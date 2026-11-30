args <- commandArgs(trailingOnly = TRUE)
code_dir <- args[match("--code", args) + 1L]
output_dir <- args[match("--out", args) + 1L]
source(file.path(code_dir, "coxph_final_zph_rmst_tt_gate.R"))
set.seed(42)
n <- 240
df <- data.frame(
  OS.time = rexp(n, rate=0.001) + 10,
  OS = rbinom(n, 1, 0.45),
  age_years = rnorm(n, 58, 10),
  stage_grouped = sample(c("I_II", "III_IV", ""), n, replace=TRUE, prob=c(0.55, 0.35, 0.10)),
  target_ok = rnorm(n),
  stringsAsFactors = FALSE
)
# Create a strong PH-violating target (high risk early, protective late)
df$target_ph_bad <- ifelse(df$OS.time < median(df$OS.time) & df$OS == 1, rnorm(n, 2.2, 0.6), rnorm(n, -0.8, 0.6))
res <- run_coxph_final_zph_rmst_tt_gate(df, target_cols=c("target_ok", "target_ph_bad"))
stopifnot(nrow(res$cox_table) == 2L)
# Blank stage_grouped must be dropped before fitting
stopifnot(all(res$cox_table$n_complete == sum(nzchar(df$stage_grouped))))
# PH-violated target must NEVER emit constant HR and must appear in separate-column rmst_tt_table
bad_row <- res$cox_table[res$cox_table$target == "target_ph_bad", ]
stopifnot(!bad_row$constant_hr_eligible, is.na(bad_row$HR))
stopifnot(all(c("rmst_5yr_diff_days","tt_time_slope_loghr","rmst_contrast_type","tt_contrast_type") %in% colnames(res$rmst_tt_table)))
stopifnot(any(res$zph_table$model_stage == "final_fitted"))
cat("VERIFY_PASS coxph_final_zph_rmst_tt_gate n_complete=", bad_row$n_complete, "rmst_rows=", nrow(res$rmst_tt_table), "\n")

writeLines("{\"scope\": \"Synthetic fixture regression\", \"checks\": [\"Complete cases, final target PH gate, suppressed constant HR, and distinct RMST and tt columns\"]}", file.path(output_dir, "checks.json"), useBytes = TRUE)
