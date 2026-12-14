#!/usr/bin/env Rscript
parse_args <- function(a) {
  o <- list(); i <- 1L
  while (i <= length(a)) {
    if (startsWith(a[i], "--") && i < length(a)) {
      o[[substring(a[i], 3L)]] <- a[i + 1L]; i <- i + 2L
    } else i <- i + 1L
  }
  o
}
expect_error <- function(expected, expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  if (!grepl(expected, conditionMessage(err), fixed = TRUE)) stop(err)
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "ropls_oplsda_ordination.R"))
suppressPackageStartupMessages(library(ropls))

# ropls::sacurine is the package's public human urine metabolomics example
# (183 samples x 109 metabolites). No private metabolomics data are used.
data(sacurine)
xmat <- sacurine[["dataMatrix"]]
smeta <- sacurine[["sampleMetadata"]]
stopifnot(nrow(xmat) == 183L, ncol(xmat) == 109L)
x_df <- data.frame(
  sample_id = rownames(xmat),
  group = as.character(smeta[["gender"]]),
  xmat,
  check.names = FALSE,
  stringsAsFactors = FALSE
)
feature_cols <- colnames(xmat)

res <- run_ropls_oplsda_ordination(
  x_df,
  sample_id_col = "sample_id",
  group_col = "group",
  feature_cols = feature_cols,
  predI = 1L,
  orthoI = 1L,
  scaleC = "pareto",
  crossvalI = 7L,
  permI = 0L,
  seed = 385L
)
pu <- res$params_used
stopifnot(identical(pu$orthoI, 1L))
expect_error("orthoI must be >= 1", run_ropls_oplsda_ordination(x_df, feature_cols = feature_cols, orthoI = 0L))
stopifnot(
  nrow(res$scores) == 183L,
  nrow(res$variable_metrics) == 109L,
  all(is.finite(res$scores$T1)),
  all(is.finite(res$scores$OrthoT1)),
  all(is.finite(res$variable_metrics$vip)),
  identical(pu$n_samples, 183L),
  identical(pu$n_features, 109L),
  identical(pu$seed, 385L),
  nzchar(pu$ropls_version),
  nzchar(pu$estimator)
)

bad_dup <- x_df; bad_dup$sample_id[2] <- bad_dup$sample_id[1]
expect_error("sample_id_col must contain unique", run_ropls_oplsda_ordination(bad_dup, feature_cols = feature_cols, crossvalI = 5, permI = 0))
bad_na <- x_df; bad_na[1, feature_cols[1]] <- NA_real_
expect_error("feature_cols must contain finite", run_ropls_oplsda_ordination(bad_na, feature_cols = feature_cols, crossvalI = 5, permI = 0))
bad_zero <- x_df; bad_zero[, feature_cols[1]] <- 0
expect_error("Zero-variance feature", run_ropls_oplsda_ordination(bad_zero, feature_cols = feature_cols, crossvalI = 5, permI = 0))
bad_group <- x_df; bad_group$group[1] <- "third_class"
expect_error("exactly two classes", run_ropls_oplsda_ordination(bad_group, feature_cols = feature_cols, crossvalI = 5, permI = 0))
expect_error("at least crossvalI=500", run_ropls_oplsda_ordination(x_df, feature_cols = feature_cols, crossvalI = 500, permI = 0))

utils::write.csv(res$scores, file.path(args$out, "oplsda_scores.csv"), row.names = FALSE)
utils::write.csv(res$variable_metrics, file.path(args$out, "oplsda_variable_metrics.csv"), row.names = FALSE)
utils::write.csv(res$model_metrics, file.path(args$out, "oplsda_model_metrics.csv"), row.names = FALSE)
utils::write.csv(res$summary_metrics, file.path(args$out, "oplsda_summary_metrics.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE, digits = 15)
}

checks_payload <- list(
  scope = "Real ropls::sacurine public metabolomics matrix (183 samples x 109 metabolites); verified binary OPLS-DA predictive/orthogonal scores, VIP/loadings, model diagnostics, and duplicate/NA/zero-variance/multiclass/cross-validation guards. No private metabolomics data used.",
  checks = c(
    sprintf("samples=%d,features=%d,class_counts=%s", pu$n_samples, pu$n_features, pu$class_counts),
    sprintf("vip_max=%.4f,r2y_cum=%.4f,q2_cum=%.4f", max(res$variable_metrics$vip), res$summary_metrics[["R2Y(cum)"]][1], res$summary_metrics[["Q2(cum)"]][1]),
    "orthoI_zero_duplicate_na_zero_variance_multiclass_bad_crossval_rejected=true",
    "params_used_with_versions_complete=true"
  ),
  environment = list(r_version = R.version.string)
)
jsonlite::write_json(checks_payload, file.path(args$out, "checks.json"), auto_unbox = TRUE, pretty = TRUE, digits = 15)
