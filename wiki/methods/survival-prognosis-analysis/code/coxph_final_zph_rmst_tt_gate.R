# Multivariable continuous Z-score Cox with FINAL-model cox.zph() PH gate,
# exact model-frame n/nevent/df/EPV extraction, and separate-column 5-yr RMST
# (unadjusted median-split contrast in days) + adjusted tt() log-HR time slope.
# Adapted from Cai et al., npj Precision Oncology 2026 (2026-cai-brca-stromal, Fig 2C/4C/5C).
# Output contract aligns with extended subgroup-effect-table.

run_coxph_final_zph_rmst_tt_gate <- function(df, target_cols, time_col = "OS.time",
                                             event_col = "OS", covariates = c("age_years", "stage_grouped"),
                                             rmst_window_days = 1826.25, epv_min = 10) {
  if (!requireNamespace("survival", quietly = TRUE)) stop("Missing required R package: survival")
  d0 <- as.data.frame(df, stringsAsFactors = FALSE)
  # Normalize blank/whitespace strings to NA before complete-case filtering
  for (cc in covariates) {
    if (is.character(d0[[cc]])) {
      d0[[cc]] <- trimws(d0[[cc]])
      d0[[cc]][!nzchar(d0[[cc]])] <- NA_character_
    }
  }
  keep <- !is.na(d0[[time_col]]) & d0[[time_col]] > 0 & d0[[event_col]] %in% c(0, 1)
  for (cc in covariates) keep <- keep & !is.na(d0[[cc]])
  d <- d0[keep, , drop = FALSE]

  cox_rows <- list(); zph_rows <- list(); rmst_rows <- list(); fits <- list()
  for (ct in target_cols) {
    tz <- as.numeric(scale(d[[ct]]))
    if (all(is.na(tz)) || stats::sd(tz, na.rm = TRUE) == 0) next
    d2 <- d; d2$theta_z <- tz
    frm0 <- stats::as.formula(paste0("survival::Surv(", time_col, ", ", event_col, ") ~ theta_z + ", paste(covariates, collapse = " + ")))
    fit <- survival::coxph(frm0, data = d2)
    z0 <- survival::cox.zph(fit)
    for (v in rownames(z0$table)) {
      zph_rows[[length(zph_rows) + 1L]] <- data.frame(
        target = ct, model_stage = "initial_unstratified", term = v,
        chisq = z0$table[v, "chisq"], df = z0$table[v, "df"], p_value = z0$table[v, "p"], stringsAsFactors = FALSE)
    }
    target_ph_ok <- !("theta_z" %in% rownames(z0$table) && is.finite(z0$table["theta_z", "p"]) && z0$table["theta_z", "p"] < 0.05)
    cov_viol <- setdiff(rownames(z0$table)[!is.na(z0$table[, "p"]) & z0$table[, "p"] < 0.05], c("theta_z", "GLOBAL"))
    action <- ""
    if (target_ph_ok && length(cov_viol) > 0L) {
      keep_c <- setdiff(covariates, cov_viol)
      rhs <- c("theta_z", keep_c, paste0("survival::strata(", paste(cov_viol, collapse = ","), ")"))
      fit <- survival::coxph(stats::as.formula(paste0("survival::Surv(", time_col, ", ", event_col, ") ~ ", paste(rhs, collapse = " + "))), data = d2)
      action <- paste0("stratified on PH-violating covariate(s): ", paste(cov_viol, collapse = ","))
      zf <- survival::cox.zph(fit)
      for (v in rownames(zf$table)) {
        zph_rows[[length(zph_rows) + 1L]] <- data.frame(
          target = ct, model_stage = "final_fitted", term = v,
          chisq = zf$table[v, "chisq"], df = zf$table[v, "df"], p_value = zf$table[v, "p"], stringsAsFactors = FALSE)
      }
      if ("theta_z" %in% rownames(zf$table) && is.finite(zf$table["theta_z", "p"]) && zf$table["theta_z", "p"] < 0.05) {
        target_ph_ok <- FALSE
      }
    } else {
      for (v in rownames(z0$table)) {
        zph_rows[[length(zph_rows) + 1L]] <- data.frame(
          target = ct, model_stage = "final_fitted", term = v,
          chisq = z0$table[v, "chisq"], df = z0$table[v, "df"], p_value = z0$table[v, "p"], stringsAsFactors = FALSE)
      }
    }
    n_fit <- as.integer(fit$n)
    ne_fit <- as.integer(fit$nevent)
    df_fit <- as.integer(length(stats::coef(fit)))
    epv_fit <- ne_fit / df_fit
    row_out <- data.frame(
      target = ct, method = "coxph", HR = NA_real_, lower95 = NA_real_, upper95 = NA_real_, p_value = NA_real_,
      n_complete = n_fit, n_events = ne_fit, df_model = df_fit, epv = epv_fit,
      epv_flag = if (epv_fit >= epv_min) "ok" else "insufficient_epv",
      ph_flag = if (target_ph_ok) "ok" else "target_ph_violated",
      constant_hr_eligible = (epv_fit >= epv_min) && target_ph_ok,
      covariate_ph_action = action, stringsAsFactors = FALSE)

    if (row_out$constant_hr_eligible) {
      s <- summary(fit)$coefficients["theta_z", ]
      ci <- stats::confint(fit)["theta_z", ]
      row_out$HR <- exp(unname(s["coef"])); row_out$lower95 <- exp(unname(ci[1]))
      row_out$upper95 <- exp(unname(ci[2])); row_out$p_value <- unname(s["Pr(>|z|)"])
    } else if (!target_ph_ok) {
      row_out$method <- "rmst_5yr_and_tt"
      d2$grp <- factor(ifelse(d2$theta_z >= stats::median(d2$theta_z), "high", "low"), levels = c("high", "low"))
      sf <- survival::survfit(stats::as.formula(paste0("survival::Surv(", time_col, ", ", event_col, ") ~ grp")), data = d2)
      tab <- summary(sf, rmean = rmst_window_days, extend = TRUE)$table
      tt_fit <- survival::coxph(
        stats::as.formula(paste0("survival::Surv(", time_col, ", ", event_col, ") ~ theta_z + tt(theta_z) + ", paste(covariates, collapse = " + "))),
        data = d2, tt = function(x, t, ...) x * t)
      s_tt <- summary(tt_fit)$coefficients["tt(theta_z)", ]
      rmst_rows[[length(rmst_rows) + 1L]] <- data.frame(
        target = ct,
        rmst_5yr_diff_days = as.numeric(tab["grp=high", "rmean"] - tab["grp=low", "rmean"]),
        se_rmst_days = as.numeric(sqrt(sum(tab[, "se(rmean)"]^2))),
        rmean_window_days = rmst_window_days,
        rmst_contrast_type = "unadjusted_median_split_high_minus_low",
        tt_time_slope_loghr = unname(s_tt["coef"]),
        se_tt_slope = unname(s_tt["se(coef)"]),
        tt_p_value = unname(s_tt["Pr(>|z|)"]),
        tt_contrast_type = "covariate_adjusted_time_varying_loghr_slope",
        stringsAsFactors = FALSE)
    }
    fits[[ct]] <- fit
    cox_rows[[length(cox_rows) + 1L]] <- row_out
  }
  cox_df <- do.call(rbind, cox_rows)
  cox_df$p_adj_BH <- stats::p.adjust(cox_df$p_value, method = "BH")
  list(
    cox_table = cox_df,
    zph_table = do.call(rbind, zph_rows),
    rmst_tt_table = if (length(rmst_rows)) do.call(rbind, rmst_rows) else data.frame(),
    fits = fits
  )
}
