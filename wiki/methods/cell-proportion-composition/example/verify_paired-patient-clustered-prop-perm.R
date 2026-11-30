args <- commandArgs(trailingOnly = TRUE)
code_dir <- args[match("--code", args) + 1L]
output_dir <- args[match("--out", args) + 1L]
source(file.path(code_dir, "paired_patient_clustered_prop_perm.R"))
set.seed(42)
pts <- paste0("SYN_PT_", sprintf("%02d", 1:12))
rows <- list()
for (p in pts[1:6]) {
  rows[[length(rows)+1]] <- data.frame(patient_id=p, Tissue="Tumor", subcluster=sample(c("S1","S2","S3"), 30, replace=TRUE, prob=c(0.6,0.2,0.2)))
  rows[[length(rows)+1]] <- data.frame(patient_id=p, Tissue="Lymphnode", subcluster=sample(c("S1","S2","S3"), 30, replace=TRUE, prob=c(0.2,0.6,0.2)))
}
for (p in pts[7:12]) {
  rows[[length(rows)+1]] <- data.frame(patient_id=p, Tissue="Normal", subcluster=sample(c("S1","S2","S3"), 30, replace=TRUE, prob=c(0.2,0.2,0.6)))
}
df <- do.call(rbind, rows)
res <- run_paired_patient_clustered_prop_perm(df, n_perm=200L, seed=42L)
stopifnot(nrow(res$proportions) == 18L * 3L, all(c("p_value","p_adj_BH","paired_wilcox_p","n_paired_patients") %in% colnames(res$stats)))
stopifnot(any(res$stats$n_paired_patients == 6L))
cat("VERIFY_PASS paired_patient_clustered_prop_perm nrows=", nrow(res$stats), "\n")

writeLines("{\"scope\": \"Synthetic fixture regression\", \"checks\": [\"Synthetic patient-tissue zero-fill, paired patient counts and BH columns\"]}", file.path(output_dir, "checks.json"), useBytes = TRUE)
