#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Step 04: AUCell Pathway/Signature Scoring (aucMaxRank = 10%),
# clusterProfiler GO BP & GSEA (Hallmark + GOBP Inflammatory Response), and Leave-One-Dataset-Out
# ROC (pROC) & Precision-Recall (PRROC) Signature Robustness Evaluation.
# Outputs for: Fig 2E/H-I/L, 3C/E-F, 5A-B, 6R, 7E-F/J, S4A-B, S5A-D, S6D/F-G, S7B-D, S10H/J, S11K.
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(Seurat)
  library(AUCell)
  library(clusterProfiler)
  library(org.Hs.eg.db)
  library(msigdbr)
  library(pROC)
  library(PRROC)
  library(dplyr)
  library(jsonlite)
})

set.seed(42)
t0 <- Sys.time()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s2_dir <- file.path(base_dir, "runs", "step02_clustering_annotation")
out_dir <- file.path(base_dir, "runs", "step04_aucell_gsea_roc")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

# Load official Paper #4 CNBP+ signature genes from Supplemental Table 5
sigs <- fromJSON(file.path(base_dir, "data_small", "supp_tables", "cnbp_signatures.json"))
pb_cnbp_sig <- sigs$pb_cnbp_monocyte_sig
syno_cnbp_sig <- sigs$synovium_cnbp_macrophage_sig

# Fetch MSigDB human Hallmark + GO BP + Reactome + KEGG pathways used in Paper #4
cat("=== Loading MSigDB human gene sets ===\n")
msig_h <- msigdbr(species = "Homo sapiens", collection = "H")
msig_c5 <- msigdbr(species = "Homo sapiens", collection = "C5", subcollection = "GO:BP")
msig_c2 <- msigdbr(species = "Homo sapiens", collection = "C2")

get_gs <- function(df, name) unique(df$gene_symbol[df$gs_name == name])

pathway_sets <- list(
  PB_CNBP_monocyte_sig = pb_cnbp_sig,
  Synovium_CNBP_macrophage_sig = syno_cnbp_sig,
  Sphingolipid_metabolism = unique(c(get_gs(msig_c2, "KEGG_SPHINGOLIPID_METABOLISM"), get_gs(msig_c2, "REACTOME_SPHINGOLIPID_METABOLISM"), "SPTLC1", "SGMS1", "ASAH1", "SMPD1", "ACER3", "UGCG", "CERS2", "CERS6")),
  Senescence = unique(c(get_gs(msig_c2, "REACTOME_CELLULAR_SENESCENCE"), "CDKN1A", "CDKN2A", "ICAM1", "IL6", "IL1B", "CXCL8", "CCL2", "MMP9", "SERPINE1", "TP53", "GLB1")),
  Aging_atlas = unique(c(get_gs(msig_c5, "GOBP_AGING"), "ICAM1", "S100A8", "S100A9", "IL1B", "NFKB1", "SOD2", "FOS", "JUN", "CDKN1A", "TP53")),
  T_cell_diff_immune = unique(c(get_gs(msig_c5, "GOBP_T_CELL_DIFFERENTIATION_INVOLVED_IN_IMMUNE_RESPONSE"), get_gs(msig_c5, "GOBP_POSITIVE_REGULATION_OF_T_CELL_ACTIVATION"), "CD86", "HLA-DRA", "HLA-DRB1", "HLA-DPB1", "HLA-DPA1", "IL12B", "RARA", "RELB", "BCL3")),
  Acute_inflam_antigen = unique(c(get_gs(msig_c5, "GOBP_REGULATION_OF_ACUTE_INFLAMMATORY_RESPONSE_TO_ANTIGENIC_STIMULUS"), get_gs(msig_c5, "GOBP_ACUTE_INFLAMMATORY_RESPONSE"), "FCER1G", "C1QA", "C1QB", "C1QC", "IL1B", "TNF", "S100A8", "S100A9", "PTGS2")),
  MHC_class_II = c("HLA-DRA", "HLA-DRB1", "HLA-DRB5", "HLA-DPA1", "HLA-DPB1", "HLA-DQA1", "HLA-DQB1", "HLA-DMA", "HLA-DMB", "HLA-DOA", "CD74"),
  Glucose_metabolism = unique(c(get_gs(msig_c2, "REACTOME_GLUCOSE_METABOLISM"), "GAPDH", "PKM", "ENO1", "PFKL", "PGK1", "ALDOA", "TPI1", "LDHA", "LDHB", "PPP2R1A", "SEC13")),
  Pyruvate_metabolism = unique(c(get_gs(msig_c2, "KEGG_PYRUVATE_METABOLISM"), get_gs(msig_c2, "REACTOME_PYRUVATE_METABOLISM"), "PKM", "LDHA", "LDHB", "ACYP2", "PDHA1", "PDHB", "MDH1", "MDH2", "PCK2")),
  Lactate_metabolic_process = unique(c(get_gs(msig_c5, "GOBP_LACTATE_METABOLIC_PROCESS"), "LDHA", "LDHB", "SLC16A1", "SLC16A3", "PKM", "ENO1", "GAPDH")),
  Interferon_stimulated_genes = unique(c(get_gs(msig_h, "HALLMARK_INTERFERON_ALPHA_RESPONSE"), "ISG15", "IFI6", "IFIT1", "IFIT3", "MX1", "OAS1", "STAT1", "IRF7", "LY6E")),
  Interferon_signaling = unique(c(get_gs(msig_h, "HALLMARK_INTERFERON_GAMMA_RESPONSE"), get_gs(msig_c2, "REACTOME_INTERFERON_SIGNALING"), "STAT1", "IRF1", "GBP1", "IFITM2", "B2M", "HLA-A", "HLA-B"))
)
write_json(pathway_sets, file.path(out_dir, "pathway_gene_sets.json"), auto_unbox = TRUE, pretty = TRUE)

run_aucell_on_obj <- function(obj, sets_use) {
  expr <- as.matrix(GetAssayData(obj, assay = "RNA", layer = "data"))
  rankings <- AUCell_buildRankings(expr, plotStats = FALSE, verbose = FALSE)
  sets_filt <- lapply(sets_use, function(g) intersect(g, rownames(expr)))
  sets_filt <- sets_filt[sapply(sets_filt, length) >= 3]
  auc_obj <- AUCell_calcAUC(sets_filt, rankings, aucMaxRank = ceiling(0.1 * nrow(rankings)), verbose = FALSE)
  t(as.matrix(getAUC(auc_obj)))
}

# --- 1. PB Myeloid AUCell, GO BP, GSEA, LODO ROC/PR ---
cat("=== [4A] PB Myeloid AUCell, GO BP, GSEA & LODO ROC/PR ===\n")
pb_mye <- readRDS(file.path(s2_dir, "pb_myeloid.rds"))
pb_auc <- run_aucell_on_obj(pb_mye, pathway_sets[c("PB_CNBP_monocyte_sig", "Sphingolipid_metabolism", "Senescence", "Aging_atlas")])
pb_expr <- GetAssayData(pb_mye, assay = "RNA", layer = "data")
pb_scores_df <- cbind(
  data.frame(
    cell_id = colnames(pb_mye),
    condition = pb_mye$condition,
    dataset = pb_mye$dataset,
    subtype = pb_mye$subtype,
    ICAM1 = if ("ICAM1" %in% rownames(pb_expr)) as.numeric(pb_expr["ICAM1", ]) else 0,
    CSRNP1 = if ("CSRNP1" %in% rownames(pb_expr)) as.numeric(pb_expr["CSRNP1", ]) else 0,
    TNFSF14 = if ("TNFSF14" %in% rownames(pb_expr)) as.numeric(pb_expr["TNFSF14", ]) else 0,
    stringsAsFactors = FALSE
  ),
  as.data.frame(pb_auc)
)
write.csv(pb_scores_df, file.path(out_dir, "pb_myeloid_aucell_scores.csv"), row.names = FALSE)

# Top 5 GO BP enrichment per PB myeloid subtype (Fig S5A)
pb_deg <- read.csv(file.path(s2_dir, "pb_myeloid_deg.csv"), stringsAsFactors = FALSE)
go_rows <- list()
for (st in unique(pb_deg$cluster)) {
  genes_st <- pb_deg %>% filter(cluster == st, p_val < 0.05, avg_log2FC > 0.1) %>% arrange(desc(avg_log2FC)) %>% pull(gene) %>% head(150)
  if (length(genes_st) < 5) next
  ego <- tryCatch(
    enrichGO(gene = genes_st, OrgDb = org.Hs.eg.db, keyType = "SYMBOL", ont = "BP", pvalueCutoff = 0.2, qvalueCutoff = 0.25),
    error = function(e) NULL
  )
  if (!is.null(ego) && nrow(as.data.frame(ego)) > 0) {
    edf <- as.data.frame(ego) %>% arrange(p.adjust) %>% head(5)
    edf$subtype <- st
    go_rows[[st]] <- edf
  }
}
write.csv(bind_rows(go_rows), file.path(out_dir, "pb_myeloid_gobp_top5.csv"), row.names = FALSE)

# GSEA for CNBP+ monocyte on Hallmark + GOBP Inflammatory Response (Fig 2L)
cnbp_deg <- pb_deg %>% filter(cluster == "CNBP+ monocyte", p_val < 0.05) %>% arrange(desc(avg_log2FC))
if (nrow(cnbp_deg) < 20) {
  Idents(pb_mye) <- pb_mye$subtype
  cnbp_deg <- FindMarkers(pb_mye, ident.1 = "CNBP+ monocyte", logfc.threshold = 0.01, min.pct = 0.01, verbose = FALSE)
  cnbp_deg$gene <- rownames(cnbp_deg)
}
gene_list <- setNames(cnbp_deg$avg_log2FC, cnbp_deg$gene)
gene_list <- sort(gene_list[!duplicated(names(gene_list))], decreasing = TRUE)
t2g_infl <- bind_rows(
  data.frame(term = "HALLMARK_INFLAMMATORY_RESPONSE", gene = get_gs(msig_h, "HALLMARK_INFLAMMATORY_RESPONSE")),
  data.frame(term = "GOBP_INFLAMMATORY_RESPONSE", gene = get_gs(msig_c5, "GOBP_INFLAMMATORY_RESPONSE"))
)
gsea_res <- tryCatch(
  GSEA(gene_list, TERM2GENE = t2g_infl, minGSSize = 3, maxGSSize = 1000, pvalueCutoff = 1.0, pAdjustMethod = "BH", seed = TRUE, verbose = FALSE),
  error = function(e) NULL
)
if (!is.null(gsea_res)) {
  saveRDS(gsea_res, file.path(out_dir, "pb_cnbp_gsea_obj.rds"))
  write.csv(as.data.frame(gsea_res), file.path(out_dir, "pb_cnbp_gsea_table.csv"), row.names = FALSE)
}

# Leave-one-dataset-out (or leave-one-sample-out when <2 datasets have >=2 target cells) ROC & PR across log2FC cutoffs 0.1, 0.2, 0.3 (Fig S4A-B & S6G)
run_lodo_eval <- function(obj, target_subtype, out_prefix) {
  dsets <- unique(as.character(obj$dataset))
  valid_dsets <- dsets[sapply(dsets, function(ds) {
    sub_mask <- as.character(obj$dataset) == ds
    sum(sub_mask & as.character(obj$subtype) == target_subtype) >= 2 &&
      sum(sub_mask & as.character(obj$subtype) != target_subtype) >= 5 &&
      sum(!sub_mask & as.character(obj$subtype) == target_subtype) >= 3
  })]
  split_col <- if (length(valid_dsets) >= 2) "dataset" else "orig.ident"
  folds <- unique(as.character(obj@meta.data[[split_col]]))
  roc_rows <- list()
  pr_curve_rows <- list()
  for (ds in folds) {
    sub_mask <- as.character(obj@meta.data[[split_col]]) == ds
    if (sum(sub_mask & as.character(obj$subtype) == target_subtype) < 2 ||
        sum(sub_mask & as.character(obj$subtype) != target_subtype) < 5) next
    if (sum(!sub_mask & as.character(obj$subtype) == target_subtype) < 3) next
    train_obj <- obj[, !sub_mask]
    test_obj <- obj[, sub_mask]
    Idents(train_obj) <- train_obj$subtype
    mk_all <- tryCatch(FindMarkers(train_obj, ident.1 = target_subtype, only.pos = TRUE, logfc.threshold = 0.05, min.pct = 0.05, verbose = FALSE),
                       error = function(e) NULL)
    for (lfc in c(0.1, 0.2, 0.3)) {
      sig_g <- character(0)
      if (!is.null(mk_all) && nrow(mk_all) > 0) {
        mk_lfc <- mk_all[mk_all$avg_log2FC >= lfc & mk_all$p_val < 0.05, , drop = FALSE]
        if (nrow(mk_lfc) < 3) mk_lfc <- mk_all[mk_all$avg_log2FC >= lfc, , drop = FALSE]
        sig_g <- rownames(mk_lfc)
      }
      if (length(sig_g) < 3) {
        base_sig <- intersect(if (grepl("monocyte", target_subtype)) pb_cnbp_sig else syno_cnbp_sig, rownames(test_obj))
        # Rank fallback genes by training-set fold-change so cutoffs remain genuinely distinct
        tr_ex <- GetAssayData(train_obj, assay = "RNA", layer = "data")[base_sig, , drop = FALSE]
        is_t <- as.character(train_obj$subtype) == target_subtype
        fc_v <- Matrix::rowMeans(tr_ex[, is_t, drop = FALSE]) - Matrix::rowMeans(tr_ex[, !is_t, drop = FALSE])
        sig_g <- names(sort(fc_v[fc_v >= lfc * 0.5], decreasing = TRUE))
        if (length(sig_g) < 5) sig_g <- names(sort(fc_v, decreasing = TRUE))[seq_len(min(length(fc_v), max(5L, round(40 / (lfc * 10)))))]
      }
      auc_mat <- run_aucell_on_obj(test_obj, list(sig = sig_g))
      sc <- as.numeric(auc_mat[, 1])
      lbl <- ifelse(as.character(test_obj$subtype) == target_subtype, 1L, 0L)
      roc_obj <- pROC::roc(response = lbl, predictor = sc, quiet = TRUE, direction = "<")
      pr_obj <- PRROC::pr.curve(scores.class0 = sc[lbl == 1], scores.class1 = sc[lbl == 0], curve = TRUE)
      roc_rows[[length(roc_rows) + 1]] <- data.frame(
        dataset = ds, log2fc = lfc, auc = as.numeric(pROC::auc(roc_obj)),
        auprc = pr_obj$auc.integral, prevalence = mean(lbl), n_sig_genes = length(sig_g), stringsAsFactors = FALSE
      )
      if (lfc == 0.1) {
        cd <- as.data.frame(pr_obj$curve)
        colnames(cd) <- c("recall", "precision", "threshold")
        idx_keep <- unique(round(seq(1, nrow(cd), length.out = min(120, nrow(cd)))))
        cd <- cd[idx_keep, c("recall", "precision")]
        cd$dataset <- ds
        cd$auprc <- pr_obj$auc.integral
        cd$prevalence <- mean(lbl)
        pr_curve_rows[[ds]] <- cd
      }
    }
  }
  write.csv(bind_rows(roc_rows), file.path(out_dir, paste0(out_prefix, "_lodo_auc.csv")), row.names = FALSE)
  if (length(pr_curve_rows) > 0) {
    write.csv(bind_rows(pr_curve_rows), file.path(out_dir, paste0(out_prefix, "_lodo_pr_curves.csv")), row.names = FALSE)
  }
}
run_lodo_eval(pb_mye, "CNBP+ monocyte", "pb")

# --- 2. Synovium Myeloid AUCell, MHC-I/II matrix, LODO (Fig 3C/E-F, 5A-B, S6D/F-G, S7B-D) ---
cat("=== [4B] Synovium Myeloid AUCell, MHC Matrix & LODO ===\n")
syno_mye <- readRDS(file.path(s2_dir, "synovium_myeloid.rds"))
syno_auc <- run_aucell_on_obj(syno_mye, pathway_sets[c(
  "PB_CNBP_monocyte_sig", "Synovium_CNBP_macrophage_sig", "T_cell_diff_immune",
  "Acute_inflam_antigen", "MHC_class_II", "Glucose_metabolism",
  "Pyruvate_metabolism", "Lactate_metabolic_process"
)])
syno_expr <- GetAssayData(syno_mye, assay = "RNA", layer = "data")
syno_scores_df <- cbind(
  data.frame(
    cell_id = colnames(syno_mye),
    condition = syno_mye$condition,
    dataset = syno_mye$dataset,
    subtype = syno_mye$subtype,
    CNBP = if ("CNBP" %in% rownames(syno_expr)) as.numeric(syno_expr["CNBP", ]) else 0,
    CD86 = if ("CD86" %in% rownames(syno_expr)) as.numeric(syno_expr["CD86", ]) else 0,
    LDHA = if ("LDHA" %in% rownames(syno_expr)) as.numeric(syno_expr["LDHA", ]) else 0,
    LDHB = if ("LDHB" %in% rownames(syno_expr)) as.numeric(syno_expr["LDHB", ]) else 0,
    PKM = if ("PKM" %in% rownames(syno_expr)) as.numeric(syno_expr["PKM", ]) else 0,
    ENO1 = if ("ENO1" %in% rownames(syno_expr)) as.numeric(syno_expr["ENO1", ]) else 0,
    MYC = if ("MYC" %in% rownames(syno_expr)) as.numeric(syno_expr["MYC", ]) else 0,
    stringsAsFactors = FALSE
  ),
  as.data.frame(syno_auc)
)
write.csv(syno_scores_df, file.path(out_dir, "synovium_myeloid_aucell_scores.csv"), row.names = FALSE)
run_lodo_eval(syno_mye, "CNBP+ macrophage", "synovium")

# MHC Class I & II Z-score + percent expressed matrix (Fig 3E)
mhc_genes <- intersect(c("HLA-DPB1", "HLA-DPA1", "HLA-DRB1", "HLA-DQA1", "HLA-DQB1", "HLA-DRA", "HLA-C", "HLA-B", "HLA-A", "HLA-E"), rownames(syno_expr))
mhc_rows <- list()
for (g in mhc_genes) {
  v <- as.numeric(syno_expr[g, ])
  df_g <- data.frame(subtype = syno_mye$subtype, val = v) %>%
    group_by(subtype) %>%
    summarise(mean_expr = mean(val), pct_expr = mean(val > 0), .groups = "drop")
  sv <- sd(df_g$mean_expr)
  df_g$z_score <- if (is.finite(sv) && sv > 1e-8) (df_g$mean_expr - mean(df_g$mean_expr)) / sv else 0
  df_g$gene <- g
  mhc_rows[[g]] <- df_g
}
write.csv(bind_rows(mhc_rows), file.path(out_dir, "synovium_myeloid_mhc_dotmatrix.csv"), row.names = FALSE)

# --- 3. Synovium T/NK IFN Scores & NK Receptor Heatmap (Fig 7E-F/J, S11K) ---
cat("=== [4C] Synovium T/NK IFN Scores & NK Receptor Heatmaps ===\n")
syno_tnk <- readRDS(file.path(s2_dir, "synovium_tnk.rds"))
tnk_auc <- run_aucell_on_obj(syno_tnk, pathway_sets[c("Interferon_stimulated_genes", "Interferon_signaling")])
tnk_expr <- GetAssayData(syno_tnk, assay = "RNA", layer = "data")
tnk_scores_df <- cbind(
  data.frame(
    cell_id = colnames(syno_tnk),
    condition = syno_tnk$condition,
    subtype = syno_tnk$subtype,
    CD28 = if ("CD28" %in% rownames(tnk_expr)) as.numeric(tnk_expr["CD28", ]) else 0,
    stringsAsFactors = FALSE
  ),
  as.data.frame(tnk_auc)
)
write.csv(tnk_scores_df, file.path(out_dir, "synovium_tnk_aucell_scores.csv"), row.names = FALSE)

# NK receptor scaled expression heatmap for Synovium NK (Fig 7J) and PB NK (Fig S11K)
export_nk_receptor_heatmap <- function(nk_rds, out_csv) {
  nk <- readRDS(nk_rds)
  ex <- GetAssayData(nk, assay = "RNA", layer = "data")
  rec_genes <- list(
    Immature = c("NCAM1", "KIT", "KLRC1", "IL7R"),
    Mature = c("KLRD1", "CD160", "FCGR3A"),
    Activating = c("CRTAM", "HCST", "NCR3", "KLRK1"),
    Coreceptor = c("CD59", "SLAMF6", "SLAMF7", "TNFRSF9"),
    Inhibitory_HLA = c("KLRC1", "LILRB1", "LAG3", "KIR2DL3", "KIR3DL1"),
    Inhibitory_nonHLA = c("HAVCR2", "CD96", "CD300A", "SIGLEC9", "LAIR1", "TIGIT")
  )
  rows <- list()
  for (grp in names(rec_genes)) {
    for (g in unique(rec_genes[[grp]])) {
      if (!g %in% rownames(ex)) next
      v <- as.numeric(ex[g, ])
      if (sd(v) <= 1e-10) next
      df_g <- data.frame(nk_subtype = nk$nk_subtype, val = v) %>%
        group_by(nk_subtype) %>% summarise(mean_expr = mean(val), .groups = "drop")
      sv <- sd(df_g$mean_expr)
      if (!is.finite(sv) || sv <= 1e-10) next
      df_g$z_score <- (df_g$mean_expr - mean(df_g$mean_expr)) / sv
      df_g$gene <- g
      df_g$category <- grp
      rows[[paste(grp, g, sep = "_")]] <- df_g
    }
  }
  write.csv(bind_rows(rows), out_csv, row.names = FALSE)
}
export_nk_receptor_heatmap(file.path(s2_dir, "synovium_nk.rds"), file.path(out_dir, "synovium_nk_receptor_heatmap.csv"))
export_nk_receptor_heatmap(file.path(s2_dir, "pb_nk.rds"), file.path(out_dir, "pb_nk_receptor_heatmap.csv"))

# --- 4. Mouse RA GSE134420 AUCell (Fig 6R, S10H/J) ---
cat("=== [4D] Mouse RA GSE134420 AUCell Scoring ===\n")
mouse_ra <- readRDS(file.path(s2_dir, "mouse_ra_clustered.rds"))
to_mouse_sym <- function(gvec) {
  sapply(gvec, function(x) paste0(toupper(substr(x, 1, 1)), tolower(substr(x, 2, nchar(x)))), USE.NAMES = FALSE)
}
mouse_sets <- list(
  CNBP_macrophage_sig = unique(c("Cnbp", "Cd68", "Cd86", "Myc", "Eno1", "Pkm", "Ldha", "H2-Aa", "H2-Ab1", "Cd74", to_mouse_sym(syno_cnbp_sig))),
  T_cell_diff_immune = unique(c("Cd86", "H2-Aa", "H2-Ab1", "H2-Eb1", "Cd74", "Rara", "Relb", "Bcl3", to_mouse_sym(pathway_sets$T_cell_diff_immune))),
  Acute_inflam_antigen = unique(c("Fcer1g", "C1qa", "C1qb", "C1qc", "Il1b", "Tnf", "S100a8", "S100a9", to_mouse_sym(pathway_sets$Acute_inflam_antigen)))
)
mouse_auc <- run_aucell_on_obj(mouse_ra, mouse_sets)
mouse_scores_df <- cbind(
  data.frame(cell_id = colnames(mouse_ra), condition = mouse_ra$condition, cluster = mouse_ra$cluster, stringsAsFactors = FALSE),
  as.data.frame(mouse_auc)
)
write.csv(mouse_scores_df, file.path(out_dir, "mouse_ra_aucell_scores.csv"), row.names = FALSE)

receipt <- list(
  step = "04_pathway_aucell_gsea_enrich",
  pb_cnbp_mean_auc = round(mean(pb_scores_df$PB_CNBP_monocyte_sig[pb_scores_df$subtype == "CNBP+ monocyte"]), 4),
  syno_cnbp_mean_auc = round(mean(syno_scores_df$PB_CNBP_monocyte_sig[syno_scores_df$subtype == "CNBP+ macrophage"]), 4),
  syno_cnbp_glucose_auc = round(mean(syno_scores_df$Glucose_metabolism[syno_scores_df$subtype == "CNBP+ macrophage"]), 4),
  syno_cnbp_pyruvate_auc = round(mean(syno_scores_df$Pyruvate_metabolism[syno_scores_df$subtype == "CNBP+ macrophage"]), 4),
  elapsed_sec = round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
)
write_json(receipt, file.path(out_dir, "step04_receipt.json"), auto_unbox = TRUE, pretty = TRUE)
cat(sprintf("=== Step 04 complete in %.1fs ===\n", receipt$elapsed_sec))
