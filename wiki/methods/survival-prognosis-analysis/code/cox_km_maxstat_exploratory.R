# Exploratory Discovery-Only Maxstat Optimal-Cutpoint Survival Stratification.
# Bucket B Split (variant): Data-driven maximally selected rank-statistic cutpoint search ONLY
# for discovery cohorts — emits full double-precision frozen_cutpoint for external validation,
# aligns grouping (strict x > cut), candidate set, statistic, and Lau92/Bonferroni P 100%
# directly with native maxstat::maxstat.test, and forbids silent median fallback when zero
# candidate cutpoints satisfy minprop!
# Three-layer governance compliant: strict binary {0,1} event check, transparent dropped-row
# accounting, explicit exploratory inference_scope, and complete params_used receipt.

run_cox_km_maxstat_exploratory <- function(
    surv_df,
    marker_cols,
    time_col = "OS.time",
    event_col = "OS",
    time_scale = 365.25,
    minprop = 0.2) {
  if (!requireNamespace("survival", quietly = TRUE)) stop("Missing required R package: survival")
  if (!requireNamespace("maxstat", quietly = TRUE)) stop("Missing required R package: maxstat")
  if (!is.data.frame(surv_df) || nrow(surv_df) == 0L) stop("surv_df must be a non-empty data.frame")
  if (!is.character(marker_cols) || length(marker_cols) < 1L || anyNA(marker_cols) || any(!nzchar(trimws(marker_cols)))) {
    stop("marker_cols must be a non-empty character vector")
  }
  if (!is.numeric(time_scale) || length(time_scale) != 1L || !is.finite(time_scale) || time_scale <= 0) {
    stop("time_scale must be a positive finite numeric value")
  }
  if (!is.numeric(minprop) || length(minprop) != 1L || !is.finite(minprop) || minprop <= 0 || minprop >= 0.5) {
    stop("minprop must be a finite numeric value in (0, 0.5)")
  }

  marker_cols <- unique(as.character(marker_cols))
  req <- c(time_col, event_col, marker_cols)
  missing <- setdiff(req, colnames(surv_df))
  if (length(missing) > 0L) stop("Missing required columns: ", paste(missing, collapse = ", "))

  # Strict binary {0, 1} validation on event_col BEFORE coercion
  ev_raw <- surv_df[[event_col]]
  if (is.factor(ev_raw) || is.character(ev_raw)) {
    ev_chr <- trimws(as.character(ev_raw))
    bad_ev <- !is.na(ev_chr) & !(ev_chr %in% c("0", "1"))
    if (any(bad_ev)) {
      stop(sprintf("event_col '%s' must be strictly binary {0, 1}; found invalid value '%s'", event_col, ev_chr[which(bad_ev)[1L]]))
    }
    ev_num <- suppressWarnings(as.integer(ev_chr))
  } else if (is.logical(ev_raw)) {
    ev_num <- as.integer(ev_raw)
  } else if (is.numeric(ev_raw)) {
    non_na <- !is.na(ev_raw)
    if (any(!is.finite(ev_raw[non_na])) || any(!(ev_raw[non_na] %in% c(0, 1)))) {
      stop(sprintf("event_col '%s' must be strictly binary {0, 1}", event_col))
    }
    ev_num <- as.integer(ev_raw)
  } else {
    stop(sprintf("event_col '%s' must be binary {0, 1}", event_col))
  }

  tm_raw <- surv_df[[time_col]]
  if (!is.numeric(tm_raw)) stop(sprintf("time_col '%s' must be numeric", time_col))
  if (any(is.infinite(tm_raw))) stop(sprintf("time_col '%s' contains infinite (+/-Inf) values", time_col))

  exploratory_note <- "Discovery-only maxstat optimal cutpoint (strict x > cut rule matching native maxstat::maxstat.test); nominal log-rank/Cox P is post-selection and MUST be validated using frozen_cutpoint on an independent cohort"
  n_rows_input <- nrow(surv_df)
  stat_rows <- list()
  km_rows <- list()
  frozen_cuts <- numeric(0)
  drop_counts <- list()
  lau92_status_by_marker <- list()

  for (mk in marker_cols) {
    mk_raw <- surv_df[[mk]]
    if (!is.numeric(mk_raw)) stop(sprintf("Marker column '%s' must be numeric", mk))
    if (any(is.infinite(mk_raw))) stop(sprintf("Marker column '%s' contains infinite (+/-Inf) values", mk))

    valid_mask <- !is.na(mk_raw) & !is.na(tm_raw) & !is.na(ev_num) & (tm_raw > 0)
    n_dropped <- as.integer(sum(!valid_mask))
    drop_counts[[mk]] <- n_dropped
    if (sum(valid_mask) < 10L) {
      stop(sprintf("Too few valid survival rows (%d < 10) for exploratory maxstat on marker '%s'", sum(valid_mask), mk))
    }

    x <- as.numeric(mk_raw[valid_mask])
    time_v <- as.numeric(tm_raw[valid_mask]) / as.numeric(time_scale)
    event_v <- ev_num[valid_mask]
    n_use <- length(x)
    min_grp_n <- max(3L, as.integer(ceiling(n_use * minprop - 1e-12)))

    # Pre-check that at least one candidate cutpoint under strict (x > cut) satisfies minprop
    ux <- sort(unique(x))
    valid_cands <- vapply(ux, function(ct) {
      n_lo <- sum(x <= ct)
      n_hi <- sum(x > ct)
      (n_lo >= min_grp_n) && (n_hi >= min_grp_n)
    }, logical(1L))
    if (!any(valid_cands)) {
      stop(sprintf(
        "Zero valid candidate cutpoints satisfied minprop=%.3f (min_group_n=%d under strict x > cut) for marker '%s'; refusing silent median fallback",
        minprop, min_grp_n, mk
      ))
    }

    # Native maxstat::maxstat.test — single source of truth for cutpoint, candidate set, and Lau92 P
    ms_df <- data.frame(time = time_v, event = event_v, x = x)
    mt_err <- NULL
    mt <- tryCatch(
      maxstat::maxstat.test(
        survival::Surv(time, event) ~ x,
        data = ms_df,
        smethod = "LogRank",
        pmethod = "Lau92",
        minprop = minprop,
        maxprop = 1 - minprop
      ),
      error = function(e) {
        mt_err <<- conditionMessage(e)
        NULL
      }
    )

    lau92_status <- "ok"
    if (is.null(mt)) {
      # If Lau92 approximation failed specifically, obtain exact native maxstat cutpoint & cuts without p-value
      # and transparently record the Lau92 failure reason (never fabricate Lau92 P)
      mt_none <- tryCatch(
        maxstat::maxstat.test(
          survival::Surv(time, event) ~ x,
          data = ms_df,
          smethod = "LogRank",
          pmethod = "none",
          minprop = minprop,
          maxprop = 1 - minprop
        ),
        error = function(e) NULL
      )
      if (is.null(mt_none) || is.null(mt_none$cuts) || length(mt_none$cuts) == 0L || !is.finite(as.numeric(mt_none$estimate))) {
        stop(sprintf(
          "maxstat::maxstat.test found zero valid candidate cutpoints for marker '%s' (%s); refusing silent median fallback",
          mk, if (is.null(mt_err)) "no valid cuts" else mt_err
        ))
      }
      mt <- mt_none
      ms_p <- NA_real_
      lau92_status <- paste0("failed: ", mt_err)
    } else {
      ms_p <- as.numeric(mt$p.value)
      if (!is.finite(ms_p)) {
        lau92_status <- "non_finite_p_value"
      }
    }

    n_eval <- as.integer(length(mt$cuts))
    best_cut <- as.numeric(mt$estimate)
    if (n_eval == 0L || !is.finite(best_cut)) {
      stop(sprintf(
        "Zero valid candidate cutpoints evaluated by maxstat::maxstat.test for marker '%s'; refusing silent median fallback",
        mk
      ))
    }
    lau92_status_by_marker[[mk]] <- lau92_status

    # STRICT x > best_cut grouping rule: 100% identical to native maxstat::maxstat.test!
    grp <- factor(ifelse(x > best_cut, "High", "Low"), levels = c("Low", "High"))
    n_hi <- as.integer(sum(grp == "High"))
    n_lo <- as.integer(sum(grp == "Low"))
    if (n_hi < 1L || n_lo < 1L) {
      stop(sprintf(
        "Estimated maxstat cutpoint %.17g produced an empty group (n_high=%d, n_low=%d) for marker '%s'",
        best_cut, n_hi, n_lo, mk
      ))
    }

    sub_use <- data.frame(time = time_v, event = event_v, group = grp, marker = x)
    sf <- survival::survfit(survival::Surv(time, event) ~ group, data = sub_use)
    sd_test <- survival::survdiff(survival::Surv(time, event) ~ group, data = sub_use)
    lr_p <- as.numeric(1 - stats::pchisq(sd_test$chisq, df = length(sd_test$n) - 1L))
    cx <- survival::coxph(survival::Surv(time, event) ~ group, data = sub_use)
    cx_sum <- summary(cx)
    hr <- cx_sum$conf.int[1, "exp(coef)"]
    hr_low <- cx_sum$conf.int[1, "lower .95"]
    hr_high <- cx_sum$conf.int[1, "upper .95"]
    cox_p <- cx_sum$coefficients[1, "Pr(>|z|)"]
    bonf_p <- min(1.0, lr_p * as.numeric(n_eval))

    # Preserve full IEEE-754 double precision for frozen_cutpoint (plus lossless 17-digit string)
    frozen_cuts[[mk]] <- best_cut
    stat_rows[[mk]] <- data.frame(
      marker = mk,
      cutpoint_mode = "exploratory_maxstat",
      high_rule = ">",
      frozen_cutpoint = best_cut,
      frozen_cutpoint_exact = sprintf("%.17g", best_cut),
      n_candidate_cutpoints = n_eval,
      n_rows_input = as.integer(n_rows_input),
      n_rows_dropped = n_dropped,
      n_samples = nrow(sub_use),
      n_events = as.integer(sum(sub_use$event == 1L)),
      n_high = n_hi,
      n_low = n_lo,
      maxstat_statistic = as.numeric(mt$statistic),
      logrank_chisq = round(as.numeric(sd_test$chisq), 4),
      nominal_logrank_p = signif(lr_p, 6),
      bonferroni_adjusted_p = signif(bonf_p, 6),
      maxstat_lau92_p = if (is.finite(ms_p)) signif(ms_p, 6) else NA_real_,
      lau92_status = lau92_status,
      cox_hr = round(as.numeric(hr), 4),
      cox_ci95_low = round(as.numeric(hr_low), 4),
      cox_ci95_high = round(as.numeric(hr_high), 4),
      nominal_cox_p = signif(as.numeric(cox_p), 6),
      inference_scope = "exploratory_post_selection_requires_external_validation",
      inference_note = exploratory_note,
      stringsAsFactors = FALSE
    )

    s_names <- names(sf$strata)
    idx_start <- 1L
    for (i in seq_along(sf$strata)) {
      k <- sf$strata[i]
      idx <- idx_start:(idx_start + k - 1L)
      idx_start <- idx_start + k
      grp_lbl <- sub("^group=", "", s_names[i])
      km_rows[[length(km_rows) + 1L]] <- data.frame(
        marker = mk,
        cutpoint_mode = "exploratory_maxstat",
        group = grp_lbl,
        time = c(0, sf$time[idx]),
        surv = c(1, sf$surv[idx]),
        lower = c(1, sf$lower[idx]),
        upper = c(1, sf$upper[idx]),
        n_risk = c(sf$n[i], sf$n.risk[idx]),
        n_event = c(0L, sf$n.event[idx]),
        stringsAsFactors = FALSE
      )
    }
  }

  stats_df <- do.call(rbind, stat_rows)
  rownames(stats_df) <- NULL
  km_df <- do.call(rbind, km_rows)
  rownames(km_df) <- NULL

  params_used <- list(
    time_col = time_col,
    event_col = event_col,
    time_scale = as.numeric(time_scale),
    minprop = as.numeric(minprop),
    high_rule = ">",
    n_markers = length(marker_cols),
    n_rows_input = as.integer(n_rows_input),
    n_rows_dropped_by_marker = drop_counts,
    frozen_cutpoints = as.list(frozen_cuts),
    frozen_cutpoints_exact = as.list(stats::setNames(sprintf("%.17g", frozen_cuts), names(frozen_cuts))),
    lau92_status_by_marker = lau92_status_by_marker,
    inference_scope = "exploratory_post_selection_requires_external_validation",
    survival_version = as.character(utils::packageVersion("survival")),
    maxstat_version = as.character(utils::packageVersion("maxstat")),
    stats_version = as.character(utils::packageVersion("stats")),
    estimator = "maxstat_exploratory_optimal_cutpoint_km_cox"
  )

  list(stats = stats_df, km_curves = km_df, frozen_cutpoints = frozen_cuts, params_used = params_used)
}

# Lossless IEEE-754 17-significant-digit writer for CSV & JSON deliverables so round-trip
# read.csv() / jsonlite::fromJSON() recovers bit-identical cutpoints even on tied boundaries.
write_maxstat_exploratory_outputs <- function(res, out_dir,
                                              stats_file = "maxstat_exploratory_stats.csv",
                                              km_file = "km_curves_maxstat.csv",
                                              params_file = "params_used.json") {
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  st_out <- res$stats
  if ("frozen_cutpoint" %in% colnames(st_out)) {
    st_out$frozen_cutpoint <- sprintf("%.17g", as.numeric(st_out$frozen_cutpoint))
  }
  utils::write.csv(st_out, file.path(out_dir, stats_file), row.names = FALSE)
  utils::write.csv(res$km_curves, file.path(out_dir, km_file), row.names = FALSE)
  if (requireNamespace("jsonlite", quietly = TRUE)) {
    jsonlite::write_json(res$params_used, file.path(out_dir, params_file),
                         auto_unbox = TRUE, digits = I(17), pretty = TRUE)
  }
  invisible(list(
    stats_path = file.path(out_dir, stats_file),
    km_path = file.path(out_dir, km_file),
    params_path = file.path(out_dir, params_file)
  ))
}
