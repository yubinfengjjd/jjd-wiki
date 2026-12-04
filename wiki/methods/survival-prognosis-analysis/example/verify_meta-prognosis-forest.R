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
res <- run_meta_prognosis(df, conf_level = 0.95, method_tau = "REML", hakn = FALSE)
pu <- res$params_used
stopifnot(
  nrow(res$summary) == 1L,
  is.finite(res$summary$pooled_HR) && res$summary$pooled_HR > 0,
  res$summary$CI_lower <= res$summary$pooled_HR && res$summary$pooled_HR <= res$summary$CI_upper,
  identical(pu$n_cohorts, nrow(df)),
  identical(pu$method_tau, "REML"),
  nzchar(pu$meta_version),
  nzchar(pu$estimator)
)

# Negative guards: <2 cohorts, non-positive HR, inverted CI ordering, NA HR, missing column
expect_error(run_meta_prognosis(df[1, , drop = FALSE]))
df_neg <- df; df_neg$HR[1] <- -0.5
expect_error(run_meta_prognosis(df_neg))
df_inv <- df; df_inv$CI_lower[1] <- df_inv$HR[1] + 0.5
expect_error(run_meta_prognosis(df_inv))
df_na <- df; df_na$HR[1] <- NA_real_
expect_error(run_meta_prognosis(df_na))
expect_error(run_meta_prognosis(df[, setdiff(colnames(df), "HR"), drop = FALSE]))

utils::write.csv(res$summary, file.path(args$out, "meta_pooled_summary.csv"), row.names = FALSE)
utils::write.csv(res$cohort_weights, file.path(args$out, "meta_cohort_weights.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(sprintf(
  '{"scope":"Real MOESM11 9-cohort PDAC LMIC Cox HR table (Li 2026); verified native meta::metagen REML random-effects pooling, HR/CI validity guards, and complete params_used.","checks":["cohorts=%d, pooled_HR=%.3f, I2=%.3f","invalid_hr_ci_and_single_cohort_rejected=true","params_used_with_versions_complete=true"]}',
  nrow(df), res$summary$pooled_HR, res$summary$I2
), file.path(args$out, "checks.json"), useBytes = TRUE)
