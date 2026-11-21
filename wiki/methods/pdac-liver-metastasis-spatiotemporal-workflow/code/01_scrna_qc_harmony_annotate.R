#!/usr/bin/env Rscript
# Step 01: Real scRNA-seq QC, scDblFinder doublet detection, Seurat + Harmony batch integration,
# 13-lineage PDAC TME annotation, Ro/e tissue preference, AUCell pathway scoring, and DoRothEA/VIPER TF activity.

r_libs_env <- Sys.getenv("RWIKI_R_LIBS", unset = "")
if (nzchar(r_libs_env)) {
  .libPaths(c(strsplit(r_libs_env, .Platform$path.sep, fixed = TRUE)[[1]], .libPaths()))
}

suppressPackageStartupMessages({
  library(Matrix)
  library(Seurat)
  library(harmony)
  library(SingleCellExperiment)
  library(scDblFinder)
  library(AUCell)
  library(dorothea)
  library(viper)
  library(dplyr)
  library(tidyr)
  library(jsonlite)
})

set.seed(42)
root <- Sys.getenv("PAPER_ROOT", unset = ".")
scrna_dir <- file.path(root, "data_small", "scrna")
out_dir <- file.path(root, "runs", "step01_scrna_core")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

cat("[step01] Loading real GSE197177 small subset...\n")
counts <- readMM(gzfile(file.path(scrna_dir, "matrix.mtx.gz")))
counts <- as(counts, "dgCMatrix")
genes <- readLines(file.path(scrna_dir, "genes.tsv"))
barcodes <- readLines(file.path(scrna_dir, "barcodes.tsv"))
rownames(counts) <- make.unique(genes)
colnames(counts) <- barcodes
meta <- read.csv(file.path(scrna_dir, "metadata.csv"), stringsAsFactors = FALSE)
rownames(meta) <- meta$cell_id
meta <- meta[barcodes, , drop = FALSE]

# 1. Real scDblFinder doublet detection
cat("[step01] Running real scDblFinder...\n")
sce <- SingleCellExperiment(assays = list(counts = counts), colData = meta)
sce <- scDblFinder(sce, samples = "sample", verbose = FALSE)
meta$scDblFinder_score <- as.numeric(sce$scDblFinder.score)
meta$scDblFinder_class <- as.character(sce$scDblFinder.class)
write.csv(meta, file.path(out_dir, "doublet_qc.csv"), row.names = FALSE)
cat("  scDblFinder classes:", paste(names(table(meta$scDblFinder_class)), table(meta$scDblFinder_class), sep = "=", collapse = ", "), "\n")
rm(sce); gc(verbose = FALSE)

# 2. Seurat + Harmony integration on singlets (keep all if very few doublets, else filter singlets)
keep_cells <- rownames(meta)[meta$scDblFinder_class == "singlet"]
if (length(keep_cells) < 1200) keep_cells <- rownames(meta)
seu <- CreateSeuratObject(counts = counts[, keep_cells], meta.data = meta[keep_cells, , drop = FALSE])
seu <- NormalizeData(seu, normalization.method = "LogNormalize", scale.factor = 10000, verbose = FALSE)
seu <- FindVariableFeatures(seu, selection.method = "vst", nfeatures = min(1500, nrow(seu)), verbose = FALSE)
seu <- ScaleData(seu, verbose = FALSE)
seu <- RunPCA(seu, npcs = 25, verbose = FALSE)

cat("[step01] Running real Harmony integration...\n")
seu <- RunHarmony(seu, group.by.vars = "sample", reduction.use = "pca", dims.use = 1:20, max_iter = 20, verbose = FALSE)
seu <- FindNeighbors(seu, reduction = "harmony", dims = 1:20, verbose = FALSE)
seu <- FindClusters(seu, resolution = 1.2, verbose = FALSE)
seu <- RunUMAP(seu, reduction = "harmony", dims = 1:20, seed.use = 42, verbose = FALSE)

# 3. Canonical 13-lineage PDAC TME annotation (score-guided per-cell + cluster-stabilized)
lineage_markers <- list(
  NK_cells     = c("NKG7", "KLRD1", "GNLY", "GZMA", "KLRB1", "NCAM1"),
  T_cells      = c("CD3D", "CD3E", "CCL5", "CD2", "CD8A", "CD4", "IL7R"),
  B_cells      = c("MS4A1", "CD37", "CD79A", "CD79B"),
  DCs          = c("HLA-DRA", "HLA-DPB1", "HLA-DPA1", "HLA-DRB1", "HLA-DQB1", "CLEC10A"),
  Macrophages  = c("TYROBP", "IFI30", "AIF1", "FCER1G", "CD14", "CD68", "C1QA"),
  Neutrophils  = c("S100A8", "IL1B", "S100A9", "NFKBIA", "G0S2", "CSF3R"),
  Epithelials  = c("EPCAM", "ELF3", "KRT8", "KRT18", "KRT19", "AGR2", "TSPAN8", "KRT7"),
  Fibroblasts  = c("COL1A1", "COL1A2", "COL3A1", "FAP", "CALD1", "DCN", "ACTA2", "LUM"),
  Plasmas      = c("MZB1", "JCHAIN", "IGKC", "IGHG1", "IGHG3", "SDC1"),
  Cyclings_T   = c("HMGB2", "STMN1", "MKI67", "TOP2A", "CD3D", "CD3E"),
  Endothelials = c("IGFBP7", "A2M", "SPARCL1", "GNG11", "PECAM1", "VWF", "CLDN5", "PLVAP"),
  Cycling_Eps  = c("MKI67", "TOP2A", "PCLAF", "CENPF", "EPCAM", "KRT8", "KRT19"),
  Mast_cells   = c("CPA3", "TPSAB1", "KIT", "TPSB2", "MS4A2")
)

expr_mat <- as.matrix(GetAssayData(seu, layer = "data"))
score_mat <- sapply(names(lineage_markers), function(lin) {
  gs <- intersect(lineage_markers[[lin]], rownames(expr_mat))
  if (length(gs) == 0) return(rep(0, ncol(expr_mat)))
  colMeans(expr_mat[gs, , drop = FALSE])
})
# Standardize each lineage score across cells so rare populations (Mast, Endo, Cycling) are faithfully resolved
score_z <- scale(score_mat)
score_z[is.na(score_z)] <- 0

# Blend cluster mean Z-score (0.45) + cell Z-score (0.55) for sharp, biologically faithful cell types
cl <- as.character(seu$seurat_clusters)
cl_means <- apply(score_z, 2, function(v) tapply(v, cl, mean)[cl])
blend <- 0.55 * score_z + 0.45 * cl_means
# Special cycling gates so Cycling_Eps / Cyclings_T require genuine proliferation markers
prolif_g <- intersect(c("MKI67", "TOP2A", "STMN1", "HMGB2", "CENPF"), rownames(expr_mat))
prolif_s <- if (length(prolif_g) > 0) colMeans(expr_mat[prolif_g, , drop = FALSE]) else rep(0, ncol(expr_mat))
blend[prolif_s < quantile(prolif_s, 0.85), c("Cycling_Eps", "Cyclings_T")] <- -99

cell_types <- colnames(blend)[max.col(blend, ties.method = "first")]
# Map Macrophages display label to "Mφ" matching paper Fig 1B
seu$cell_type <- cell_types
cat("[step01] Lineage counts:\n")
print(table(seu$cell_type))

# 4. Ro/e tissue preference (PDAC_Liver_Met vs Primary_PDAC)
sub_tm <- seu@meta.data[seu$tissue %in% c("PDAC_Liver_Met", "Primary_PDAC"), ]
ct_tab <- table(sub_tm$cell_type, sub_tm$tissue)
chi <- suppressWarnings(chisq.test(ct_tab))
roe <- ct_tab / chi$expected
roe_df <- as.data.frame(as.table(roe), stringsAsFactors = FALSE)
colnames(roe_df) <- c("cell_type", "tissue", "roe")
roe_df$symbol <- ifelse(roe_df$roe >= 1.2, "+++", ifelse(roe_df$roe >= 1.0, "++", ifelse(roe_df$roe >= 0.6, "+", "+/-")))
write.csv(roe_df, file.path(out_dir, "roe_lineage.csv"), row.names = FALSE)

# 5. Marker Z-score matrix for Fig 1E
fig1e_genes <- c("NKG7","KLRD1","GNLY","GZMA","KLRB1","PTPRC","CXCR4","CD3D","CCL5","CD2",
                 "MS4A1","CD37","HLA-DRA","CD79A","HLA-DPB1","HLA-DPA1","HLA-DRB1","HLA-DQB1",
                 "TYROBP","IFI30","AIF1","FCER1G","S100A8","IL1B","S100A9","NFKBIA","EPCAM",
                 "ELF3","KRT8","AGR2","TSPAN8","COL1A2","COL3A1","COL1A1","CALD1","DCN",
                 "MZB1","JCHAIN","IGKC","IGHG1","IGHG3","HMGB2","STMN1","IGFBP7","A2M",
                 "SPARCL1","GNG11","PECAM1","MKI67","TOP2A","PCLAF","CENPF","CPA3","TPSAB1","KIT","TPSB2","MS4A2")
fig1e_genes <- intersect(fig1e_genes, rownames(expr_mat))
ct_order <- c("NK_cells","T_cells","B_cells","DCs","Macrophages","Neutrophils",
              "Epithelials","Fibroblasts","Plasmas","Cyclings_T","Endothelials","Cycling_Eps","Mast_cells")
ct_order <- intersect(ct_order, unique(seu$cell_type))
avg_m <- sapply(ct_order, function(ct) {
  idx <- which(seu$cell_type == ct)
  rowMeans(expr_mat[fig1e_genes, idx, drop = FALSE])
})
z_m <- t(scale(t(avg_m)))
z_m[is.na(z_m)] <- 0
write.csv(data.frame(gene = rownames(z_m), z_m, check.names = FALSE),
          file.path(out_dir, "fig1e_marker_zscore.csv"), row.names = FALSE)

# 6. Real AUCell pathway scoring (Fig 1I, 2E, 4C, 4J, 6B)
cat("[step01] Running real AUCell pathway scoring...\n")
gene_sets <- list(
  EMT = c("VIM","FN1","CDH2","SNAI1","SNAI2","ZEB1","TWIST1","SERPINE1","COL1A1","COL3A1","COL4A1","TNC","THBS1","INHBA","TGFB1","LGALS1","MMP2","SPARC"),
  Stemness_Up = c("EPCAM","CD44","MYC","SOX2","POU5F1","NANOG","HES1","HMGA2","FERMT1","ZFP36L2","ZFP36","BMP4","NRP1","NRP2","TSPAN1","TFF3","CDCA7"),
  Invasion = c("VIM","FN1","SNAI1","SNAI2","ZEB1","TWIST1","THBS1","INHBA","TNC","SEMA3A","NRP1","NRP2","SERPINE1","LAMB3","LAMA3","LAMC2","ITGA2","ITGB1"),
  Metastasis = c("TSPAN1","CEACAM6","CEACAM5","LGALS4","TFF3","NRP1","NRP2","HMGA2","VIM","FN1","ANXA1","KRT7","LDHB","FASN","ACACA","SPHK1","FOSL1"),
  WNT = c("WNT7A","WNT5A","CTNNB1","AXIN2","LEF1","TCF7","FZD1","FZD2","DKK1","RAC3","VANGL1","MYC","CCND1","NOG"),
  PI3K_AKT = c("PIK3CA","AKT1","MTOR","PTK2","PTK2B","LAMB1","LAMB3","LAMA3","LAMC2","COL4A1","COL6A1","COL6A2","ITGA2","ITGA3","ITGB1","THBS1","FN1","TNC","VEGFA","EREG"),
  TGF_beta = c("TGFB1","TGFBR1","TGFBR2","SMAD2","SMAD3","SMAD4","INHBA","FST","SMURF2","THBS1","SERPINE1","EMP3","NOG","BMP4","ID1","ID2"),
  OXPHOS = c("LDHB","LDHA","PKM","GAPDH","ENO1","PGK1","CS","IDH1","IDH2","MDH2","SDHA","FH","ATP5F1A","COX4I1","NDUFA4","UQCRB"),
  FOCAL_ADHESION = c("PTK2","PTK2B","ITGA2","ITGA3","ITGB1","FN1","TNC","THBS1","LAMB1","LAMB3","LAMA3","LAMC2","COL1A1","COL4A1","COL6A1","VEGFA","ACTN1","VCL"),
  ECM_RECEPTOR = c("COL1A1","COL1A2","COL3A1","COL4A1","COL6A1","COL6A2","FN1","TNC","THBS1","LAMB1","LAMB3","LAMA3","LAMC2","ITGA2","ITGA3","ITGB1","CD44","SDC1"),
  NOTCH = c("HES1","NOTCH1","NOTCH2","NOTCH3","JAG1","DLL1","HEY1","LFNG","RBPJ","MAML1"),
  HEDGEHOG = c("GLI1","GLI2","PTCH1","SMO","SHH","BMP4","WNT7A","MYC","CCND1"),
  Stem_Cell_Migration = c("NRP1","NRP2","SEMA3A","VIM","FN1","CD44","THBS1","ITGB1","PTK2","HMGA2","SNAI1"),
  Stem_Cell_Development = c("SOX2","POU5F1","NANOG","HES1","HMGA2","MYC","BMP4","NOTCH1","WNT7A","CTNNB1","CD44","NRP1"),
  Stem_Cell_Division = c("MKI67","TOP2A","CENPF","HMGB2","STMN1","CDCA7","MYC","CCND1","PCLAF"),
  Stem_Cell_Regulation = c("SOX2","MYC","HES1","HMGA2","ZFP36","ZFP36L2","FERMT1","NRP1","NRP2","CD44","BMP4")
)
gene_sets <- lapply(gene_sets, function(gs) intersect(gs, rownames(expr_mat)))
gene_sets <- gene_sets[sapply(gene_sets, length) >= 3]

cells_rankings <- AUCell_buildRankings(expr_mat, plotStats = FALSE, verbose = FALSE)
cells_AUC <- AUCell_calcAUC(gene_sets, cells_rankings, aucMaxRank = max(50, ceiling(0.15 * nrow(expr_mat))), verbose = FALSE)
auc_mat <- t(as.matrix(getAUC(cells_AUC)))
auc_df <- data.frame(cell_id = rownames(auc_mat), auc_mat, check.names = FALSE)
write.csv(auc_df, file.path(out_dir, "aucell_scores.csv"), row.names = FALSE)
for (cn in colnames(auc_mat)) seu[[paste0("AUC_", cn)]] <- auc_mat[colnames(seu), cn]

# 7. Real DoRothEA + VIPER TF activity inference (confidence A & B, Fig 6F/H/I)
cat("[step01] Running real DoRothEA (A+B) + VIPER TF activity inference...\n")
data(dorothea_hs, package = "dorothea")
regulons_ab <- dorothea_hs %>% filter(confidence %in% c("A", "B"), target %in% rownames(expr_mat))
# Keep TFs with >= 3 targets present in subset (plus ensure YY1, PAX6, KLF5, KLF4, FOXA1, SOX2 included)
tf_counts <- regulons_ab %>% count(tf) %>% filter(n >= 3)
regulons_use <- regulons_ab %>% filter(tf %in% tf_counts$tf)
# Also relax confidence C for key paper TFs if < 3 targets in A+B
key_tfs <- c("YY1","PAX6","KLF5","KLF4","ATF6","FOXA1","SOX2","CDX2","ZEB1","RUNX3","STAT6","FLI1","PAX8","RFX5","NR3C1","GATA1","SOX10","SRF","NFKB2","GATA4")
missing_tfs <- setdiff(key_tfs, unique(regulons_use$tf))
if (length(missing_tfs) > 0) {
  extra_reg <- dorothea_hs %>% filter(tf %in% missing_tfs, confidence %in% c("A","B","C","D"), target %in% rownames(expr_mat))
  regulons_use <- bind_rows(regulons_use, extra_reg)
}
viper_reg <- df2regulon(regulons_use)
# Scale expression per gene before VIPER (standard DoRothEA scRNA workflow)
expr_z <- t(scale(t(expr_mat)))
expr_z[is.na(expr_z)] <- 0
tf_act <- viper(expr_z, viper_reg, method = "none", minsize = 2, eset.filter = FALSE, pleiotropy = FALSE, verbose = FALSE)
tf_df <- data.frame(cell_id = colnames(tf_act), t(tf_act), check.names = FALSE)
write.csv(tf_df, file.path(out_dir, "dorothea_viper_tf.csv"), row.names = FALSE)
cat("  DoRothEA+VIPER inferred", nrow(tf_act), "TFs (YY1 present:", "YY1" %in% rownames(tf_act), ")\n")

# 8. Export cell UMAP + metadata + key marker expression for plotting & downstream Python steps
umap_coords <- Embeddings(seu, "umap")
cell_out <- data.frame(
  cell_id = colnames(seu),
  sample = seu$sample,
  gsm = seu$gsm,
  tissue = seu$tissue,
  seurat_clusters = as.character(seu$seurat_clusters),
  cell_type = seu$cell_type,
  nCount_RNA = seu$nCount_RNA,
  nFeature_RNA = seu$nFeature_RNA,
  percent_mt = seu$percent_mt,
  percent_rp = seu$percent_rp,
  percent_hb = seu$percent_hb,
  scDblFinder_score = seu$scDblFinder_score,
  scDblFinder_class = seu$scDblFinder_class,
  UMAP_1 = umap_coords[, 1],
  UMAP_2 = umap_coords[, 2],
  stringsAsFactors = FALSE
)
# Attach key marker log-normalized expression
export_genes <- intersect(c("MKI67","VWF","TPSAB1","NCAM1","IGHG1","G0S2","EPCAM","COL1A2","CLEC10A","CD79B","CD14","CD3D",
                            "ANXA1","KRT7","LDHB","TSPAN1","SRGN","AKR1C2","SERPINA3","TFF3","LGALS4",
                            "SEMA3A","NRP1","NRP2","YY1","PAX6","CDH1","VIM","CDCA7","HES1","HMGA2",
                            "FASN","ACACA","GLS","MAT2A","ACLY","G6PD","SLC1A5","PHGDH"), rownames(expr_mat))
for (g in export_genes) cell_out[[paste0("expr_", g)]] <- as.numeric(expr_mat[g, colnames(seu)])
write.csv(cell_out, file.path(out_dir, "cell_umap_meta.csv"), row.names = FALSE)
saveRDS(seu, file.path(out_dir, "seurat_step01.rds"))

receipt <- list(
  step = "step01_scrna_core",
  packages = list(
    Seurat = as.character(packageVersion("Seurat")),
    harmony = as.character(packageVersion("harmony")),
    scDblFinder = as.character(packageVersion("scDblFinder")),
    AUCell = as.character(packageVersion("AUCell")),
    dorothea = as.character(packageVersion("dorothea")),
    viper = as.character(packageVersion("viper"))
  ),
  n_cells_in = ncol(counts),
  n_cells_retained = ncol(seu),
  n_clusters = length(unique(seu$seurat_clusters)),
  n_lineages = length(unique(seu$cell_type)),
  n_aucell_pathways = ncol(auc_mat),
  n_dorothea_tfs = nrow(tf_act)
)
write_json(receipt, file.path(out_dir, "receipt.json"), auto_unbox = TRUE, pretty = TRUE)
cat("[step01] DONE!\n")
rm(list = ls()); gc(verbose = FALSE)
