#!/usr/bin/env Rscript
if (.Platform$OS.type == "windows" && requireNamespace("clusterProfiler", quietly = TRUE)) {
  invisible(loadNamespace("clusterProfiler"))
}
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "dorothea_viper_tf.R"))

expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

cnt <- utils::read.csv(file.path(args$example, "pdac_epi_counts_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
mat <- as.matrix(cnt[, -1, drop = FALSE]); rownames(mat) <- cnt$gene

expect_error(run_dorothea_viper_tf(mat, viper_method = "rank", minsize = 2L))
expect_error(run_dorothea_viper_tf(mat, viper_method = "", minsize = 2L))
# Negative guard: chunking under viper_method="scale" must error (refuses per-chunk rescaling drift)
expect_error(run_dorothea_viper_tf(mat, viper_method = "scale", minsize = 2L, chunk_size = 15L))

res_none <- run_dorothea_viper_tf(mat, confidence = c("A", "B", "C"), minsize = 2L, viper_method = "none", chunk_size = NULL, target_tfs = c("MYC", "CNBP", "FAKE_TF_XYZ"))
res_dense_chunk <- run_dorothea_viper_tf(mat, confidence = c("A", "B", "C"), minsize = 2L, viper_method = "none", chunk_size = 20L)
mat_sp <- Matrix::Matrix(mat, sparse = TRUE)
res_sp_full <- run_dorothea_viper_tf(mat_sp, confidence = c("A", "B", "C"), minsize = 2L, viper_method = "none", chunk_size = NULL)
res_chunk <- run_dorothea_viper_tf(mat_sp, confidence = c("A", "B", "C"), minsize = 2L, viper_method = "none", chunk_size = 20L)
res_scale <- run_dorothea_viper_tf(mat, confidence = c("A", "B", "C"), minsize = 2L, viper_method = "scale", chunk_size = NULL)

score_none <- as.matrix(res_none[, -1, drop = FALSE])
score_dense_chunk <- as.matrix(res_dense_chunk[, -1, drop = FALSE])
score_sp_full <- as.matrix(res_sp_full[, -1, drop = FALSE])
score_chunk <- as.matrix(res_chunk[, -1, drop = FALSE])
score_scale <- as.matrix(res_scale[, -1, drop = FALSE])
chunk_max_diff <- max(max(abs(score_none - score_dense_chunk)), max(abs(score_sp_full - score_chunk)))
sp_dense_cor <- stats::cor(as.numeric(score_none), as.numeric(score_chunk))

stopifnot(
  nrow(res_none) == ncol(mat), ncol(res_none) >= 10L, all(is.finite(score_none)),
  nrow(res_scale) == ncol(mat), ncol(res_scale) >= 10L, all(is.finite(score_scale)),
  identical(dim(score_none), dim(score_scale)),
  identical(dim(score_none), dim(score_chunk)),
  chunk_max_diff < 1e-12,
  sp_dense_cor >= 0.9999,
  !isTRUE(all.equal(score_none, score_scale, tolerance = 1e-12, check.attributes = FALSE))
)
params_none <- attr(res_none, "params_used")
params_chunk <- attr(res_chunk, "params_used")
params_scale <- attr(res_scale, "params_used")
cov_aud <- attr(res_none, "coverage_audit")
stopifnot(
  identical(params_none$viper_method, "none"),
  identical(params_scale$viper_method, "scale"),
  identical(params_none$minsize, 2L),
  identical(params_none$confidence, c("A", "B", "C")),
  identical(params_none$eset_filter, FALSE),
  identical(params_none$pleiotropy, FALSE),
  identical(params_none$species, "human"),
  isTRUE(params_chunk$chunking_used),
  params_chunk$n_chunks >= 2L,
  nzchar(params_none$dorothea_version),
  nzchar(params_none$viper_version),
  is.data.frame(cov_aud),
  nrow(cov_aud) == 3L,
  identical(cov_aud$all_db_confidences[cov_aud$tf == "FAKE_TF_XYZ"], "ABSENT")
)

utils::write.csv(res_none, file.path(args$out, "dorothea_tf_activity_none.csv"), row.names = FALSE)
utils::write.csv(res_scale, file.path(args$out, "dorothea_tf_activity_scale.csv"), row.names = FALSE)
utils::write.csv(cov_aud, file.path(args$out, "dorothea_target_tf_coverage.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(params_none, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(
  sprintf(
    '{"scope":"Real GSE197177 PDAC epithelial slice (%d genes x %d cells); verified native DoRothEA regulons + VIPER none/scale, Windows-safe sparse cell-chunking exact parity (max_diff=%.2e), chunk+scale drift rejection, target_tfs coverage audit, and complete params_used.","checks":["cells=%d, tfs_inferred=%d","all_scores_finite=true","none_and_scale_outputs_distinct=true","sparse_chunk_exact_parity_max_diff=%.2e","chunk_plus_scale_rejected=true","target_tf_coverage_audit_verified=true","params_used_with_versions_complete=true"]}',
    nrow(mat), ncol(mat), chunk_max_diff, nrow(res_none), ncol(res_none) - 1L, chunk_max_diff
  ),
  file.path(args$out, "checks.json"),
  useBytes = TRUE
)
