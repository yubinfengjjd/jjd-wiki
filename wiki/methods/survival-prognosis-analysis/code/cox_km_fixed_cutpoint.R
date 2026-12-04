# Predefined Fixed-Cutpoint Kaplan-Meier Log-Rank & Cox PH Survival Stratification.
# Bucket B Split (default): Confirmatory survival inference ONLY under predefined fixed cutpoints
# ('median', 'quartile', or externally frozen 'external_fixed'). Strictly forbids in-cohort
# optimal-cutpoint search (see sibling variant cox-km-maxstat-exploratory for discovery search).
# Adapted from Nirmal et al., Cancer Discovery 2022 (07_s100b_network_tcga_survival.R).
# Three-layer governance compliant: strict binary {0,1} event validation before coercion,
# transparent dropped-row accounting (NA or time <= 0), empty-group guard, C-radix ordering,
# and complete params_used receipt.

run_cox_km_fixed_cutpoint <- function(
    surv_df,
    marker_cols,
    time_col = "OS.time",
    event_col = "OS",
    time_scale = 365.25,
    cutpoint_mode = c("median", "quartile", "external_fixed"),
    fixed_cutpoint = NULL,
    high_rule = NULL) {
  if (!requireNamespace("survival", quietly = TRUE)) stop("Missing required R package: survival")
  cutpoint_mode <- match.arg(cutpoint_mode)
  if (is.null(high_rule)) {
    # Default external_fixed to strict '>' so frozen_cutpoint from maxstat::maxstat.test
    # transfers seamlessly with exact sample-level parity; median/quartile keep '>='.
    high_rule <- if (identical(cutpoint_mode, "external_fixed")) ">" else ">="
  } else {
    high_rule <- match.arg(high_rule, choices = c(">", ">="))
  }
  if (!is.data.frame(surv_df) || nrow(surv_df) == 0L) stop("surv_df must be a non-empty data.frame")
  if (!is.character(marker_cols) || length(marker_cols) < 1L || anyNA(marker_cols) || any(!nzchar(trimws(marker_cols)))) {
    stop("marker_cols must be a non-empty character vector")
  }
  if (!is.numeric(time_scale) || length(time_scale) != 1L || !is.finite(time_scale) || time_scale <= 0) {
    stop("time_scale must be a positive finite numeric value")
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
      bad_v <- ev_raw[non_na][which(!(ev_raw[non_na] %in% c(0, 1)) | !is.finite(ev_raw[non_na]))[1L]]
      stop(sprintf("event_col '%s' must be strictly binary {0, 1}; found invalid value %s", event_col, as.character(bad_v)))
    }
    ev_num <- as.integer(ev_raw)
  } else {
    stop(sprintf("event_col '%s' must be binary {0, 1}", event_col))
  }

  # Strict numeric validation on time_col
  tm_raw <- surv_df[[time_col]]
  if (!is.numeric(tm_raw)) stop(sprintf("time_col '%s' must be numeric", time_col))
  if (any(is.infinite(tm_raw))) stop(sprintf("time_col '%s' contains infinite (+/-Inf) values", time_col))

  # Resolve external_fixed cutpoints if requested
  ext_cuts <- NULL
  if (identical(cutpoint_mode, "external_fixed")) {
    if (is.null(fixed_cutpoint) || !is.numeric(fixed_cutpoint) || any(!is.finite(fixed_cutpoint))) {
      stop("cutpoint_mode='external_fixed' requires finite numeric fixed_cutpoint")
    }
    if (!is.null(names(fixed_cutpoint))) {
      miss_fc <- setdiff(marker_cols, names(fixed_cutpoint))
      if (length(miss_fc) > 0L) {
        stop("Named fixed_cutpoint is missing marker(s): ", paste(miss_fc, collapse = ", "))
      }
      ext_cuts <- stats::setNames(as.numeric(fixed_cutpoint[marker_cols]), marker_cols)
    } else if (length(fixed_cutpoint) == 1L) {
      ext_cuts <- stats::setNames(rep(as.numeric(fixed_cutpoint), length(marker_cols)), marker_cols)
    } else {
      stop("fixed_cutpoint must be a scalar (for shared threshold) or a named numeric vector covering all marker_cols")
    }
  }

  fixed_note <- "Predefined fixed cutpoint; standard log-rank and Cox PH inference without cutpoint selection bias"
  n_rows_input <- nrow(surv_df)
  stat_rows <- list()
  km_rows <- list()
  drop_counts <- list()

  for (mk in marker_cols) {
    mk_raw <- surv_df[[mk]]
    if (!is.numeric(mk_raw)) stop(sprintf("Marker column '%s' must be numeric", mk))
    if (any(is.infinite(mk_raw))) stop(sprintf("Marker column '%s' contains infinite (+/-Inf) values", mk))

    valid_mask <- !is.na(mk_raw) & !is.na(tm_raw) & !is.na(ev_num) & (tm_raw > 0)
    n_dropped <- as.integer(sum(!valid_mask))
    drop_counts[[mk]] <- n_dropped
    if (sum(valid_mask) < 6L) {
      stop(sprintf("Too few valid survival rows (%d < 6) for marker '%s' after dropping %d NA/non-positive-time rows", sum(valid_mask), mk, n_dropped))
    }

    x <- as.numeric(mk_raw[valid_mask])
    time_v <- as.numeric(tm_raw[valid_mask]) / as.numeric(time_scale)
    event_v <- ev_num[valid_mask]

    if (identical(cutpoint_mode, "median")) {
      cut_val <- as.numeric(stats::median(x))
      is_hi <- if (identical(high_rule, ">")) (x > cut_val) else (x >= cut_val)
      grp <- factor(ifelse(is_hi, "High", "Low"), levels = c("Low", "High"))
      sub_use <- data.frame(time = time_v, event = event_v, group = grp, marker = x)
    } else if (identical(cutpoint_mode, "quartile")) {
      q25 <- as.numeric(stats::quantile(x, probs = 0.25))
      q75 <- as.numeric(stats::quantile(x, probs = 0.75))
      cut_val <- q75
      keep_q <- (x <= q25) | (x >= q75)
      is_hi <- if (identical(high_rule, ">")) (x[keep_q] > q75) else (x[keep_q] >= q75)
      grp <- factor(ifelse(is_hi, "High", "Low"), levels = c("Low", "High"))
      sub_use <- data.frame(time = time_v[keep_q], event = event_v[keep_q], group = grp, marker = x[keep_q])
    } else {
      cut_val <- ext_cuts[[mk]]
      is_hi <- if (identical(high_rule, ">")) (x > cut_val) else (x >= cut_val)
      grp <- factor(ifelse(is_hi, "High", "Low"), levels = c("Low", "High"))
      sub_use <- data.frame(time = time_v, event = event_v, group = grp, marker = x)
    }

    n_hi <- as.integer(sum(sub_use$group == "High"))
    n_lo <- as.integer(sum(sub_use$group == "Low"))
    if (n_hi < 2L || n_lo < 2L) {
      stop(sprintf(
        "Fixed cutpoint %.6g (%s) for marker '%s' produced an empty or degenerate group (n_high=%d, n_low=%d)",
        cut_val, cutpoint_mode, mk, n_hi, n_lo
      ))
    }
    if (sum(sub_use$event == 1L) < 1L) {
      stop(sprintf("Zero survival events remain in stratified groups for marker '%s'", mk))
    }

    sf <- survival::survfit(survival::Surv(time, event) ~ group, data = sub_use)
    sd_test <- survival::survdiff(survival::Surv(time, event) ~ group, data = sub_use)
    lr_p <- as.numeric(1 - stats::pchisq(sd_test$chisq, df = length(sd_test$n) - 1L))
    cx <- survival::coxph(survival::Surv(time, event) ~ group, data = sub_use)
    cx_sum <- summary(cx)
    hr <- cx_sum$conf.int[1, "exp(coef)"]
    hr_low <- cx_sum$conf.int[1, "lower .95"]
    hr_high <- cx_sum$conf.int[1, "upper .95"]
    cox_p <- cx_sum$coefficients[1, "Pr(>|z|)"]

    stat_rows[[mk]] <- data.frame(
      marker = mk,
      cutpoint_mode = cutpoint_mode,
      high_rule = high_rule,
      cutpoint_value = as.numeric(cut_val),
      n_rows_input = as.integer(n_rows_input),
      n_rows_dropped = n_dropped,
      n_samples = nrow(sub_use),
      n_events = as.integer(sum(sub_use$event == 1L)),
      n_high = n_hi,
      n_low = n_lo,
      logrank_chisq = round(as.numeric(sd_test$chisq), 4),
      logrank_p = signif(lr_p, 6),
      cox_hr = round(as.numeric(hr), 4),
      cox_ci95_low = round(as.numeric(hr_low), 4),
      cox_ci95_high = round(as.numeric(hr_high), 4),
      cox_p = signif(as.numeric(cox_p), 6),
      inference_scope = "confirmatory_fixed_cutpoint",
      inference_note = fixed_note,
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
        cutpoint_mode = cutpoint_mode,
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
    cutpoint_mode = cutpoint_mode,
    high_rule = high_rule,
    external_fixed_supplied = !is.null(fixed_cutpoint),
    n_markers = length(marker_cols),
    n_rows_input = as.integer(n_rows_input),
    n_rows_dropped_by_marker = drop_counts,
    inference_scope = "confirmatory_fixed_cutpoint",
    survival_version = as.character(utils::packageVersion("survival")),
    stats_version = as.character(utils::packageVersion("stats")),
    estimator = "kaplan_meier_logrank_coxph_fixed_cutpoint"
  )

  list(stats = stats_df, km_curves = km_df, params_used = params_used)
}
