# Covariate-adjusted multivariable linear regression (OLS + HC3 robust SE) for continuous clinical outcomes.
# Strictly forbids applying binary EPV rules to continuous lm; reports separate OLS & HC3 p-values and BH families.
# Decoupled from figure rendering (feeds templates/multivar-lm-adjusted-forest).

run_multivar_lm_hc3_clinical_forest <- function(df, predictor_col, endpoints,
                                                cov_cols = c("age", "sex"),
                                                sample_col = NULL,
                                                hc_type = "HC3",
                                                forest_inference = c("HC3", "OLS"),
                                                p_adjust_method = "BH",
                                                conf_level = 0.95) {
  for (pkg in c("sandwich", "lmtest")) {
    if (!requireNamespace(pkg, quietly = TRUE)) stop("Missing required R package: ", pkg)
  }
  forest_inference <- match.arg(forest_inference)
  df <- as.data.frame(df)
  if (!predictor_col %in% colnames(df)) stop("predictor_col not found in df")
  if (!is.character(endpoints) || length(endpoints) < 1L || any(!endpoints %in% colnames(df))) {
    stop("endpoints must be non-empty column names present in df")
  }
  if (is.null(cov_cols)) {
    cov_use <- character(0)
  } else {
    if (!is.character(cov_cols)) stop("cov_cols must be a character vector or NULL")
    missing_cov <- setdiff(cov_cols, colnames(df))
    if (length(missing_cov) > 0L) {
      stop("Missing declared covariate column(s) in df: ", paste(missing_cov, collapse = ", "))
    }
    cov_use <- cov_cols
  }
  if (!is.null(sample_col)) {
    if (!sample_col %in% colnames(df)) stop("sample_col not found in df")
    if (anyDuplicated(df[[sample_col]])) {
      stop("Duplicate sample IDs detected in sample_col: deduplicate repeat visits before fitting patient-level lm")
    }
  }
  if (!hc_type %in% c("HC0", "HC1", "HC2", "HC3", "HC4")) stop("Unsupported hc_type: ", hc_type)
  if (!is.numeric(conf_level) || conf_level <= 0 || conf_level >= 1) stop("conf_level must be in (0, 1)")

  alpha <- 1 - conf_level
  rows <- list()
  models <- list()

  for (ep in endpoints) {
    rhs_terms <- c(predictor_col, cov_use)
    fml <- stats::as.formula(paste(ep, "~", paste(rhs_terms, collapse = " + ")))
    keep_cols <- unique(c(ep, rhs_terms))
    sub_df <- df[, keep_cols, drop = FALSE]
    sub_df <- sub_df[stats::complete.cases(sub_df), , drop = FALSE]
    if (nrow(sub_df) < length(rhs_terms) + 3L) {
      stop(sprintf("Insufficient complete cases (n=%d) for endpoint %s", nrow(sub_df), ep))
    }
    fit <- stats::lm(fml, data = sub_df)
    sm <- summary(fit)
    co_ols <- sm$coefficients
    ci_ols <- stats::confint(fit, level = conf_level)

    vc_hc <- sandwich::vcovHC(fit, type = hc_type)
    co_hc <- lmtest::coeftest(fit, vcov. = vc_hc)
    beta <- unname(co_ols[predictor_col, 1])
    se_ols <- unname(co_ols[predictor_col, 2])
    p_ols <- unname(co_ols[predictor_col, 4])
    se_hc <- unname(co_hc[predictor_col, 2])
    p_hc <- unname(co_hc[predictor_col, 4])
    t_crit <- stats::qt(1 - alpha / 2, df = fit$df.residual)

    res <- stats::residuals(fit)
    shapiro_p <- if (length(res) >= 3L && length(res) <= 5000L) stats::shapiro.test(res)$p.value else NA_real_
    het_fit <- stats::lm(res^2 ~ stats::fitted(fit))
    het_p <- unname(summary(het_fit)$coefficients[2, 4])
    max_cook <- max(stats::cooks.distance(fit), na.rm = TRUE)

    models[[ep]] <- fit
    rows[[ep]] <- data.frame(
      endpoint = ep,
      predictor = predictor_col,
      n_complete = nrow(sub_df),
      model_rank = as.integer(fit$rank),
      df_residual = as.integer(fit$df.residual),
      beta = beta,
      se_ols = se_ols,
      conf_low_ols = unname(ci_ols[predictor_col, 1]),
      conf_high_ols = unname(ci_ols[predictor_col, 2]),
      p_value_ols = p_ols,
      se_hc3 = se_hc,
      conf_low_hc3 = beta - t_crit * se_hc,
      conf_high_hc3 = beta + t_crit * se_hc,
      p_value_hc3 = p_hc,
      r2 = sm$r.squared,
      adj_r2 = sm$adj.r.squared,
      shapiro_resid_p = shapiro_p,
      heteroscedasticity_p = het_p,
      max_cooks_d = max_cook,
      stringsAsFactors = FALSE
    )
  }

  out_df <- do.call(rbind, rows)
  rownames(out_df) <- NULL
  # Separate BH families for OLS and HC3 p-values across the predefined endpoint family!
  out_df$fdr_bh_ols <- stats::p.adjust(out_df$p_value_ols, method = p_adjust_method)
  out_df$fdr_bh_hc3 <- stats::p.adjust(out_df$p_value_hc3, method = p_adjust_method)

  # Standard linear-regression-forest-table output using one consistent inference family (HC3 or OLS)
  if (identical(forest_inference, "HC3")) {
    forest_df <- data.frame(
      label = as.character(out_df$endpoint),
      beta = as.numeric(out_df$beta),
      lower = as.numeric(out_df$conf_low_hc3),
      upper = as.numeric(out_df$conf_high_hc3),
      p_value = as.numeric(out_df$p_value_hc3),
      fdr = as.numeric(out_df$fdr_bh_hc3),
      n = as.integer(out_df$n_complete),
      null_value = rep(0.0, nrow(out_df)),
      stringsAsFactors = FALSE
    )
  } else {
    forest_df <- data.frame(
      label = as.character(out_df$endpoint),
      beta = as.numeric(out_df$beta),
      lower = as.numeric(out_df$conf_low_ols),
      upper = as.numeric(out_df$conf_high_ols),
      p_value = as.numeric(out_df$p_value_ols),
      fdr = as.numeric(out_df$fdr_bh_ols),
      n = as.integer(out_df$n_complete),
      null_value = rep(0.0, nrow(out_df)),
      stringsAsFactors = FALSE
    )
  }

  params_used <- list(
    predictor_col = predictor_col,
    endpoints = endpoints,
    cov_cols_requested = cov_cols,
    cov_cols_used = cov_use,
    sample_col = sample_col,
    hc_type = hc_type,
    forest_inference = forest_inference,
    p_adjust_method = p_adjust_method,
    conf_level = conf_level,
    n_endpoints = nrow(out_df),
    epv_applied = FALSE,
    sandwich_version = as.character(utils::packageVersion("sandwich")),
    lmtest_version = as.character(utils::packageVersion("lmtest")),
    estimator = sprintf("stats::lm + sandwich::vcovHC(%s) + separate OLS/HC3 BH endpoint families (forest_inference=%s)", hc_type, forest_inference)
  )

  list(results = out_df, forest_table = forest_df, models = models, params_used = params_used)
}
