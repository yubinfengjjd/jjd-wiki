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
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "multivar_lm_hc3_clinical_forest.R"))

set.seed(2026L)
n <- 60L
x <- stats::rnorm(n, mean = 0, sd = 1)
age <- stats::rnorm(n, mean = 55, sd = 10)
sex <- factor(sample(c("F", "M"), n, replace = TRUE))
# Endpoint 1: homoscedastic positive slope; Endpoint 2: heteroscedastic noise scaling with |x|
ep1 <- 1.5 + 0.8 * x + 0.03 * age + stats::rnorm(n, 0, 0.6)
ep2 <- 2.0 + 0.6 * x - 0.02 * age + stats::rnorm(n, 0, 0.2 + 0.8 * abs(x))

df <- data.frame(
  patient_id = paste0("PT_", sprintf("%03d", seq_len(n))),
  cnbp_score = x,
  age = age,
  sex = sex,
  DAS28_CRP = ep1,
  ESR_score = ep2,
  stringsAsFactors = FALSE
)

res <- run_multivar_lm_hc3_clinical_forest(
  df = df,
  predictor_col = "cnbp_score",
  endpoints = c("DAS28_CRP", "ESR_score"),
  cov_cols = c("age", "sex"),
  sample_col = "patient_id",
  hc_type = "HC3",
  p_adjust_method = "BH",
  conf_level = 0.95
)

# Verify duplicate sample_id rejection guard
df_dup <- rbind(df, df[1, ])
dup_caught <- FALSE
tryCatch(
  run_multivar_lm_hc3_clinical_forest(df_dup, "cnbp_score", c("DAS28_CRP"), sample_col = "patient_id"),
  error = function(e) { dup_caught <<- grepl("Duplicate sample IDs", conditionMessage(e)) }
)

# Regression: missing declared covariate column must error immediately (never silently degrade model)
df_nosex <- df[, setdiff(colnames(df), "sex"), drop = FALSE]
missing_cov_caught <- FALSE
tryCatch(
  run_multivar_lm_hc3_clinical_forest(
    df_nosex, "cnbp_score", c("DAS28_CRP"), cov_cols = c("age", "sex"), sample_col = "patient_id"
  ),
  error = function(e) {
    msg <- conditionMessage(e)
    missing_cov_caught <<- grepl("Missing declared covariate", msg) && grepl("sex", msg)
  }
)

ft <- res$forest_table
stopifnot(
  nrow(ft) == 2L,
  all(is.finite(ft$beta)),
  all(is.finite(ft$se_ols)),
  all(is.finite(ft$se_hc3)),
  all(abs(ft$se_hc3 - ft$se_ols) > 1e-6),
  all(c("fdr_bh_ols", "fdr_bh_hc3", "shapiro_resid_p", "heteroscedasticity_p", "max_cooks_d") %in% colnames(ft)),
  isFALSE(res$params_used$epv_applied),
  isTRUE(dup_caught),
  isTRUE(missing_cov_caught)
)

utils::write.csv(ft, file.path(args$out, "forest_table.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(res$params_used, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}

writeLines(sprintf(
  '{"scope":"Synthetic 60-patient covariate-adjusted clinical regression fixture (1 homoscedastic + 1 heteroscedastic endpoint); verified OLS + HC3 robust SE, separate BH families, duplicate-sample guard, missing-covariate rejection, and epv_applied=false.","checks":["n_endpoints=%d, epv_applied=false","duplicate_sample_guard_caught=true, missing_declared_covariate_rejected=true","se_hc3_differs_from_se_ols=true","sandwich=%s, lmtest=%s"]}',
  nrow(ft), res$params_used$sandwich_version, res$params_used$lmtest_version
), file.path(args$out, "checks.json"), useBytes = TRUE)
