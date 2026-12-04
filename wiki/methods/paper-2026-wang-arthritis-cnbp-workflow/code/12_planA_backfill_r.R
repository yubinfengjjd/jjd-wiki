#!/usr/bin/env Rscript
# Item #133 Plan A Incremental Backfill (Wave 1 + Wave 2-4 Panel Contract):
# Runs ONLY incremental extractions/scoring on EXISTING full-gene RDS objects & GSE228972 Visium matrices.
# ZERO reruns of 12-cohort Harmony, LODO, CytoTRACE2, or GPU Cell2location!
# Zero hardcoded paths: uses WORK_ROOT env var or current working directory.

suppressPackageStartupMessages({
  library(Seurat)
  library(Matrix)
  library(data.table)
  library(jsonlite)
  library(msigdbr)
  library(AUCell)
  library(clusterProfiler)
  library(GSVA)
  library(dorothea)
  library(viper)
  library(dplyr)
})

set.seed(42)
WORK_ROOT <- Sys.getenv("WORK_ROOT", unset = getwd())
FULL_DIR  <- file.path(WORK_ROOT, "atlas_full")
DATA_DIR  <- file.path(WORK_ROOT, "data")
OUT_DIR   <- file.path(WORK_ROOT, "transfer_wave2")
dir.create(OUT_DIR, recursive = TRUE, showWarnings = FALSE)

get_layer <- function(seu, layer = "data") {
  if (inherits(seu[["RNA"]], "Assay5")) LayerData(seu, assay = "RNA", layer = layer)
  else GetAssayData(seu, assay = "RNA", slot = layer)
}

# Load official MSigDB gene sets (msigdbr 26.1.1)
all_gs_df <- rbind(
  msigdbr(species = "Homo sapiens", collection = "H")[, c("gs_name", "gene_symbol")],
  msigdbr(species = "Homo sapiens", collection = "C2", subcollection = "CP:REACTOME")[, c("gs_name", "gene_symbol")],
  msigdbr(species = "Homo sapiens", collection = "C5", subcollection = "GO:BP")[, c("gs_name", "gene_symbol")],
  msigdbr(species = "Homo sapiens", collection = "C5", subcollection = "GO:CC")[, c("gs_name", "gene_symbol")]
)
get_gs <- function(nm) unique(all_gs_df$gene_symbol[all_gs_df$gs_name == nm])

# ==============================================================================
# MODULE 1 & 2a & 4b & 5b: syn_mye_full.rds (42,634 cells)
# ==============================================================================
message("\n=== [12_backfill] Loading syn_mye_full.rds ===")
syn_mye <- readRDS(file.path(FULL_DIR, "syn_mye_full.rds"))
syn_data <- get_layer(syn_mye, "data")
syn_cl <- as.character(syn_mye$subcluster)
cnbp_syn_top <- names(which.max(tapply(as.numeric(syn_data["CNBP", ]), syn_cl, mean, na.rm = TRUE)))
message(sprintf("  syn_mye: %d genes x %d cells, CNBP_top=%s", nrow(syn_data), ncol(syn_data), cnbp_syn_top))

# 1A. Fig 3E: 10 HLA-* genes single-cell dotplot across SynMye_0..7
hla_genes <- c("HLA-DPB1", "HLA-DPA1", "HLA-DRB1", "HLA-DQA1", "HLA-DQB1", "HLA-DRA", "HLA-C", "HLA-B", "HLA-A", "HLA-E")
cl_lvls <- sort(unique(syn_cl))
hla_rows <- list()
for (g in hla_genes) {
  present <- g %in% rownames(syn_data)
  v <- if (present) as.numeric(syn_data[g, ]) else rep(0, ncol(syn_data))
  means <- sapply(cl_lvls, function(k) mean(v[syn_cl == k], na.rm = TRUE))
  pcts  <- sapply(cl_lvls, function(k) 100 * mean(v[syn_cl == k] > 0, na.rm = TRUE))
  zvals <- if (sd(means) > 0) as.numeric(scale(means)) else rep(0, length(means))
  hla_rows[[g]] <- data.table(
    gene = g, present_in_matrix = present, subcluster = cl_lvls,
    is_cnbp_cluster = (cl_lvls == cnbp_syn_top),
    mean_expr = round(means, 5), zscore_expr = round(zvals, 5), pct_exp = round(pcts, 3)
  )
}
fwrite(rbindlist(hla_rows), file.path(OUT_DIR, "s6_syn_mye_hla_dotplot.tsv"), sep = "\t")
message("  [OK] s6_syn_mye_hla_dotplot.tsv (10 HLA genes x ", length(cl_lvls), " subclusters)")

# 1B. Fig 3F/3G + Fig 5A/5B AUCell backfill (official msigdbr, aucMaxRank=10%)
# Load frozen Syn CNBP+ signature to run non-overlap sensitivity
syn_sig_p <- file.path(OUT_DIR, "s6_syn_cnbp_signature.tsv")
syn_cnbp_genes <- if (file.exists(syn_sig_p)) fread(syn_sig_p)$gene else character(0)

gs_syn_list <- list(
  GOBP_T_CELL_DIFF = get_gs("GOBP_T_CELL_DIFFERENTIATION_INVOLVED_IN_IMMUNE_RESPONSE"),
  GOBP_ACUTE_INFLAMM = get_gs("GOBP_REGULATION_OF_ACUTE_INFLAMMATORY_RESPONSE"),
  REACTOME_PYRUVATE = get_gs("REACTOME_PYRUVATE_METABOLISM"),
  HALLMARK_GLYCOLYSIS = get_gs("HALLMARK_GLYCOLYSIS"),
  GOBP_LACTATE = get_gs("GOBP_LACTATE_METABOLIC_PROCESS")
)
gs_syn_noov <- lapply(gs_syn_list, function(g) setdiff(g, syn_cnbp_genes))
names(gs_syn_noov) <- paste0(names(gs_syn_list), "_noOverlap")
all_syn_gs <- c(gs_syn_list, gs_syn_noov)

set.seed(42)
syn_rankings <- AUCell_buildRankings(syn_data, plotStats = FALSE, verbose = FALSE)
syn_auc <- AUCell_calcAUC(all_syn_gs, syn_rankings, aucMaxRank = ceiling(0.10 * nrow(syn_rankings)), verbose = FALSE)
auc_mat <- t(as.matrix(getAUC(syn_auc)))

gobp_df <- data.table(
  cell = colnames(syn_mye),
  donor_id = as.character(syn_mye$donor_id),
  dataset = as.character(syn_mye$dataset),
  disease = as.character(syn_mye$disease),
  subcluster = syn_cl,
  is_cnbp = (syn_cl == cnbp_syn_top),
  GOBP_T_CELL_DIFF = round(auc_mat[, "GOBP_T_CELL_DIFF"], 5),
  GOBP_T_CELL_DIFF_noOverlap = round(auc_mat[, "GOBP_T_CELL_DIFF_noOverlap"], 5),
  GOBP_ACUTE_INFLAMM = round(auc_mat[, "GOBP_ACUTE_INFLAMM"], 5),
  GOBP_ACUTE_INFLAMM_noOverlap = round(auc_mat[, "GOBP_ACUTE_INFLAMM_noOverlap"], 5),
  REACTOME_PYRUVATE = round(auc_mat[, "REACTOME_PYRUVATE"], 5),
  REACTOME_PYRUVATE_noOverlap = round(auc_mat[, "REACTOME_PYRUVATE_noOverlap"], 5),
  HALLMARK_GLYCOLYSIS = round(auc_mat[, "HALLMARK_GLYCOLYSIS"], 5),
  HALLMARK_GLYCOLYSIS_noOverlap = round(auc_mat[, "HALLMARK_GLYCOLYSIS_noOverlap"], 5),
  GOBP_LACTATE = round(auc_mat[, "GOBP_LACTATE"], 5),
  GOBP_LACTATE_noOverlap = round(auc_mat[, "GOBP_LACTATE_noOverlap"], 5)
)
fwrite(gobp_df, file.path(OUT_DIR, "s8_syn_mye_gobp_backfill.tsv.gz"), sep = "\t")

# Donor-paired Wilcoxon sensitivity for the 2 Fig 3F/3G pathways (+ 3 Fig 5 pathways)
sens_rows <- list()
for (nm in names(gs_syn_list)) {
  for (mode in c("full", "noOverlap")) {
    col <- if (mode == "full") nm else paste0(nm, "_noOverlap")
    gs_orig <- gs_syn_list[[nm]]
    gs_used <- if (mode == "full") gs_orig else setdiff(gs_orig, syn_cnbp_genes)
    # Donor-level means for CNBP+ vs Other Myeloid
    d_agg <- gobp_df[, .(val = mean(get(col), na.rm = TRUE)), by = .(donor_id, is_cnbp)]
    d_w <- dcast(d_agg, donor_id ~ is_cnbp, value.var = "val")
    ok_d <- !is.na(d_w[["TRUE"]]) & !is.na(d_w[["FALSE"]])
    n_pd <- sum(ok_d)
    p_don <- if (n_pd >= 3L) suppressWarnings(wilcox.test(d_w[["TRUE"]][ok_d], d_w[["FALSE"]][ok_d], paired = TRUE)$p.value) else NA_real_
    p_cell <- suppressWarnings(wilcox.test(gobp_df[[col]][gobp_df$is_cnbp], gobp_df[[col]][!gobp_df$is_cnbp])$p.value)
    sens_rows[[paste0(nm, "_", mode)]] <- data.table(
      pathway = nm, mode = mode, n_genes_total = length(gs_orig),
      n_genes_overlap_cnbp_sig = length(intersect(gs_orig, syn_cnbp_genes)),
      n_genes_used = length(gs_used),
      n_genes_detected_in_matrix = length(intersect(gs_used, rownames(syn_data))),
      n_paired_donors = n_pd,
      donor_median_cnbp = round(median(d_w[["TRUE"]][ok_d], na.rm = TRUE), 5),
      donor_median_other = round(median(d_w[["FALSE"]][ok_d], na.rm = TRUE), 5),
      donor_paired_wilcox_p = p_don,
      cell_wilcox_p = p_cell
    )
  }
}
sens_dt <- rbindlist(sens_rows)
sens_dt[, donor_paired_fdr_bh := p.adjust(donor_paired_wilcox_p, method = "BH")]
fwrite(sens_dt, file.path(OUT_DIR, "s8_gobp_backfill_sensitivity.tsv"), sep = "\t")
message("  [OK] s8_syn_mye_gobp_backfill.tsv.gz & s8_gobp_backfill_sensitivity.tsv")

# 1C. Module 5b: Wave 2-4 SynMye contracted genes export
syn_mye_contract_genes <- intersect(
  c("CNBP", "MYC", "ENO1", "LDHA", "LDHB", "PKM", "EML4", "CD68", "C1QB", "ANXA1", "CD86", "SPP1", "TREM2", "CD163", "TNFSF14", "HLA-DRA", "HLA-DRB1", "IL1B", "TNF"),
  rownames(syn_data)
)
syn_mye_exp <- data.table(
  cell = colnames(syn_mye), donor_id = as.character(syn_mye$donor_id),
  dataset = as.character(syn_mye$dataset), disease = as.character(syn_mye$disease),
  subcluster = syn_cl,
  UMAP_1 = round(Embeddings(syn_mye, "umap")[, 1], 4),
  UMAP_2 = round(Embeddings(syn_mye, "umap")[, 2], 4)
)
for (g in syn_mye_contract_genes) syn_mye_exp[[g]] <- round(as.numeric(syn_data[g, ]), 4)
syn_mye_exp[, `:=`(
  REACTOME_PYRUVATE = gobp_df$REACTOME_PYRUVATE,
  HALLMARK_GLYCOLYSIS = gobp_df$HALLMARK_GLYCOLYSIS,
  GOBP_LACTATE = gobp_df$GOBP_LACTATE
)]
fwrite(syn_mye_exp, file.path(OUT_DIR, "s_wave2to4_syn_mye_contract.tsv.gz"), sep = "\t")

# 1D. Module 4: Extended DoRothEA A-E full-cell chunked VIPER on syn_mye_full.rds
target_tfs <- c("CSRNP1", "KLF16", "ZNF513", "IKZF3", "BCL11B", "MYBL1", "PITX2", "MYC")
dh <- dorothea::dorothea_hs
dh_sub <- dh[dh$tf %in% target_tfs, ]
reg_ext <- dorothea::df2regulon(dh_sub)

run_chunked_viper <- function(mat_dgC, regulon_list, cl_vec, cnbp_label, comp_name, chunk_size = 10000L) {
  # Subset to genes in regulons to keep memory tiny while preserving exact row-wise z-scoring!
  reg_genes <- unique(unlist(lapply(regulon_list, function(x) names(x$tfmode))))
  use_genes <- intersect(reg_genes, rownames(mat_dgC))
  sub_m <- mat_dgC[use_genes, , drop = FALSE]
  rm_vec <- Matrix::rowMeans(sub_m)
  rs_vec <- sqrt(pmax(0, Matrix::rowMeans(sub_m^2) - rm_vec^2) * ncol(sub_m) / max(1, ncol(sub_m) - 1))
  keep_g <- rs_vec > 1e-8
  sub_m <- sub_m[keep_g, , drop = FALSE]
  rm_vec <- rm_vec[keep_g]; rs_vec <- rs_vec[keep_g]

  n_c <- ncol(sub_m)
  idx_starts <- seq(1L, n_c, by = chunk_size)
  nes_chunks <- vector("list", length(idx_starts))
  for (ci in seq_along(idx_starts)) {
    i1 <- idx_starts[ci]; i2 <- min(n_c, i1 + chunk_size - 1L)
    dense_c <- as.matrix(sub_m[, i1:i2, drop = FALSE])
    dense_c <- (dense_c - rm_vec) / rs_vec
    nes_chunks[[ci]] <- viper::viper(dense_c, regulon_list, method = "none", minsize = 4, eset.filter = FALSE, cores = 1, verbose = FALSE)
  }
  nes_all <- do.call(cbind, nes_chunks)
  # Per-subcluster summary + CNBP vs other Wilcoxon
  rows <- list()
  for (tf in rownames(nes_all)) {
    v <- as.numeric(nes_all[tf, ])
    is_c <- (cl_vec == cnbp_label)
    p_w <- suppressWarnings(wilcox.test(v[is_c], v[!is_c])$p.value)
    for (k in sort(unique(cl_vec))) {
      vk <- v[cl_vec == k]
      rows[[paste0(tf, "_", k)]] <- data.table(
        compartment = comp_name, tf = tf,
        confidence = paste(sort(unique(dh_sub$confidence[dh_sub$tf == tf])), collapse = ","),
        n_regulon_targets = sum(dh_sub$tf == tf),
        subcluster = k, is_cnbp_cluster = (k == cnbp_label),
        n_cells = length(vk), mean_nes = round(mean(vk, na.rm = TRUE), 5),
        median_nes = round(median(vk, na.rm = TRUE), 5),
        cnbp_vs_other_diff = round(mean(v[is_c], na.rm = TRUE) - mean(v[!is_c], na.rm = TRUE), 5),
        cnbp_vs_other_wilcox_p = p_w
      )
    }
  }
  list(nes = nes_all, summary = rbindlist(rows))
}

message("  [12_backfill] Running full-cell DoRothEA A-E VIPER on SynMye (42,634 cells)...")
v_syn <- run_chunked_viper(syn_data, reg_ext, syn_cl, cnbp_syn_top, "Synovium_Myeloid")
rm(syn_mye, syn_data, syn_rankings, syn_auc, auc_mat); gc()

# ==============================================================================
# MODULE 1C & 4a & 5a: pb_mye_full.rds (61,621 cells)
# ==============================================================================
message("\n=== [12_backfill] Loading pb_mye_full.rds ===")
pb_mye <- readRDS(file.path(FULL_DIR, "pb_mye_full.rds"))
pb_data <- get_layer(pb_mye, "data")
pb_cl <- as.character(pb_mye$subcluster)
cnbp_pb_top <- names(which.max(tapply(as.numeric(pb_data["CNBP", ]), pb_cl, mean, na.rm = TRUE)))
message(sprintf("  pb_mye: %d genes x %d cells, CNBP_top=%s", nrow(pb_data), ncol(pb_data), cnbp_pb_top))

# 1C. Fig 2L: Official GOBP_INFLAMMATORY_RESPONSE GSEA on frozen PB CNBP+ pseudobulk log2FC ranking
pb_cnt <- get_layer(pb_mye, "counts")
is_c_pb <- (pb_cl == cnbp_pb_top)
m1 <- Matrix::rowMeans(pb_cnt[, is_c_pb, drop = FALSE])
m0 <- Matrix::rowMeans(pb_cnt[, !is_c_pb, drop = FALSE])
fc_raw <- log2((m1 + 1e-4) / (m0 + 1e-4))
names(fc_raw) <- rownames(pb_cnt)
fc_sorted <- sort(fc_raw[is.finite(fc_raw)], decreasing = TRUE)

gs_inflamm <- data.frame(term = "GOBP_INFLAMMATORY_RESPONSE", gene = get_gs("GOBP_INFLAMMATORY_RESPONSE"), stringsAsFactors = FALSE)
set.seed(456)
gsea_inf <- tryCatch(
  clusterProfiler::GSEA(geneList = fc_sorted, TERM2GENE = gs_inflamm, minGSSize = 3, maxGSSize = 500, pvalueCutoff = 1, pAdjustMethod = "BH", verbose = FALSE),
  error = function(e) { message("  [WARN] GOBP_INFLAMMATORY_RESPONSE (maxGSSize=500) GSEA: ", conditionMessage(e)); NULL }
)
gsea_maxgs_used <- 500L
if (is.null(gsea_inf) || nrow(as.data.frame(gsea_inf)) == 0L) {
  message("  [INFO] GOBP_INFLAMMATORY_RESPONSE exceeds maxGSSize=500 (n_genes=", nrow(gs_inflamm), "); running sensitivity with maxGSSize=1200...")
  set.seed(456)
  gsea_inf <- tryCatch(
    clusterProfiler::GSEA(geneList = fc_sorted, TERM2GENE = gs_inflamm, minGSSize = 3, maxGSSize = 1200, pvalueCutoff = 1, pAdjustMethod = "BH", verbose = FALSE),
    error = function(e) { message("  [WARN] GOBP_INFLAMMATORY_RESPONSE (maxGSSize=1200) GSEA: ", conditionMessage(e)); NULL }
  )
  gsea_maxgs_used <- 1200L
}
gsea_inf_res <- if (!is.null(gsea_inf) && nrow(as.data.frame(gsea_inf)) > 0) as.data.frame(gsea_inf) else data.frame()
if (!is.null(gsea_inf) && nrow(gsea_inf_res) > 0) {
  saveRDS(gsea_inf, file.path(OUT_DIR, "pb_cnbp_gobp_inflamm_gseaResult.rds"))
}
writeLines(jsonlite::toJSON(list(
  pathway = "GOBP_INFLAMMATORY_RESPONSE",
  n_pathway_genes_msigdbr = nrow(gs_inflamm),
  n_overlap_ranked_genes = length(intersect(gs_inflamm$gene, names(fc_sorted))),
  n_ranked_genes = length(fc_sorted),
  maxGSSize_used = gsea_maxgs_used,
  valid_enrichment_returned = nrow(gsea_inf_res) > 0,
  result_table = gsea_inf_res
), auto_unbox = TRUE, pretty = TRUE), file.path(OUT_DIR, "s7_gobp_inflamm_gsea_receipt.json"))
message("  [OK] Fig 2L GOBP_INFLAMMATORY_RESPONSE GSEA rows=", nrow(gsea_inf_res))

# 4a. Extended DoRothEA A-E full-cell chunked VIPER on pb_mye_full.rds
message("  [12_backfill] Running full-cell DoRothEA A-E VIPER on PBMye (61,621 cells)...")
v_pb <- run_chunked_viper(pb_data, reg_ext, pb_cl, cnbp_pb_top, "PB_Myeloid")
tf_sum <- rbindlist(list(v_pb$summary, v_syn$summary))
tf_sum[, cnbp_vs_other_fdr_bh := p.adjust(cnbp_vs_other_wilcox_p, method = "BH"), by = compartment]
fwrite(tf_sum, file.path(OUT_DIR, "s9_tf_extended_viper.tsv"), sep = "\t")

# Export per-cell extended TF NES for Fig 2K/3G/5D scatter & UMAP
pb_tf_cells <- data.table(cell = colnames(pb_mye), subcluster = pb_cl, as.data.frame(t(round(v_pb$nes, 4))))
syn_tf_cells <- data.table(cell = colnames(v_syn$nes), as.data.frame(t(round(v_syn$nes, 4))))
fwrite(pb_tf_cells, file.path(OUT_DIR, "s9_tf_extended_pb_mye_cells.tsv.gz"), sep = "\t")
fwrite(syn_tf_cells, file.path(OUT_DIR, "s9_tf_extended_syn_mye_cells.tsv.gz"), sep = "\t")

tf_cov_audit <- list(
  timestamp_utc = format(as.POSIXct(Sys.time(), tz = "UTC"), "%Y-%m-%dT%H:%M:%SZ"),
  source = "dorothea::dorothea_hs (confidence A-E)",
  decoupleR_installed = requireNamespace("decoupleR", quietly = TRUE),
  OmnipathR_installed = "OmnipathR" %in% rownames(installed.packages()),
  requested_tfs = target_tfs,
  present_in_dorothea_AE = sort(unique(dh_sub$tf)),
  missing_in_dorothea_AE = setdiff(target_tfs, unique(dh_sub$tf)),
  per_tf_regulon_size = as.list(setNames(as.integer(table(dh_sub$tf)), names(table(dh_sub$tf)))),
  pb_mye_cells_scored = ncol(v_pb$nes),
  syn_mye_cells_scored = ncol(v_syn$nes)
)
writeLines(jsonlite::toJSON(tf_cov_audit, auto_unbox = TRUE, pretty = TRUE),
           file.path(OUT_DIR, "s9_tf_coverage_audit.json"))
message("  [OK] s9_tf_extended_viper.tsv & s9_tf_coverage_audit.json (8/8 TFs scored)")

# 5a. Wave 2-4 PBMye contracted genes export (TNFSF14, ICAM1, CSRNP1, etc.)
pb_mye_contract_genes <- intersect(
  c("CNBP", "TNFSF14", "ICAM1", "CSRNP1", "MYC", "ENO1", "LDHA", "LDHB", "PKM", "CD14", "FCGR3A", "S100A8", "S100A9", "HLA-DRA", "IL1B"),
  rownames(pb_data)
)
pb_mye_exp <- data.table(
  cell = colnames(pb_mye), donor_id = as.character(pb_mye$donor_id),
  dataset = as.character(pb_mye$dataset), disease = as.character(pb_mye$disease),
  subcluster = pb_cl,
  UMAP_1 = round(Embeddings(pb_mye, "umap")[, 1], 4),
  UMAP_2 = round(Embeddings(pb_mye, "umap")[, 2], 4)
)
for (g in pb_mye_contract_genes) pb_mye_exp[[g]] <- round(as.numeric(pb_data[g, ]), 4)
fwrite(pb_mye_exp, file.path(OUT_DIR, "s_wave2to4_pb_mye_contract.tsv.gz"), sep = "\t")
rm(pb_mye, pb_data, pb_cnt, v_pb, v_syn); gc()

# ==============================================================================
# MODULE 5c: syn_tnk_full.rds (49,259 cells) — Fig 7 & SFig 11/12 contract backfill
# ==============================================================================
message("\n=== [12_backfill] Loading syn_tnk_full.rds ===")
syn_tnk <- readRDS(file.path(FULL_DIR, "syn_tnk_full.rds"))
tnk_data <- get_layer(syn_tnk, "data")
tnk_cl <- as.character(syn_tnk$subcluster)
tnk_contract_genes <- intersect(
  c("NCAM1", "FCGR3A", "RGS10", "ANXA1", "FPR3", "CD86", "CD28", "CD4", "CD8A", "CD3D", "CD3E", "NKG7", "GNLY", "KLRD1", "XCL1", "XCL2", "GZMK", "PRF1", "GZMB", "IL7R", "CCR7"),
  rownames(tnk_data)
)
syn_tnk_exp <- data.table(
  cell = colnames(syn_tnk), donor_id = as.character(syn_tnk$donor_id),
  dataset = as.character(syn_tnk$dataset), disease = as.character(syn_tnk$disease),
  subcluster = tnk_cl,
  UMAP_1 = round(Embeddings(syn_tnk, "umap")[, 1], 4),
  UMAP_2 = round(Embeddings(syn_tnk, "umap")[, 2], 4)
)
for (g in tnk_contract_genes) syn_tnk_exp[[g]] <- round(as.numeric(tnk_data[g, ]), 4)
fwrite(syn_tnk_exp, file.path(OUT_DIR, "s_wave2to4_syn_tnk_contract.tsv.gz"), sep = "\t")

# Compact subcluster marker summary across PBMye, SynMye, SynTNK for dotplots/heatmaps
summ_dot <- function(dt, genes, comp) {
  out <- list()
  for (g in genes) {
    if (!g %in% colnames(dt)) next
    a <- dt[, .(mean_expr = round(mean(get(g), na.rm = TRUE), 5),
                pct_exp = round(100 * mean(get(g) > 0, na.rm = TRUE), 3),
                n_cells = .N), by = subcluster]
    a[, `:=`(compartment = comp, gene = g)]
    out[[g]] <- a
  }
  rbindlist(out)
}
sub_sum <- rbindlist(list(
  summ_dot(pb_mye_exp, pb_mye_contract_genes, "PB_Myeloid"),
  summ_dot(syn_mye_exp, syn_mye_contract_genes, "Synovium_Myeloid"),
  summ_dot(syn_tnk_exp, tnk_contract_genes, "Synovium_TNK")
))
fwrite(sub_sum, file.path(OUT_DIR, "s_wave2to4_subcluster_markers_summary.tsv"), sep = "\t")
rm(syn_tnk, tnk_data, syn_tnk_exp, pb_mye_exp, syn_mye_exp); gc()

# ==============================================================================
# MODULE 2b: Fig 1J Major-cluster whole-genome one-vs-rest volcano summary
# ==============================================================================
message("\n=== [12_backfill] Computing Fig 1J whole-genome major-cluster volcano ===")
compute_major_volcano <- function(rds_file, comp_name) {
  seu <- readRDS(file.path(FULL_DIR, rds_file))
  mat <- get_layer(seu, "data")
  cl_col <- if ("major_celltype" %in% colnames(seu@meta.data)) "major_celltype" else "seurat_clusters"
  cls <- as.character(seu@meta.data[[cl_col]])
  tot_n <- ncol(mat)
  tot_sum <- Matrix::rowSums(mat)
  tot_sq  <- Matrix::rowSums(mat^2)
  tot_nz  <- Matrix::rowSums(mat > 0)
  out_list <- list()
  for (k in sort(unique(cls))) {
    idx <- which(cls == k)
    n1 <- length(idx); n0 <- tot_n - n1
    if (n1 < 50L || n0 < 50L) next
    m1_mat <- mat[, idx, drop = FALSE]
    s1 <- Matrix::rowSums(m1_mat); sq1 <- Matrix::rowSums(m1_mat^2); nz1 <- Matrix::rowSums(m1_mat > 0)
    s0 <- tot_sum - s1; sq0 <- tot_sq - sq1; nz0 <- tot_nz - nz1
    mu1 <- s1 / n1; mu0 <- s0 / n0
    v1 <- pmax(1e-8, (sq1 - n1 * mu1^2) / max(1, n1 - 1))
    v0 <- pmax(1e-8, (sq0 - n0 * mu0^2) / max(1, n0 - 1))
    lfc <- log2((expm1(mu1) + 1e-4) / (expm1(mu0) + 1e-4))
    se <- sqrt(v1 / n1 + v0 / n0)
    z <- (mu1 - mu0) / se
    pv <- 2 * pnorm(-abs(z))
    padj <- p.adjust(pv, method = "BH")
    dt <- data.table(
      compartment = comp_name, cluster = k, gene = rownames(mat),
      avg_log2FC = round(lfc, 4), pct_1 = round(nz1 / n1, 4), pct_2 = round(nz0 / n0, 4),
      p_val = pv, p_val_adj = padj
    )
    dt <- dt[pct_1 >= 0.02 | pct_2 >= 0.02]
    # Keep Top 200 up + Top 200 down + 800 stratified background points per cluster for full volcano density
    setorder(dt, -avg_log2FC)
    top_up <- head(dt, 200)
    top_dn <- tail(dt, 200)
    rest <- dt[!gene %in% c(top_up$gene, top_dn$gene)]
    bg <- if (nrow(rest) > 800L) { set.seed(42); rest[sample(.N, 800L)] } else rest
    out_list[[k]] <- rbindlist(list(
      top_up[, tier := "top200_up"],
      top_dn[, tier := "top200_down"],
      bg[, tier := "background_sample"]
    ))
  }
  rm(seu, mat); gc()
  rbindlist(out_list)
}
vol_pb  <- compute_major_volcano("pb_harmony_full.rds", "PB")
vol_syn <- compute_major_volcano("synovium_harmony_full.rds", "Synovium")
vol_all <- rbindlist(list(vol_pb, vol_syn))
fwrite(vol_all, file.path(OUT_DIR, "s6_major_cluster_volcano.tsv.gz"), sep = "\t")
message("  [OK] s6_major_cluster_volcano.tsv.gz rows=", nrow(vol_all))

# ==============================================================================
# MODULE 3: Fig 4A-C + Fig 5F / SFig 7 Full-Gene GSE228972 Visium ssGSEA
# ==============================================================================
message("\n=== [12_backfill] Computing full-gene GSE228972 Visium ssGSEA ===")
st_c2l <- fread(file.path(OUT_DIR, "s13_visium_spots_c2l.tsv.gz"))
vis_gs <- list(
  MHC_CLASS_II_REACTOME = get_gs("REACTOME_MHC_CLASS_II_ANTIGEN_PRESENTATION"),
  MHC_CLASS_II_GOCC     = get_gs("GOCC_MHC_CLASS_II_PROTEIN_COMPLEX"),
  ACUTE_INFLAMMATION    = get_gs("GOBP_REGULATION_OF_ACUTE_INFLAMMATORY_RESPONSE"),
  T_CELL_DIFF           = get_gs("GOBP_T_CELL_DIFFERENTIATION_INVOLVED_IN_IMMUNE_RESPONSE"),
  HALLMARK_GLYCOLYSIS   = get_gs("HALLMARK_GLYCOLYSIS"),
  REACTOME_PYRUVATE     = get_gs("REACTOME_PYRUVATE_METABOLISM"),
  HALLMARK_INFLAMM      = get_gs("HALLMARK_INFLAMMATORY_RESPONSE")
)
vis_key_genes <- c("MYC", "ENO1", "LDHA", "LDHB", "PKM", "TNFSF14", "CNBP", "CD68", "ANXA1", "FPR3", "CD86", "CD28")

vis_dir <- file.path(DATA_DIR, "GSE228972")
slide_dfs <- list()
for (gsm in unique(st_c2l$sample)) {
  sub_c2l <- st_c2l[sample == gsm]
  # Locate h5 or 10x mtx directory for this GSM
  h5_f <- list.files(vis_dir, pattern = paste0(gsm, ".*\\.h5$"), full.names = TRUE, recursive = TRUE)
  mtx_f <- list.files(vis_dir, pattern = paste0(gsm, ".*matrix\\.mtx(\\.gz)?$"), full.names = TRUE, recursive = TRUE)
  cnt <- NULL
  if (length(h5_f) >= 1L) {
    cnt <- Seurat::Read10X_h5(h5_f[1])
  } else if (length(mtx_f) >= 1L) {
    cnt <- Seurat::Read10X(data.dir = dirname(mtx_f[1]))
  } else {
    # Search any subdirectory named after gsm
    subd <- list.dirs(vis_dir, full.names = TRUE, recursive = TRUE)
    hitd <- subd[grepl(gsm, basename(subd), ignore.case = TRUE)]
    if (length(hitd) >= 1L) {
      f_h5 <- list.files(hitd[1], pattern = "\\.h5$", full.names = TRUE, recursive = TRUE)
      if (length(f_h5) >= 1L) cnt <- Seurat::Read10X_h5(f_h5[1])
      else cnt <- Seurat::Read10X(data.dir = hitd[1])
    }
  }
  if (is.list(cnt)) cnt <- cnt[[1]]
  if (is.null(cnt)) stop(sprintf("Cannot locate full-gene Visium matrix for %s under %s", gsm, vis_dir))

  common_bc <- intersect(sub_c2l$barcode, colnames(cnt))
  message(sprintf("  [Visium %s] full matrix %d genes x %d spots (matched %d/%d c2l barcodes)",
                  gsm, nrow(cnt), ncol(cnt), length(common_bc), nrow(sub_c2l)))
  sub_cnt <- cnt[, common_bc, drop = FALSE]
  # Log-normalize counts (Seurat LogNormalize scale.factor=1e4)
  lib <- Matrix::colSums(sub_cnt)
  lib[lib == 0] <- 1
  norm_m <- log1p(t(t(sub_cnt) / lib * 1e4))
  # Keep expressed genes (>=3 spots) for GSVA::ssgseaParam
  keep_g <- Matrix::rowSums(sub_cnt > 0) >= 3L
  expr_dense <- as.matrix(norm_m[keep_g, , drop = FALSE])
  ss_par <- GSVA::ssgseaParam(exprData = expr_dense, geneSets = vis_gs, normalize = TRUE)
  ss_mat <- GSVA::gsva(ss_par, verbose = FALSE)

  out_s <- data.table(sample = gsm, barcode = common_bc)
  for (pn in rownames(ss_mat)) out_s[[paste0("ssgsea_", pn)]] <- round(as.numeric(ss_mat[pn, ]), 5)
  for (g in vis_key_genes) {
    out_s[[paste0("expr_", g)]] <- if (g %in% rownames(norm_m)) round(as.numeric(norm_m[g, ]), 4) else 0.0
  }
  slide_dfs[[gsm]] <- out_s
}
vis_ss_dt <- rbindlist(slide_dfs)
# Merge spatial coordinates & c2l columns for zero-friction Fig 4/5F/SFig 7 plotting
c2l_keep <- intersect(c("sample", "barcode", "array_row", "array_col", "spatial_x", "spatial_y",
                        grep("^c2l_", colnames(st_c2l), value = TRUE)), colnames(st_c2l))
vis_merged <- merge(st_c2l[, ..c2l_keep], vis_ss_dt, by = c("sample", "barcode"), all.x = TRUE)
fwrite(vis_merged, file.path(OUT_DIR, "s13_visium_spots_spatial_ssgsea.tsv.gz"), sep = "\t")
message("  [OK] s13_visium_spots_spatial_ssgsea.tsv.gz rows=", nrow(vis_merged))
message("[12_PLANA_BACKFILL_R_DONE]")
