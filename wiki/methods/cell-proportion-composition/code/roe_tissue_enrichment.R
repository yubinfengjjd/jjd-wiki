# Chi-squared Ro/e tissue/group enrichment ratio calculation.
# Adapted from Zhang et al. (Nature 2018) and Cai et al. (npj Precision Oncology 2026, 02_progeny_roe_cox.R).
# Three-layer governance compliant: Cartesian-product true-zero completion, explicit cell-level descriptive
# scope tagging (forbidding misinterpreting cell-level chi-square as patient-level inference), and params_used.

run_roe_tissue_enrichment <- function(
  meta_df,
  cluster_col = "cluster",
  group_col = "group",
  count_col = NULL,
  all_clusters = NULL,
  all_groups = NULL,
  input_unit = c("auto", "cell_level", "aggregated_counts")
) {
  input_unit <- match.arg(input_unit)
  if (!is.data.frame(meta_df) || nrow(meta_df) == 0L) {
    stop("meta_df must be a non-empty data.frame")
  }
  for (col in c(cluster_col, group_col)) {
    if (!(col %in% colnames(meta_df))) {
      stop("Missing required column: ", col)
    }
  }
  cl_raw <- as.character(meta_df[[cluster_col]])
  gr_raw <- as.character(meta_df[[group_col]])
  if (anyNA(cl_raw) || any(!nzchar(trimws(cl_raw)))) {
    stop("cluster_col contains NA or empty values")
  }
  if (anyNA(gr_raw) || any(!nzchar(trimws(gr_raw)))) {
    stop("group_col contains NA or empty values")
  }

  unit_resolved <- if (identical(input_unit, "auto")) {
    if (is.null(count_col)) "cell_level" else "aggregated_counts"
  } else {
    input_unit
  }

  clusters_levels <- if (!is.null(all_clusters)) {
    if (!is.character(all_clusters) || length(all_clusters) < 2L || anyNA(all_clusters) || any(!nzchar(all_clusters))) {
      stop("all_clusters must be a non-empty character vector of >= 2 unique cluster names")
    }
    missing_obs_cl <- setdiff(unique(cl_raw), all_clusters)
    if (length(missing_obs_cl) > 0L) {
      stop("meta_df contains cluster(s) absent from all_clusters: ", paste(missing_obs_cl, collapse = ", "))
    }
    unique(all_clusters)
  } else {
    sort(unique(cl_raw))
  }

  groups_levels <- if (!is.null(all_groups)) {
    if (!is.character(all_groups) || length(all_groups) < 2L || anyNA(all_groups) || any(!nzchar(all_groups))) {
      stop("all_groups must be a non-empty character vector of >= 2 unique group names")
    }
    missing_obs_gr <- setdiff(unique(gr_raw), all_groups)
    if (length(missing_obs_gr) > 0L) {
      stop("meta_df contains group(s) absent from all_groups: ", paste(missing_obs_gr, collapse = ", "))
    }
    unique(all_groups)
  } else {
    sort(unique(gr_raw))
  }

  if (length(clusters_levels) < 2L || length(groups_levels) < 2L) {
    stop("Ro/e requires at least 2 clusters and 2 groups")
  }

  cl_fac <- factor(cl_raw, levels = clusters_levels)
  gr_fac <- factor(gr_raw, levels = groups_levels)

  if (is.null(count_col)) {
    obs_full <- as.matrix(table(cl_fac, gr_fac))
    storage.mode(obs_full) <- "double"
  } else {
    if (!(count_col %in% colnames(meta_df))) {
      stop("Missing count_col: ", count_col)
    }
    cnt_v <- meta_df[[count_col]]
    if (!is.numeric(cnt_v) || any(!is.finite(cnt_v)) || any(cnt_v < 0)) {
      stop("count_col must contain finite non-negative numeric counts")
    }
    df_tmp <- data.frame(cl = cl_fac, gr = gr_fac, cnt = as.numeric(cnt_v))
    agg <- stats::xtabs(cnt ~ cl + gr, data = df_tmp, drop.unused.levels = FALSE)
    obs_full <- as.matrix(agg)
    storage.mode(obs_full) <- "double"
  }
  rownames(obs_full) <- clusters_levels
  colnames(obs_full) <- groups_levels

  active_rows <- rowSums(obs_full) > 0
  active_cols <- colSums(obs_full) > 0
  dropped_zero_clusters <- rownames(obs_full)[!active_rows]
  dropped_zero_groups <- colnames(obs_full)[!active_cols]
  obs_active <- obs_full[active_rows, active_cols, drop = FALSE]
  if (nrow(obs_active) < 2L || ncol(obs_active) < 2L) {
    stop("Fewer than 2 active non-zero clusters or groups remain for chi-squared expectation")
  }

  chi_warn <- NULL
  chi <- withCallingHandlers(
    stats::chisq.test(obs_active),
    warning = function(w) {
      chi_warn <<- conditionMessage(w)
      invokeRestart("muffleWarning")
    }
  )

  # Map active expected/RoE back onto the FULL Cartesian product (preserving true-zero pairs & zero margins)
  exp_full <- matrix(0, nrow = nrow(obs_full), ncol = ncol(obs_full), dimnames = dimnames(obs_full))
  roe_full <- matrix(NA_real_, nrow = nrow(obs_full), ncol = ncol(obs_full), dimnames = dimnames(obs_full))
  exp_full[active_rows, active_cols] <- chi$expected
  roe_full[active_rows, active_cols] <- obs_active / chi$expected

  roe_wide <- data.frame(
    cluster = rownames(roe_full),
    as.data.frame.matrix(round(roe_full, 4)),
    check.names = FALSE,
    stringsAsFactors = FALSE
  )

  classify_roe <- function(v) {
    ifelse(is.na(v), "zero_margin",
      ifelse(v == 0, "-",
        ifelse(v < 0.8, "+/-",
          ifelse(v <= 1.2, "+",
            ifelse(v <= 2.0, "++", "+++")))))
  }

  grid_idx <- expand.grid(
    cluster = rownames(obs_full),
    group = colnames(obs_full),
    KEEP.OUT.ATTRS = FALSE,
    stringsAsFactors = FALSE
  )
  roe_vals <- as.numeric(roe_full)
  obs_vals <- as.numeric(obs_full)
  exp_vals <- as.numeric(exp_full)
  roe_long <- data.frame(
    cluster = grid_idx$cluster,
    group = grid_idx$group,
    observed = obs_vals,
    expected = round(exp_vals, 4),
    roe = round(roe_vals, 4),
    is_true_zero = (obs_vals == 0),
    enrichment_symbol = classify_roe(roe_vals),
    stringsAsFactors = FALSE
  )

  inference_scope <- "descriptive_contingency_cell_level_only"
  scope_note <- "Contingency chi-square treats cells as independent draws (pseudoreplication); report Ro/e descriptively and use patient-clustered permutation for donor-level p-values."

  params_used <- list(
    cluster_col = cluster_col,
    group_col = group_col,
    count_col = count_col,
    input_unit = unit_resolved,
    cartesian_grid_complete = TRUE,
    n_clusters_cartesian = length(clusters_levels),
    n_groups_cartesian = length(groups_levels),
    n_cartesian_pairs = nrow(roe_long),
    n_true_zero_pairs = sum(obs_vals == 0),
    n_total_count = sum(obs_vals),
    dropped_zero_clusters = dropped_zero_clusters,
    dropped_zero_groups = dropped_zero_groups,
    inference_scope = inference_scope,
    scope_note = scope_note,
    stats_version = as.character(utils::packageVersion("stats")),
    estimator = "Chi-squared Ro/e (O/E) with Cartesian true-zero completion"
  )

  list(
    roe_wide = roe_wide,
    roe_long = roe_long,
    chi_square = list(
      statistic = unname(as.numeric(chi$statistic)),
      df = unname(as.numeric(chi$parameter)),
      p_value = as.numeric(chi$p.value),
      warning = chi_warn,
      inference_scope = inference_scope,
      scope_note = scope_note
    ),
    params_used = params_used
  )
}
