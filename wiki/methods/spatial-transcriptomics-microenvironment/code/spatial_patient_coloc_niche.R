# Layer-2 multi-slice spatial colocalization & niche analysis (composable on top of RCTD weights):
#   1) Confirmed-patient clustered Spearman inference (forbids unmapped slice_id or NA/blank
#      patient_id from counting as confirmed patients; tracks per-channel valid patient pairs
#      and refuses inference when valid patients < min_confirmed_patients)
#   2) Per-slice Top-(1 - top_quantile) tie-rule joint-high niche identification (q>0 -> w>=q; q==0 -> w>0)
#   3) A priori multi-gene z-score example slice/patient selection
# Adapted from Cai et al., npj Precision Oncology 2026 (2026-cai-brca-stromal, Fig 3B/3E/6D-E).

run_spatial_patient_coloc_niche <- function(weights_df, anchor_col, partner_col,
                                            slice_col = "slice_id", patient_col = "patient_id",
                                            confirmed_col = "patient_confirmed",
                                            zscore_gene_cols = NULL,
                                            weight_cols = NULL,
                                            top_quantile = 0.75,
                                            min_confirmed_patients = 3L) {
  if (!requireNamespace("data.table", quietly = TRUE)) stop("Missing required R package: data.table")
  if (!is.data.frame(weights_df) || nrow(weights_df) < 1L) {
    stop("weights_df must be a non-empty data.frame")
  }
  req_cols <- c(slice_col, patient_col, confirmed_col, anchor_col, partner_col)
  if (!all(req_cols %in% colnames(weights_df))) {
    stop(sprintf("weights_df missing required column(s): %s", paste(setdiff(req_cols, colnames(weights_df)), collapse = ", ")))
  }
  if (!is.numeric(top_quantile) || length(top_quantile) != 1L || !is.finite(top_quantile) || top_quantile <= 0 || top_quantile >= 1) {
    stop("top_quantile must be a finite number strictly in (0, 1)")
  }
  if (!is.numeric(min_confirmed_patients) || length(min_confirmed_patients) != 1L || !is.finite(min_confirmed_patients) ||
      min_confirmed_patients < 3 || abs(min_confirmed_patients - round(min_confirmed_patients)) > 1e-8) {
    stop("min_confirmed_patients must be an integer >= 3")
  }
  min_pts_int <- as.integer(round(min_confirmed_patients))

  dt <- data.table::copy(data.table::as.data.table(weights_df))
  # Normalize patient_id up front (trim whitespace while preserving NA) so counting,
  # aggregation, and per-channel pairing 100% share the exact same canonical patient key!
  raw_pat <- dt[[patient_col]]
  dt[, (patient_col) := ifelse(is.na(raw_pat), NA_character_, trimws(as.character(raw_pat)))]

  conf_vec <- dt[[confirmed_col]]
  if (!is.logical(conf_vec) || any(is.na(conf_vec))) {
    stop(sprintf("confirmed_col '%s' must be a non-NA logical vector", confirmed_col))
  }

  if (!is.null(zscore_gene_cols)) {
    if (!is.character(zscore_gene_cols) || length(zscore_gene_cols) < 1L || any(is.na(zscore_gene_cols)) || any(!nzchar(zscore_gene_cols))) {
      stop("zscore_gene_cols must be NULL or a non-empty character vector")
    }
    missing_zg <- setdiff(zscore_gene_cols, colnames(dt))
    if (length(missing_zg) > 0L) {
      stop(sprintf("Declared zscore_gene_cols missing from weights_df: %s", paste(missing_zg, collapse = ", ")))
    }
    for (g in zscore_gene_cols) {
      if (!is.numeric(dt[[g]])) {
        stop(sprintf("zscore_gene_cols column '%s' must be numeric", g))
      }
    }
  }

  if (is.null(weight_cols)) {
    cand <- setdiff(colnames(dt), c(slice_col, patient_col, confirmed_col, "barcode", zscore_gene_cols))
    wcols <- cand[vapply(cand, function(cn) is.numeric(dt[[cn]]), logical(1L))]
  } else {
    if (!is.character(weight_cols) || length(weight_cols) < 2L || any(is.na(weight_cols)) || any(!nzchar(weight_cols))) {
      stop("weight_cols must be NULL or a character vector with at least 2 column names")
    }
    missing_w <- setdiff(weight_cols, colnames(dt))
    if (length(missing_w) > 0L) {
      stop(sprintf("Declared weight_cols missing from weights_df: %s", paste(missing_w, collapse = ", ")))
    }
    for (wc in weight_cols) {
      if (!is.numeric(dt[[wc]])) {
        stop(sprintf("weight_cols column '%s' must be numeric", wc))
      }
    }
    wcols <- unique(weight_cols)
  }
  if (!all(c(anchor_col, partner_col) %in% wcols)) {
    stop("Both anchor_col and partner_col must be numeric columns included in weight_cols")
  }
  if (length(setdiff(wcols, anchor_col)) < 1L) {
    stop("weight_cols must contain at least one cell-type column besides anchor_col")
  }

  # 1) Confirmed-patient clustered inference ONLY (reject NA/blank patient_id on confirmed rows!)
  dt_conf <- dt[get(confirmed_col) == TRUE]
  if (nrow(dt_conf) < 1L) {
    stop(sprintf("Zero confirmed patient rows found (%s == TRUE)", confirmed_col))
  }
  conf_pat_chr <- trimws(as.character(dt_conf[[patient_col]]))
  if (any(is.na(dt_conf[[patient_col]])) || any(!nzchar(conf_pat_chr))) {
    stop(sprintf("Confirmed rows (%s == TRUE) contain NA or blank '%s'; refusing to count missing IDs as confirmed patients", confirmed_col, patient_col))
  }
  n_confirmed_patients <- length(unique(conf_pat_chr))
  if (n_confirmed_patients < min_pts_int) {
    stop(sprintf(
      "Insufficient confirmed patients (%d < min_confirmed_patients=%d) for clustered Spearman inference",
      n_confirmed_patients, min_pts_int
    ))
  }
  safe_median <- function(v) {
    vf <- v[is.finite(v)]
    if (length(vf) == 0L) NA_real_ else stats::median(vf)
  }
  pt_med <- dt_conf[, lapply(.SD, safe_median), by = patient_col, .SDcols = wcols]
  target_cols <- sort(setdiff(wcols, anchor_col), method = "radix")
  pat_rows <- lapply(target_cols, function(ct) {
    valid_pair <- is.finite(pt_med[[ct]]) & is.finite(pt_med[[anchor_col]])
    n_valid <- as.integer(sum(valid_pair))
    if (n_valid < min_pts_int) {
      data.frame(
        celltype = ct,
        anchor = anchor_col,
        n_confirmed_patients = as.integer(nrow(pt_med)),
        n_valid_patients = n_valid,
        patient_median_spearman_rho = NA_real_,
        p_value = NA_real_,
        inference_role = "insufficient_valid_patients",
        stringsAsFactors = FALSE
      )
    } else {
      ctst <- suppressWarnings(stats::cor.test(pt_med[[ct]][valid_pair], pt_med[[anchor_col]][valid_pair], method = "spearman", exact = FALSE))
      data.frame(
        celltype = ct,
        anchor = anchor_col,
        n_confirmed_patients = as.integer(nrow(pt_med)),
        n_valid_patients = n_valid,
        patient_median_spearman_rho = unname(as.numeric(ctst$estimate)),
        p_value = as.numeric(ctst$p.value),
        inference_role = "formal_confirmed_patient_clustered",
        stringsAsFactors = FALSE
      )
    }
  })
  pat_stats <- do.call(rbind, pat_rows)
  pat_stats$p_adj_BH <- stats::p.adjust(pat_stats$p_value, method = "BH")
  pat_stats <- pat_stats[order(pat_stats$celltype, method = "radix"), , drop = FALSE]
  rownames(pat_stats) <- NULL

  # 2) Top-(1 - top_quantile) tie-rule joint-high spots per slice
  top_q_mask <- function(w) {
    qv <- as.numeric(stats::quantile(w, top_quantile, type = 7, na.rm = TRUE, names = FALSE))
    if (is.na(qv)) return(rep(FALSE, length(w)))
    if (qv > 0) (!is.na(w) & w >= qv) else (!is.na(w) & w > 0)
  }
  joint_dt <- dt[, {
    m1 <- top_q_mask(get(anchor_col))
    m2 <- top_q_mask(get(partner_col))
    list(
      n_spots = as.integer(.N),
      n_anchor_high = as.integer(sum(m1)),
      n_partner_high = as.integer(sum(m2)),
      n_joint_high = as.integer(sum(m1 & m2)),
      prop_joint_high = mean(m1 & m2)
    )
  }, by = slice_col]
  joint_df <- as.data.frame(joint_dt, stringsAsFactors = FALSE)
  joint_df <- joint_df[order(as.character(joint_df[[slice_col]]), method = "radix"), , drop = FALSE]
  rownames(joint_df) <- NULL

  # 3) Optional a priori multi-gene z-score ranking
  z_rank <- data.frame(
    slice_id = character(0),
    z_score_mean = numeric(0),
    n_spots = integer(0),
    patient_confirmed = logical(0),
    stringsAsFactors = FALSE
  )
  colnames(z_rank)[1L] <- slice_col
  if (!is.null(zscore_gene_cols)) {
    zmat <- do.call(cbind, lapply(zscore_gene_cols, function(g) {
      v <- as.numeric(dt[[g]])
      s <- stats::sd(v, na.rm = TRUE)
      if (!is.finite(s) || s == 0) rep(0, length(v)) else (v - mean(v, na.rm = TRUE)) / s
    }))
    dt[, .__rwiki_z_mean__ := rowMeans(zmat)]
    z_dt <- dt[, .(
      z_score_mean = mean(.__rwiki_z_mean__, na.rm = TRUE),
      n_spots = as.integer(.N),
      patient_confirmed = all(get(confirmed_col))
    ), by = slice_col]
    dt[, .__rwiki_z_mean__ := NULL]
    z_rank <- as.data.frame(z_dt, stringsAsFactors = FALSE)
    z_rank <- z_rank[order(-z_rank$z_score_mean, as.character(z_rank[[slice_col]]), method = "radix"), , drop = FALSE]
    rownames(z_rank) <- NULL
  }

  slice_conf <- dt[, .(confirmed = all(get(confirmed_col))), by = slice_col]
  params_used <- list(
    anchor_col = anchor_col,
    partner_col = partner_col,
    slice_col = slice_col,
    patient_col = patient_col,
    confirmed_col = confirmed_col,
    weight_cols = as.character(wcols),
    zscore_gene_cols = if (is.null(zscore_gene_cols)) NULL else as.character(zscore_gene_cols),
    top_quantile = as.numeric(top_quantile),
    min_confirmed_patients = min_pts_int,
    n_spots_total = as.integer(nrow(dt)),
    n_slices = as.integer(nrow(slice_conf)),
    n_confirmed_patients = as.integer(n_confirmed_patients),
    n_channels_insufficient_valid = as.integer(sum(pat_stats$inference_role == "insufficient_valid_patients")),
    n_unconfirmed_slices = as.integer(sum(!slice_conf$confirmed)),
    datatable_version = as.character(utils::packageVersion("data.table")),
    stats_version = as.character(utils::packageVersion("stats")),
    estimator = "confirmed_patient_clustered_spearman_and_topq_niche"
  )

  list(
    patient_clustered_stats = pat_stats,
    joint_top25_summary = joint_df,
    zscore_ranking = z_rank,
    params_used = params_used
  )
}
