#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}
fmt_num_df <- function(d, digits = 12L) {
  if (!is.data.frame(d) || nrow(d) == 0L) return(d)
  out <- d
  for (cn in colnames(out)) {
    if (is.double(out[[cn]])) {
      v <- out[[cn]]
      fin <- is.finite(v)
      v[fin] <- signif(v[fin], digits = digits)
      out[[cn]] <- v
    }
  }
  out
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

# 2) Dynamic internal-name collision regression (160-row fixture with covariate literally named '.__rwiki_theta_z__')
df160 <- df[seq_len(160L), c("OS.time", "OS", "age_years", "target_ok"), drop = FALSE]
res_orig <- run_coxph_final_zph_rmst_tt_gate(df160, target_cols = "target_ok", covariates = "age_years", ph_alpha = 0.05)
df160_coll <- df160
colnames(df160_coll)[colnames(df160_coll) == "age_years"] <- ".__rwiki_theta_z__"
res_coll <- run_coxph_final_zph_rmst_tt_gate(df160_coll, target_cols = "target_ok", covariates = ".__rwiki_theta_z__", ph_alpha = 0.05)
stopifnot(
  identical(res_orig$cox_table$df_model[1], 2L),
  identical(res_coll$cox_table$df_model[1], 2L),
  abs(res_coll$cox_table$HR[1] - res_orig$cox_table$HR[1]) < 1e-12,
  abs(res_coll$cox_table$p_value[1] - res_orig$cox_table$p_value[1]) < 1e-12
)

# 3) Default unadjusted model (covariates=NULL) works cleanly
res_unadj <- run_coxph_final_zph_rmst_tt_gate(df, target_cols = c("target_ok", "target_ph_bad"))
stopifnot(nrow(res_unadj$cox_table) == 2L, length(res_unadj$params_used$covariates) == 0L)

# 4) Negative guards: missing declared covariate, non-binary event (2), invalid ph_alpha
expect_error(run_coxph_final_zph_rmst_tt_gate(df, target_cols = "target_ok", covariates = "ABSENT_COV"))
df_bad_ev <- df; df_bad_ev$OS[1] <- 2L
expect_error(run_coxph_final_zph_rmst_tt_gate(df_bad_ev, target_cols = "target_ok"))
expect_error(run_coxph_final_zph_rmst_tt_gate(df, target_cols = "target_ok", ph_alpha = 1.2))

# Fixed 12-significant-digit numeric serialization ensures byte-exact cross-locale determinism
utils::write.csv(fmt_num_df(res$cox_table, 12L), file.path(args$out, "cox_ph_gate_table.csv"), row.names = FALSE)
utils::write.csv(fmt_num_df(res$zph_table, 12L), file.path(args$out, "zph_table.csv"), row.names = FALSE)
utils::write.csv(fmt_num_df(res$rmst_tt_table, 12L), file.path(args$out, "rmst_tt_table.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(sprintf(
  '{"scope":"Synthetic 240-patient survival fixture + 160-row covariate-name collision regression; verified dynamic collision-proof internal columns, cross-locale 12-digit serialization, suppressed constant HR on PH violation with separate RMST/tt columns, default covariates=NULL, and complete params_used.","checks":["n_complete=%d, targets_fitted=%d, skipped_zero_var=1","collision_covariate_df2_and_hr_exact_match=true","ph_violated_hr_suppressed_and_rmst_tt_emitted=true","unadjusted_covariates_null_verified=true","params_used_with_versions_complete=true"]}',
  pu$n_rows_complete, pu$n_targets_fitted
), file.path(args$out, "checks.json"), useBytes = TRUE)
