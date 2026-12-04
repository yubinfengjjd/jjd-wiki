#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "scdblfinder_doublet.R"))

cnt <- utils::read.csv(file.path(args$example, "pdac_scrna_counts_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta <- utils::read.csv(file.path(args$example, "pdac_scrna_meta_slice.csv"), stringsAsFactors = FALSE)
mat <- as.matrix(cnt[, -1, drop = FALSE]); rownames(mat) <- cnt$gene
storage.mode(mat) <- "integer"

# Real slice has Case1_Primary (n=85) + Case1_LiverMet (n=5):
# 1) Default small_sample_policy='error' MUST error (refusing silent cross-sample pooling!)
expect_error(run_scdblfinder_doublet(mat, meta, sample_col = "sample", dims = 10L, k = 10L, nfeatures = 100L, min_cells_per_sample = 20L, seed = 42L))

# 2) Explicit small_sample_policy='skip' scores Case1_Primary (n=85) and honestly marks Case1_LiverMet (n=5) as skipped_small_sample
res <- run_scdblfinder_doublet(
  mat, meta, sample_col = "sample",
  dims = 10L, k = 10L, nfeatures = 100L,
  min_cells_per_sample = 20L, small_sample_policy = "skip", seed = 42L
)
pu <- attr(res, "params_used")
scored <- res$scdbl_status == "scored"
skipped <- res$scdbl_status == "skipped_small_sample"
stopifnot(
  nrow(res) == ncol(mat),
  sum(scored) == 85L,
  sum(skipped) == 5L,
  all(is.finite(res$scDblFinder_score[scored])),
  all(res$scDblFinder_class[scored] %in% c("singlet", "doublet")),
  all(is.na(res$scdbl_error_msg[scored])),
  all(is.na(res$scDblFinder_score[skipped])),
  all(is.na(res$scDblFinder_class[skipped])),
  all(nzchar(res$scdbl_error_msg[skipped])),
  identical(pu$n_samples_scored, 1L),
  identical(pu$n_samples_skipped, 1L),
  identical(pu$skipped_samples, "Case1_LiverMet"),
  identical(pu$dims, 10L),
  nzchar(pu$scdblfinder_version),
  nzchar(pu$estimator)
)

# 3) Multi-sample per_sample_mode=TRUE under strict small_sample_policy='error' (two balanced >=40-cell samples)
prim_idx <- which(meta$sample == "Case1_Primary")
mat_2s <- mat[, prim_idx, drop = FALSE]
meta_2s <- meta[prim_idx, , drop = FALSE]
meta_2s$sample <- c(rep("S_A", 42L), rep("S_B", length(prim_idx) - 42L))
res_strict <- run_scdblfinder_doublet(
  mat_2s, meta_2s,
  sample_col = "sample", dims = 10L, k = 10L, nfeatures = 100L,
  min_cells_per_sample = 30L, small_sample_policy = "error", seed = 42L
)
pu_strict <- attr(res_strict, "params_used")
stopifnot(
  all(res_strict$scdbl_status == "scored"),
  identical(pu_strict$n_samples_scored, 2L),
  identical(pu_strict$n_samples_skipped, 0L),
  isTRUE(pu_strict$per_sample_mode)
)

# 4) Negative guards: float counts, negative counts, NA counts, explicit rownames conflict, dims overflow
mat_float <- mat_2s; storage.mode(mat_float) <- "double"; mat_float[1, 1] <- 2.5
expect_error(run_scdblfinder_doublet(mat_float, meta_2s, dims = 10L, min_cells_per_sample = 30L))
mat_neg <- mat_2s; mat_neg[1, 1] <- -1L
expect_error(run_scdblfinder_doublet(mat_neg, meta_2s, dims = 10L, min_cells_per_sample = 30L))
mat_na <- mat_2s; mat_na[1, 1] <- NA_integer_
expect_error(run_scdblfinder_doublet(mat_na, meta_2s, dims = 10L, min_cells_per_sample = 30L))
meta_conf <- meta_2s; rownames(meta_conf) <- meta_conf$cell_id; meta_conf$cell_id <- rev(meta_conf$cell_id)
expect_error(run_scdblfinder_doublet(mat_2s, meta_conf, cell_id_col = "cell_id", dims = 10L, min_cells_per_sample = 30L))
expect_error(run_scdblfinder_doublet(mat_2s, meta_2s, dims = 99L, min_cells_per_sample = 30L))

utils::write.csv(res, file.path(args$out, "scdblfinder_results.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
n_s <- sum(res$scDblFinder_class == "singlet", na.rm = TRUE)
n_d <- sum(res$scDblFinder_class == "doublet", na.rm = TRUE)
writeLines(
  sprintf(
    '{"scope":"Real GSE197177 PDAC scRNA count slice (%d genes x %d cells: Case1_Primary=85, Case1_LiverMet=5; explicit dims=10L, min_cells_per_sample=20L; production defaults 20L/50L); verified per-sample scDblFinder without silent cross-sample pooling, small_sample_policy error & skip modes, non-negative integer & key-conflict guards, and complete params_used.","checks":["cells=%d, scored=%d, skipped=%d","singlets=%d, doublets=%d","per_sample_multi_sample_and_skip_policy_verified=true","float_neg_na_dims_and_keyconflict_rejected=true","params_used_with_versions_complete=true"]}',
    nrow(mat), ncol(mat), nrow(res), sum(scored), sum(skipped), n_s, n_d
  ),
  file.path(args$out, "checks.json"),
  useBytes = TRUE
)
