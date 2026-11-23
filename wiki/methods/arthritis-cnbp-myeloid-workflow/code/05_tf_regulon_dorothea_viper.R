#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Step 05: DoRothEA (Confidence A-C) & VIPER TF Regulon Activity,
# MYC Normalized Enrichment Score (NES), TF-Pathway Spearman Correlations, and
# Hypergeometric Overrepresentation Test (MYC targets vs Glucose/Pyruvate Metabolism DEGs).
# Outputs for: Fig 2K/M-N, 3G-H, 5C-D, S8C-D.
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(Seurat)
  library(dorothea)
  library(viper)
  library(dplyr)
  library(jsonlite)
})

set.seed(42)
t0 <- Sys.time()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s2_dir <- file.path(base_dir, "runs", "step02_clustering_annotation")
s4_dir <- file.path(base_dir, "runs", "step04_aucell_gsea_roc")
out_dir <- file.path(base_dir, "runs", "step05_tf_regulon")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

data("dorothea_hs", package = "dorothea")
reg_abc <- dorothea_hs %>% filter(confidence %in% c("A", "B", "C"))
reg_list <- split(reg_abc, reg_abc$tf)
regulon_viper <- lapply(reg_list, function(df) {
  list(tfmode = setNames(df$mor, df$target), likelihood = rep(1, nrow(df)))
})

run_viper_safe <- function(obj, method_use = "scale") {
  expr_mat <- as.matrix(GetAssayData(obj, assay = "RNA", layer = "data"))
  # Remove zero-variance rows before viper scale
  rv <- apply(expr_mat, 1, stats::var)
  expr_mat <- expr_mat[is.finite(rv) & rv > 1e-10, , drop = FALSE]
  suppressWarnings(viper::viper(expr_mat, regulon_viper, method = method_use, minsize = 4,
                                eset.filter = FALSE, cores = 1, verbose = FALSE))
}

# --- 1. PB Myeloid DoRothEA TF Activity (Fig 2K, 2M, 2N) ---
cat("=== [5A] PB Myeloid DoRothEA + VIPER ===\n")
pb_mye <- readRDS(file.path(s2_dir, "pb_myeloid.rds"))
pb_tf <- run_viper_safe(pb_mye, method_use = "scale")

pb_key_tfs <- intersect(c("CSRNP1", "IKZF3", "BCL11B", "TCF7L2", "TBX21", "MYBL1", "PITX2", "MYC", "NFKB1", "RELA", "STAT1", "IRF1", "SPI1", "CEBPB"), rownames(pb_tf))
pb_tf_cell <- cbind(
  data.frame(cell_id = colnames(pb_mye), subtype = pb_mye$subtype, condition = pb_mye$condition, stringsAsFactors = FALSE),
  as.data.frame(t(pb_tf[pb_key_tfs, , drop = FALSE]))
)
write.csv(pb_tf_cell, file.path(out_dir, "pb_myeloid_tf_activity_cells.csv"), row.names = FALSE)

pb_tf_mean <- as.data.frame(t(pb_tf)) %>%
  mutate(subtype = as.character(pb_mye$subtype)) %>%
  group_by(subtype) %>%
  summarise(across(everything(), mean), .groups = "drop")
write.csv(pb_tf_mean[, c("subtype", pb_key_tfs)], file.path(out_dir, "pb_myeloid_tf_mean_by_subtype.csv"), row.names = FALSE)

# PB CNBP+ TF -> Target -> Pathway edges (Fig 2M)
pb_tfs_m <- c("IKZF3", "BCL11B", "TCF7L2", "TBX21", "MYBL1", "PITX2")
pb_edges_m <- reg_abc %>% filter(tf %in% pb_tfs_m) %>% select(tf, target, mor, confidence)
write.csv(pb_edges_m, file.path(out_dir, "pb_cnbp_tf_targets.csv"), row.names = FALSE)

# --- 2. Synovium Myeloid DoRothEA TF Activity + MYC NES (Fig 3G-H, 5C-D, S8C-D) ---
cat("=== [5B] Synovium Myeloid DoRothEA + VIPER MYC NES ===\n")
syno_mye <- readRDS(file.path(s2_dir, "synovium_myeloid.rds"))
syno_tf <- run_viper_safe(syno_mye, method_use = "scale")
syno_nes <- run_viper_safe(syno_mye, method_use = "none")
syno_auc <- read.csv(file.path(s4_dir, "synovium_myeloid_aucell_scores.csv"), stringsAsFactors = FALSE)
rownames(syno_auc) <- syno_auc$cell_id
syno_auc <- syno_auc[colnames(syno_mye), ]

# Top 30 TFs highest in CNBP+ macrophage & positively correlated with T-cell / inflammation pathways (Fig 3G)
cnbp_idx <- which(as.character(syno_mye$subtype) == "CNBP+ macrophage")
tf_cnbp_diff <- rowMeans(syno_tf[, cnbp_idx, drop = FALSE]) - rowMeans(syno_tf[, -cnbp_idx, drop = FALSE])
cor_tcell <- apply(syno_tf, 1, function(x) suppressWarnings(cor(x, syno_auc$T_cell_diff_immune, method = "spearman")))
cor_acute <- apply(syno_tf, 1, function(x) suppressWarnings(cor(x, syno_auc$Acute_inflam_antigen, method = "spearman")))
cor_gluc  <- apply(syno_tf, 1, function(x) suppressWarnings(cor(x, syno_auc$Glucose_metabolism, method = "spearman")))
cor_pyru  <- apply(syno_tf, 1, function(x) suppressWarnings(cor(x, syno_auc$Pyruvate_metabolism, method = "spearman")))
cor_lact  <- apply(syno_tf, 1, function(x) suppressWarnings(cor(x, syno_auc$Lactate_metabolic_process, method = "spearman")))

tf_corr_summary <- data.frame(
  tf = rownames(syno_tf),
  cnbp_diff = tf_cnbp_diff,
  cor_tcell = cor_tcell,
  cor_acute = cor_acute,
  cor_glucose = cor_gluc,
  cor_pyruvate = cor_pyru,
  cor_lactate = cor_lact,
  stringsAsFactors = FALSE
) %>% arrange(desc(cnbp_diff))
write.csv(tf_corr_summary, file.path(out_dir, "synovium_tf_pathway_correlations.csv"), row.names = FALSE)

# Ensure paper highlighted TFs (MYC, KLF16, ZNF513, ATF5, SPIB, CREB1, NFYB, STAT2, BATF2, etc.) are exported per subtype
paper_tfs <- unique(c(
  intersect(c("SP140", "TBX3", "FOXS1", "DMBX1", "SP140L", "PRDM5", "KLF16", "ZNF22", "ZNF91", "STAT2",
              "NKX3-1", "ZNF397", "ZNF431", "ZNF54C", "BATF2", "ZNF124", "ZNF304", "ZNF568", "TCF23",
              "HES6", "INSM1", "SP110", "ATF5", "ZNF513", "MYC", "DEAF1", "ZFP42", "SPIB", "CREB1", "NFYB"), rownames(syno_tf)),
  head(tf_corr_summary$tf, 30)
))[1:min(30, nrow(syno_tf))]

syno_tf_sub <- as.data.frame(t(syno_tf[paper_tfs, , drop = FALSE])) %>%
  mutate(subtype = as.character(syno_mye$subtype)) %>%
  group_by(subtype) %>%
  summarise(across(everything(), mean), .groups = "drop")
write.csv(syno_tf_sub, file.path(out_dir, "synovium_tf_mean_by_subtype.csv"), row.names = FALSE)

# Per-cell MYC & ZNF513 + metabolism AUCell scores (Fig 5D & Fig S8C)
myc_nes_vec <- if ("MYC" %in% rownames(syno_nes)) as.numeric(syno_nes["MYC", ]) else rep(0, ncol(syno_mye))
myc_act_vec <- if ("MYC" %in% rownames(syno_tf)) as.numeric(syno_tf["MYC", ]) else rep(0, ncol(syno_mye))
znf_tf_name <- if ("ZNF513" %in% rownames(syno_tf)) "ZNF513" else tf_corr_summary$tf[tf_corr_summary$tf != "MYC"][1]
znf_act_vec <- as.numeric(syno_tf[znf_tf_name, ])

syno_myc_cell <- data.frame(
  cell_id = colnames(syno_mye),
  subtype = syno_mye$subtype,
  MYC_activity = myc_act_vec,
  MYC_nes = myc_nes_vec,
  ZNF513_tf_name = znf_tf_name,
  ZNF513_activity = znf_act_vec,
  Glucose_metabolism = syno_auc$Glucose_metabolism,
  Pyruvate_metabolism = syno_auc$Pyruvate_metabolism,
  Lactate_metabolic_process = syno_auc$Lactate_metabolic_process,
  stringsAsFactors = FALSE
)
write.csv(syno_myc_cell, file.path(out_dir, "synovium_myc_znf513_metabolism_cells.csv"), row.names = FALSE)

# --- 3. Hypergeometric Overrepresentation Test: MYC targets vs Glucose / Pyruvate Metabolism DEGs (Fig S8D) ---
path_sets <- fromJSON(file.path(s4_dir, "pathway_gene_sets.json"))
syno_deg <- read.csv(file.path(s2_dir, "synovium_myeloid_deg.csv"), stringsAsFactors = FALSE)
cnbp_degs <- unique(syno_deg$gene[syno_deg$cluster == "CNBP+ macrophage" & syno_deg$p_val < 0.05])
myc_targets <- unique(dorothea_hs$target[dorothea_hs$tf == "MYC"])
bkg <- rownames(syno_mye)

hyper_rows <- list()
for (pname in c("Glucose_metabolism", "Pyruvate_metabolism")) {
  p_genes <- intersect(path_sets[[pname]], bkg)
  deg_p <- intersect(cnbp_degs, p_genes)
  inter_g <- intersect(deg_p, myc_targets)
  # One-sided hypergeometric test matching ###synovium myeloid.r line 154
  p_val <- if (length(inter_g) > 0 && length(deg_p) > 0) {
    phyper(length(inter_g) - 1, length(deg_p), length(setdiff(bkg, deg_p)), length(intersect(myc_targets, bkg)), lower.tail = FALSE)
  } else 1.0
  hyper_rows[[pname]] <- data.frame(
    pathway = pname,
    n_myc_targets_in_bkg = length(intersect(myc_targets, bkg)),
    n_deg_in_pathway = length(deg_p),
    n_overlap = length(inter_g),
    p_value = p_val,
    overlap_genes = paste(inter_g, collapse = ","),
    stringsAsFactors = FALSE
  )
}
hyper_df <- bind_rows(hyper_rows)
write.csv(hyper_df, file.path(out_dir, "myc_metabolism_hypergeom.csv"), row.names = FALSE)

# TF -> target -> pathway network edges for Fig 3H & Fig 5C
net_edges <- reg_abc %>%
  filter(tf %in% c("MYC", "KLF16", "ZNF513")) %>%
  filter(target %in% unique(c(path_sets$T_cell_diff_immune, path_sets$Glucose_metabolism,
                              path_sets$Pyruvate_metabolism, path_sets$Lactate_metabolic_process,
                              "RARA", "RELB", "BCL3", "GAPDH", "ENO1", "PKM", "LDHA", "LDHB", "PFKL", "PPP2R1A", "SEC13", "ACYP2")))
write.csv(net_edges, file.path(out_dir, "synovium_tf_network_edges.csv"), row.names = FALSE)

receipt <- list(
  step = "05_tf_regulon_dorothea_viper",
  n_tfs_pb = nrow(pb_tf),
  n_tfs_synovium = nrow(syno_tf),
  myc_kw_p = tryCatch(kruskal.test(MYC_nes ~ subtype, data = syno_myc_cell)$p.value, error = function(e) NA_real_),
  hypergeom = hyper_df,
  elapsed_sec = round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
)
write_json(receipt, file.path(out_dir, "step05_receipt.json"), auto_unbox = TRUE, pretty = TRUE)
cat(sprintf("=== Step 05 complete in %.1fs ===\n", receipt$elapsed_sec))
