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
  all(c("p_value", "p_adj_BH", "paired_wilcox_p", "paired_wilcox_status", "n_paired_patients",
        "n_paired_donors", "n_unpaired_donors_excluded", "n_donors_used_in_test", "pairing_mode") %in% colnames(res$stats)),
  any(res$stats$n_paired_patients == 6L),
  res$params_used$n_true_zero_rows >= 18L,
  identical(res$params_used$n_perm, 200L),
  identical(res$params_used$pairing_mode, "mixed_all_donors"),
  identical(res$params_used$estimator_scope, "mixed_all_donors"),
  identical(res$params_used$inference_unit, "patient_level_clustered"),
  nzchar(res$params_used$data_table_version),
  nzchar(res$params_used$estimator)
)

# Pairing-mode contamination counterexample:
# 4 paired donors (Group A = 0.80 S1, Group B = 0.50 S1 -> true paired effect = -0.300)
# + 4 A-only unpaired donors (Group A = 0.05 S1 -> mixing flips effect to +0.075!)
make_cells <- function(pt, grp, n_s1, n_s2) {
  data.frame(
    patient_id = pt,
    Tissue = grp,
    subcluster = c(rep("S1", n_s1), rep("S2", n_s2)),
    stringsAsFactors = FALSE
  )
}
paired_rows <- do.call(rbind, lapply(paste0("P", 1:4), function(p) {
  rbind(make_cells(p, "A", 16L, 4L), make_cells(p, "B", 10L, 10L))
}))
unpaired_rows <- do.call(rbind, lapply(paste0("U", 1:4), function(u) {
  make_cells(u, "A", 1L, 19L)
}))
df_pure_paired <- paired_rows
df_pure_paired$cell_id <- paste0("PC_", seq_len(nrow(df_pure_paired)))
df_mixed_unpaired <- rbind(paired_rows, unpaired_rows)
df_mixed_unpaired$cell_id <- paste0("MC_", seq_len(nrow(df_mixed_unpaired)))

res_base <- run_paired_patient_clustered_prop_perm(df_pure_paired, require_paired = TRUE, n_perm = 200L, seed = 42L)
res_paired_only <- run_paired_patient_clustered_prop_perm(df_mixed_unpaired, require_paired = TRUE, n_perm = 200L, seed = 42L)
s1_base <- res_base$stats[res_base$stats$subcluster == "S1", , drop = FALSE]
s1_po   <- res_paired_only$stats[res_paired_only$stats$subcluster == "S1", , drop = FALSE]
stopifnot(
  identical(res_paired_only$params_used$pairing_mode, "paired_only"),
  abs(s1_base$statistic - (-0.300)) < 1e-12,
  abs(s1_po$statistic - (-0.300)) < 1e-12,
  abs(s1_po$p_value - s1_base$p_value) < 1e-12,
  identical(s1_po$n_paired_donors, 4L),
  identical(s1_po$n_unpaired_donors_excluded, 4L),
  identical(s1_po$n_donors_used_in_test, 4L),
  identical(res_paired_only$params_used$n_paired_donors, 4L),
  identical(res_paired_only$params_used$n_unpaired_donors_excluded, 4L),
  identical(res_paired_only$params_used$n_donors_used_in_test, 4L)
)

# strict_reject_unpaired MUST error when unpaired donors are present
expect_error(run_paired_patient_clustered_prop_perm(
  df_mixed_unpaired, require_paired = TRUE, pairing_mode = "strict_reject_unpaired", n_perm = 50L, seed = 42L
))

# explicit opt-in mixed_all_donors runs and transparently counts paired vs unpaired donors
res_mixed <- run_paired_patient_clustered_prop_perm(
  df_mixed_unpaired, require_paired = FALSE, pairing_mode = "mixed_all_donors", n_perm = 200L, seed = 42L
)
s1_mix <- res_mixed$stats[res_mixed$stats$subcluster == "S1", , drop = FALSE]
stopifnot(
  identical(res_mixed$params_used$pairing_mode, "mixed_all_donors"),
  identical(res_mixed$params_used$estimator_scope, "mixed_all_donors"),
  abs(s1_mix$statistic - 0.075) < 1e-12,
  identical(s1_mix$n_paired_donors, 4L),
  identical(s1_mix$n_unpaired_donors, 4L),
  identical(s1_mix$n_unpaired_donors_excluded, 0L),
  identical(s1_mix$n_donors_used_in_test, 8L),
  identical(res_mixed$params_used$n_paired_donors, 4L),
  identical(res_mixed$params_used$n_unpaired_donors, 4L),
  identical(res_mixed$params_used$n_unpaired_donors_excluded, 0L),
  identical(res_mixed$params_used$n_donors_used_in_test, 8L)
)

# 3-tissue partial-coverage reconciliation counterexample:
# 3 donors cover all 3 tissues (A/B/C), 1 donor covers only 2 tissues (A/B) ->
# Omnibus KW row AND top-level params_used MUST reconcile: 3 complete + 1 partial = 4 total, 1 excluded -> 3 used!
df_3t <- rbind(
  do.call(rbind, lapply(paste0("T", 1:3), function(p) {
    rbind(make_cells(p, "A", 14L, 6L), make_cells(p, "B", 10L, 10L), make_cells(p, "C", 4L, 16L))
  })),
  rbind(make_cells("T4_PARTIAL", "A", 12L, 8L), make_cells("T4_PARTIAL", "B", 8L, 12L))
)
df_3t$cell_id <- paste0("T3C_", seq_len(nrow(df_3t)))
res_3t <- run_paired_patient_clustered_prop_perm(df_3t, require_paired = TRUE, min_paired_patients = 3L, n_perm = 100L, seed = 42L)
kw_3t <- res_3t$stats[res_3t$stats$test == "patient_clustered_perm_KW" & res_3t$stats$subcluster == "S1", , drop = FALSE]
ab_3t <- res_3t$stats[res_3t$stats$comparison == "A_vs_B" & res_3t$stats$subcluster == "S1", , drop = FALSE]
ac_3t <- res_3t$stats[res_3t$stats$comparison == "A_vs_C" & res_3t$stats$subcluster == "S1", , drop = FALSE]
p3t <- res_3t$params_used
stopifnot(
  identical(p3t$n_patients, 4L),
  identical(p3t$n_complete_all_tissues, 3L),
  identical(p3t$n_partial_donors, 1L),
  identical(p3t$n_single_tissue_donors, 0L),
  identical(p3t$n_incomplete_all_tissues, 1L),
  identical(p3t$n_paired_donors, 3L),
  identical(p3t$n_unpaired_donors, 1L),
  identical(p3t$n_unpaired_donors_excluded, 1L),
  identical(p3t$n_donors_used_in_test, 3L),
  identical(kw_3t$n_paired_patients, 3L),
  identical(kw_3t$n_paired_donors, 3L),
  identical(kw_3t$n_unpaired_donors, 1L),
  identical(kw_3t$n_partial_donors, 1L),
  identical(kw_3t$n_single_tissue_donors, 0L),
  identical(kw_3t$n_unpaired_donors_excluded, 1L),
  identical(kw_3t$n_donors_used_in_test, 3L),
  identical(ab_3t$n_paired_donors, 4L),
  identical(ab_3t$n_unpaired_donors, 0L),
  identical(ab_3t$n_donors_used_in_test, 4L),
  identical(ac_3t$n_paired_donors, 3L),
  identical(ac_3t$n_unpaired_donors, 1L),
  identical(ac_3t$n_unpaired_donors_excluded, 1L),
  identical(ac_3t$n_donors_used_in_test, 3L)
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
  '{"scope":"Synthetic 12-patient x 3-tissue fixture plus 4-paired + 4-unpaired contamination counterexample (explicit n_perm=200L; production default 1000L); verified Cartesian true-zero completion, pairing_mode (paired_only / strict_reject_unpaired / mixed_all_donors) isolation preventing -0.300 -> +0.075 unpaired drift, duplicate/NA guards, and complete params_used receipt.","checks":["cartesian_zero_fill_verified=true","paired_only_excludes_unpaired_and_preserves_effect_and_p=true","strict_reject_unpaired_and_mixed_all_donors_verified=true","require_paired_and_duplicate_donor_guards_stop=true","params_used_with_versions_complete=true"]}',
  file.path(output_dir, "checks.json"),
  useBytes = TRUE
)
