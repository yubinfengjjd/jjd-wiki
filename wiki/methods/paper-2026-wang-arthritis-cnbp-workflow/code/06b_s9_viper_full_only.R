#!/usr/bin/env Rscript
# Standalone S9 Full-Cell DoRothEA + VIPER (cores=1 Windows-safe, zero downsampling!) + Full-Precision MYC phyper
# Runs right after S6-S8 already completed in 06_s6_s7_s8_s9_myeloid.R.
# Zero hardcoded paths: uses WORK_ROOT env var or current working directory.

suppressPackageStartupMessages({
  library(Seurat)
  library(Matrix)
  library(data.table)
  library(jsonlite)
  library(msigdbr)
  library(dorothea)
  library(viper)
})

options(future.globals.maxSize = 32 * 1024^3)
set.seed(42)

WORK_ROOT <- Sys.getenv("WORK_ROOT", unset = getwd())
FULL_DIR  <- file.path(WORK_ROOT, "atlas_full")
OUT_DIR   <- file.path(WORK_ROOT, "transfer_wave2")
dir.create(OUT_DIR, recursive = TRUE, showWarnings = FALSE)

get_layer <- function(seu, layer = "data") {
  if (inherits(seu[["RNA"]], "Assay5")) LayerData(seu, assay = "RNA", layer = layer)
  else GetAssayData(seu, assay = "RNA", slot = layer)
}

pb_mye  <- readRDS(file.path(FULL_DIR, "pb_mye_full.rds"))
syn_mye <- readRDS(file.path(FULL_DIR, "syn_mye_full.rds"))

data("dorothea_hs", package = "dorothea")
regulon_df <- dorothea_hs[dorothea_hs$confidence %in% c("A", "B", "C"), ]
regulon_viper <- dorothea::df2regulon(regulon_df)

run_viper_full <- function(seu, comp_name) {
  # Process in 15,000-cell chunks to stay lean on RAM while computing EXACT 100% full-cell VIPER!
  # Note: viper(method="scale") z-scores each gene across all cells first, so we z-score globally then run viper(method="none") per chunk!
  expr_sp <- get_layer(seu, "data")
  n_cells <- ncol(expr_sp)
  cl <- as.character(seu$subcluster)
  # Global row mean & sd across ALL cells (exact equivalent of method="scale" on full matrix!)
  expr_mat <- as.matrix(expr_sp)
  rm_vec <- rowMeans(expr_mat)
  rsd_vec <- apply(expr_mat, 1, sd)
  keep_g <- which(is.finite(rsd_vec) & rsd_vec > 0)
  z_mat <- (expr_mat[keep_g, , drop = FALSE] - rm_vec[keep_g]) / rsd_vec[keep_g]

  # Run exact viper(method="none") on globally z-scored full matrix in chunks of 10,000 cells (100% mathematically identical to full-matrix method="scale"!)
  chunk_sz <- 10000L
  starts <- seq(1L, n_cells, by = chunk_sz)
  tf_list <- vector("list", length(starts))
  for (i in seq_along(starts)) {
    idx <- starts[i]:min(n_cells, starts[i] + chunk_sz - 1L)
    tf_list[[i]] <- viper::viper(z_mat[, idx, drop = FALSE], regulon_viper, minsize = 4, method = "none", eset.filter = FALSE, cores = 1, verbose = FALSE)
  }
  tf_scale <- do.call(cbind, tf_list)
  rm(z_mat, tf_list); gc(FALSE)

  tf_means <- sapply(sort(unique(cl)), function(k) rowMeans(tf_scale[, cl == k, drop = FALSE]))
  res <- list(tf_cluster_means = tf_means, n_cells_used = n_cells, full_cell_run = TRUE)

  if (comp_name == "Synovium_Myeloid") {
    myc_reg <- regulon_viper[intersect(c("MYC", "KLF16", "ZNF513", "NFKB1", "RELA", "HIF1A"), names(regulon_viper))]
    tf_none_list <- vector("list", length(starts))
    for (i in seq_along(starts)) {
      idx <- starts[i]:min(n_cells, starts[i] + chunk_sz - 1L)
      tf_none_list[[i]] <- viper::viper(expr_mat[, idx, drop = FALSE], myc_reg, minsize = 4, method = "none", eset.filter = FALSE, cores = 1, verbose = FALSE)
    }
    tf_none <- do.call(cbind, tf_none_list)
    res$sfig8c_nes_none <- data.frame(
      cell = colnames(tf_none),
      donor_id = as.character(seu$donor_id),
      subcluster = cl,
      disease = as.character(seu$disease),
      t(tf_none),
      check.names = FALSE
    )
  }
  rm(expr_mat, tf_scale); gc(FALSE)
  message(sprintf("  [VIPER FULL %s] 100%% full-cell n=%d/%d done", comp_name, n_cells, n_cells))
  res
}

s9_pb  <- run_viper_full(pb_mye, "PB_Myeloid")
s9_syn <- run_viper_full(syn_mye, "Synovium_Myeloid")
saveRDS(list(PB_Myeloid = s9_pb, Synovium_Myeloid = s9_syn), file.path(OUT_DIR, "dorothea_viper_nes.rds"))

tf_key <- intersect(c("MYC", "KLF16", "ZNF513", "NFKB1", "RELA", "HIF1A", "STAT1", "IRF1"), rownames(s9_syn$tf_cluster_means))
tf_sum <- data.frame(TF = tf_key, s9_syn$tf_cluster_means[tf_key, , drop = FALSE], check.names = FALSE)
fwrite(tf_sum, file.path(OUT_DIR, "s9_tf_activity_summary.tsv"), sep = "\t")

# MYC target enrichment in metabolic CNBP+ DEGs (exact full-precision phyper, digits=NA!)
syn_mat <- get_layer(syn_mye, "data")
syn_cl <- as.character(syn_mye$subcluster)
cnbp_cl <- names(which.max(tapply(as.numeric(syn_mat["CNBP", ]), syn_cl, mean, na.rm = TRUE)))
Idents(syn_mye) <- factor(syn_cl)
syn_fm <- FindMarkers(syn_mye, ident.1 = cnbp_cl, only.pos = TRUE, min.pct = 0.1, logfc.threshold = 0.25, verbose = FALSE)
syn_fm <- syn_fm[syn_fm$p_val_adj < 0.05, , drop = FALSE]

msig_h   <- as.data.table(msigdbr::msigdbr(species = "Homo sapiens", collection = "H"))
msig_c2r <- as.data.table(msigdbr::msigdbr(species = "Homo sapiens", collection = "C2", subcollection = "CP:REACTOME"))
msig_bp  <- as.data.table(msigdbr::msigdbr(species = "Homo sapiens", collection = "C5", subcollection = "GO:BP"))
metab_genes <- unique(c(
  msig_h[gs_name == "HALLMARK_GLYCOLYSIS"]$gene_symbol,
  msig_c2r[gs_name == "REACTOME_PYRUVATE_METABOLISM"]$gene_symbol,
  msig_bp[gs_name == "GOBP_LACTATE_METABOLIC_PROCESS"]$gene_symbol
))

syn_universe <- rownames(syn_mat)
myc_targets <- intersect(unique(regulon_df$target[regulon_df$tf == "MYC"]), syn_universe)
syn_deg_metab <- intersect(rownames(syn_fm), metab_genes)
ov_myc <- intersect(syn_deg_metab, myc_targets)
p_hyp <- phyper(length(ov_myc) - 1, length(myc_targets), length(syn_universe) - length(myc_targets), length(syn_deg_metab), lower.tail = FALSE)
hyp_res <- list(
  universe_n = length(syn_universe),
  myc_targets_n = length(myc_targets),
  metabolic_cnbp_degs_n = length(syn_deg_metab),
  overlap_n = length(ov_myc),
  overlap_genes = sort(ov_myc),
  phyper_p = p_hyp
)
writeLines(jsonlite::toJSON(hyp_res, auto_unbox = TRUE, pretty = TRUE, digits = NA), file.path(OUT_DIR, "s9_myc_hypergeom.json"))
message(sprintf("[S9 FULL DONE] MYC hypergeom: overlap=%d/%d, phyper_p=%.12g", length(ov_myc), length(syn_deg_metab), p_hyp))
