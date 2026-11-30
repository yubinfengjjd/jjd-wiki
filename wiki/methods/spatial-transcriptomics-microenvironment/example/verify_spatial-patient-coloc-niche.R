args <- commandArgs(trailingOnly = TRUE)
code_dir <- args[match("--code", args) + 1L]
output_dir <- args[match("--out", args) + 1L]
source(file.path(code_dir, "spatial_patient_coloc_niche.R"))
set.seed(42)
# Layer-2 confirmed-patient colocalization + Top-25% tie + 4-gene z-score
w2 <- do.call(rbind, lapply(1:8, function(k) {
  a <- runif(20); b <- a * 0.8 + runif(20, 0, 0.2)
  data.frame(slice_id=paste0("SL", k), patient_id=if (k <= 6) paste0("PT", k) else paste0("unmapped_", k),
             patient_confirmed=(k <= 6), barcode=paste0("S", k, "_", 1:20),
             CT_A=a, CT_B=b, CT_C=1-a, G1=a*2, G2=b*2, G3=a+b, G4=b-a, stringsAsFactors=FALSE)
}))
l2 <- run_spatial_patient_coloc_niche(w2, anchor_col="CT_A", partner_col="CT_B", zscore_gene_cols=c("G1","G2","G3","G4"))
stopifnot(all(l2$patient_clustered_stats$n_confirmed_patients == 6L), nrow(l2$joint_top25_summary) == 8L, nrow(l2$zscore_ranking) == 8L)

writeLines("{\"scope\": \"Synthetic fixture regression\", \"checks\": [\"Confirmed patients only for inference, all slices for niche summary, and four-gene ranking\"]}", file.path(output_dir, "checks.json"), useBytes = TRUE)
