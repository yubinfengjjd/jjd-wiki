# Layer-2 multi-slice spatial colocalization & niche analysis (composable on top of RCTD weights):
#   1) Confirmed-patient clustered Spearman inference (forbids unmapped slice_id as patient_id)
#   2) Per-slice Top-25% tie-rule joint-high niche identification (q75>0 -> w>=q75; q75==0 -> w>0)
#   3) A priori 4-gene z-score example slice/patient selection
# Adapted from Cai et al., npj Precision Oncology 2026 (2026-cai-brca-stromal, Fig 3B/3E/6D-E).

run_spatial_patient_coloc_niche <- function(weights_df, anchor_col, partner_col,
                                            slice_col = "slice_id", patient_col = "patient_id",
                                            confirmed_col = "patient_confirmed",
                                            zscore_gene_cols = NULL) {
  dt <- data.table::as.data.table(weights_df)
  stopifnot(all(c(slice_col, patient_col, confirmed_col, anchor_col, partner_col) %in% colnames(dt)))
  wcols <- setdiff(colnames(dt), c(slice_col, patient_col, confirmed_col, "barcode", zscore_gene_cols))

  # 1) Confirmed-patient clustered inference ONLY (unmapped slices stay descriptive with p_value = NA)
  dt_conf <- dt[get(confirmed_col) == TRUE]
  pt_med <- dt_conf[, lapply(.SD, stats::median, na.rm = TRUE), by = patient_col, .SDcols = wcols]
  pat_rows <- lapply(setdiff(wcols, anchor_col), function(ct) {
    ctst <- suppressWarnings(stats::cor.test(pt_med[[ct]], pt_med[[anchor_col]], method = "spearman", exact = FALSE))
    data.frame(celltype = ct, anchor = anchor_col, n_confirmed_patients = nrow(pt_med),
               patient_median_spearman_rho = unname(ctst$estimate), p_value = ctst$p.value,
               inference_role = "formal_confirmed_patient_clustered", stringsAsFactors = FALSE)
  })
  pat_stats <- do.call(rbind, pat_rows)
  pat_stats$p_adj_BH <- stats::p.adjust(pat_stats$p_value, method = "BH")

  # 2) Top-25% tie-rule joint-high spots per slice
  top_q75_mask <- function(w) {
    q75 <- as.numeric(stats::quantile(w, 0.75, type = 7, na.rm = TRUE, names = FALSE))
    if (is.na(q75)) return(rep(FALSE, length(w)))
    if (q75 > 0) w >= q75 else w > 0
  }
  joint_df <- dt[, {
    m1 <- top_q75_mask(get(anchor_col))
    m2 <- top_q75_mask(get(partner_col))
    list(n_spots = .N, n_anchor_high = sum(m1), n_partner_high = sum(m2),
         n_joint_high = sum(m1 & m2), prop_joint_high = mean(m1 & m2))
  }, by = slice_col]

  # 3) Optional a priori multi-gene z-score ranking
  z_rank <- data.frame()
  if (!is.null(zscore_gene_cols) && all(zscore_gene_cols %in% colnames(dt))) {
    zmat <- sapply(zscore_gene_cols, function(g) {
      v <- as.numeric(dt[[g]]); s <- stats::sd(v, na.rm = TRUE)
      if (!is.finite(s) || s == 0) rep(0, length(v)) else (v - mean(v, na.rm = TRUE)) / s
    })
    dt[, .z_mean := rowMeans(zmat)]
    z_rank <- as.data.frame(dt[, .(z_score_mean = mean(.z_mean, na.rm = TRUE), n_spots = .N,
                                   patient_confirmed = all(get(confirmed_col))), by = slice_col][order(-z_score_mean)])
    dt[, .z_mean := NULL]
  }
  list(patient_clustered_stats = pat_stats, joint_top25_summary = as.data.frame(joint_df), zscore_ranking = z_rank)
}
