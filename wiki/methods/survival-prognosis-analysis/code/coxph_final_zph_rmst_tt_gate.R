# Multivariable/univariable continuous Z-score Cox with FINAL-model cox.zph() PH gate,
# exact model-frame n/nevent/df/EPV extraction, and separate-column RMST
# (unadjusted median-split contrast in days) + adjusted tt() log-HR time slope.
# Adapted from Cai et al., npj Precision Oncology 2026 (2026-cai-brca-stromal, Fig 2C/4C/5C).
# Three-layer governance compliant: default covariates=NULL (handles unadjusted & adjusted cleanly),
# validates all declared columns, strict binary {0,1} event & positive time guards, dynamically
# generated collision-proof internal columns (cannot collide with ANY user covariate name),
# exposed ph_alpha=0.05, skipped_zero_var_targets accounting, and complete params_used.

.make_unique_col <- function(existing, prefix) {
  cand <- prefix
  k <- 1L
  while (cand %in% existing) {
    cand <- paste0(prefix, "_", k)
    k <- k + 1L
  }
  cand
}

run_coxph_final_zph_rmst_tt_gate <- function(
    df,
    target_cols,
    time_col = "OS.time",
    event_col = "OS",
    covariates = NULL,
    rmst_window_days = 1826.25,
    epv_min = 10,
    ph_alpha = 0.05) {
  if (!requireNamespace("survival", quietly = TRUE)) stop("Missing required R package: survival")
  if (!is.data.frame(df) || nrow(df) < 6L) stop("df must be a data.frame with >= 6 rows")
  if (!is.character(target_cols) || length(target_cols) < 1L || anyNA(target_cols) || any(!nzchar(trimws(target_cols)))) {
    stop("target_cols must be a non-empty character vector")
  }
  if (!is.null(covariates) && (!is.character(covariates) || anyNA(covariates) || any(!nzchar(trimws(covariates))))) {
    stop("covariates must be NULL or a character vector of column names")
  }
  covariates <- if (is.null(covariates) || length(covariates) == 0L) character(0) else unique(as.character(covariates))
  target_cols <- unique(as.character(target_cols))
  if (!is.numeric(rmst_window_days) || length(rmst_window_days) != 1L || !is.finite(rmst_window_days) || rmst_window_days <= 0) {
    stop("rmst_window_days must be a positive finite number")
  }
  if (!is.numeric(epv_min) || length(epv_min) != 1L || !is.finite(epv_min) || epv_min <= 0) {
    stop("epv_min must be a positive finite number")
  }
  if (!is.numeric(ph_alpha) || length(ph_alpha) != 1L || !is.finite(ph_alpha) || ph_alpha <= 0 || ph_alpha >= 1) {
    stop("ph_alpha must be a finite numeric value in (0, 1)")
  }

  req_cols <- unique(c(time_col, event_col, target_cols, covariates))
  miss_cols <- setdiff(req_cols, colnames(df))
  if (length(miss_cols) > 0L) stop("Missing declared column(s) in df: ", paste(miss_cols, collapse = ", "))

  d0 <- as.data.frame(df, stringsAsFactors = FALSE)
  n_rows_input <- nrow(d0)

  # Strict binary {0, 1} validation on event_col BEFORE filtering/coercion
  ev_raw <- d0[[event_col]]
  if (is.factor(ev_raw) || is.character(ev_raw)) {
    ev_c <- trimws(as.character(ev_raw))
    ev_c[!nzchar(ev_c)] <- NA_character_
    bad_ev <- !is.na(ev_c) & !(ev_c %in% c("0", "1"))
    if (any(bad_ev)) stop(sprintf("event_col '%s' must be strictly binary {0, 1}", event_col))
    ev_num <- suppressWarnings(as.integer(ev_c))
  } else if (is.logical(ev_raw)) {
    ev_num <- as.integer(ev_raw)
  } else if (is.numeric(ev_raw)) {
    non_na <- !is.na(ev_raw)
    if (any(!is.finite(ev_raw[non_na])) || any(!(ev_raw[non_na] %in% c(0, 1)))) {
      stop(sprintf("event_col '%s' must be strictly binary {0, 1}", event_col))
    }
    ev_num <- as.integer(ev_raw)
  } else {
    stop(sprintf("event_col '%s' must be strictly binary {0, 1}", event_col))
  }
  d0[[event_col]] <- ev_num

  tm_raw <- d0[[time_col]]
  if (!is.numeric(tm_raw) || any(is.infinite(tm_raw))) {
    stop(sprintf("time_col '%s' must be finite numeric (NA permitted and dropped)", time_col))
  }

  # Normalize blank/whitespace strings to NA before complete-case filtering
  for (cc in covariates) {
    if (is.character(d0[[cc]]) || is.factor(d0[[cc]])) {
      cv <- trimws(as.character(d0[[cc]]))
      cv[!nzchar(cv)] <- NA_character_
      d0[[cc]] <- cv
    }
  }
  keep <- !is.na(d0[[time_col]]) & d0[[time_col]] > 0 & !is.na(d0[[event_col]])
  for (cc in covariates) keep <- keep & !is.na(d0[[cc]])
  d <- d0[keep, , drop = FALSE]
  n_rows_complete <- nrow(d)
  if (n_rows_complete < 6L) stop(sprintf("Too few complete survival rows (%d < 6)", n_rows_complete))

  cox_rows <- list(); zph_rows <- list(); rmst_rows <- list(); fits <- list()
  skipped_zero_var <- character(0)

  for (ct in target_cols) {
    if (!is.numeric(d[[ct]])) stop("Target column must be numeric: ", ct)
    if (any(is.infinite(d[[ct]]))) stop("Target column contains +/-Inf: ", ct)
    t_sub_ok <- !is.na(d[[ct]])
    d_ct <- d[t_sub_ok, , drop = FALSE]
    sd_ct <- stats::sd(d_ct[[ct]])
    if (nrow(d_ct) < 6L || !is.finite(sd_ct) || sd_ct <= 1e-12) {
      skipped_zero_var <- c(skipped_zero_var, ct)
      next
    }
    tz <- as.numeric(scale(d_ct[[ct]]))
    d2 <- d_ct
    # Dynamically generate guaranteed collision-free internal column names
    z_col <- .make_unique_col(colnames(d2), ".__rwiki_theta_z__")
    d2[[z_col]] <- tz

    rhs0 <- c(z_col, covariates)
    frm0 <- stats::as.formula(paste0("survival::Surv(", time_col, ", ", event_col, ") ~ ", paste(rhs0, collapse = " + ")))
    fit <- survival::coxph(frm0, data = d2)
    z0 <- survival::cox.zph(fit)
    for (v in rownames(z0$table)) {
      term_lbl <- if (identical(v, z_col)) "theta_z" else v
      zph_rows[[length(zph_rows) + 1L]] <- data.frame(
        target = ct, model_stage = "initial_unstratified", term = term_lbl,
        chisq = z0$table[v, "chisq"], df = z0$table[v, "df"], p_value = z0$table[v, "p"],
        stringsAsFactors = FALSE
      )
    }

    target_ph_ok <- !(z_col %in% rownames(z0$table) &&
                        is.finite(z0$table[z_col, "p"]) &&
                        z0$table[z_col, "p"] < ph_alpha)
    cov_viol <- setdiff(
      rownames(z0$table)[!is.na(z0$table[, "p"]) & z0$table[, "p"] < ph_alpha],
      c(z_col, "GLOBAL")
    )
    action <- ""
    if (target_ph_ok && length(cov_viol) > 0L) {
      keep_c <- setdiff(covariates, cov_viol)
      rhs <- c(z_col, keep_c, paste0("survival::strata(", paste(cov_viol, collapse = ","), ")"))
      fit <- survival::coxph(
        stats::as.formula(paste0("survival::Surv(", time_col, ", ", event_col, ") ~ ", paste(rhs, collapse = " + "))),
        data = d2
      )
      action <- paste0("stratified on PH-violating covariate(s): ", paste(cov_viol, collapse = ","))
      zf <- survival::cox.zph(fit)
      for (v in rownames(zf$table)) {
        term_lbl <- if (identical(v, z_col)) "theta_z" else v
        zph_rows[[length(zph_rows) + 1L]] <- data.frame(
          target = ct, model_stage = "final_fitted", term = term_lbl,
          chisq = zf$table[v, "chisq"], df = zf$table[v, "df"], p_value = zf$table[v, "p"],
          stringsAsFactors = FALSE
        )
      }
      if (z_col %in% rownames(zf$table) &&
          is.finite(zf$table[z_col, "p"]) &&
          zf$table[z_col, "p"] < ph_alpha) {
        target_ph_ok <- FALSE
      }
    } else {
      for (v in rownames(z0$table)) {
        term_lbl <- if (identical(v, z_col)) "theta_z" else v
        zph_rows[[length(zph_rows) + 1L]] <- data.frame(
          target = ct, model_stage = "final_fitted", term = term_lbl,
          chisq = z0$table[v, "chisq"], df = z0$table[v, "df"], p_value = z0$table[v, "p"],
          stringsAsFactors = FALSE
        )
      }
    }

    n_fit <- as.integer(fit$n)
    ne_fit <- as.integer(fit$nevent)
    df_fit <- as.integer(length(stats::coef(fit)))
    epv_fit <- ne_fit / df_fit
    row_out <- data.frame(
      target = ct,
      method = "coxph",
      HR = NA_real_,
      lower95 = NA_real_,
      upper95 = NA_real_,
      p_value = NA_real_,
      n_complete = n_fit,
      n_events = ne_fit,
      df_model = df_fit,
      epv = epv_fit,
      epv_flag = if (epv_fit >= epv_min) "ok" else "insufficient_epv",
      ph_flag = if (target_ph_ok) "ok" else "target_ph_violated",
      constant_hr_eligible = (epv_fit >= epv_min) && target_ph_ok,
      covariate_ph_action = action,
      stringsAsFactors = FALSE
    )

    if (row_out$constant_hr_eligible) {
      s <- summary(fit)$coefficients[z_col, ]
      ci <- stats::confint(fit)[z_col, ]
      row_out$HR <- exp(unname(s["coef"]))
      row_out$lower95 <- exp(unname(ci[1]))
      row_out$upper95 <- exp(unname(ci[2]))
      row_out$p_value <- unname(s["Pr(>|z|)"])
    } else if (!target_ph_ok) {
      row_out$method <- "rmst_5yr_and_tt"
      grp_col <- .make_unique_col(colnames(d2), ".__rwiki_grp__")
      d2[[grp_col]] <- factor(
        ifelse(d2[[z_col]] >= stats::median(d2[[z_col]]), "high", "low"),
        levels = c("high", "low")
      )
      sf <- survival::survfit(
        stats::as.formula(paste0("survival::Surv(", time_col, ", ", event_col, ") ~ ", grp_col)),
        data = d2
      )
      tab <- summary(sf, rmean = rmst_window_days, extend = TRUE)$table
      tt_term <- paste0("tt(", z_col, ")")
      rhs_tt <- c(z_col, tt_term, covariates)
      tt_fit <- survival::coxph(
        stats::as.formula(paste0("survival::Surv(", time_col, ", ", event_col, ") ~ ", paste(rhs_tt, collapse = " + "))),
        data = d2,
        tt = function(x, t, ...) x * t
      )
      s_tt <- summary(tt_fit)$coefficients[tt_term, ]
      rmst_rows[[length(rmst_rows) + 1L]] <- data.frame(
        target = ct,
        rmst_5yr_diff_days = as.numeric(tab[paste0(grp_col, "=high"), "rmean"] - tab[paste0(grp_col, "=low"), "rmean"]),
        se_rmst_days = as.numeric(sqrt(sum(tab[, "se(rmean)"]^2))),
        rmean_window_days = rmst_window_days,
        rmst_contrast_type = "unadjusted_median_split_high_minus_low",
        tt_time_slope_loghr = unname(s_tt["coef"]),
        se_tt_slope = unname(s_tt["se(coef)"]),
        tt_p_value = unname(s_tt["Pr(>|z|)"]),
        tt_contrast_type = if (length(covariates) > 0L) "covariate_adjusted_time_varying_loghr_slope" else "unadjusted_time_varying_loghr_slope",
        stringsAsFactors = FALSE
      )
    }
    fits[[ct]] <- fit
    cox_rows[[length(cox_rows) + 1L]] <- row_out
  }

  if (length(cox_rows) == 0L) {
    stop("No non-zero-variance target columns could be fitted")
  }
  cox_df <- do.call(rbind, cox_rows)
  rownames(cox_df) <- NULL
  cox_df$p_adj_BH <- stats::p.adjust(cox_df$p_value, method = "BH")
  zph_df <- do.call(rbind, zph_rows)
  rownames(zph_df) <- NULL
  rmst_df <- if (length(rmst_rows) > 0L) do.call(rbind, rmst_rows) else data.frame()
  if (nrow(rmst_df) > 0L) rownames(rmst_df) <- NULL

  params_used <- list(
    time_col = time_col,
    event_col = event_col,
    covariates = covariates,
    rmst_window_days = as.numeric(rmst_window_days),
    epv_min = as.numeric(epv_min),
    ph_alpha = as.numeric(ph_alpha),
    n_rows_input = as.integer(n_rows_input),
    n_rows_complete = as.integer(n_rows_complete),
    n_rows_dropped = as.integer(n_rows_input - n_rows_complete),
    n_targets_input = length(target_cols),
    n_targets_fitted = nrow(cox_df),
    skipped_zero_var_targets = skipped_zero_var,
    survival_version = as.character(utils::packageVersion("survival")),
    stats_version = as.character(utils::packageVersion("stats")),
    estimator = "coxph_final_zph_ph_gate_with_rmst_and_tt"
  )

  list(
    cox_table = cox_df,
    zph_table = zph_df,
    rmst_tt_table = rmst_df,
    fits = fits,
    params_used = params_used
  )
}
