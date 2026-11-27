# 05_myeloid_subtyping_polarization.R — pmc13788201
# Fig. 3A-O: myeloid re-clustering + 11-subtype annotation, Ro/e, scDist,
# LN+ vs LN- DEG, macrophage M1/M2 + CancerSEA + immune-function scoring,
# macrophage slingshot/CytoTRACE2 trajectory, SPP1+ TAM DEG + Hallmark GSEA.
# Inputs : data_small/step01_scrna_full_qc.rds (celltype == "Myeloid" subset)
#          data_small/gene_sets/paper_gene_sets.json (M1_Signature, M2_Signature)
#          data_small/gene_sets/cancersea_14states.json
#          data_small/gene_sets/immune_functions_13.json
# Outputs: data_small/step05_myeloid_annotated.rds
#          data_small/markers_spp1_tam_top300.tsv
#          data_small/fig03/{fig03_tsne_cells, fig03_dotplot_markers,
#                           fig03_subtype_corr, fig03_myeloid_roe,
#                           fig03_myeloid_scdist, fig03_ln_deg_volcano,
#                           fig03_macro_heatmap_summary, fig03_macro_m1_m2_hypoxia,
#                           fig03_immune_functions, fig03_macro_trajectory,
#                           fig03_spp1_deg_rank, fig03_spp1_gsea_hallmark,
#                           fig03_spp1_gsea_curves, step05_myeloid_donor_summary}.tsv
#          runs/step05_receipt.json

.rwiki_libs <- strsplit(Sys.getenv("RWIKI_R_LIBS", ""), .Platform$path.sep, fixed = TRUE)[[1]]
.rwiki_libs <- .rwiki_libs[nzchar(.rwiki_libs)]
if (length(.rwiki_libs) > 0L) .libPaths(c(.rwiki_libs, .libPaths()))
set.seed(42)

suppressPackageStartupMessages({
  library(Seurat)
  library(Matrix)
  library(dplyr)
  library(data.table)
  library(jsonlite)
  library(harmony)
  library(presto)
  library(UCell)
  library(scDist)
  library(CytoTRACE2)
  library(slingshot)
  library(destiny)
})
summarise <- dplyr::summarise; mutate <- dplyr::mutate; arrange <- dplyr::arrange; select <- dplyr::select; rename <- dplyr::rename; filter <- dplyr::filter; group_by <- dplyr::group_by; count <- dplyr::count; ungroup <- dplyr::ungroup; desc <- dplyr::desc
suppressPackageStartupMessages({
  library(fgsea)
  library(msigdbr)
})

.resolve_paper_root <- function() {
  env_root <- Sys.getenv("PAPER_ROOT", "")
  if (nzchar(env_root)) return(normalizePath(env_root, winslash = "/", mustWork = FALSE))
  fa <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
  if (length(fa) > 0L) return(normalizePath(file.path(dirname(sub("^--file=", "", fa[1])), ".."), winslash = "/", mustWork = FALSE))
  normalizePath(".", winslash = "/", mustWork = FALSE)
}
ROOT <- .resolve_paper_root()
DSM  <- file.path(ROOT, "data_small")
RUNS <- file.path(ROOT, "runs")
FIG  <- file.path(DSM, "fig03")
dir.create(FIG, showWarnings = FALSE, recursive = TRUE)
dir.create(RUNS, showWarnings = FALSE, recursive = TRUE)

TISSUES <- c("ANT", "Tumor(LN-)", "Tumor(LN+)")
MYE_SIG <- list(
  "SPP1+ TAM"    = c("SPP1", "CXCL2", "CCL7", "CCL2", "MMP19", "MARCO"),
  "C1Q+ TAM"     = c("C1QC", "STAB1", "F13A1", "C1QA"),
  "APOC1+ TAM"   = c("APOC1", "APOE", "CYP27A1", "ACP5", "GPNMB"),
  "Cycling Mye"  = c("MKI67", "TOP2A", "CDK1", "TK1"),
  "CD14+ mono"   = c("S100A12", "FCN1", "CD300E", "FGR"),
  "CD16+ mono"   = c("FCGR3A", "CX3CR1", "CCL4", "BHLHE41"),
  "Neut"         = c("CXCR2", "CXCR1", "IL1R2", "FCGR3B"),
  "cDC1"         = c("CLEC9A", "XCR1", "RAB7B", "CLNK"),
  "cDC2"         = c("CD1C", "FCER1A", "CLEC10A", "CD207"),
  "mDC"          = c("CCR7", "CCL19", "CCL22", "LAMP3", "IL7R"),
  "pDC"          = c("LILRA4", "IL3RA", "GZMB", "CLEC4C"))
MACRO_SUBTYPES <- c("SPP1+ TAM", "C1Q+ TAM", "APOC1+ TAM", "Cycling Mye")
CANCERSEA_STATES <- c("Angiogenesis", "Apoptosis", "CellCycle", "Differentiation",
                      "DNADamage", "DNARepair", "EMT", "Hypoxia", "Inflammation",
                      "Invasion", "Metastasis", "Proliferation", "Quiescence", "Stemness")
GSEA4 <- c("HALLMARK_TNFA_SIGNALING_VIA_NFKB", "HALLMARK_HYPOXIA",
           "HALLMARK_EPITHELIAL_MESENCHYMAL_TRANSITION", "HALLMARK_KRAS_SIGNALING_UP")

write_tsv <- function(x, path) data.table::fwrite(as.data.frame(x), file = path, sep = "\t", quote = FALSE)
write_receipt <- function(name, obj) jsonlite::write_json(obj, file.path(RUNS, name), auto_unbox = TRUE, pretty = TRUE, digits = NA)
msg <- function(...) message(sprintf("[%s] %s", format(Sys.time(), "%H:%M:%S"), sprintf(...)))

roe_long <- function(obs_tbl, level_label) {
  obs <- as.matrix(obs_tbl)
  expd <- outer(rowSums(obs), colSums(obs), "*") / sum(obs)
  roe <- obs / expd
  cls <- cut(roe, breaks = c(-Inf, 0, 0.2, 0.8, 1, 1.5, Inf),
             labels = c("-", "+/-", "+", "++", "+++", "++++"), right = FALSE)
  cls[roe == 0] <- "-"
  p_all <- suppressWarnings(chisq.test(obs)$p.value)
  data.frame(group_level = level_label,
             group = rep(rownames(obs), times = ncol(obs)),
             tissue_group = rep(colnames(obs), each = nrow(obs)),
             observed = as.vector(obs), expected = as.vector(expd),
             roe = as.vector(roe), roe_class = as.vector(cls),
             chisq_p_overall = p_all, row.names = NULL)
}

## ================================================================ A. subset + re-cluster
msg("Loading step01 QC object")
scr <- readRDS(file.path(DSM, "step01_scrna_full_qc.rds"))
mye <- subset(scr, subset = celltype == "Myeloid")
mye <- JoinLayers(mye)
stopifnot(ncol(mye) > 0)
msg("Myeloid cells: %d", ncol(mye))

mye <- NormalizeData(mye, normalization.method = "LogNormalize", scale.factor = 1e4, verbose = FALSE)
mye <- FindVariableFeatures(mye, nfeatures = 2000, verbose = FALSE)
mye <- ScaleData(mye, verbose = FALSE)
mye <- RunPCA(mye, npcs = 20, verbose = FALSE)
mye <- harmony::RunHarmony(mye, group.by.vars = "sample_id", dims.use = 1:15,
                           reduction.use = "pca", verbose = FALSE)
mye <- FindNeighbors(mye, reduction = "harmony", dims = 1:15, verbose = FALSE)
mye <- FindClusters(mye, resolution = 1.5, verbose = FALSE)
mye <- RunTSNE(mye, reduction = "harmony", dims = 1:15, seed.use = 42, check_duplicates = FALSE)
mye$mye_cluster <- sprintf("C%02d", as.integer(as.character(mye$seurat_clusters)))

## ================================================================ B. subtype annotation by marker UCell
sig_genes <- lapply(MYE_SIG, intersect, rownames(mye))
sig_genes <- sig_genes[lengths(sig_genes) > 0]
mye <- UCell::AddModuleScore_UCell(mye, features = sig_genes, name = "_UCell",
                                   assay = "RNA", slot = "data")
ss_cols <- paste0(names(sig_genes), "_UCell")
cl_sig <- mye@meta.data %>%
  group_by(mye_cluster) %>%
  summarise(across(all_of(ss_cols), ~ mean(.x, na.rm = TRUE)), .groups = "drop")
mat <- as.matrix(cl_sig[, ss_cols]); rownames(mat) <- cl_sig$mye_cluster
zmat <- scale(mat)
zmat[!is.finite(zmat)] <- 0
best_idx <- max.col(zmat, ties.method = "first")
cluster_subtype <- setNames(names(sig_genes)[best_idx], rownames(mat))
z_best <- zmat[cbind(seq_len(nrow(zmat)), best_idx)]
raw_best <- mat[cbind(seq_len(nrow(mat)), best_idx)]
low_conf <- rownames(mat)[raw_best < 0.05 | (!is.finite(z_best) | z_best < 0)]
cluster_subtype[low_conf] <- "unassigned"
mye$mye_subtype <- unname(cluster_subtype[mye$mye_cluster])
subtype_tab <- table(mye$mye_subtype)
msg("Myeloid subtype counts: %s",
    paste(sprintf("%s=%d", names(subtype_tab), as.integer(subtype_tab)), collapse = "; "))

## ================================================================ C. dotplot table + subtype corr
all_markers <- unique(unlist(sig_genes))
dmat <- LayerData(mye, assay = "RNA", layer = "data")
dot <- do.call(rbind, lapply(sort(unique(mye$mye_subtype)), function(st) {
  cells <- colnames(mye)[mye$mye_subtype == st]
  sub <- dmat[intersect(all_markers, rownames(dmat)), cells, drop = FALSE]
  data.frame(subtype = st, gene = rownames(sub),
             avg_log_expr = rowMeans(sub),
             pct_expr = Matrix::rowMeans(sub > 0),
             row.names = NULL)
}))
dot$scaled_expr <- ave(dot$avg_log_expr, dot$gene, FUN = function(v) as.numeric(scale(v)))
write_tsv(dot, file.path(FIG, "fig03_dotplot_markers.tsv"))

hvg <- VariableFeatures(mye)
pb <- sapply(names(cluster_subtype), function(cl) {
  cells <- colnames(mye)[mye$mye_cluster == cl]
  if (length(cells) == 0) return(rep(NA_real_, length(hvg)))
  Matrix::rowMeans(dmat[hvg, cells, drop = FALSE])
})
colnames(pb) <- names(cluster_subtype)
keep <- apply(pb, 1, function(v) all(is.finite(v)))
corr <- suppressWarnings(cor(pb[keep, ], method = "spearman", use = "pairwise.complete.obs"))
corr_df <- as.data.frame(as.table(corr))
colnames(corr_df) <- c("cluster_a", "cluster_b", "spearman_r")
corr_df$subtype_a <- unname(cluster_subtype[as.character(corr_df$cluster_a)])
corr_df$subtype_b <- unname(cluster_subtype[as.character(corr_df$cluster_b)])
write_tsv(corr_df, file.path(FIG, "fig03_subtype_corr.tsv"))

## ================================================================ D. Ro/e + scDist + LN DEG + donor summary
ts_lv <- factor(mye$tissue_group, levels = TISSUES)
roe_df <- rbind(roe_long(table(mye$mye_subtype, ts_lv), "mye_subtype"),
                roe_long(table(mye$mye_cluster, ts_lv), "mye_cluster"))
write_tsv(roe_df, file.path(FIG, "fig03_myeloid_roe.tsv"))

tum_cells <- colnames(mye)[mye$tissue_group != "ANT"]
sc_meta <- mye@meta.data[tum_cells, ]
sc_counts <- LayerData(mye, assay = "RNA", layer = "data")[, tum_cells, drop = FALSE]
sc_meta$subtype_f <- factor(sc_meta$mye_subtype)
sd_res <- tryCatch(
  scDist::scDist(normalized_counts = sc_counts, meta.data = sc_meta,
                 fixed.effects = "ln_status", random.effects = "sample_id",
                 clusters = "subtype_f", d = 20),
  error = function(e) e)
sd_note <- "random.effects=sample_id"
if (inherits(sd_res, "error")) {
  msg("scDist with random.effects failed (%s); retrying without", conditionMessage(sd_res))
  sd_note <- paste0("fallback_no_random_effects: ", conditionMessage(sd_res))
  sd_res <- tryCatch(
    scDist::scDist(normalized_counts = sc_counts, meta.data = sc_meta,
                   fixed.effects = "ln_status", random.effects = c(),
                   clusters = "subtype_f", d = 20),
    error = function(e) e)
}
if (!inherits(sd_res, "error")) {
  sd_df <- sd_res$results
  sd_df <- data.frame(subtype = rownames(sd_df), sd_df, check.names = FALSE)
  sd_df$note <- sd_note
} else {
  sd_df <- data.frame(note = paste0("scDist_failed: ", conditionMessage(sd_res)))
}
write_tsv(sd_df, file.path(FIG, "fig03_myeloid_scdist.tsv"))

deg <- presto::wilcoxauc(LayerData(mye, assay = "RNA", layer = "data")[, tum_cells, drop = FALSE],
                         as.character(mye$ln_status[tum_cells]))
deg <- deg[deg$group == "LN+", ]
deg$delta_pct <- deg$pct_in - deg$pct_out
deg$significant <- abs(deg$logFC) > 0.5 & deg$padj < 0.05
deg <- deg[order(-deg$auc), ]
write_tsv(deg[, c("feature", "group", "avgExpr", "logFC", "statistic", "auc",
                  "pval", "padj", "pct_in", "pct_out", "delta_pct", "significant")],
          file.path(FIG, "fig03_ln_deg_volcano.tsv"))

donor <- mye@meta.data %>%
  count(patient_id, ln_status, tissue_group, mye_subtype, name = "n_cells") %>%
  group_by(patient_id, tissue_group) %>%
  mutate(frac_of_patient_tissue = n_cells / sum(n_cells)) %>%
  ungroup() %>%
  mutate(note = "descriptive; LN+ stratum has n=1 donor (P02)")
write_tsv(donor, file.path(DSM, "step05_myeloid_donor_summary.tsv"))

## ================================================================ E. macrophage scoring + trajectory
mac_cells <- colnames(mye)[mye$mye_subtype %in% MACRO_SUBTYPES]
mac <- subset(mye, cells = mac_cells)
mac <- JoinLayers(mac)
gs <- jsonlite::read_json(file.path(DSM, "gene_sets", "paper_gene_sets.json"), simplifyVector = TRUE)
csea <- jsonlite::read_json(file.path(DSM, "gene_sets", "cancersea_14states.json"), simplifyVector = TRUE)
csea <- lapply(csea[CANCERSEA_STATES], function(g) intersect(g, rownames(mac)))
imm <- jsonlite::read_json(file.path(DSM, "gene_sets", "immune_functions_13.json"), simplifyVector = TRUE)
imm <- lapply(imm, function(g) intersect(g, rownames(mac)))
m1m2 <- list(M1_Signature = intersect(gs$M1_Signature, rownames(mac)),
             M2_Signature = intersect(gs$M2_Signature, rownames(mac)))
all_sig <- c(m1m2, csea, imm)
all_sig <- all_sig[lengths(all_sig) > 0]
mac <- UCell::AddModuleScore_UCell(mac, features = all_sig, name = "_UCell",
                                   assay = "RNA", slot = "data")

sig_cat <- c(M1_Signature = "M1M2", M2_Signature = "M1M2",
             setNames(rep("CancerSEA", length(csea)), names(csea)),
             setNames(rep("ImmuneFunction", length(imm)), names(imm)))
heat_rows <- do.call(rbind, lapply(names(all_sig), function(sn) {
  col <- paste0(sn, "_UCell")
  do.call(rbind, lapply(MACRO_SUBTYPES, function(sb) {
    v <- mac@meta.data[mac$mye_subtype == sb, col]
    data.frame(subtype = sb, signature = sn, category = sig_cat[[sn]],
               mean = mean(v, na.rm = TRUE), sd = sd(v, na.rm = TRUE),
               row.names = NULL)
  }))
}))

imm_stats <- do.call(rbind, lapply(names(imm), function(sn) {
  col <- paste0(sn, "_UCell")
  v <- mac@meta.data[mac$mye_subtype %in% MACRO_SUBTYPES, col]
  g <- factor(mac$mye_subtype[mac$mye_subtype %in% MACRO_SUBTYPES])
  kw <- tryCatch(kruskal.test(v ~ g)$p.value, error = function(e) NA_real_)
  data.frame(signature = sn, kruskal_p = kw, row.names = NULL)
}))
imm_stats$fdr <- p.adjust(imm_stats$kruskal_p, method = "BH")
heat_rows <- merge(heat_rows, imm_stats[, c("signature", "kruskal_p", "fdr")],
                   by = "signature", all.x = TRUE)
write_tsv(heat_rows, file.path(FIG, "fig03_macro_heatmap_summary.tsv"))

m1m2_df <- data.frame(cell_id = colnames(mac), mye_subtype = mac$mye_subtype,
                      mye_cluster = mac$mye_cluster,
                      tissue_group = mac$tissue_group, ln_status = mac$ln_status,
                      patient_id = mac$patient_id, sample_id = mac$sample_id,
                      M1_UCell = mac$M1_Signature_UCell, M2_UCell = mac$M2_Signature_UCell,
                      Hypoxia_UCell = if ("Hypoxia_UCell" %in% colnames(mac@meta.data)) mac$Hypoxia_UCell else NA_real_,
                      row.names = NULL)
write_tsv(m1m2_df, file.path(FIG, "fig03_macro_m1_m2_hypoxia.tsv"))

imm_long <- do.call(rbind, lapply(names(imm), function(sn) {
  data.frame(cell_id = colnames(mac), mye_subtype = mac$mye_subtype,
             tissue_group = mac$tissue_group, ln_status = mac$ln_status,
             signature = sn, score = mac@meta.data[, paste0(sn, "_UCell")],
             row.names = NULL)
}))
imm_long <- merge(imm_long, imm_stats, by = "signature", all.x = TRUE)
write_tsv(imm_long, file.path(FIG, "fig03_immune_functions.tsv"))

## macrophage trajectory
mac <- FindNeighbors(mac, reduction = "harmony", dims = 1:15, verbose = FALSE)
mac <- RunTSNE(mac, reduction = "harmony", dims = 1:15, seed.use = 42, check_duplicates = FALSE)
mac_counts <- LayerData(mac, assay = "RNA", layer = "counts")
ct_res <- tryCatch(
  CytoTRACE2::cytotrace2(mac_counts, species = "human", is_seurat = FALSE,
                         slot_type = "counts", ncores = 1, seed = 42),
  error = function(e) e)
options(warn = 0, Matrix.warnDeprecatedCoerce = 0)
if (!inherits(ct_res, "error") && is.data.frame(ct_res) && "CytoTRACE2_Score" %in% colnames(ct_res)) {
  cids <- colnames(mac)
  idx <- match(cids, rownames(ct_res))
  if (any(is.na(idx))) idx <- match(make.names(cids), rownames(ct_res))
  mac$CytoTRACE2_Score <- as.numeric(ct_res$CytoTRACE2_Score[idx])
} else if (!inherits(ct_res, "error") && is.list(ct_res) && !is.null(ct_res$CytoTRACE2_Score)) {
  mac$CytoTRACE2_Score <- as.numeric(ct_res$CytoTRACE2_Score[colnames(mac)])
} else {
  mac$CytoTRACE2_Score <- NA_real_
  if (inherits(ct_res, "error")) msg("CytoTRACE2 (macrophages) failed: %s", conditionMessage(ct_res))
}
mac_tsne <- Embeddings(mac, "tsne")
cl_cyto <- mac@meta.data %>%
  group_by(mye_cluster) %>%
  summarise(med = median(CytoTRACE2_Score, na.rm = TRUE), .groups = "drop")
root_cl <- cl_cyto$mye_cluster[which.max(cl_cyto$med)]
if (length(root_cl) == 0 || is.na(root_cl)) {
  root_cl <- NULL
  msg("CytoTRACE2 cluster medians all NA; slingshot will pick its own root")
}
sds <- tryCatch(
  slingshot::slingshot(mac_tsne, clusterLabels = mac$mye_cluster, start.clus = root_cl),
  error = function(e) e)
if (inherits(sds, "error")) {
  msg("slingshot on macrophages failed: %s", conditionMessage(sds))
}
mtraj <- data.frame(cell_id = colnames(mac), mye_cluster = mac$mye_cluster,
                    mye_subtype = mac$mye_subtype, tsne_1 = mac_tsne[, 1], tsne_2 = mac_tsne[, 2],
                    cytotrace2 = mac$CytoTRACE2_Score,
                    root_cluster = if (is.null(root_cl)) NA_character_ else root_cl)
if (!inherits(sds, "error")) {
  pt <- slingPseudotime(sds); lw <- slingCurveWeights(sds)
  mtraj$n_lineages <- ncol(pt)
  for (i in seq_len(ncol(pt))) mtraj[[paste0("pseudotime_", i)]] <- pt[, i]
  w_eff <- ifelse(is.na(pt), 0, lw)
  mtraj$pseudotime_avg <- ifelse(rowSums(w_eff) > 0, rowSums(pt * w_eff, na.rm = TRUE) / rowSums(w_eff), NA_real_)
} else {
  mtraj$n_lineages <- 0L
  mtraj$pseudotime_avg <- NA_real_
}
write_tsv(mtraj, file.path(FIG, "fig03_macro_trajectory.tsv"))

## ================================================================ F. SPP1+ TAM DEG + Hallmark GSEA
mac$spp1_flag <- ifelse(mac$mye_subtype == "SPP1+ TAM", "SPP1+ TAM", "other_malig_macrophage")
spp <- presto::wilcoxauc(LayerData(mac, assay = "RNA", layer = "data"),
                         as.character(mac$spp1_flag))
spp <- spp[spp$group == "SPP1+ TAM", ]
spp$delta_pct <- spp$pct_in - spp$pct_out
spp <- spp[order(-spp$auc), ]
spp$rank <- seq_len(nrow(spp))
write_tsv(spp[, c("feature", "group", "avgExpr", "logFC", "statistic", "auc",
                  "pval", "padj", "pct_in", "pct_out", "delta_pct", "rank")],
          file.path(FIG, "fig03_spp1_deg_rank.tsv"))

hmark <- msigdbr::msigdbr(species = "Homo sapiens", collection = "H")
pw <- split(hmark$gene_symbol, hmark$gs_name)
stats <- spp$logFC * -log10(pmax(spp$pval, .Machine$double.xmin))
names(stats) <- spp$feature
stats <- stats[is.finite(stats)]
stats <- stats[order(-stats)]
fg <- fgsea::fgsea(pathways = pw, stats = stats, minSize = 5, maxSize = 500)
fg <- as.data.frame(fg)
fg$leadingEdge <- vapply(fg$leadingEdge, function(x) paste(x, collapse = ";"), character(1))
fg <- fg[order(fg$padj, -abs(fg$NES)), ]
write_tsv(fg, file.path(FIG, "fig03_spp1_gsea_hallmark.tsv"))

run_es <- function(stats_vec, pathway_genes) {
  hits <- names(stats_vec) %in% pathway_genes
  N <- length(stats_vec); Nh <- sum(hits)
  if (Nh == 0) return(NULL)
  w <- abs(stats_vec[hits]); Nr <- sum(w)
  es <- numeric(N); phit <- numeric(N); pmis <- numeric(N)
  phit[hits] <- w / Nr
  pmis[!hits] <- 1 / (N - Nh)
  es <- cumsum(phit - pmis)
  data.frame(rank_idx = seq_len(N), running_es = es, is_hit = hits,
             gene = names(stats_vec))
}
curves <- do.call(rbind, lapply(GSEA4[GSEA4 %in% names(pw)], function(p) {
  d <- run_es(stats, pw[[p]])
  if (!is.null(d)) d$pathway <- p
  d
}))
if (is.null(curves)) {
  curves <- data.frame(rank_idx = integer(), running_es = numeric(), is_hit = logical(),
                       gene = character(), pathway = character())
}
write_tsv(curves, file.path(FIG, "fig03_spp1_gsea_curves.tsv"))

## ================================================================ G. SPP1+ TAM top-300 vs all other TME cells (full QC)
full <- scr
full <- JoinLayers(full)
full$spp1_tam_flag <- ifelse(colnames(full) %in% colnames(mac)[mac$mye_subtype == "SPP1+ TAM"],
                           "SPP1+ TAM", "other")
mk <- presto::wilcoxauc(LayerData(full, assay = "RNA", layer = "data"),
                        as.character(full$spp1_tam_flag))
mk <- mk[mk$group == "SPP1+ TAM", ]
mk <- mk[order(-mk$auc, -mk$logFC), ]
mk$rank <- seq_len(nrow(mk))
top300 <- head(mk, 300)
top300$contrast <- "SPP1+ TAM vs all_other_QC_cells"
write_tsv(top300[, c("feature", "group", "avgExpr", "logFC", "statistic", "auc",
                     "pval", "padj", "pct_in", "pct_out", "rank", "contrast")],
          file.path(DSM, "markers_spp1_tam_top300.tsv"))

## ================================================================ H. tsne cells + save + receipt
cells_df <- data.frame(cell_id = colnames(mye), mye_cluster = mye$mye_cluster,
                       mye_subtype = mye$mye_subtype,
                       tsne_1 = Embeddings(mye, "tsne")[, 1],
                       tsne_2 = Embeddings(mye, "tsne")[, 2],
                       sample_id = mye$sample_id, patient_id = mye$patient_id,
                       tissue_group = mye$tissue_group, ln_status = mye$ln_status,
                       row.names = NULL)
write_tsv(cells_df, file.path(FIG, "fig03_tsne_cells.tsv"))

mye$mye_cluster <- factor(mye$mye_cluster)
mye$mye_subtype <- factor(mye$mye_subtype)
saveRDS(mye, file.path(DSM, "step05_myeloid_annotated.rds"))

write_receipt("step05_receipt.json", list(
  step = "05_myeloid_subtyping_polarization",
  clustering = list(harmony_dims = "1:15", resolution = 1.5, hvg = 2000,
                    mye_clusters = sort(unique(as.character(mye$mye_cluster)))),
  subtype_counts = as.list(subtype_tab),
  low_confidence_clusters = low_conf,
  roe = "fig03_myeloid_roe.tsv",
  scdist = list(note = sd_note, n_cells_tumor = length(tum_cells),
                fixed = "ln_status", random = "sample_id"),
  ln_deg = list(contrast = "LN+ vs LN- tumor myeloid", n_genes = nrow(deg),
                n_sig = sum(deg$significant, na.rm = TRUE), rule = "|avg_log2FC|>0.5 & BH<0.05"),
  macrophage = list(subtypes = MACRO_SUBTYPES, n_cells = ncol(mac),
                    n_signature_scored = length(all_sig),
                    immune_kw_bh = nrow(imm_stats)),
  trajectory = list(root_cluster = if (is.null(root_cl)) NA_character_ else root_cl,
                    engine = "slingshot on harmony-tSNE",
                    cytotrace2_n = sum(!is.na(mac$CytoTRACE2_Score))),
  gsea = list(ranking = "logFC * -log10(pval)", pathways = length(pw),
              curves = GSEA4[GSEA4 %in% names(pw)]),
  markers_spp1_tam_top300 = nrow(top300),
  outputs = c("data_small/step05_myeloid_annotated.rds", "data_small/markers_spp1_tam_top300.tsv",
              "data_small/step05_myeloid_donor_summary.tsv",
              paste0("data_small/fig03/", c("fig03_tsne_cells.tsv", "fig03_dotplot_markers.tsv",
              "fig03_subtype_corr.tsv", "fig03_myeloid_roe.tsv", "fig03_myeloid_scdist.tsv",
              "fig03_ln_deg_volcano.tsv", "fig03_macro_heatmap_summary.tsv",
              "fig03_macro_m1_m2_hypoxia.tsv", "fig03_immune_functions.tsv",
              "fig03_macro_trajectory.tsv", "fig03_spp1_deg_rank.tsv",
              "fig03_spp1_gsea_hallmark.tsv", "fig03_spp1_gsea_curves.tsv"))),
  session = list(r_version = R.version.string, seurat = as.character(packageVersion("Seurat")))))
msg("Step 05 done.")
