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

res_none <- run_dorothea_viper_tf(mat, confidence = c("A", "B", "C"), minsize = 2L, viper_method = "none")
res_scale <- run_dorothea_viper_tf(mat, confidence = c("A", "B", "C"), minsize = 2L, viper_method = "scale")
score_none <- as.matrix(res_none[, -1, drop = FALSE])
score_scale <- as.matrix(res_scale[, -1, drop = FALSE])
stopifnot(
  nrow(res_none) == ncol(mat), ncol(res_none) >= 10L, all(is.finite(score_none)),
  nrow(res_scale) == ncol(mat), ncol(res_scale) >= 10L, all(is.finite(score_scale)),
  identical(dim(score_none), dim(score_scale)),
  !isTRUE(all.equal(score_none, score_scale, tolerance = 1e-12, check.attributes = FALSE))
)
params_none <- attr(res_none, "params_used")
params_scale <- attr(res_scale, "params_used")
stopifnot(
  identical(params_none$viper_method, "none"),
  identical(params_scale$viper_method, "scale"),
  identical(params_none$minsize, 2L),
  identical(params_none$confidence, c("A", "B", "C")),
  identical(params_none$eset_filter, FALSE),
  identical(params_none$pleiotropy, FALSE)
)

utils::write.csv(res_none, file.path(args$out, "dorothea_tf_activity_none.csv"), row.names = FALSE)
utils::write.csv(res_scale, file.path(args$out, "dorothea_tf_activity_scale.csv"), row.names = FALSE)
writeLines(sprintf('{"scope":"Real GSE197177 PDAC epithelial slice (%d genes x %d cells); verified native DoRothEA human regulons plus VIPER method none and method scale as distinct explicit estimators.","checks":["cells=%d, tfs_inferred=%d","all_scores_finite=true","none_and_scale_outputs_distinct=true","params_used_recorded=true","invalid_viper_methods_stop=true"]}', nrow(mat), ncol(mat), nrow(res_none), ncol(res_none) - 1L), file.path(args$out, "checks.json"), useBytes = TRUE)
