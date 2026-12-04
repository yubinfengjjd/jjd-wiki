# Covariate-adjusted multivariable linear regression (OLS + HC robust SE) for continuous clinical outcomes.
# Strictly forbids applying binary EPV rules to continuous lm; reports separate OLS & HC p-values and BH families.
# Decoupled from figure rendering (feeds templates/multivar-lm-adjusted-forest).
# Stage 8 closure: enforces strict consistency between hc_type and forest_inference and honest HC column naming.

run_multivar_lm_hc3_clinical_forest <- function(df, predictor_col, endpoints,
                                                cov_cols = c("age", "sex"),
                                                sample_col = NULL,
                                                hc_type = "HC3",
                                                forest_inference = c("HC3", "OLS", "HC", "HC0", "HC1", "HC2", "HC4"),
                                                p_adjust_method = "BH",
                                                conf_level = 0.95,
                                                return_forest_table = NULL) {
  for (pkg in c("sandwich", "lmtest")) {
    if (!requireNamespace(pkg, quietly = TRUE)) stop("Missing required R package: ", pkg)
  }
  valid_hc <- c("HC0", "HC1", "HC2", "HC3", "HC4")
  if (!is.character(hc_type) || length(hc_type) != 1L || !(hc_type %in% valid_hc)) {
    stop("Unsupported hc_type: ", hc_type)
  }
  if (!is.character(p_adjust_method) || length(p_adjust_method) != 1L || !(p_adjust_method %in% stats::p.adjust.methods)) {
    stop("Unsupported p_adjust_method: ", paste(p_adjust_method, collapse = ", "))
  }
  is_bh <- p_adjust_method %in% c("BH", "fdr")
  if (!is.null(return_forest_table)) {
    if (!is.logical(return_forest_table) || length(return_forest_table) != 1L || is.na(return_forest_table)) {
      stop("return_forest_table must be NULL, TRUE, or FALSE")
    }
    if (isTRUE(return_forest_table) && !is_bh) {
      stop(sprintf(
        "Cannot build BH-FDR forest_table for templates/multivar-lm-adjusted-forest when p_adjust_method='%s' (template hard-codes 'FDR =' label); use p_adjust_method='BH' or set return_forest_table=FALSE",
        p_adjust_method
      ))
    }
    build_forest_table <- isTRUE(return_forest_table)
  } else {
    build_forest_table <- is_bh
  }
  forest_inference <- match.arg(forest_inference)
  if (!identical(forest_inference, "OLS") && !identical(forest_inference, "HC") && !identical(forest_inference, hc_type)) {
    stop(sprintf(
      "Inconsistent hc_type ('%s') and forest_inference ('%s'): use forest_inference='OLS', 'HC', or exact '%s'",
      hc_type, forest_inference, hc_type
    ))
  }
  forest_inference_effective <- if (identical(forest_inference, "OLS")) "OLS" else hc_type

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
  if (!is.numeric(conf_level) || length(conf_level) != 1L || !is.finite(conf_level) || conf_level <= 0 || conf_level >= 1) {
    stop("conf_level must be in (0, 1)")
  }

  alpha <- 1 - conf_level
  hc_tag <- tolower(hc_type)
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
    ci_low_hc <- beta - t_crit * se_hc
    ci_high_hc <- beta + t_crit * se_hc

    res <- stats::residuals(fit)
    shapiro_p <- if (length(res) >= 3L && length(res) <= 5000L) stats::shapiro.test(res)$p.value else NA_real_
    het_fit <- stats::lm(res^2 ~ stats::fitted(fit))
    het_p <- unname(summary(het_fit)$coefficients[2, 4])
    max_cook <- max(stats::cooks.distance(fit), na.rm = TRUE)

    models[[ep]] <- fit
    row_df <- data.frame(
      endpoint = ep,
      predictor = predictor_col,
      hc_type = hc_type,
      n_complete = nrow(sub_df),
      model_rank = as.integer(fit$rank),
      df_residual = as.integer(fit$df.residual),
      beta = beta,
      se_ols = se_ols,
      conf_low_ols = unname(ci_ols[predictor_col, 1]),
      conf_high_ols = unname(ci_ols[predictor_col, 2]),
      p_value_ols = p_ols,
      se_hc = se_hc,
      conf_low_hc = ci_low_hc,
      conf_high_hc = ci_high_hc,
      p_value_hc = p_hc,
      r2 = sm$r.squared,
      adj_r2 = sm$adj.r.squared,
      shapiro_resid_p = shapiro_p,
      heteroscedasticity_p = het_p,
      max_cooks_d = max_cook,
      stringsAsFactors = FALSE
    )
    # Honest HC-specific named columns (se_hc3 only when hc_type == "HC3", se_hc0 when hc_type == "HC0", etc.)
    row_df[[paste0("se_", hc_tag)]] <- se_hc
    row_df[[paste0("conf_low_", hc_tag)]] <- ci_low_hc
    row_df[[paste0("conf_high_", hc_tag)]] <- ci_high_hc
    row_df[[paste0("p_value_", hc_tag)]] <- p_hc
    rows[[ep]] <- row_df
  }

  out_df <- do.call(rbind, rows)
  rownames(out_df) <- NULL
  # Always provide method-honest p_adj_* + p_adjust_method; emit fdr_bh_* ONLY for BH/fdr!
  out_df$p_adjust_method <- p_adjust_method
  out_df$p_adj_ols <- stats::p.adjust(out_df$p_value_ols, method = p_adjust_method)
  out_df$p_adj_hc <- stats::p.adjust(out_df$p_value_hc, method = p_adjust_method)
  out_df[[paste0("p_adj_", hc_tag)]] <- out_df$p_adj_hc
  if (is_bh) {
    out_df$fdr_bh_ols <- out_df$p_adj_ols
    out_df$fdr_bh_hc <- out_df$p_adj_hc
    out_df[[paste0("fdr_bh_", hc_tag)]] <- out_df$p_adj_hc
  }

  # Standard linear-regression-forest-table output ONLY for BH/fdr (template hard-codes 'FDR =' label)
  forest_df <- NULL
  forest_omit_reason <- NULL
  if (build_forest_table) {
    if (!identical(forest_inference_effective, "OLS")) {
      forest_df <- data.frame(
        label = as.character(out_df$endpoint),
        beta = as.numeric(out_df$beta),
        lower = as.numeric(out_df$conf_low_hc),
        upper = as.numeric(out_df$conf_high_hc),
        p_value = as.numeric(out_df$p_value_hc),
        fdr = as.numeric(out_df$fdr_bh_hc),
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
  } else {
    forest_omit_reason <- if (!is_bh) {
      sprintf("omitted: templates/multivar-lm-adjusted-forest hard-codes 'FDR =' label and is incompatible with p_adjust_method='%s'", p_adjust_method)
    } else {
      "omitted by caller (return_forest_table=FALSE)"
    }
  }

  params_used <- list(
    predictor_col = predictor_col,
    endpoints = endpoints,
    cov_cols_requested = cov_cols,
    cov_cols_used = cov_use,
    sample_col = sample_col,
    hc_type = hc_type,
    forest_inference = forest_inference_effective,
    forest_inference_requested = forest_inference,
    p_adjust_method = p_adjust_method,
    bh_fdr_columns_emitted = is_bh,
    forest_table_generated = !is.null(forest_df),
    forest_table_omit_reason = forest_omit_reason,
    conf_level = conf_level,
    n_endpoints = nrow(out_df),
    epv_applied = FALSE,
    sandwich_version = as.character(utils::packageVersion("sandwich")),
    lmtest_version = as.character(utils::packageVersion("lmtest")),
    stats_version = as.character(utils::packageVersion("stats")),
    estimator = sprintf("stats::lm + sandwich::vcovHC(%s) + separate OLS/%s %s endpoint families (forest_inference=%s)", hc_type, hc_type, p_adjust_method, forest_inference_effective)
  )

  list(results = out_df, forest_table = forest_df, models = models, params_used = params_used)
}
