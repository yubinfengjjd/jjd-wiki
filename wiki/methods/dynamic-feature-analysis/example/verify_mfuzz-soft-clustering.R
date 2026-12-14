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
source(file.path(args$code, "mfuzz_soft_clustering.R"))
suppressPackageStartupMessages({
  library(Biobase)
  library(Mfuzz)
})

# Mfuzz::yeast is the packaged public yeast cell-cycle cdc28 time-course
# ExpressionSet. The verification fixture uses the first 120 complete rows in
# original row order; rows with missing measurements are explicitly excluded
# because this hardened branch rejects NA rather than imputing them.
data(yeast)
mat_all <- Biobase::exprs(yeast)
complete_ix <- which(stats::complete.cases(mat_all))
stopifnot(length(complete_ix) >= 120L)
sel_ix <- complete_ix[seq_len(120L)]
mat <- mat_all[sel_ix, , drop = FALSE]
time_cols <- colnames(mat)
expr_df <- data.frame(feature_id = rownames(mat), mat, check.names = FALSE, stringsAsFactors = FALSE)
timepoints <- as.numeric(sub("^cdc28_", "", time_cols))
stopifnot(all(is.finite(timepoints)), all(diff(timepoints) > 0))

res <- run_mfuzz_soft_clustering(
  expr_df,
  feature_id_col = "feature_id",
  time_cols = time_cols,
  timepoints = timepoints,
  centers = 4L,
  m = 1.25,
  seed = 385L
)
pu <- res$params_used
stopifnot(
  nrow(res$standardized_expression) == 120L,
  ncol(res$standardized_expression) == 18L,
  nrow(res$membership) == 120L,
  nrow(res$cluster_centers) == 4L * 17L,
  all(res$membership$cluster >= 1L & res$membership$cluster <= 4L),
  abs(pu$membership_row_sum_max_abs_error) < 1e-8,
  identical(pu$centers, 4L),
  identical(pu$seed, 385L),
  nzchar(pu$mfuzz_version),
  nzchar(pu$estimator)
)

bad_dup <- expr_df; bad_dup$feature_id[2] <- bad_dup$feature_id[1]
expect_error("feature_id_col must contain unique", run_mfuzz_soft_clustering(bad_dup, time_cols = time_cols, timepoints = timepoints, centers = 4L, m = 1.25))
bad_na <- expr_df; bad_na[1, time_cols[1]] <- NA_real_
expect_error("time_cols must contain finite", run_mfuzz_soft_clustering(bad_na, time_cols = time_cols, timepoints = timepoints, centers = 4L, m = 1.25))
bad_zero <- expr_df; bad_zero[1, time_cols] <- 0
expect_error("Zero-variance/non-finite", run_mfuzz_soft_clustering(bad_zero, time_cols = time_cols, timepoints = timepoints, centers = 4L, m = 1.25))
expect_error("timepoints must be strictly increasing", run_mfuzz_soft_clustering(expr_df, time_cols = time_cols, timepoints = rev(timepoints), centers = 4L, m = 1.25))
expect_error("centers must be >= 2", run_mfuzz_soft_clustering(expr_df, time_cols = time_cols, timepoints = timepoints, centers = 1L, m = 1.25))
expect_error("m must be > 1", run_mfuzz_soft_clustering(expr_df, time_cols = time_cols, timepoints = timepoints, centers = 4L, m = 1.0))

utils::write.csv(res$standardized_expression, file.path(args$out, "mfuzz_standardized_expression.csv"), row.names = FALSE)
utils::write.csv(res$membership, file.path(args$out, "mfuzz_membership.csv"), row.names = FALSE)
utils::write.csv(res$cluster_centers, file.path(args$out, "mfuzz_cluster_centers.csv"), row.names = FALSE)
utils::write.csv(res$cluster_sizes, file.path(args$out, "mfuzz_cluster_sizes.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE, digits = 15)
}

checks_payload <- list(
  scope = "Real Mfuzz::yeast public cdc28 time-course interface subset (first 120 complete rows x 17 ordered timepoints); verified standardise+mfuzz fuzzy memberships, centers, cluster sizes, membership row-sum closure, and duplicate/NA/zero-variance/time-order guards.",
  checks = c(
    sprintf("features=%d,timepoints=%d,centers=%d", nrow(expr_df), length(time_cols), pu$centers),
    sprintf("cluster_sizes=%s", paste(sprintf("%s:%d", res$cluster_sizes$cluster, res$cluster_sizes$n_features), collapse = "|")),
    sprintf("membership_row_sum_max_abs_error=%.3e", pu$membership_row_sum_max_abs_error),
    "duplicate_na_zero_variance_time_order_invalid_centers_m_rejected=true",
    "params_used_with_versions_complete=true"
  ),
  environment = list(r_version = R.version.string)
)
jsonlite::write_json(checks_payload, file.path(args$out, "checks.json"), auto_unbox = TRUE, pretty = TRUE, digits = 15)
