#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "coxph_final_zph_rmst_tt_gate.R"))

RNGkind("Mersenne-Twister", "Inversion", "Rejection")
set.seed(42L)
n <- 240L
df <- data.frame(
  OS.time = stats::rexp(n, rate = 0.001) + 10,
  OS = stats::rbinom(n, 1, 0.45),
  age_years = stats::rnorm(n, 58, 10),
  stage_grouped = sample(c("I_II", "III_IV", ""), n, replace = TRUE, prob = c(0.55, 0.35, 0.10)),
  target_ok = stats::rnorm(n),
  target_const = rep(1.0, n),
  stringsAsFactors = FALSE
)
df$target_ph_bad <- ifelse(df$OS.time < stats::median(df$OS.time) & df$OS == 1, stats::rnorm(n, 2.2, 0.6), stats::rnorm(n, -0.8, 0.6))

# 1) Adjusted model with explicit covariates + zero-variance target skipped honestly
res <- run_coxph_final_zph_rmst_tt_gate(
  df,
  target_cols = c("target_ok", "target_ph_bad", "target_const"),
  covariates = c("age_years", "stage_grouped"),
  ph_alpha = 0.05
)
pu <- res$params_used
stopifnot(
  nrow(res$cox_table) == 2L,
  identical(pu$skipped_zero_var_targets, "target_const"),
  all(res$cox_table$n_complete == sum(nzchar(df$stage_grouped))),
  identical(pu$n_rows_input, n),
  identical(pu$n_rows_complete, sum(nzchar(df$stage_grouped))),
  nzchar(pu$survival_version),
  nzchar(pu$estimator)
)
bad_row <- res$cox_table[res$cox_table$target == "target_ph_bad", ]
stopifnot(!bad_row$constant_hr_eligible, is.na(bad_row$HR))
stopifnot(all(c("rmst_5yr_diff_days", "tt_time_slope_loghr", "rmst_contrast_type", "tt_contrast_type") %in% colnames(res$rmst_tt_table)))
stopifnot(any(res$zph_table$model_stage == "final_fitted"))

# 2) Default unadjusted model (covariates=NULL) works cleanly
res_unadj <- run_coxph_final_zph_rmst_tt_gate(df, target_cols = c("target_ok", "target_ph_bad"))
stopifnot(nrow(res_unadj$cox_table) == 2L, length(res_unadj$params_used$covariates) == 0L)

# 3) Negative guards: missing declared covariate, non-binary event (2), invalid ph_alpha
expect_error(run_coxph_final_zph_rmst_tt_gate(df, target_cols = "target_ok", covariates = "ABSENT_COV"))
df_bad_ev <- df; df_bad_ev$OS[1] <- 2L
expect_error(run_coxph_final_zph_rmst_tt_gate(df_bad_ev, target_cols = "target_ok"))
expect_error(run_coxph_final_zph_rmst_tt_gate(df, target_cols = "target_ok", ph_alpha = 1.2))

utils::write.csv(res$cox_table, file.path(args$out, "cox_ph_gate_table.csv"), row.names = FALSE)
utils::write.csv(res$zph_table, file.path(args$out, "zph_table.csv"), row.names = FALSE)
utils::write.csv(res$rmst_tt_table, file.path(args$out, "rmst_tt_table.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(sprintf(
  '{"scope":"Synthetic 240-patient survival fixture; verified adjusted & default covariates=NULL Cox PH gate, suppressed constant HR on PH violation with separate RMST/tt columns, zero-var target audit, {0,1} event & missing-col guards, and complete params_used.","checks":["n_complete=%d, targets_fitted=%d, skipped_zero_var=1","ph_violated_hr_suppressed_and_rmst_tt_emitted=true","unadjusted_covariates_null_verified=true","missing_cov_and_nonbinary_event_rejected=true","params_used_with_versions_complete=true"]}',
  pu$n_rows_complete, pu$n_targets_fitted
), file.path(args$out, "checks.json"), useBytes = TRUE)
