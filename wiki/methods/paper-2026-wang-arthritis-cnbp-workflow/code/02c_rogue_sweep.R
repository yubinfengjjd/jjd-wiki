#!/usr/bin/env Rscript
# Item #133 Stage 5 Wave 1 — Standalone ROGUE Resolution Sweep (res 0.1..1.0, RNA@data, platform="UMI", span=0.6)
# Explicitly attaches tibble + dplyr + ggplot2 + ROGUE so ROGUE::rogue() resolves tibble() cleanly.
# Zero hardcoded paths: uses WORK_ROOT env var or current working directory.

suppressPackageStartupMessages({
  library(Seurat)
  library(tibble)
  library(dplyr)
  library(ggplot2)
  library(ROGUE)
  library(data.table)
  library(Matrix)
})

set.seed(42)
WORK_ROOT <- Sys.getenv("WORK_ROOT", unset = getwd())
FULL_DIR  <- file.path(WORK_ROOT, "atlas_full")
OUT_DIR   <- file.path(WORK_ROOT, "transfer_wave1")
dir.create(OUT_DIR, recursive = TRUE, showWarnings = FALSE)

get_data_mat <- function(seu) {
  if (inherits(seu[["RNA"]], "Assay5")) LayerData(seu, assay = "RNA", layer = "data")
  else GetAssayData(seu, assay = "RNA", slot = "data")
}

run_rogue_for_rds <- function(rds_path, comp_name, sample_col = "dataset", max_cells = 6000L) {
  if (!file.exists(rds_path)) return(NULL)
  seu <- readRDS(rds_path)
  n_total <- ncol(seu)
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
  expr_mat <- as.matrix(get_data_mat(seu))
  res_cols <- intersect(paste0("RNA_snn_res.", seq(0.1, 1.0, by = 0.1)), colnames(seu@meta.data))
  mats <- list()
  rows <- list()
  for (rc in res_cols) {
    rv <- sub("^RNA_snn_res\\.", "", rc)
    rog <- tryCatch(
      ROGUE::rogue(
        expr = expr_mat,
        labels = as.character(seu@meta.data[[rc]]),
        samples = as.character(seu@meta.data[[sample_col]]),
        platform = "UMI",
        span = 0.6
      ),
      error = function(e) {
        message(sprintf("  [WARN] %s %s: %s", comp_name, rc, conditionMessage(e)))
        NULL
      }
    )
    if (!is.null(rog)) {
      mats[[rv]] <- rog
      vals <- as.numeric(as.matrix(rog))
      vals <- vals[!is.na(vals)]
      rows[[rv]] <- data.frame(
        compartment = comp_name,
        resolution = as.numeric(rv),
        n_cells_total = n_total,
        n_cells_used = ncol(seu),
        sampling_mode = sampling_mode,
        sample_unit = sample_col,
        n_clusters = length(unique(seu@meta.data[[rc]])),
        n_entries_cluster_x_sample = length(vals),
        n_below_0.9_unit = "cluster_x_sample_entries",
        n_below_0.9 = sum(vals < 0.9),
        n_clusters_median_below_0.9 = sum(apply(as.matrix(rog), 2, function(x) median(x, na.rm = TRUE) < 0.9), na.rm = TRUE),
        median_rogue = round(median(vals), 4),
        mean_rogue = round(mean(vals), 4),
        stringsAsFactors = FALSE
      )
    }
  }
  message(sprintf("[ROGUE OK] %s: %d resolutions computed (%s)", comp_name, length(rows), sampling_mode))
  list(mats = mats, summary = rbindlist(rows, fill = TRUE))
}

targets <- list(
  list(file = "pb_mye_full.rds", name = "PB_Myeloid", scol = "dataset"),
  list(file = "pb_tnk_full.rds", name = "PB_TNK", scol = "dataset"),
  list(file = "syn_mye_full.rds", name = "Synovium_Myeloid", scol = "dataset"),
  list(file = "syn_tnk_full.rds", name = "Synovium_TNK", scol = "dataset"),
  list(file = "val_GSE134420_full.rds", name = "Val_GSE134420", scol = "orig.ident"),
  list(file = "val_EMTAB8322_full.rds", name = "Val_E-MTAB-8322", scol = "orig.ident"),
  list(file = "val_GSE243917_full.rds", name = "Val_GSE243917", scol = "donor")
)

all_mats <- list()
all_sum <- list()
for (t in targets) {
  r <- run_rogue_for_rds(file.path(FULL_DIR, t$file), t$name, t$scol)
  if (!is.null(r)) {
    all_mats[[t$name]] <- r$mats
    all_sum[[t$name]] <- r$summary
  }
}

saveRDS(all_mats, file.path(OUT_DIR, "rogue_res_list.rds"))
if (length(all_sum) > 0) {
  dt_sum <- rbindlist(all_sum, fill = TRUE)
  fwrite(dt_sum, file.path(OUT_DIR, "rogue_summary.tsv"), sep = "\t")
  print(dt_sum)
}
message("[02c_ROGUE_DONE]")
