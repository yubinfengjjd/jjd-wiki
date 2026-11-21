# Native meta::metagen random-effects prognostic meta-analysis wrapper across multiple cohorts.
# Adapted from Li et al., JTM 2026 (PMC13508459, Fig 5E & Fig S3L).

run_meta_prognosis <- function(cohorts_df, hr_col = "HR", lo_col = "CI_lower", hi_col = "CI_upper", label_col = "cohort") {
  if (!requireNamespace("meta", quietly = TRUE)) stop("Missing required R package: meta")
  log_hr <- log(as.numeric(cohorts_df[[hr_col]]))
  se_te <- (log(as.numeric(cohorts_df[[hi_col]])) - log(as.numeric(cohorts_df[[lo_col]]))) / (2 * 1.96)
  m_res <- meta::metagen(TE = log_hr, seTE = se_te, studlab = as.character(cohorts_df[[label_col]]), sm = "HR", random = TRUE, common = FALSE)
  summary_df <- data.frame(
    n_cohorts = nrow(cohorts_df),
    pooled_HR = exp(m_res$TE.random),
    CI_lower = exp(m_res$lower.random),
    CI_upper = exp(m_res$upper.random),
    p_value = m_res$pval.random,
    I2 = m_res$I2,
    tau2 = m_res$tau2,
    Q_pval = m_res$pval.Q,
    stringsAsFactors = FALSE
  )
  weights_df <- data.frame(
    cohort = as.character(cohorts_df[[label_col]]),
    HR = as.numeric(cohorts_df[[hr_col]]),
    CI_lower = as.numeric(cohorts_df[[lo_col]]),
    CI_upper = as.numeric(cohorts_df[[hi_col]]),
    weight_pct = round(m_res$w.random / sum(m_res$w.random) * 100, 2),
    stringsAsFactors = FALSE
  )
  list(summary = summary_df, cohort_weights = weights_df)
}
