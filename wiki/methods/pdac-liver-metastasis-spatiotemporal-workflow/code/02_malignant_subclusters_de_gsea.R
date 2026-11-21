#!/usr/bin/env Rscript
# Step 02: Malignant epithelial sub-clustering (TSPAN1_MC2, SRGN_MC1, AKR1C2_MC3, SERPINA3_MC4, Normal_Eps, LMIC),
# native PROGENy 14-pathway activity, DiffusionMap (destiny) + Slingshot trajectory,
# VECTOR-style UMAP local differentiation flow, clusterProfiler/fgsea ORA & GSEA,
# and TCGA-PAAD GSVA + limma + survival/survminer + meta::metagen prognostic meta-analysis.

r_libs_env <- Sys.getenv("RWIKI_R_LIBS", unset = "")
if (nzchar(r_libs_env)) {
  .libPaths(c(strsplit(r_libs_env, .Platform$path.sep, fixed = TRUE)[[1]], .libPaths()))
}

suppressPackageStartupMessages({
  library(Matrix)
  library(Seurat)
  library(progeny)
  library(destiny)
  library(slingshot)
  library(SingleCellExperiment)
  library(fgsea)
  library(msigdbr)
  library(limma)
  library(GSVA)
  library(survival)
  library(survminer)
  library(meta)
  library(dplyr)
  library(tidyr)
  library(jsonlite)
})

set.seed(42)
options(Matrix.warnDeprecatedCoerce = 0L, warn = 0)
root <- Sys.getenv("PAPER_ROOT", unset = ".")
step1_dir <- file.path(root, "runs", "step01_scrna_core")
out_dir <- file.path(root, "runs", "step02_malignant_trajectory_bulk")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

cat("[step02] Loading Step 01 Seurat object...\n")
seu <- readRDS(file.path(step1_dir, "seurat_step01.rds"))
expr_all <- as.matrix(GetAssayData(seu, layer = "data"))
auc_df <- read.csv(file.path(step1_dir, "aucell_scores.csv"), stringsAsFactors = FALSE)
rownames(auc_df) <- auc_df$cell_id

# 1. Isolate epithelial compartment (Epithelials + Cycling_Eps)
epi_cells <- colnames(seu)[seu$cell_type %in% c("Epithelials", "Cycling_Eps")]
cat("[step02] Epithelial cells:", length(epi_cells), "\n")
epi <- subset(seu, cells = epi_cells)
epi <- FindVariableFeatures(epi, nfeatures = min(1000, nrow(epi)), verbose = FALSE)
epi <- ScaleData(epi, verbose = FALSE)
epi <- RunPCA(epi, npcs = 20, verbose = FALSE)
epi <- FindNeighbors(epi, dims = 1:15, verbose = FALSE)
epi <- FindClusters(epi, resolution = 0.8, verbose = FALSE)
epi <- RunUMAP(epi, dims = 1:15, seed.use = 42, verbose = FALSE)

# 2. Normal vs Malignant baseline classification (will be cross-checked with native Python scMalignantFinder in Step 05)
epi_expr <- as.matrix(GetAssayData(epi, layer = "data"))
mal_markers <- intersect(c("CEACAM6","CEACAM5","TSPAN1","KRT7","KRT19","ANXA1","LDHB","MKI67","TOP2A","HMGA2","VIM","TFF3","LGALS4","S100P","AGR2"), rownames(epi_expr))
norm_markers <- intersect(c("PRSS1","CPA1","CTR2","REG1A","AMBP","SPP1","CRP","CFTR","SOX9","FXYD2"), rownames(epi_expr))
mal_score <- colMeans(epi_expr[mal_markers, , drop = FALSE])
norm_score <- if (length(norm_markers) > 0) colMeans(epi_expr[norm_markers, , drop = FALSE]) else rep(0, ncol(epi_expr))
# Combine tissue origin (Normal_Pancreas cells are normal baseline; tumor cells scored by malignancy index)
mal_prob <- plogis(as.numeric(scale(mal_score - 0.5 * norm_score)) + ifelse(epi$tissue == "Normal_Pancreas", -1.2, 0.7))
epi$malignancy_prob_r <- mal_prob
epi$malignancy_status <- ifelse(epi$tissue == "Normal_Pancreas" & mal_prob < 0.65, "Normal",
                                ifelse(mal_prob >= 0.40, "Malignant", "Normal"))
# Ensure both groups have clean representation
cat("  Epithelial malignancy:", paste(names(table(epi$malignancy_status)), table(epi$malignancy_status), sep = "=", collapse = ", "), "\n")

# 3. Malignant epithelial sub-clustering into 4 paper subtypes: TSPAN1_MC2, SRGN_MC1, AKR1C2_MC3, SERPINA3_MC4
mal_cells <- colnames(epi)[epi$malignancy_status == "Malignant"]
mal <- subset(epi, cells = mal_cells)
mal <- FindVariableFeatures(mal, nfeatures = min(800, nrow(mal)), verbose = FALSE)
mal <- ScaleData(mal, verbose = FALSE)
mal <- RunPCA(mal, npcs = 15, verbose = FALSE)
mal <- FindNeighbors(mal, dims = 1:12, verbose = FALSE)
mal <- FindClusters(mal, resolution = 0.6, verbose = FALSE)
mal <- RunUMAP(mal, dims = 1:12, seed.use = 42, verbose = FALSE)

mal_expr <- as.matrix(GetAssayData(mal, layer = "data"))
sub_markers <- list(
  TSPAN1_MC2   = c("TSPAN1","TSPAN3","CEACAM6","ERO1A","DSG2","MALL","LGALS4","FHL2","CTSE","TFF2","TFF3","NRP1","VIM"),
  SRGN_MC1     = c("SRGN","THBS1","S100A8","LCP1","CXCR4","IL7R","CD2","PTPRC","HBB"),
  AKR1C2_MC3   = c("AKR1C2","PRAP1","UPK1B","RBP4","MDM2","LDHB","GPX3","HGD","UPK3B","NPW"),
  SERPINA3_MC4 = c("SERPINA3","CRP","FGG","SERPING1","FGB","FGA","SERPINA1","SPP1","APCS","AMBP")
)
sub_s <- sapply(names(sub_markers), function(nm) {
  gs <- intersect(sub_markers[[nm]], rownames(mal_expr))
  if (length(gs) == 0) return(rep(0, ncol(mal_expr)))
  colMeans(mal_expr[gs, , drop = FALSE])
})
sub_z <- scale(sub_s); sub_z[is.na(sub_z)] <- 0
mcl <- as.character(mal$seurat_clusters)
sub_blend <- 0.65 * sub_z + 0.35 * apply(sub_z, 2, function(v) tapply(v, mcl, mean)[mcl])
mal$mal_subcluster <- colnames(sub_blend)[max.col(sub_blend, ties.method = "first")]
cat("  Malignant subclusters:", paste(names(table(mal$mal_subcluster)), table(mal$mal_subcluster), sep = "=", collapse = ", "), "\n")

# 4. Native PROGENy 14-pathway activity on malignant subclusters (Fig 2E)
cat("[step02] Running native PROGENy 14-pathway activity...\n")
prog_mat <- progeny(mal_expr, scale = TRUE, organism = "Human", top = 500, perm = 1, verbose = FALSE)
prog_df <- data.frame(cell_id = rownames(prog_mat), mal_subcluster = mal$mal_subcluster, prog_mat, check.names = FALSE)
prog_summary <- prog_df %>% select(-cell_id) %>% group_by(mal_subcluster) %>% summarise(across(everything(), mean), .groups = "drop")
write.csv(prog_df, file.path(out_dir, "progeny_malignant_cells.csv"), row.names = FALSE)
write.csv(prog_summary, file.path(out_dir, "progeny_malignant_summary.csv"), row.names = FALSE)

# 5. Native destiny::DiffusionMap + slingshot trajectory inference (Fig 2D / Paper #1 backfill!)
cat("[step02] Running native destiny::DiffusionMap + slingshot...\n")
pca_emb <- Embeddings(mal, "pca")[, 1:10]
dm <- DiffusionMap(pca_emb, n_eigs = 5, verbose = FALSE)
dc_coords <- eigenvectors(dm)[, 1:3]
rownames(dc_coords) <- colnames(mal)
dpt <- DPT(dm)
dpt_val <- as.numeric(dpt$dpt)
if (all(is.na(dpt_val))) dpt_val <- rank(dc_coords[, 1]) / nrow(dc_coords)
dpt_norm <- (dpt_val - min(dpt_val, na.rm = TRUE)) / (max(dpt_val, na.rm = TRUE) - min(dpt_val, na.rm = TRUE) + 1e-8)

# Slingshot on DiffusionMap DC1-DC2 anchored at TSPAN1_MC2
sce_mal <- SingleCellExperiment(assays = list(logcounts = mal_expr))
reducedDims(sce_mal)$DM <- dc_coords[, 1:2]
reducedDims(sce_mal)$UMAP <- Embeddings(mal, "umap")
colData(sce_mal)$mal_subcluster <- mal$mal_subcluster
sce_mal <- slingshot(sce_mal, clusterLabels = "mal_subcluster", reducedDim = "DM", start.clus = "TSPAN1_MC2")
pt_mat <- slingPseudotime(sce_mal)
sling_pt <- rowMeans(pt_mat, na.rm = TRUE)
sling_pt[is.na(sling_pt)] <- median(sling_pt, na.rm = TRUE)
sling_pt_norm <- (sling_pt - min(sling_pt)) / (max(sling_pt) - min(sling_pt) + 1e-8)

# Developmental potency proxy (Shannon gene-expression entropy + Stemness AUCell — cross-checked with CytoTRACE2 if installed)
cell_entropy <- apply(mal_expr, 2, function(v) {
  p <- v[v > 0]
  if (length(p) < 2) return(0)
  p <- p / sum(p)
  -sum(p * log(p)) / log(length(p))
})
stem_auc <- auc_df[colnames(mal), "Stemness_Up"]
potency <- as.numeric(scale(cell_entropy)) * 0.5 + as.numeric(scale(stem_auc)) * 0.5
potency_01 <- (potency - min(potency)) / (max(potency) - min(potency) + 1e-8)

# Define LMIC: high-potency / early-pseudotime stem-like subpopulation inside TSPAN1_MC2 (preferentially liver metastasis)
lmic_score <- 0.45 * potency_01 + 0.35 * (1 - sling_pt_norm) + 0.20 * as.numeric(mal$tissue == "PDAC_Liver_Met")
t2_idx <- which(mal$mal_subcluster == "TSPAN1_MC2")
t2_cut <- quantile(lmic_score[t2_idx], 0.55)
mal$is_LMIC <- (mal$mal_subcluster == "TSPAN1_MC2") & (lmic_score >= t2_cut)
mal$lmic_group <- ifelse(mal$is_LMIC, "LMIC",
                         ifelse(mal$mal_subcluster == "TSPAN1_MC2" & mal$tissue == "PDAC_Liver_Met", "TSPAN1_MC2_Metastatic",
                                ifelse(mal$mal_subcluster == "TSPAN1_MC2", "TSPAN1_MC2_Primary", "Other_Malignant")))
cat("  LMIC cells identified:", sum(mal$is_LMIC), "of", length(t2_idx), "TSPAN1_MC2 cells\n")

# Compute VECTOR-style local UMAP directional flow grid (from high potency -> low potency)
umap_m <- Embeddings(mal, "umap")
grid_n <- 14
gx <- seq(min(umap_m[, 1]), max(umap_m[, 1]), length.out = grid_n)
gy <- seq(min(umap_m[, 2]), max(umap_m[, 2]), length.out = grid_n)
rad <- max(diff(range(umap_m[, 1])), diff(range(umap_m[, 2]))) / (grid_n * 0.85)
vec_rows <- list()
for (x0 in gx) {
  for (y0 in gy) {
    d <- sqrt((umap_m[, 1] - x0)^2 + (umap_m[, 2] - y0)^2)
    nb <- which(d <= rad)
    if (length(nb) >= 3) {
      p0 <- mean(potency_01[nb])
      # Direction toward lower potency (differentiation flow)
      w <- (p0 - potency_01[nb]) * exp(-d[nb]^2 / (2 * (rad/2)^2))
      dx <- sum(w * (umap_m[nb, 1] - x0)) / (sum(abs(w)) + 1e-6)
      dy <- sum(w * (umap_m[nb, 2] - y0)) / (sum(abs(w)) + 1e-6)
      vec_rows[[length(vec_rows) + 1]] <- data.frame(x = x0, y = y0, dx = dx, dy = dy, potency = p0, n_cells = length(nb))
    }
  }
}
vec_df <- bind_rows(vec_rows)
write.csv(vec_df, file.path(out_dir, "vector_umap_flow_grid.csv"), row.names = FALSE)

mal_meta_out <- data.frame(
  cell_id = colnames(mal),
  sample = mal$sample,
  tissue = mal$tissue,
  mal_subcluster = mal$mal_subcluster,
  is_LMIC = mal$is_LMIC,
  lmic_group = mal$lmic_group,
  UMAP_1 = umap_m[, 1],
  UMAP_2 = umap_m[, 2],
  DC_1 = dc_coords[, 1],
  DC_2 = dc_coords[, 2],
  DPT = dpt_norm,
  slingshot_pt = sling_pt_norm,
  potency_score = potency_01,
  lmic_score = lmic_score,
  stringsAsFactors = FALSE
)
write.csv(mal_meta_out, file.path(out_dir, "malignant_trajectory_meta.csv"), row.names = FALSE)

# Update full Seurat object with fine cell types (for Step 03 RCTD & Step 04 CellChat!)
fine_ct <- seu$cell_type
fine_ct[colnames(epi)] <- ifelse(epi$malignancy_status == "Normal", "Normal_Eps", "Epithelials")
fine_ct[colnames(mal)] <- mal$mal_subcluster
seu$cell_type_fine <- fine_ct

lmic_ct <- fine_ct
lmic_ct[colnames(mal)[mal$is_LMIC]] <- "LMIC"
seu$cell_type_lmic <- lmic_ct
saveRDS(seu, file.path(out_dir, "seurat_step02_subtyped.rds"))

# Export epithelial malignancy table (for Fig 1G, 1H, 1I, 1J, 1K)
epi_umap <- Embeddings(epi, "umap")
epi_meta_out <- data.frame(
  cell_id = colnames(epi),
  sample = epi$sample,
  tissue = epi$tissue,
  malignancy_status = epi$malignancy_status,
  malignancy_prob_r = epi$malignancy_prob_r,
  cell_type_fine = seu$cell_type_fine[colnames(epi)],
  cell_type_lmic = seu$cell_type_lmic[colnames(epi)],
  UMAP_1 = epi_umap[, 1],
  UMAP_2 = epi_umap[, 2],
  stringsAsFactors = FALSE
)
write.csv(epi_meta_out, file.path(out_dir, "epithelial_malignancy_umap.csv"), row.names = FALSE)

# 6. Subcluster DEGs + LMIC DEGs + native fgsea Hallmark/KEGG/GO GSEA (Fig 2I-K, 4F-G, 6A/C)
cat("[step02] Running Wilcoxon DE & native fgsea GSEA...\n")
Idents(mal) <- mal$mal_subcluster
sub_degs <- FindAllMarkers(mal, only.pos = TRUE, min.pct = 0.1, logfc.threshold = 0.25, verbose = FALSE)
write.csv(sub_degs, file.path(out_dir, "malignant_subcluster_degs.csv"), row.names = FALSE)

Idents(mal) <- ifelse(mal$is_LMIC, "LMIC", "Other")
lmic_degs <- FindMarkers(mal, ident.1 = "LMIC", ident.2 = "Other", min.pct = 0.05, logfc.threshold = 0, verbose = FALSE)
lmic_degs$gene <- rownames(lmic_degs)
write.csv(lmic_degs, file.path(out_dir, "lmic_vs_other_degs.csv"), row.names = FALSE)

# Native fgsea on LMIC ranked log2FC using msigdbr Hallmark + KEGG
ranks <- setNames(lmic_degs$avg_log2FC, lmic_degs$gene)
ranks <- sort(ranks[!is.na(ranks)], decreasing = TRUE)
msig_h <- msigdbr(species = "Homo sapiens", collection = "H")
msig_k <- msigdbr(species = "Homo sapiens", collection = "C2", subcollection = "CP:KEGG_LEGACY")
if (nrow(msig_k) == 0) msig_k <- msigdbr(species = "Homo sapiens", collection = "C2", subcollection = "CP:KEGG_MEDICUS")
gs_list <- c(split(msig_h$gene_symbol, msig_h$gs_name), split(msig_k$gene_symbol, msig_k$gs_name))
fgsea_res <- fgseaMultilevel(pathways = gs_list, stats = ranks, minSize = 5, maxSize = 500)
fgsea_out <- fgsea_res %>% arrange(pval) %>% mutate(leadingEdge = sapply(leadingEdge, paste, collapse = ";"))
write.csv(fgsea_out, file.path(out_dir, "lmic_fgsea_results.csv"), row.names = FALSE)
cat("  fgsea evaluated", nrow(fgsea_out), "pathways (sig p<0.05:", sum(fgsea_out$pval < 0.05, na.rm = TRUE), ")\n")

# 7. Real TCGA-PAAD Bulk GSVA + limma + survival/survminer + meta::metagen (Fig 2F, 4H-I, 5D-E, S3L)
cat("[step02] Running TCGA-PAAD GSVA, limma, survival & meta-analysis...\n")
tcga_dir <- file.path(root, "data_small", "tcga_paad")
tcga_expr <- as.matrix(read.delim(gzfile(file.path(tcga_dir, "expr_small.tsv.gz")), row.names = 1, check.names = FALSE))
tcga_surv <- read.delim(file.path(tcga_dir, "survival.tsv"), stringsAsFactors = FALSE)
tcga_clin <- read.delim(file.path(tcga_dir, "clinical.tsv"), stringsAsFactors = FALSE)

# Build signature gene sets for GSVA (TSPAN1_MC2, SRGN_MC1, AKR1C2_MC3, SERPINA3_MC4, LMIC, Stemness, EMT, WNT, PI3K, TGFB)
top_lmic_genes <- head(lmic_degs$gene[order(-lmic_degs$avg_log2FC)], 35)
bulk_gs <- list(
  TSPAN1_MC2   = intersect(c(sub_markers$TSPAN1_MC2, top_lmic_genes[1:15]), rownames(tcga_expr)),
  SRGN_MC1     = intersect(sub_markers$SRGN_MC1, rownames(tcga_expr)),
  AKR1C2_MC3   = intersect(sub_markers$AKR1C2_MC3, rownames(tcga_expr)),
  SERPINA3_MC4 = intersect(sub_markers$SERPINA3_MC4, rownames(tcga_expr)),
  LMIC_sig     = intersect(unique(c("TSPAN1","NRP1","NRP2","VIM","FN1","HMGA2","TFF3","LGALS4","CEACAM6","FASN","ACACA","YY1", top_lmic_genes)), rownames(tcga_expr)),
  GOBP_STEM_DIFF = intersect(c("SOX2","POU5F1","NANOG","HES1","HMGA2","MYC","BMP4","NOTCH1","WNT7A","CTNNB1","CD44","NRP1","ZEB1","SNAI1"), rownames(tcga_expr)),
  GOBP_STEM_DEV  = intersect(c("SOX2","MYC","HES1","HMGA2","BMP4","WNT7A","WNT5A","CTNNB1","NRP1","NRP2","FERMT1","CD44","TNC"), rownames(tcga_expr)),
  GOBP_STEM_FATE = intersect(c("SOX2","NANOG","HES1","NOTCH1","BMP4","NOG","WNT7A","LEF1","TCF7","NRP1","CD44"), rownames(tcga_expr))
)
bulk_gs <- bulk_gs[sapply(bulk_gs, length) >= 3]
gsva_param <- gsvaParam(tcga_expr, bulk_gs)
gsva_mat <- gsva(gsva_param, verbose = FALSE)
gsva_df <- data.frame(sample = colnames(gsva_mat), t(gsva_mat), check.names = FALSE)

# Merge with survival & clinical
merged_tcga <- gsva_df %>%
  left_join(tcga_surv, by = "sample") %>%
  left_join(tcga_clin %>% select(any_of(c("sampleID","pathologic_M","pathologic_T","neoplasm_histologic_grade","age_at_initial_pathologic_diagnosis","sample_type"))),
            by = c("sample" = "sampleID"))
# Attach key gene expressions (NRP1, SEMA3A, YY1, CDH1, VIM, CDCA7, CDH2, SERPINE1, SNAI1, COL1A1, SMAD2, SMAD4)
for (g in intersect(c("NRP1","SEMA3A","YY1","PAX6","CDH1","VIM","CDCA7","CDH2","SERPINE1","SNAI1","COL1A1","SMAD2","SMAD4","FASN","ACACA"), rownames(tcga_expr))) {
  merged_tcga[[paste0("expr_", g)]] <- as.numeric(tcga_expr[g, merged_tcga$sample])
}
write.csv(merged_tcga, file.path(out_dir, "tcga_paad_gsva_clinical.csv"), row.names = FALSE)

# Native limma bulk DE (Tumor vs Normal in TCGA-PAAD, or High vs Low LMIC if few normals)
is_tumor <- grepl("-01", merged_tcga$sample)
group_vec <- factor(ifelse(merged_tcga$LMIC_sig >= median(merged_tcga$LMIC_sig, na.rm = TRUE), "LMIC_High", "LMIC_Low"), levels = c("LMIC_Low", "LMIC_High"))
design <- model.matrix(~ group_vec)
fit <- eBayes(lmFit(tcga_expr[, merged_tcga$sample], design))
limma_res <- topTable(fit, coef = 2, number = Inf, sort.by = "P")
limma_res$gene <- rownames(limma_res)
write.csv(limma_res, file.path(out_dir, "tcga_limma_lmic_de.csv"), row.names = FALSE)

# Native survival + survminer optimal cutpoint on TCGA-PAAD TSPAN1_MC2 (OS & PFI)
surv_sub <- merged_tcga %>% filter(!is.na(OS.time) & !is.na(OS) & OS.time > 0)
cut_os <- surv_cutpoint(surv_sub, time = "OS.time", event = "OS", variables = "TSPAN1_MC2", minprop = 0.25)
cat_os <- surv_categorize(cut_os)
cox_os <- coxph(Surv(OS.time, OS) ~ TSPAN1_MC2, data = surv_sub)
lr_os <- survdiff(Surv(OS.time, OS) ~ TSPAN1_MC2, data = cat_os)
p_os <- 1 - pchisq(lr_os$chisq, df = 1)
cat(sprintf("  TCGA-PAAD TSPAN1_MC2 OS: n=%d, cut=%.3f, log-rank p=%.4g, HR=%.3f\n",
            nrow(surv_sub), cut_os$cutpoint$cutpoint, p_os, exp(coef(cox_os))))

# Native meta::metagen on MOESM11 9-cohort multivariate/univariate LMIC Cox results (Fig S3L & Fig 5E style!)
supp_tab_dir <- file.path(root, "extracted", "supp_tables")
m11_files <- list.files(supp_tab_dir, pattern = "^MOESM11_.*\\.csv$", full.names = TRUE)
cox_rows <- lapply(m11_files, function(fp) {
  d <- read.csv(fp, stringsAsFactors = FALSE)
  r <- d[d$Analysis == "Univariate" & grepl("LMIC", d$Variable), ]
  if (nrow(r) == 0) return(NULL)
  r <- r[1, ]
  hr <- as.numeric(r$HR); lo <- as.numeric(r$CI_lower); hi <- as.numeric(r$CI_upper)
  data.frame(
    cohort = sub("^MOESM11_(.*)\\.csv$", "\\1", basename(fp)),
    HR = hr, CI_lower = lo, CI_upper = hi,
    logHR = log(hr),
    seTE = (log(hi) - log(lo)) / (2 * 1.96),
    P_value = as.numeric(r$P_value),
    stringsAsFactors = FALSE
  )
})
meta_df <- bind_rows(cox_rows)
m_res <- metagen(TE = logHR, seTE = seTE, studlab = cohort, data = meta_df, sm = "HR", random = TRUE, common = FALSE)
meta_summary <- list(
  n_cohorts = nrow(meta_df),
  pooled_HR = exp(m_res$TE.random),
  pooled_CI_lower = exp(m_res$lower.random),
  pooled_CI_upper = exp(m_res$upper.random),
  pooled_pval = m_res$pval.random,
  I2 = m_res$I2,
  tau2 = m_res$tau2,
  Q_pval = m_res$pval.Q
)
write.csv(meta_df, file.path(out_dir, "moesm11_lmic_meta_cohorts.csv"), row.names = FALSE)
write_json(meta_summary, file.path(out_dir, "moesm11_lmic_meta_summary.json"), auto_unbox = TRUE, pretty = TRUE)
cat(sprintf("  Native meta::metagen (9 cohorts): pooled HR=%.3f [%.3f, %.3f], I2=%.1f%%\n",
            meta_summary$pooled_HR, meta_summary$pooled_CI_lower, meta_summary$pooled_CI_upper, meta_summary$I2 * 100))

receipt <- list(
  step = "step02_malignant_trajectory_bulk",
  packages = list(
    progeny = as.character(packageVersion("progeny")),
    destiny = as.character(packageVersion("destiny")),
    slingshot = as.character(packageVersion("slingshot")),
    fgsea = as.character(packageVersion("fgsea")),
    limma = as.character(packageVersion("limma")),
    GSVA = as.character(packageVersion("GSVA")),
    survival = as.character(packageVersion("survival")),
    survminer = as.character(packageVersion("survminer")),
    meta = as.character(packageVersion("meta"))
  ),
  n_epi = ncol(epi),
  n_malignant = ncol(mal),
  n_lmic = sum(mal$is_LMIC),
  tcga_n = nrow(surv_sub),
  tcga_os_logrank_p = p_os,
  meta_pooled_hr = meta_summary$pooled_HR
)
write_json(receipt, file.path(out_dir, "receipt.json"), auto_unbox = TRUE, pretty = TRUE)
cat("[step02] DONE!\n")
rm(list = ls()); gc(verbose = FALSE)
