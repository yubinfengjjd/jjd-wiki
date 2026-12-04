#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "meta_prognosis_forest.R"))

df <- utils::read.csv(file.path(args$example, "pdac_moesm11_cohorts.csv"), stringsAsFactors = FALSE)
res <- run_meta_prognosis(df, conf_level = 0.95, method_tau = "REML", hakn = FALSE, input_ci_level = 0.95)
pu <- res$params_used
stopifnot(
  nrow(res$summary) == 1L,
  is.finite(res$summary$pooled_HR) && res$summary$pooled_HR > 0,
  res$summary$CI_lower <= res$summary$pooled_HR && res$summary$pooled_HR <= res$summary$CI_upper,
  identical(pu$n_cohorts, nrow(df)),
  identical(pu$input_ci_level, 0.95),
  identical(pu$conf_level, 0.95),
  identical(pu$method_tau, "REML"),
  nzchar(pu$meta_version),
  nzchar(pu$estimator)
)

# 2) Separation of input_ci_level vs output conf_level regression:
# Changing ONLY output conf_level (0.95 -> 0.90) MUST keep pooled_HR, weights, and tau^2 invariant (<1e-12)
# while strictly narrowing the pooled output CI!
two_df <- data.frame(
  cohort = c("Study_A", "Study_B"),
  HR = c(1.2, 3.0),
  CI_lower = c(0.8, 1.3),
  CI_upper = c(1.8, 6.92),
  stringsAsFactors = FALSE
)
r95 <- run_meta_prognosis(two_df, conf_level = 0.95, input_ci_level = 0.95)
r90 <- run_meta_prognosis(two_df, conf_level = 0.90, input_ci_level = 0.95)
stopifnot(
  abs(r95$summary$pooled_HR - r90$summary$pooled_HR) < 1e-12,
  abs(r95$summary$tau2 - r90$summary$tau2) < 1e-12,
  max(abs(r95$cohort_weights$weight_pct - r90$cohort_weights$weight_pct)) < 1e-12,
  r90$summary$CI_lower > r95$summary$CI_lower,
  r90$summary$CI_upper < r95$summary$CI_upper
)

# 3) Negative guards: <2 cohorts, non-positive HR, inverted CI ordering, NA HR, missing column, invalid input_ci_level
expect_error(run_meta_prognosis(df[1, , drop = FALSE]))
df_neg <- df; df_neg$HR[1] <- -0.5
expect_error(run_meta_prognosis(df_neg))
df_inv <- df; df_inv$CI_lower[1] <- df_inv$HR[1] + 0.5
expect_error(run_meta_prognosis(df_inv))
df_na <- df; df_na$HR[1] <- NA_real_
expect_error(run_meta_prognosis(df_na))
expect_error(run_meta_prognosis(df[, setdiff(colnames(df), "HR"), drop = FALSE]))
expect_error(run_meta_prognosis(df, input_ci_level = 1.5))

utils::write.csv(res$summary, file.path(args$out, "meta_pooled_summary.csv"), row.names = FALSE)
utils::write.csv(res$cohort_weights, file.path(args$out, "meta_cohort_weights.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(sprintf(
  '{"scope":"Real MOESM11 9-cohort PDAC LMIC Cox HR table (Li 2026) + 2-study input_ci_level vs output conf_level separation regression; verified native meta::metagen REML pooling invariance, HR/CI validity guards, and complete params_used.","checks":["cohorts=%d, pooled_HR=%.3f, I2=%.3f","conf_level_0.95_to_0.90_preserves_hr_weights_tau2_and_narrows_ci=true","invalid_hr_ci_and_single_cohort_rejected=true","params_used_with_versions_complete=true"]}',
  nrow(df), res$summary$pooled_HR, res$summary$I2
), file.path(args$out, "checks.json"), useBytes = TRUE)
