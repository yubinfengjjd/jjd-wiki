#!/usr/bin/env Rscript
# B1/B2 Fast Metadata Fix + Hard Assertion Audit for qc_rds/
# Zero hardcoded paths: uses WORK_ROOT env var or current working directory.
suppressPackageStartupMessages({
  library(Seurat)
  library(data.table)
  library(jsonlite)
})

WORK_ROOT <- Sys.getenv("WORK_ROOT", unset = getwd())
QC_DIR    <- file.path(WORK_ROOT, "qc_rds")
OUT_DIR   <- file.path(WORK_ROOT, "transfer_wave2")
dir.create(OUT_DIR, recursive = TRUE, showWarnings = FALSE)

# 1. Fix GSE200815_Synovium.rds disease labels in-place (GSM6044087-091 = PsA, GSM6044092-095 = RA)
p200 <- file.path(QC_DIR, "GSE200815_Synovium.rds")
if (file.exists(p200)) {
  s <- readRDS(p200)
  oid <- as.character(s$orig.ident)
  s$disease <- ifelse(grepl("GSM604408[789]|GSM604409[01]|PsA", oid, ignore.case = TRUE), "PsA", "RA")
  print(table(s$orig.ident, s$disease))
  saveRDS(s, p200)
  dp <- sub("\\.rds$", "_doublets.tsv", p200)
  if (file.exists(dp)) {
    d <- fread(dp)
    d[, disease := ifelse(grepl("GSM604408[789]|GSM604409[01]|PsA", sample, ignore.case = TRUE), "PsA", "RA")]
    fwrite(d, dp, sep = "\t")
  }
  message("[GSE200815_FIX_OK]")
}

# 2. Audit ALL *_doublets.tsv files, classify every pK=NA sample explicitly, and run B1 hard assertions!
dt_files <- sort(list.files(QC_DIR, pattern = "_doublets\\.tsv$", full.names = TRUE))
dt_files <- dt_files[!grepl("GSE216884", basename(dt_files))]
comb <- rbindlist(lapply(dt_files, fread), fill = TRUE)
if (!("df_status" %in% colnames(comb))) comb[, df_status := NA_character_]
if (!("df_error_msg" %in% colnames(comb))) comb[, df_error_msg := ""]

comb[is.na(df_status) | !nzchar(df_status), df_status := fifelse(
  dataset %in% c("GSE159117", "GSE155527"), "pre_qc_skipped",
  fifelse(post_qc < 100L, "too_few_cells_skipped",
  fifelse(!is.na(pK), "native_df_ok", "native_df_failed_kept"))
)]
comb[df_status == "pre_qc_skipped" & !nzchar(df_error_msg), df_error_msg := "pre-quality-controlled dataset per Supplemental Table 2"]
comb[df_status == "too_few_cells_skipped" & !nzchar(df_error_msg), df_error_msg := "post_qc < 100 cells (DoubletFinder skipped)"]
comb[df_status == "native_df_failed_kept" & !nzchar(df_error_msg), df_error_msg := "native DoubletFinder error; post-QC cells retained"]

# B1 Hard Machine Assertions
stopifnot(identical(sort(unique(comb[dataset == "GSE216883"]$disease)), "AS"))
stopifnot(identical(sort(unique(comb[dataset == "GSE161500"]$disease)), "PsA"))
stopifnot(identical(sort(unique(comb[dataset == "GSE205095"]$disease)), sort(c("Healthy", "Healthy+TNF", "JIA", "JIA+TNF"))))
if ("GSE200815" %in% comb$dataset) {
  stopifnot(all(unique(comb[dataset == "GSE200815"]$disease) %in% c("PsA", "RA")))
}

fwrite(comb, file.path(OUT_DIR, "doublet_rates.tsv"), sep = "\t")
pk_na_rows <- comb[is.na(pK), .(dataset, tissue, sample, post_qc, singlets, df_status, df_error_msg)]
receipt <- list(
  b1_assertions_passed = TRUE,
  gse216883_diseases = sort(unique(comb[dataset == "GSE216883"]$disease)),
  gse161500_diseases = sort(unique(comb[dataset == "GSE161500"]$disease)),
  gse205095_diseases = sort(unique(comb[dataset == "GSE205095"]$disease)),
  gse200815_diseases = sort(unique(comb[dataset == "GSE200815"]$disease)),
  n_datasets = length(unique(comb$dataset)),
  datasets_included = sort(unique(comb$dataset)),
  n_samples_total = nrow(comb),
  df_status_counts = as.list(table(comb$df_status)),
  pk_na_samples_detail = pk_na_rows
)
writeLines(jsonlite::toJSON(receipt, auto_unbox = TRUE, pretty = TRUE),
           file.path(OUT_DIR, "b1_b2_qc_label_audit_receipt.json"))
message(sprintf("[B1_B2_AUDIT_PASS] %d datasets, %d samples, pK=NA accounted=%d",
                length(unique(comb$dataset)), nrow(comb), nrow(pk_na_rows)))
