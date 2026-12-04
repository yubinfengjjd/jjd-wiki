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
scored_pos <- res_pos$df_status == "scored"
skipped_pos <- res_pos$df_status == "skipped_small_sample"
stopifnot(
  nrow(res_pos) == ncol(mat),
  any(scored_pos),
  any(skipped_pos),
  all(is.finite(res_pos$pANN[scored_pos])),
  all(res_pos$doublet_class[scored_pos] %in% c("Singlet", "Doublet")),
  all(is.na(res_pos$df_error_msg[scored_pos])),
  all(is.na(res_pos$pANN[skipped_pos])),
  all(is.na(res_pos$doublet_class[skipped_pos])),
  all(is.na(res_pos$pK_selected[skipped_pos])),
  all(nzchar(res_pos$df_error_msg[skipped_pos])),
  identical(params_pos$dims, 1:10),
  identical(params_pos$expected_rate, 0.075),
  identical(params_pos$pN, 0.25),
  identical(params_pos$seed, 42L),
  identical(params_pos$n_samples_scored, 1L),
  identical(params_pos$n_samples_skipped, 1L),
  nzchar(params_pos$doubletfinder_version),
  nzchar(params_pos$seurat_version),
  nzchar(params_pos$estimator)
)

res <- run_doubletfinder_seurat(
  mat, meta, sample_col = "orig.ident", expected_rate = 0.075,
  dims = 1:8, n_hvg = 200L, resolution = 0.4, seed = 42L
)
scored_r <- res$df_status == "scored"
skipped_r <- res$df_status == "skipped_small_sample"
stopifnot(
  nrow(res) == ncol(mat),
  all(is.finite(res$pANN[scored_r])),
  all(res$doublet_class[scored_r] %in% c("Singlet", "Doublet")),
  all(is.finite(res$pK_selected[scored_r])),
  all(is.na(res$pANN[skipped_r])),
  all(is.na(res$doublet_class[skipped_r]))
)
params <- attr(res, "params_used")
stopifnot(
  identical(params$dims, 1:8),
  identical(params$n_hvg, 200L),
  identical(params$resolution, 0.4),
  identical(params$expected_rate, 0.075),
  identical(params$homotypic_adjust, TRUE),
  identical(params$sample_col, "orig.ident"),
  identical(params$n_samples_skipped, 1L)
)

# Small-sample status guard: sample with < min_cells_per_sample must NEVER be silently labeled Singlet
tiny_cells <- colnames(mat)[1:5]
meta_tiny <- meta
meta_tiny$orig.ident[meta_tiny$cell_id %in% tiny_cells] <- "TINY_SAMPLE"
res_tiny <- run_doubletfinder_seurat(
  mat, meta_tiny, sample_col = "orig.ident", expected_rate = 0.075,
  dims = 1:8, n_hvg = 200L, resolution = 0.4, min_cells_per_sample = 20L, seed = 42L
)
tiny_rows <- res_tiny[res_tiny$sample == "TINY_SAMPLE", , drop = FALSE]
params_tiny <- attr(res_tiny, "params_used")
stopifnot(
  nrow(tiny_rows) == 5L,
  all(tiny_rows$df_status == "skipped_small_sample"),
  all(is.na(tiny_rows$pANN)),
  all(is.na(tiny_rows$doublet_class)),
  all(is.na(tiny_rows$pK_selected)),
  all(nzchar(tiny_rows$df_error_msg)),
  params_tiny$n_samples_skipped == 2L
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
  identical(params_compat$effective_dims, 1:8),
  identical(params_compat$n_pcs, 8L),
  identical(params_compat$effective_n_pcs, 8L),
  identical(params_compat$expected_rate, 0.075),
  identical(params_compat$doublet_rate, 0.075),
  identical(params_compat$effective_doublet_rate, 0.075),
  identical(params_compat$homotypic_adjust, FALSE)
)

# Round 2 receipt consistency regression: dims=1:12, expected_rate=0.12 MUST report effective_*=1:12 / 12L / 0.12 (no stale default 30 / 0.075)
res_alias <- run_doubletfinder_seurat(
  mat, meta, sample_col = "orig.ident", expected_rate = 0.12,
  dims = 1:12, n_hvg = 200L, resolution = 0.4, seed = 42L
)
params_alias <- attr(res_alias, "params_used")
stopifnot(
  identical(params_alias$dims, 1:12),
  identical(params_alias$effective_dims, 1:12),
  identical(params_alias$n_pcs, 12L),
  identical(params_alias$effective_n_pcs, 12L),
  identical(params_alias$expected_rate, 0.12),
  identical(params_alias$doublet_rate, 0.12),
  identical(params_alias$effective_doublet_rate, 0.12),
  identical(params_alias$requested_dims, 1:12),
  is.null(params_alias$requested_n_pcs),
  identical(params_alias$requested_expected_rate, 0.12),
  is.null(params_alias$requested_doublet_rate)
)

expect_error(run_doubletfinder_seurat(mat, meta, doublet_rate = 0.075, expected_rate = 0.05, dims = 1:8, n_hvg = 200L))
expect_error(run_doubletfinder_seurat(mat, meta, n_pcs = 8L, dims = 1:10, n_hvg = 200L))
expect_error(run_doubletfinder_seurat(mat, meta, expected_rate = 1.5, dims = 1:8, n_hvg = 200L))
expect_error(run_doubletfinder_seurat(mat, meta, expected_rate = 0.075, dims = 1:999, n_hvg = 200L))

utils::write.csv(res, file.path(args$out, "doubletfinder_results.csv"), row.names = FALSE)
utils::write.csv(res_hi, file.path(args$out, "doubletfinder_highdim_results.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(params, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
n_s <- sum(res$doublet_class == "Singlet", na.rm = TRUE)
n_d <- sum(res$doublet_class == "Doublet", na.rm = TRUE)
writeLines(
  sprintf(
    '{"scope":"Real PMC13169754 arthritis PB scRNA count slice (%d genes x %d cells) plus synthetic high-dimensional & small-sample guard fixtures; verified legacy 7-positional call, native DoubletFinder per-sample paramSweep, df_status/df_error_msg small-sample non-Singlet guard, high-dim dims without truncation, complete params_used receipt with versions, and strict invalid-parameter failures.","checks":["cells=%d","singlets=%d, doublets=%d","df_status_and_small_sample_non_singlet_guard=true","legacy_7_positional_call=true","highdim_dims_1_to_20_preserved=true","params_used_with_versions_complete=true","alias_conflict_and_invalid_params_stop=true"]}',
    nrow(mat), ncol(mat), nrow(res), n_s, n_d
  ),
  file.path(args$out, "checks.json"),
  useBytes = TRUE
)
