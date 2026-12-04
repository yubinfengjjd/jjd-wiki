#!/usr/bin/env Rscript
# Export Synovium scRNA reference (counts + cell-type annotations incl. CNBP+ Mac, CD56+CD16- NK, RGS10+ T)
# from frozen atlas_full/syn_*.rds for Cell2location GPU deconvolution on GSE228972 (2 PsA Visium slides).
# Zero hardcoded paths: uses WORK_ROOT env var or current working directory.

suppressPackageStartupMessages({
  library(Seurat)
  library(Matrix)
  library(data.table)
})

set.seed(42)
WORK_ROOT <- Sys.getenv("WORK_ROOT", unset = getwd())
FULL_DIR  <- file.path(WORK_ROOT, "atlas_full")
REF_DIR   <- file.path(WORK_ROOT, "tmp", "c2l_ref")
dir.create(REF_DIR, recursive = TRUE, showWarnings = FALSE)

get_layer <- function(seu, layer = "counts") {
  if (inherits(seu[["RNA"]], "Assay5")) LayerData(seu, assay = "RNA", layer = layer)
  else GetAssayData(seu, assay = "RNA", slot = layer)
}

syn <- readRDS(file.path(FULL_DIR, "synovium_harmony_full.rds"))
mye <- readRDS(file.path(FULL_DIR, "syn_mye_full.rds"))
tnk <- readRDS(file.path(FULL_DIR, "syn_tnk_full.rds"))

# Identify CNBP+ Macrophage subcluster (highest CNBP mean in Syn Myeloid)
mye_data <- get_layer(mye, "data")
mye_cl <- as.character(mye$subcluster)
cnbp_means <- tapply(as.numeric(mye_data["CNBP", ]), mye_cl, mean, na.rm = TRUE)
cnbp_top <- names(which.max(cnbp_means))
message(sprintf("[REF] Top CNBP+ Syn Myeloid cluster: %s (mean=%.3f)", cnbp_top, max(cnbp_means)))

# Identify CD56+CD16- NK & RGS10+ T in Syn T/NK using B5 multi-marker lineage verification!
tnk_data <- get_layer(tnk, "data")
tnk_cl <- as.character(tnk$subcluster)
lin_p <- file.path(WORK_ROOT, "transfer_wave2", "s11_tnk_lineage_verification.tsv")
if (file.exists(lin_p)) {
  lin_df <- fread(lin_p)
  nk_top  <- lin_df[assigned_label == "CD56pos_CD16neg_NK"]$subcluster[1]
  rgs_top <- lin_df[assigned_label == "RGS10_pos_T"]$subcluster[1]
  message(sprintf("[REF B6] Loaded lineage-verified T/NK labels from s11_tnk_lineage_verification.tsv: NK=%s, RGS10_T=%s", nk_top, rgs_top))
} else {
  cl_levels <- sort(unique(tnk_cl))
  get_m <- function(g) if (g %in% rownames(tnk_data)) tapply(as.numeric(tnk_data[g, ]), tnk_cl, mean, na.rm = TRUE)[cl_levels] else rep(0, length(cl_levels))
  sc_nk <- (get_m("NCAM1") + get_m("NKG7") + get_m("GNLY") + get_m("KLRD1")) / 4 - (get_m("CD3D") + get_m("CD3E")) / 2 - get_m("FCGR3A")
  nk_top <- cl_levels[which.max(sc_nk)]
  sc_t  <- get_m("RGS10") + (get_m("CD3D") + get_m("CD3E") + get_m("CD4")) / 3 - get_m("NKG7")
  sc_t[cl_levels == nk_top] <- -Inf
  rgs_top <- cl_levels[which.max(sc_t)]
  message(sprintf("[REF B6] Computed multi-marker lineage-verified T/NK labels: NK=%s, RGS10_T=%s", nk_top, rgs_top))
}

# Assign fine cell_type labels on syn
ct <- as.character(syn$cluster)
names(ct) <- colnames(syn)
ct[colnames(mye)] <- ifelse(mye_cl == cnbp_top, "CNBP_pos_Mac", "Other_Myeloid")
ct[colnames(tnk)] <- ifelse(tnk_cl == nk_top, "CD56pos_CD16neg_NK",
                     ifelse(tnk_cl == rgs_top, "RGS10_pos_T", "Other_TNK"))
syn$c2l_cell_type <- unname(ct[colnames(syn)])
print(table(syn$c2l_cell_type))

# Stratified subsample up to 2,500 cells per cell_type (max ~15,000 cells) for fast, balanced RegressionModel
keep <- unlist(lapply(split(seq_len(ncol(syn)), syn$c2l_cell_type), function(ii) {
  sample(ii, min(length(ii), 2500L))
}))
syn_sub <- syn[, sort(keep)]
cnt <- get_layer(syn_sub, "counts")
# Keep genes expressed in >= 10 cells
g_keep <- Matrix::rowSums(cnt > 0) >= 10
cnt <- cnt[g_keep, , drop = FALSE]

Matrix::writeMM(cnt, file.path(REF_DIR, "matrix.mtx"))
writeLines(rownames(cnt), file.path(REF_DIR, "genes.txt"))
meta_out <- data.frame(
  barcode = colnames(cnt),
  cell_type = as.character(syn_sub$c2l_cell_type),
  dataset = as.character(syn_sub$dataset),
  disease = as.character(syn_sub$disease)
)
fwrite(meta_out, file.path(REF_DIR, "obs.tsv"), sep = "\t")
message(sprintf("[REF EXPORTED] %d genes x %d cells (%d cell types)", nrow(cnt), ncol(cnt), length(unique(meta_out$cell_type))))
