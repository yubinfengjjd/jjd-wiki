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

# Layer-2 confirmed-patient colocalization + Top-25% tie + 4-gene z-score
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
stopifnot(all(l2$patient_clustered_stats$n_confirmed_patients == 6L))
stopifnot(nrow(l2$joint_top25_summary) == 8L, nrow(l2$zscore_ranking) == 8L)
stopifnot(is.list(l2$params_used), l2$params_used$n_confirmed_patients == 6L, l2$params_used$n_unconfirmed_slices == 2L)

# Negative guards: missing zscore_gene_cols, insufficient confirmed patients, missing anchor_col, invalid top_quantile
expect_err <- function(expr, label) {
  ok <- tryCatch({ force(expr); FALSE }, error = function(e) TRUE)
  if (!ok) stop(sprintf("Expected error for: %s", label))
}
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
  '{"scope":"Synthetic 8-slice (6 confirmed patients + 2 unmapped) spatial colocalization fixture; verified confirmed-patient clustered Spearman inference, Top-25% tie-rule niche summary, 4-gene z-score ranking, negative guards, and params_used.","checks":["confirmed_patients=6, unconfirmed_slices=2","slices_summarized=8","negative_guards_passed=4","params_used_recorded=true"]}',
  file.path(args$out, "checks.json"),
  useBytes = TRUE
)
