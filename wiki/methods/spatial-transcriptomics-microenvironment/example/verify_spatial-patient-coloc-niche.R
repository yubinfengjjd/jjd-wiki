#!/usr/bin/env Rscript
parse_args <- function(a) {
  o <- list(); i <- 1L
  while (i <= length(a)) {
    if (startsWith(a[i], "--") && i < length(a)) {
      o[[substring(a[i], 3L)]] <- a[i + 1L]; i <- i + 2L
    } else i <- i + 1L
  }
  o
}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "spatial_patient_coloc_niche.R"))

RNGkind("Mersenne-Twister", "Inversion", "Rejection")
set.seed(42L)

# 1) Layer-2 confirmed-patient colocalization + Top-25% tie + 4-gene z-score
w2 <- do.call(rbind, lapply(1:8, function(k) {
  a <- stats::runif(20)
  b <- a * 0.8 + stats::runif(20, 0, 0.2)
  data.frame(
    slice_id = paste0("SL", k),
    patient_id = if (k <= 6) paste0("PT", k) else paste0("unmapped_", k),
    patient_confirmed = (k <= 6),
    barcode = paste0("S", k, "_", 1:20),
    CT_A = a, CT_B = b, CT_C = 1 - a,
    G1 = a * 2, G2 = b * 2, G3 = a + b, G4 = b - a,
    stringsAsFactors = FALSE
  )
}))

l2 <- run_spatial_patient_coloc_niche(
  w2, anchor_col = "CT_A", partner_col = "CT_B",
  zscore_gene_cols = c("G1", "G2", "G3", "G4"),
  top_quantile = 0.75, min_confirmed_patients = 3L
)
stopifnot(
  all(l2$patient_clustered_stats$n_confirmed_patients == 6L),
  all(l2$patient_clustered_stats$n_valid_patients == 6L),
  all(l2$patient_clustered_stats$inference_role == "formal_confirmed_patient_clustered"),
  nrow(l2$joint_top25_summary) == 8L,
  nrow(l2$zscore_ranking) == 8L,
  is.list(l2$params_used),
  l2$params_used$n_confirmed_patients == 6L,
  l2$params_used$n_unconfirmed_slices == 2L
)

# 2) Per-channel all-NA patient regression: 3 confirmed patients (P1, P2, P3), but P3 has all-NA in CT_C
# CT_B has 3 valid patients -> formal inference; CT_C has only 2 valid patients (<3) -> insufficient_valid_patients & p=NA!
w_part_na <- w2[w2$slice_id %in% c("SL1", "SL2", "SL3"), , drop = FALSE]
w_part_na$CT_C[w_part_na$patient_id == "PT3"] <- NA_real_
l_part <- run_spatial_patient_coloc_niche(w_part_na, anchor_col = "CT_A", partner_col = "CT_B", min_confirmed_patients = 3L)
row_b <- l_part$patient_clustered_stats[l_part$patient_clustered_stats$celltype == "CT_B", ]
row_c <- l_part$patient_clustered_stats[l_part$patient_clustered_stats$celltype == "CT_C", ]
stopifnot(
  identical(row_b$n_valid_patients, 3L),
  identical(row_b$inference_role, "formal_confirmed_patient_clustered"),
  is.finite(row_b$p_value),
  identical(row_c$n_valid_patients, 2L),
  identical(row_c$inference_role, "insufficient_valid_patients"),
  is.na(row_c$patient_median_spearman_rho),
  is.na(row_c$p_value),
  is.na(row_c$p_adj_BH),
  identical(l_part$params_used$n_channels_insufficient_valid, 1L)
)

# 2b) Whitespace-padded duplicate patient_id regression (QA 4-group x 3-spot all-confirmed fixture):
# P1 / P2 / " P1 " / P3 where P3 has all-NA in CT_C -> canonical patients = {P1, P2, P3} (3 confirmed),
# so CT_C has ONLY 2 valid paired patients (P1, P2) and MUST report insufficient_valid_patients & p=NA!
w_ws <- data.frame(
  slice_id = rep(c("SL_A", "SL_B", "SL_C", "SL_D"), each = 3L),
  patient_id = rep(c("P1", "P2", " P1 ", "P3"), each = 3L),
  patient_confirmed = rep(TRUE, 12L),
  barcode = paste0("B", seq_len(12L)),
  CT_A = c(0.1, 0.2, 0.3,  0.4, 0.5, 0.6,  0.15, 0.25, 0.35,  0.7, 0.8, 0.9),
  CT_B = c(0.2, 0.3, 0.4,  0.5, 0.6, 0.7,  0.22, 0.32, 0.42,  0.8, 0.85, 0.95),
  CT_C = c(0.9, 0.8, 0.7,  0.6, 0.5, 0.4,  0.85, 0.75, 0.65,  NA_real_, NA_real_, NA_real_),
  stringsAsFactors = FALSE
)
l_ws <- run_spatial_patient_coloc_niche(w_ws, anchor_col = "CT_A", partner_col = "CT_B", min_confirmed_patients = 3L)
ws_b <- l_ws$patient_clustered_stats[l_ws$patient_clustered_stats$celltype == "CT_B", ]
ws_c <- l_ws$patient_clustered_stats[l_ws$patient_clustered_stats$celltype == "CT_C", ]
stopifnot(
  identical(l_ws$params_used$n_confirmed_patients, 3L),
  identical(ws_b$n_confirmed_patients, 3L),
  identical(ws_b$n_valid_patients, 3L),
  identical(ws_b$inference_role, "formal_confirmed_patient_clustered"),
  identical(ws_c$n_confirmed_patients, 3L),
  identical(ws_c$n_valid_patients, 2L),
  identical(ws_c$inference_role, "insufficient_valid_patients"),
  is.na(ws_c$patient_median_spearman_rho),
  is.na(ws_c$p_value)
)

# 3) Negative guards:
expect_err <- function(expr, label) {
  ok <- tryCatch({ force(expr); FALSE }, error = function(e) TRUE)
  if (!ok) stop(sprintf("Expected error for: %s", label))
}
# P1 / P2 / NA confirmed rows MUST refuse counting NA as a 3rd confirmed patient!
w_na_pat <- w2[w2$slice_id %in% c("SL1", "SL2", "SL3"), , drop = FALSE]
w_na_pat$patient_id[w_na_pat$slice_id == "SL3"] <- NA_character_
expect_err(
  run_spatial_patient_coloc_niche(w_na_pat, anchor_col = "CT_A", partner_col = "CT_B", min_confirmed_patients = 3L),
  "NA patient_id on confirmed slice"
)
# Blank patient_id on confirmed slice also rejected
w_blank_pat <- w2[w2$slice_id %in% c("SL1", "SL2", "SL3"), , drop = FALSE]
w_blank_pat$patient_id[w_blank_pat$slice_id == "SL3"] <- "   "
expect_err(
  run_spatial_patient_coloc_niche(w_blank_pat, anchor_col = "CT_A", partner_col = "CT_B", min_confirmed_patients = 3L),
  "blank patient_id on confirmed slice"
)
expect_err(
  run_spatial_patient_coloc_niche(w2, anchor_col = "CT_A", partner_col = "CT_B", zscore_gene_cols = c("G1", "MISSING_GENE")),
  "missing zscore_gene_cols"
)
w_few <- w2[w2$slice_id %in% c("SL1", "SL2", "SL7", "SL8"), , drop = FALSE]
expect_err(
  run_spatial_patient_coloc_niche(w_few, anchor_col = "CT_A", partner_col = "CT_B", min_confirmed_patients = 3L),
  "insufficient confirmed patients"
)
expect_err(
  run_spatial_patient_coloc_niche(w2, anchor_col = "MISSING_CT", partner_col = "CT_B"),
  "missing anchor_col"
)
expect_err(
  run_spatial_patient_coloc_niche(w2, anchor_col = "CT_A", partner_col = "CT_B", top_quantile = 1.2),
  "invalid top_quantile"
)

utils::write.csv(l2$patient_clustered_stats, file.path(args$out, "patient_clustered_stats.csv"), row.names = FALSE)
utils::write.csv(l2$joint_top25_summary, file.path(args$out, "joint_top25_summary.csv"), row.names = FALSE)
utils::write.csv(l2$zscore_ranking, file.path(args$out, "zscore_ranking.csv"), row.names = FALSE)
jsonlite::write_json(l2$params_used, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)

writeLines(
  '{"scope":"Synthetic 8-slice (6 confirmed patients + 2 unmapped) spatial colocalization fixture + NA/blank patient_id & partial-NA channel valid-patient regression; verified confirmed-patient clustered Spearman inference, Top-25% tie-rule niche summary, 4-gene z-score ranking, negative guards, and params_used.","checks":["confirmed_patients=6, unconfirmed_slices=2","na_and_blank_confirmed_patient_id_rejected=true","partial_na_channel_marks_insufficient_valid_patients=true","negative_guards_passed=6","params_used_recorded=true"]}',
  file.path(args$out, "checks.json"),
  useBytes = TRUE
)
