# Batch univariable binomial GLM risk-gene screen with exact fitted EPV and formal 1D separation guards.
# Explicitly distinguishes zero-variance (constant), complete separation, quasi-complete separation,
# numerical instability, and insufficient-n features with deterministic disposition tracking.

run_binomial_glm_epv_separation_screen <- function(expr_mat, outcome01,
                                                   min_samples = 6L,
                                                   epv_threshold = 10,
                                                   beta_cap = 15,
                                                   se_cap = 10,
                                                   p_adjust_method = "BH") {
  expr_mat <- as.matrix(expr_mat)
  storage.mode(expr_mat) <- "numeric"
  if (is.null(rownames(expr_mat))) rownames(expr_mat) <- paste0("feature_", seq_len(nrow(expr_mat)))
  if (is.factor(outcome01) || is.character(outcome01) || is.logical(outcome01) || !is.numeric(outcome01)) {
    stop("outcome01 must be a numeric/integer vector containing strictly exact 0, 1, or NA")
  }
  if (ncol(expr_mat) != length(outcome01)) stop("ncol(expr_mat) must equal length(outcome01)")
  non_na_y <- outcome01[!is.na(outcome01)]
  if (any(!is.finite(non_na_y))) stop("outcome01 contains non-finite values")
  bad_y <- non_na_y[!(non_na_y == 0 | non_na_y == 1)]
  if (length(bad_y) > 0L) {
    stop(sprintf(
      "outcome01 must contain strictly exact binary 0/1 values (rejected non-binary/fractional values: %s)",
      paste(utils::head(unique(bad_y), 5), collapse = ", ")
    ))
  }
  y_all <- as.integer(outcome01)
  if (!is.numeric(min_samples) || min_samples < 4) stop("min_samples must be >= 4")
  if (!is.numeric(epv_threshold) || epv_threshold <= 0) stop("epv_threshold must be > 0")

  rows <- vector("list", nrow(expr_mat))
  df_predictors <- 1L

  for (i in seq_len(nrow(expr_mat))) {
    g <- rownames(expr_mat)[i]
    x_raw <- as.numeric(expr_mat[i, ])
    ok <- is.finite(x_raw) & !is.na(y_all)
    n_ok <- sum(ok)
    x <- x_raw[ok]; y <- y_all[ok]
    n0 <- sum(y == 0L); n1 <- sum(y == 1L)

    if (n_ok < as.integer(min_samples) || n0 < 2L || n1 < 2L) {
      rows[[i]] <- data.frame(
        gene = g, n_fitted = n_ok, n_ctrl_fitted = n0, n_case_fitted = n1,
        df_predictors = df_predictors, epv_fitted = min(n0, n1) / df_predictors,
        epv_below_threshold = (min(n0, n1) / df_predictors) < epv_threshold,
        estimate = NA_real_, se = NA_real_, p_value = NA_real_,
        separation_type = "insufficient_n", separation_flag = TRUE,
        disposition = "excluded_insufficient_n",
        stringsAsFactors = FALSE
      )
      next
    }

    if (stats::sd(x) == 0) {
      rows[[i]] <- data.frame(
        gene = g, n_fitted = n_ok, n_ctrl_fitted = n0, n_case_fitted = n1,
        df_predictors = df_predictors, epv_fitted = min(n0, n1) / df_predictors,
        epv_below_threshold = (min(n0, n1) / df_predictors) < epv_threshold,
        estimate = NA_real_, se = NA_real_, p_value = NA_real_,
        separation_type = "zero_variance", separation_flag = TRUE,
        disposition = "excluded_zero_variance",
        stringsAsFactors = FALSE
      )
      next
    }

    fit <- suppressWarnings(stats::glm(y ~ x, family = stats::binomial()))
    mf_y <- stats::model.frame(fit)[[1]]
    n_fit <- length(mf_y)
    n_ctrl_fit <- sum(mf_y == 0L)
    n_case_fit <- sum(mf_y == 1L)
    epv_fit <- min(n_ctrl_fit, n_case_fit) / df_predictors

    x0 <- x[y == 0L]; x1 <- x[y == 1L]
    complete_sep <- (max(x0) < min(x1)) || (max(x1) < min(x0))
    quasi_sep <- (!complete_sep) && ((max(x0) <= min(x1)) || (max(x1) <= min(x0)))

    co <- summary(fit)$coefficients
    est <- if (nrow(co) >= 2L) unname(co[2, 1]) else NA_real_
    se  <- if (nrow(co) >= 2L) unname(co[2, 2]) else NA_real_
    pv  <- if (nrow(co) >= 2L) unname(co[2, 4]) else NA_real_
    num_instab <- !isTRUE(fit$converged) || !is.finite(est) || !is.finite(se) || abs(est) > beta_cap || se > se_cap

    sep_type <- if (complete_sep) {
      "complete_separation"
    } else if (quasi_sep) {
      "quasi_complete_separation"
    } else if (num_instab) {
      "numerical_instability"
    } else {
      "none"
    }
    sep_flag <- !identical(sep_type, "none")
    disp <- if (!sep_flag) "retained_valid" else paste0("flagged_", sep_type)

    rows[[i]] <- data.frame(
      gene = g, n_fitted = n_fit, n_ctrl_fitted = n_ctrl_fit, n_case_fitted = n_case_fit,
      df_predictors = df_predictors, epv_fitted = epv_fit,
      epv_below_threshold = epv_fit < epv_threshold,
      estimate = est, se = se, p_value = pv,
      separation_type = sep_type, separation_flag = sep_flag,
      disposition = disp,
      stringsAsFactors = FALSE
    )
  }

  res_df <- do.call(rbind, rows)
  res_df$fdr_bh <- NA_real_
  valid_idx <- which(res_df$disposition == "retained_valid" & is.finite(res_df$p_value))
  if (length(valid_idx) > 0L) {
    res_df$fdr_bh[valid_idx] <- stats::p.adjust(res_df$p_value[valid_idx], method = p_adjust_method)
  }
  res_df$is_risk_p05 <- !res_df$separation_flag & is.finite(res_df$estimate) & res_df$estimate > 0 & is.finite(res_df$p_value) & res_df$p_value < 0.05
  res_df$is_risk_fdr05 <- !res_df$separation_flag & is.finite(res_df$estimate) & res_df$estimate > 0 & is.finite(res_df$fdr_bh) & res_df$fdr_bh < 0.05

  params_used <- list(
    n_features_input = nrow(expr_mat),
    n_retained_valid = length(valid_idx),
    n_zero_variance = sum(res_df$separation_type == "zero_variance"),
    n_complete_separation = sum(res_df$separation_type == "complete_separation"),
    n_quasi_complete_separation = sum(res_df$separation_type == "quasi_complete_separation"),
    n_numerical_instability = sum(res_df$separation_type == "numerical_instability"),
    min_samples = as.integer(min_samples),
    epv_threshold = as.numeric(epv_threshold),
    df_predictors = df_predictors,
    beta_cap = as.numeric(beta_cap),
    se_cap = as.numeric(se_cap),
    p_adjust_method = p_adjust_method,
    r_stats_version = as.character(utils::packageVersion("stats")),
    estimator = "stats::glm(binomial) + exact_model_frame_EPV + 1D_separation_guard"
  )

  list(results = res_df, params_used = params_used)
}
