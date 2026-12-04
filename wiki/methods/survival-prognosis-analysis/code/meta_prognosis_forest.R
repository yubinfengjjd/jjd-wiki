# Native meta::metagen random-effects prognostic meta-analysis wrapper across multiple cohorts.
# Adapted from Li et al., JTM 2026 (PMC13508459, Fig 5E & Fig S3L).
# Three-layer governance compliant: validates required columns, >=2 cohorts, finite HR > 0 and
# 0 < CI_lower <= HR <= CI_upper (CI_upper > CI_lower), exposes conf_level/method_tau/hakn,
# and emits complete params_used receipt.

run_meta_prognosis <- function(
    cohorts_df,
    hr_col = "HR",
    lo_col = "CI_lower",
    hi_col = "CI_upper",
    label_col = "cohort",
    conf_level = 0.95,
    method_tau = "REML",
    hakn = FALSE) {
  if (!requireNamespace("meta", quietly = TRUE)) stop("Missing required R package: meta")
  if (!is.data.frame(cohorts_df) || nrow(cohorts_df) < 2L) {
    stop("cohorts_df must be a data.frame with at least 2 cohorts")
  }
  req <- c(hr_col, lo_col, hi_col, label_col)
  miss <- setdiff(req, colnames(cohorts_df))
  if (length(miss) > 0L) stop("Missing required column(s): ", paste(miss, collapse = ", "))
  if (!is.numeric(conf_level) || length(conf_level) != 1L || !is.finite(conf_level) || conf_level <= 0 || conf_level >= 1) {
    stop("conf_level must be a finite numeric value in (0, 1)")
  }
  if (!is.character(method_tau) || length(method_tau) != 1L || is.na(method_tau) || !nzchar(trimws(method_tau))) {
    stop("method_tau must be a non-empty string (e.g. 'REML', 'DL', 'PM')")
  }
  if (!is.logical(hakn) || length(hakn) != 1L || is.na(hakn)) stop("hakn must be TRUE or FALSE")

  labels <- as.character(cohorts_df[[label_col]])
  if (anyNA(labels) || any(!nzchar(trimws(labels)))) {
    stop(sprintf("label_col '%s' contains NA or blank cohort labels", label_col))
  }

  parse_pos_num <- function(x, cname) {
    if (!is.numeric(x)) stop(sprintf("Column '%s' must be numeric", cname))
    v <- as.numeric(x)
    if (any(!is.finite(v))) stop(sprintf("Column '%s' contains NA/NaN/Inf values", cname))
    if (any(v <= 0)) stop(sprintf("Column '%s' must be strictly positive (> 0)", cname))
    v
  }
  hr_v <- parse_pos_num(cohorts_df[[hr_col]], hr_col)
  lo_v <- parse_pos_num(cohorts_df[[lo_col]], lo_col)
  hi_v <- parse_pos_num(cohorts_df[[hi_col]], hi_col)

  if (any(lo_v > hr_v) || any(hr_v > hi_v) || any(hi_v <= lo_v)) {
    stop("Invalid confidence interval ordering: require 0 < CI_lower <= HR <= CI_upper and CI_lower < CI_upper for every cohort")
  }

  z_crit <- stats::qnorm(0.5 + conf_level / 2)
  log_hr <- log(hr_v)
  se_te <- (log(hi_v) - log(lo_v)) / (2 * z_crit)
  m_res <- meta::metagen(
    TE = log_hr,
    seTE = se_te,
    studlab = labels,
    sm = "HR",
    level = conf_level,
    level.ma = conf_level,
    method.tau = method_tau,
    hakn = isTRUE(hakn),
    random = TRUE,
    common = FALSE
  )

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
    cohort = labels,
    HR = hr_v,
    CI_lower = lo_v,
    CI_upper = hi_v,
    weight_pct = round(m_res$w.random / sum(m_res$w.random) * 100, 2),
    stringsAsFactors = FALSE
  )

  params_used <- list(
    hr_col = hr_col,
    lo_col = lo_col,
    hi_col = hi_col,
    label_col = label_col,
    n_cohorts = nrow(cohorts_df),
    conf_level = as.numeric(conf_level),
    method_tau = method_tau,
    hakn = isTRUE(hakn),
    meta_version = as.character(utils::packageVersion("meta")),
    stats_version = as.character(utils::packageVersion("stats")),
    estimator = sprintf("meta::metagen_random_effects (method_tau=%s, hakn=%s)", method_tau, tolower(as.character(hakn)))
  )

  list(summary = summary_df, cohort_weights = weights_df, params_used = params_used)
}
