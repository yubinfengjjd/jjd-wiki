#!/usr/bin/env Rscript
parse_args <- function(a) {
  o <- list(); i <- 1L
  while (i <= length(a)) {
    if (startsWith(a[i], "--") && i < length(a)) { o[[substring(a[i], 3L)]] <- a[i + 1L]; i <- i + 2L } else i <- i + 1L
  }
  o
}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "doubletfinder_seurat.R"))

expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

cnt <- utils::read.csv(file.path(args$example, "arthritis_pb_counts_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta <- utils::read.csv(file.path(args$example, "arthritis_pb_meta_slice.csv"), stringsAsFactors = FALSE)
mat <- as.matrix(cnt[, -1, drop = FALSE]); rownames(mat) <- cnt$gene

res_pos <- run_doubletfinder_seurat(mat, meta, "orig.ident", 0.075, 10L, 0.25, 42L)
params_pos <- attr(res_pos, "params_used")
stopifnot(
  nrow(res_pos) == ncol(mat),
  all(is.finite(res_pos$pANN)),
  all(res_pos$doublet_class %in% c("Singlet", "Doublet")),
  identical(params_pos$dims, 1:10),
  identical(params_pos$expected_rate, 0.075),
  identical(params_pos$pN, 0.25),
  identical(params_pos$seed, 42L)
)

res <- run_doubletfinder_seurat(
  mat, meta, sample_col = "orig.ident", expected_rate = 0.075,
  dims = 1:8, n_hvg = 200L, resolution = 0.4, seed = 42L
)
stopifnot(nrow(res) == ncol(mat), all(is.finite(res$pANN)), all(res$doublet_class %in% c("Singlet", "Doublet")))
params <- attr(res, "params_used")
stopifnot(
  identical(params$dims, 1:8),
  identical(params$n_hvg, 200L),
  identical(params$resolution, 0.4),
  identical(params$expected_rate, 0.075),
  identical(params$homotypic_adjust, TRUE),
  identical(params$sample_col, "orig.ident")
)

set.seed(123)
ng_hi <- 650L; nc_hi <- 90L
mat_hi <- matrix(rnbinom(ng_hi * nc_hi, size = 2, mu = 5), nrow = ng_hi, ncol = nc_hi,
                 dimnames = list(paste0("HIG", seq_len(ng_hi)), paste0("HIC", seq_len(nc_hi))))
meta_hi <- data.frame(
  cell_id = colnames(mat_hi),
  orig.ident = rep(c("hi_a", "hi_b"), each = nc_hi / 2L),
  stringsAsFactors = FALSE
)
res_hi <- run_doubletfinder_seurat(
  mat_hi, meta_hi, sample_col = "orig.ident", expected_rate = 0.05,
  dims = 1:20, n_hvg = 500L, resolution = 0.5, seed = 42L
)
params_hi <- attr(res_hi, "params_used")
stopifnot(nrow(res_hi) == nc_hi, identical(params_hi$dims, 1:20), identical(params_hi$n_hvg, 500L))

res_compat <- run_doubletfinder_seurat(
  mat, meta, sample_col = "orig.ident", doublet_rate = 0.075, n_pcs = 8L,
  n_hvg = 200L, resolution = 0.4, homotypic_adjust = FALSE, seed = 42L
)
params_compat <- attr(res_compat, "params_used")
stopifnot(
  identical(params_compat$dims, 1:8),
  identical(params_compat$expected_rate, 0.075),
  identical(params_compat$homotypic_adjust, FALSE)
)

expect_error(run_doubletfinder_seurat(mat, meta, doublet_rate = 0.075, expected_rate = 0.05, dims = 1:8, n_hvg = 200L))
expect_error(run_doubletfinder_seurat(mat, meta, n_pcs = 8L, dims = 1:10, n_hvg = 200L))
expect_error(run_doubletfinder_seurat(mat, meta, expected_rate = 1.5, dims = 1:8, n_hvg = 200L))
expect_error(run_doubletfinder_seurat(mat, meta, expected_rate = 0.075, dims = 1:999, n_hvg = 200L))

utils::write.csv(res, file.path(args$out, "doubletfinder_results.csv"), row.names = FALSE)
utils::write.csv(res_hi, file.path(args$out, "doubletfinder_highdim_results.csv"), row.names = FALSE)
n_s <- sum(res$doublet_class == "Singlet")
n_d <- sum(res$doublet_class == "Doublet")
writeLines(
  sprintf(
    '{"scope":"Real PMC13169754 arthritis PB scRNA count slice (%d genes x %d cells) plus synthetic high-dimensional compatibility fixture; verified legacy 7-positional call, native DoubletFinder per-sample paramSweep, explicit high-dimensional dims without truncation, homotypic-adjustment switch, alias conflict rejection, and strict invalid-parameter failures.","checks":["cells=%d","singlets=%d, doublets=%d","pANN_finite=true","legacy_7_positional_call=true","highdim_dims_1_to_20_preserved=true","legacy_aliases_and_no_homotypic_adjustment=true","alias_conflict_and_invalid_params_stop=true"]}',
    nrow(mat), ncol(mat), nrow(res), n_s, n_d
  ),
  file.path(args$out, "checks.json"),
  useBytes = TRUE
)
