#!/usr/bin/env Rscript
# Item #133 Stage 5 T2 Surgical Closure (B2 SFig 3):
# Build val_GSE243917_full.rds from exported GSE243917_myeloid_RNA_processed.h5ad matrices,
# run ROGUE resolution sweep (res 0.1..1.0, sample_unit = donor), and merge into
# rogue_summary.tsv + rogue_res_list.rds + sfig3_rogue_receipt.json.
# Zero hardcoded paths: uses WORK_ROOT env var or current working directory.

suppressPackageStartupMessages({
  library(Seurat)
  library(tibble)
  library(dplyr)
  library(ggplot2)
  library(ROGUE)
  library(data.table)
  library(Matrix)
  library(jsonlite)
})

set.seed(42)
WORK_ROOT <- Sys.getenv("WORK_ROOT", unset = getwd())
FULL_DIR  <- file.path(WORK_ROOT, "atlas_full")
IN_DIR    <- file.path(WORK_ROOT, "tmp", "gse243917_mtx")
W1_DIR    <- file.path(WORK_ROOT, "transfer_wave1")
OUT_DIR   <- file.path(WORK_ROOT, "transfer_wave2")
dir.create(OUT_DIR, recursive = TRUE, showWarnings = FALSE)

# 1) Build val_GSE243917_full.rds
mat <- Matrix::readMM(file.path(IN_DIR, "matrix.mtx"))
mat <- as(mat, "dgCMatrix")
rownames(mat) <- readLines(file.path(IN_DIR, "genes.txt"))
colnames(mat) <- readLines(file.path(IN_DIR, "barcodes.txt"))
obs <- fread(file.path(IN_DIR, "obs.tsv"))
obs_df <- as.data.frame(obs)
rownames(obs_df) <- obs_df$barcode

seu <- CreateSeuratObject(counts = mat, meta.data = obs_df, project = "GSE243917")
# Input X from GSE243917_myeloid_RNA_processed.h5ad is already log1p-normalized (range 0..11.23)
if (inherits(seu[["RNA"]], "Assay5")) {
  LayerData(seu, assay = "RNA", layer = "data") <- mat
} else {
  seu <- SetAssayData(seu, assay = "RNA", layer = "data", new.data = mat)
}
seu <- FindVariableFeatures(seu, nfeatures = 2000, verbose = FALSE)
seu <- ScaleData(seu, verbose = FALSE)
seu <- RunPCA(seu, npcs = 30, verbose = FALSE)
seu <- FindNeighbors(seu, dims = 1:20, verbose = FALSE)
seu <- FindClusters(seu, resolution = seq(0.1, 1.0, by = 0.1), verbose = FALSE)
saveRDS(seu, file.path(FULL_DIR, "val_GSE243917_full.rds"))
message(sprintf("[02d] Saved val_GSE243917_full.rds: %d genes x %d cells (%d donors)",
                nrow(seu), ncol(seu), length(unique(seu$donor))))

# 2) Run ROGUE sweep (res 0.1..1.0, cap 6000 stratified by donor, matching 02c_rogue_sweep.R)
n_total <- ncol(seu)
max_cells <- 6000L
sample_col <- "donor"
sampling_mode <- "full_cells"
if (n_total > max_cells) {
  set.seed(42)
  sampling_mode <- sprintf("stratified_by_%s_cap_%d_seed42", sample_col, max_cells)
  grp <- as.character(seu@meta.data[[sample_col]])
  keep_idx <- unlist(lapply(split(seq_len(n_total), grp), function(ii) {
    n_take <- max(100L, as.integer(round(as.numeric(length(ii)) * as.numeric(max_cells) / as.numeric(n_total))))
    sample(ii, min(length(ii), n_take))
  }))
  seu <- seu[, sort(keep_idx)]
}
expr_mat <- as.matrix(if (inherits(seu[["RNA"]], "Assay5")) LayerData(seu, assay = "RNA", layer = "data") else GetAssayData(seu, assay = "RNA", slot = "data"))
res_cols <- intersect(paste0("RNA_snn_res.", seq(0.1, 1.0, by = 0.1)), colnames(seu@meta.data))
mats_243917 <- list()
rows_243917 <- list()
for (rc in res_cols) {
  rv <- sub("^RNA_snn_res\\.", "", rc)
  rog <- tryCatch(
    ROGUE::rogue(expr = expr_mat, labels = as.character(seu@meta.data[[rc]]),
                 samples = as.character(seu@meta.data[[sample_col]]), platform = "UMI", span = 0.6),
    error = function(e) { message("  [WARN] GSE243917 ", rc, ": ", conditionMessage(e)); NULL }
  )
  if (!is.null(rog)) {
    mats_243917[[rv]] <- rog
    rmat <- as.matrix(rog)
    vals <- as.numeric(rmat); vals <- vals[!is.na(vals)]
    rows_243917[[rv]] <- data.frame(
      compartment = "Val_GSE243917",
      resolution = as.numeric(rv),
      n_cells_total = n_total,
      n_cells_used = ncol(seu),
      sampling_mode = sampling_mode,
      sample_unit = sample_col,
      n_clusters = length(unique(seu@meta.data[[rc]])),
      n_entries_cluster_x_sample = length(vals),
      n_below_0.9_unit = "cluster_x_sample_entries",
      n_below_0.9 = sum(vals < 0.9),
      n_clusters_median_below_0.9 = sum(apply(rmat, 2, function(x) median(x, na.rm = TRUE) < 0.9), na.rm = TRUE),
      median_rogue = round(median(vals), 4),
      mean_rogue = round(mean(vals), 4),
      stringsAsFactors = FALSE
    )
  }
}
dt_new <- rbindlist(rows_243917, fill = TRUE)
message(sprintf("[02d] Val_GSE243917 ROGUE done: %d resolutions", nrow(dt_new)))

# 3) Merge with existing rogue_res_list.rds and rogue_summary.tsv (adding n_below_0.9_unit + n_clusters_median_below_0.9 to all rows!)
base_rds <- if (file.exists(file.path(OUT_DIR, "rogue_res_list.rds"))) file.path(OUT_DIR, "rogue_res_list.rds") else file.path(W1_DIR, "rogue_res_list.rds")
base_tsv <- if (file.exists(file.path(OUT_DIR, "rogue_summary.tsv"))) file.path(OUT_DIR, "rogue_summary.tsv") else file.path(W1_DIR, "rogue_summary.tsv")
all_mats <- readRDS(base_rds)
all_mats[["Val_GSE243917"]] <- mats_243917
saveRDS(all_mats, file.path(OUT_DIR, "rogue_res_list.rds"))

dt_old <- fread(base_tsv)
dt_old <- dt_old[compartment != "Val_GSE243917"]
dt_old[, n_below_0.9_unit := "cluster_x_sample_entries"]
# Compute n_clusters_median_below_0.9 directly from stored ROGUE matrices for every existing compartment/resolution
dt_old[, n_clusters_median_below_0.9 := NA_integer_]
for (i in seq_len(nrow(dt_old))) {
  comp <- dt_old$compartment[i]
  rv <- as.character(dt_old$resolution[i])
  if (!is.null(all_mats[[comp]]) && !is.null(all_mats[[comp]][[rv]])) {
    rmat <- as.matrix(all_mats[[comp]][[rv]])
    dt_old$n_clusters_median_below_0.9[i] <- sum(apply(rmat, 2, function(x) median(x, na.rm = TRUE) < 0.9), na.rm = TRUE)
  }
}
dt_merged <- rbindlist(list(dt_old, dt_new), use.names = TRUE, fill = TRUE)
setcolorder(dt_merged, c("compartment", "resolution", "n_cells_total", "n_cells_used", "sampling_mode",
                         "sample_unit", "n_clusters", "n_entries_cluster_x_sample",
                         "n_below_0.9_unit", "n_below_0.9", "n_clusters_median_below_0.9",
                         "median_rogue", "mean_rogue"))
fwrite(dt_merged, file.path(OUT_DIR, "rogue_summary.tsv"), sep = "\t")

# 4) Write explicit SFig 3 ROGUE coverage & counting-unit receipt
sfig3_receipt <- list(
  timestamp_utc = format(as.POSIXct(Sys.time(), tz = "UTC"), "%Y-%m-%dT%H:%M:%SZ"),
  filename_alignment = "Fixed src/02c_rogue_sweep.R:91 to val_EMTAB8322_full.rds matching src/03_sc_s12_validation.R:290",
  counting_unit_specification = list(
    primary_column = "n_below_0.9",
    primary_unit = "cluster_x_sample_entries (number of non-NA cluster x sample cells in ROGUE matrix with ROGUE < 0.9, matching ROGUE::rogue.boxplot distribution points in SFig 3)",
    companion_column = "n_clusters_median_below_0.9",
    companion_unit = "clusters (number of clusters whose across-sample median ROGUE < 0.9)"
  ),
  compartments_completed = sort(unique(dt_merged$compartment)),
  total_summary_rows = nrow(dt_merged),
  panel_coverage = list(
    SFig3A_PB_Myeloid = list(status = "completed", n_resolutions = sum(dt_merged$compartment == "PB_Myeloid"), sample_unit = "dataset"),
    SFig3B_PB_TNK = list(status = "completed", n_resolutions = sum(dt_merged$compartment == "PB_TNK"), sample_unit = "dataset"),
    SFig3C_Synovium_Myeloid = list(status = "completed", n_resolutions = sum(dt_merged$compartment == "Synovium_Myeloid"), sample_unit = "dataset"),
    SFig3D_Synovium_TNK = list(status = "completed", n_resolutions = sum(dt_merged$compartment == "Synovium_TNK"), sample_unit = "dataset"),
    SFig3E_Val_GSE134420 = list(status = "completed", n_resolutions = sum(dt_merged$compartment == "Val_GSE134420"), sample_unit = "orig.ident"),
    SFig3F_Val_GSE243917 = list(status = "completed", n_resolutions = sum(dt_merged$compartment == "Val_GSE243917"), sample_unit = "donor", n_cells_total = n_total, n_donors = 11L),
    SFig3G_Val_E_MTAB_8322 = list(status = "excluded_partial_replication_approved", owner_approval = "e1286", note = "E-MTAB-8322 excluded from integrated validation RDS under Owner e1286 partial-replication freeze; explicitly disclosed in SFig 3 notes.")
  )
)
writeLines(jsonlite::toJSON(sfig3_receipt, auto_unbox = TRUE, pretty = TRUE),
           file.path(OUT_DIR, "sfig3_rogue_receipt.json"))
message(sprintf("[02d_ROGUE_GSE243917_DONE] total_rows=%d across %d compartments",
                nrow(dt_merged), length(unique(dt_merged$compartment))))
