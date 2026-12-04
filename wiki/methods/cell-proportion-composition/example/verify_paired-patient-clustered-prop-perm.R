#!/usr/bin/env Rscript
args <- commandArgs(trailingOnly = TRUE)
code_dir <- args[match("--code", args) + 1L]
output_dir <- args[match("--out", args) + 1L]
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
source(file.path(code_dir, "paired_patient_clustered_prop_perm.R"))

expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

set.seed(42)
pts <- paste0("SYN_PT_", sprintf("%02d", 1:12))
rows <- list()
for (p in pts[1:6]) {
  rows[[length(rows)+1]] <- data.frame(patient_id=p, Tissue="Tumor", subcluster=sample(c("S1","S2","S3"), 30, replace=TRUE, prob=c(0.6,0.2,0.2)), stringsAsFactors=FALSE)
  rows[[length(rows)+1]] <- data.frame(patient_id=p, Tissue="Lymphnode", subcluster=sample(c("S1","S2","S3"), 30, replace=TRUE, prob=c(0.2,0.6,0.2)), stringsAsFactors=FALSE)
}
for (p in pts[7:12]) {
  rows[[length(rows)+1]] <- data.frame(patient_id=p, Tissue="Normal", subcluster=sample(c("S1","S2","S3"), 30, replace=TRUE, prob=c(0.2,0.2,0.6)), stringsAsFactors=FALSE)
}
df <- do.call(rbind, rows)
df$cell_id <- paste0("CELL_", seq_len(nrow(df)))

# Explicit small n_perm=200L override (production default stays 1000L)
res <- run_paired_patient_clustered_prop_perm(df, all_subclusters = c("S1", "S2", "S3", "S4_Absent"), n_perm = 200L, seed = 42L)
stopifnot(
  nrow(res$proportions) == 18L * 4L,
  all(c("p_value", "p_adj_BH", "paired_wilcox_p", "paired_wilcox_status", "n_paired_patients") %in% colnames(res$stats)),
  any(res$stats$n_paired_patients == 6L),
  res$params_used$n_true_zero_rows >= 18L,
  identical(res$params_used$n_perm, 200L),
  identical(res$params_used$inference_unit, "patient_level_clustered"),
  nzchar(res$params_used$data_table_version),
  nzchar(res$params_used$estimator)
)

# Negative guards:
# 1) require_paired=TRUE must fail when Normal has 0 paired donors with Tumor
expect_error(run_paired_patient_clustered_prop_perm(df, require_paired = TRUE, min_paired_patients = 3L, n_perm = 50L))
# 2) Duplicate cell_id must fail
df_dupc <- df; df_dupc$cell_id[2] <- df_dupc$cell_id[1]
expect_error(run_paired_patient_clustered_prop_perm(df_dupc, n_perm = 50L))
# 3) Duplicate donor-tissue sample_id mapping must fail
df_dups <- df[df$Tissue %in% c("Tumor", "Lymphnode"), , drop = FALSE]
df_dups$sample_id <- paste0(df_dups$patient_id, "_", df_dups$Tissue)
df_dups$sample_id[1] <- paste0(df_dups$sample_id[1], "_REPEAT")
expect_error(run_paired_patient_clustered_prop_perm(df_dups, n_perm = 50L))
# 4) NA patient_id must fail (no silent row dropping)
df_na <- df; df_na$patient_id[1] <- NA_character_
expect_error(run_paired_patient_clustered_prop_perm(df_na, n_perm = 50L))

utils::write.csv(res$proportions, file.path(output_dir, "paired_proportions.csv"), row.names = FALSE)
utils::write.csv(res$stats, file.path(output_dir, "paired_stats.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(res$params_used, file.path(output_dir, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
cat("VERIFY_PASS paired_patient_clustered_prop_perm nrows=", nrow(res$stats), "\n")
writeLines(
  '{"scope":"Synthetic 12-patient x 3-tissue fixture (explicit n_perm=200L; production default 1000L); verified Cartesian true-zero completion, patient-clustered permutation KW & pairwise + paired Wilcoxon, strict missing-pair/duplicate-donor/duplicate-cell/NA guards, and complete params_used receipt.","checks":["cartesian_zero_fill_verified=true","paired_patient_counts_and_bh_columns=true","require_paired_and_duplicate_donor_guards_stop=true","params_used_with_versions_complete=true"]}',
  file.path(output_dir, "checks.json"),
  useBytes = TRUE
)
