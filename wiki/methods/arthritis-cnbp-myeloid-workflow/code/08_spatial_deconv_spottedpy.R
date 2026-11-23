#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Step 08a (R): Spatial Deconvolution via Native spacexr::RCTD (v2.2.1,
# full mode) on open GEO PsA Visium slides GSM7146857 & GSM7146858 (GSE228972), plus exact GSVA
# ssGSEA pathway scoring, geometric-mean co-expression (CNBP_CD68, ANXA1_FPR3, CD86_CD28),
# spot classification, and 1,000-permutation ANXA1-FPR3 test (seed = 42).
# Fallback note: cell2location v0.1.5 PyTorch Lightning CPU VI loop deadlocked on Windows CPU;
# per Wave 1 spec, native spacexr::RCTD (2.2.1) is used cleanly for deconvolution, followed by
# native Python SpottedPy Getis-Ord Gi* in Step 08b (08_spatial_deconv_spottedpy.py).
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(Seurat)
  library(spacexr)
  library(Matrix)
  library(GSVA)
  library(dplyr)
  library(jsonlite)
})

set.seed(42)
t0 <- Sys.time()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
data_small <- file.path(base_dir, "data_small")
s1_dir <- file.path(base_dir, "runs", "step01_qc_harmony")
s2_dir <- file.path(base_dir, "runs", "step02_clustering_annotation")
s4_dir <- file.path(base_dir, "runs", "step04_aucell_gsea_roc")
out_dir <- file.path(base_dir, "runs", "step08_spatial_spottedpy")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

path_sets <- fromJSON(file.path(s4_dir, "pathway_gene_sets.json"))
ssgsea_sets <- list(
  T_cell_diff_immune = path_sets$T_cell_diff_immune,
  Acute_inflam_antigen = path_sets$Acute_inflam_antigen,
  MHC_class_II = path_sets$MHC_class_II,
  Glucose_metabolism = path_sets$Glucose_metabolism,
  Pyruvate_metabolism = path_sets$Pyruvate_metabolism,
  TNK_neg_ctrl = c("IL32", "CCL5", "CD52", "CXCR4", "PTPRC")
)

run_gsva_ssgsea <- function(expr_mat, gsets) {
  gsets_f <- lapply(gsets, function(g) intersect(g, rownames(expr_mat)))
  gsets_f <- gsets_f[sapply(gsets_f, length) >= 2]
  if (exists("ssgseaParam", where = asNamespace("GSVA"), inherits = FALSE)) {
    param <- GSVA::ssgseaParam(expr_mat, gsets_f, normalize = TRUE)
    GSVA::gsva(param, verbose = FALSE)
  } else {
    GSVA::gsva(expr_mat, gsets_f, method = "ssgsea", kcdf = "Gaussian", abs.ranking = TRUE, verbose = FALSE)
  }
}

# 1. Build spacexr Reference from Step 01 + Step 02 synovial atlas
cat("=== [8A] Building spacexr::RCTD Reference from Synovial scRNA Atlas ===\n")
syno <- readRDS(file.path(s1_dir, "synovium_harmony.rds"))
syno_mye <- readRDS(file.path(s2_dir, "synovium_myeloid.rds"))
syno_tnk <- readRDS(file.path(s2_dir, "synovium_tnk.rds"))
syno_nk <- readRDS(file.path(s2_dir, "synovium_nk.rds"))

fine_lbl <- as.character(syno$major_lineage); names(fine_lbl) <- colnames(syno)
fine_lbl[colnames(syno_mye)] <- as.character(syno_mye$subtype)
fine_lbl[colnames(syno_tnk)] <- as.character(syno_tnk$subtype)
fine_lbl[colnames(syno_nk)] <- as.character(syno_nk$nk_subtype)

# Consolidate to 13 crisp synovial cell states preserving every spatially plotted target
# (CNBP+ macrophage, CD56+CD16- NK, RGS10+ T, IL7R+ T, etc.) so native RCTD full-mode runs fast
keep_explicit <- c("CNBP+ macrophage", "C1QC+ macrophage", "IL1B+ monocyte", "APOE+ macrophage",
                   "CD56+CD16- NK", "CD56-CD16+ NK", "RGS10+ T", "IL7R+ T",
                   "Stromal", "Endothelial", "B")
fine_lbl <- gsub("/", "_", fine_lbl)
mapped_lbl <- ifelse(fine_lbl %in% keep_explicit, fine_lbl,
                     ifelse(grepl("macrophage|monocyte|dendritic", fine_lbl), "Other myeloid", "Other T_NK"))
names(mapped_lbl) <- names(fine_lbl)
ct_tab <- table(mapped_lbl)
keep_cts <- names(ct_tab[ct_tab >= 15])
keep_cells <- names(mapped_lbl)[mapped_lbl %in% keep_cts]
ref_counts <- GetAssayData(syno, assay = "RNA", layer = "counts")[, keep_cells, drop = FALSE]
ref_ct <- factor(mapped_lbl[keep_cells], levels = sort(keep_cts))
ref_nUMI <- as.numeric(Matrix::colSums(ref_counts)); names(ref_nUMI) <- colnames(ref_counts)
reference <- spacexr::Reference(counts = ref_counts, cell_types = ref_ct, nUMI = ref_nUMI, min_UMI = 50)
cat(sprintf("  RCTD Reference: %d cells across %d cell types\n", length(keep_cells), length(keep_cts)))

load_visium_r <- function(slide_dir) {
  mtx_dir <- file.path(slide_dir, "filtered_feature_bc_matrix")
  mat <- Matrix::readMM(file.path(mtx_dir, "matrix.mtx.gz"))
  feats <- read.delim(file.path(mtx_dir, "features.tsv.gz"), header = FALSE, stringsAsFactors = FALSE)
  bcs <- read.delim(file.path(mtx_dir, "barcodes.tsv.gz"), header = FALSE, stringsAsFactors = FALSE)[, 1]
  gsyms <- if (ncol(feats) >= 2) feats[, 2] else feats[, 1]
  keep_g <- !duplicated(gsyms) & nzchar(gsyms)
  mat <- mat[keep_g, , drop = FALSE]
  rownames(mat) <- gsyms[keep_g]
  colnames(mat) <- bcs

  pos_path <- file.path(slide_dir, "spatial", "tissue_positions_list.csv")
  first_line <- readLines(pos_path, n = 1)
  if (grepl("in_tissue", first_line)) {
    pos <- read.csv(pos_path, stringsAsFactors = FALSE)
  } else {
    pos <- read.csv(pos_path, header = FALSE, stringsAsFactors = FALSE)
  }
  colnames(pos)[1:6] <- c("barcode", "in_tissue", "array_row", "array_col", "image_row", "image_col")
  pos <- pos[pos$in_tissue == 1, , drop = FALSE]
  rownames(pos) <- pos$barcode
  common <- intersect(colnames(mat), rownames(pos))
  mat <- mat[, common, drop = FALSE]
  pos <- pos[common, , drop = FALSE]
  list(counts = mat, pos = pos)
}

perm_all <- list()
stat_summary <- list()

for (gsm in c("GSM7146857", "GSM7146858")) {
  cat(sprintf("\n=== [8A] Running RCTD + GSVA ssGSEA + Permutation on %s ===\n", gsm))
  vis <- load_visium_r(file.path(data_small, paste0("visium_", gsm)))
  counts_sp <- vis$counts
  pos <- vis$pos
  coords <- data.frame(x = as.numeric(pos$image_col), y = as.numeric(pos$image_row), row.names = rownames(pos))
  nUMI_sp <- as.numeric(Matrix::colSums(counts_sp)); names(nUMI_sp) <- colnames(counts_sp)

  # Filter spots with UMI >= 100 and crop to 1,000-spot central ROI (per scale-down-policy)
  valid_sp <- names(nUMI_sp)[nUMI_sp >= 100]
  if (length(valid_sp) > 1000) {
    sub_xy <- coords[valid_sp, , drop = FALSE]
    cx <- stats::median(sub_xy$x); cy <- stats::median(sub_xy$y)
    d2 <- (sub_xy$x - cx)^2 + (sub_xy$y - cy)^2
    valid_sp <- valid_sp[order(d2)[1:1000]]
  }
  counts_sp <- counts_sp[, valid_sp, drop = FALSE]
  pos <- pos[valid_sp, , drop = FALSE]
  coords <- coords[valid_sp, , drop = FALSE]
  nUMI_sp <- nUMI_sp[valid_sp]

  puck <- spacexr::SpatialRNA(coords = coords, counts = counts_sp, nUMI = nUMI_sp)
  myRCTD <- spacexr::create.RCTD(puck, reference, max_cores = 2, UMI_min = 100,
                                 CELL_MIN_INSTANCE = 15, fc_cutoff = 0.75, fc_cutoff_reg = 1.0)
  myRCTD <- spacexr::run.RCTD(myRCTD, doublet_mode = "full")

  # Normalize weights and scale by N_cells_per_location = 30 (matching Paper #4 Cell2location scale)
  w_mat <- as.matrix(spacexr::normalize_weights(myRCTD@results$weights))
  abund <- as.data.frame(w_mat * 30.0)
  # Align all tables to spots retained by RCTD
  sp_ids <- rownames(abund)
  pos <- pos[sp_ids, , drop = FALSE]
  counts_sp <- counts_sp[, sp_ids, drop = FALSE]
  write.csv(abund, file.path(out_dir, sprintf("%s_cell_abundance.csv", gsm)))

  # Log1p CP10K normalization + exact GSVA ssGSEA
  lib_sz <- Matrix::colSums(counts_sp)
  norm_mat <- log1p(t(t(as.matrix(counts_sp)) / pmax(lib_sz, 1) * 1e4))
  top_bg <- names(sort(rowMeans(norm_mat), decreasing = TRUE))[1:min(3500, nrow(norm_mat))]
  keep_genes <- intersect(unique(c(top_bg, unlist(ssgsea_sets))), rownames(norm_mat))
  gsva_res <- run_gsva_ssgsea(norm_mat[keep_genes, , drop = FALSE], ssgsea_sets)
  gsva_df <- as.data.frame(t(gsva_res))
  colnames(gsva_df) <- paste0("ssGSEA_", colnames(gsva_df))

  # Key gene expression & geometric-mean co-expressions (matching ###Cell2location.r lines 258-265)
  get_g <- function(g) if (g %in% rownames(norm_mat)) as.numeric(norm_mat[g, ]) else rep(0, ncol(norm_mat))
  gene_df <- data.frame(
    CNBP = get_g("CNBP"), CD68 = get_g("CD68"), ANXA1 = get_g("ANXA1"), FPR3 = get_g("FPR3"),
    CD86 = get_g("CD86"), CD28 = get_g("CD28"), MYC = get_g("MYC"), ENO1 = get_g("ENO1"),
    PKM = get_g("PKM"), LDHA = get_g("LDHA"), LDHB = get_g("LDHB"), C1QB = get_g("C1QB"),
    row.names = sp_ids
  )
  gene_df$CNBP_CD68 <- sqrt(pmax(gene_df$CNBP * gene_df$CD68, 0))
  gene_df$ANXA1_FPR3 <- sqrt(pmax(gene_df$ANXA1 * gene_df$FPR3, 0))
  gene_df$CD86_CD28 <- sqrt(pmax(gene_df$CD86 * gene_df$CD28, 0))

  # Spot classification matching ###Cell2location.r lines 268-326
  mye_cols <- grep("macrophage|monocyte|dendritic|Other myeloid", colnames(abund), value = TRUE)
  tnk_cols <- grep("T$|NK$", colnames(abund), value = TRUE)
  mye_sum <- rowSums(abund[, mye_cols, drop = FALSE])
  tnk_sum <- rowSums(abund[, tnk_cols, drop = FALSE])
  mye_spots <- which(mye_sum > mean(mye_sum))
  tnk_spots <- which(tnk_sum > mean(tnk_sum))

  cnbp_col <- if ("CNBP+ macrophage" %in% colnames(abund)) "CNBP+ macrophage" else mye_cols[1]
  nk_col <- if ("CD56+CD16- NK" %in% colnames(abund)) "CD56+CD16- NK" else tnk_cols[1]
  rgs_col <- if ("RGS10+ T" %in% colnames(abund)) "RGS10+ T" else tnk_cols[1]

  m5_spots <- mye_spots[abund[mye_spots, cnbp_col] > mean(abund[mye_spots, cnbp_col])]
  other_mye_spots <- setdiff(mye_spots, m5_spots)
  cd56_spots <- tnk_spots[abund[tnk_spots, nk_col] > mean(abund[tnk_spots, nk_col])]
  rgs_spots <- tnk_spots[abund[tnk_spots, rgs_col] > mean(abund[tnk_spots, rgs_col])]

  coloc_nk <- intersect(m5_spots, cd56_spots)
  other_coloc_nk <- setdiff(intersect(mye_spots, tnk_spots), coloc_nk)

  mye_class <- rep("Others", nrow(abund))
  mye_class[other_mye_spots] <- "Other myeloid"
  mye_class[m5_spots] <- "CNBP+ macrophage"

  nk_coloc_class <- rep("Others", nrow(abund))
  nk_coloc_class[other_coloc_nk] <- "Other myeloid & NK"
  nk_coloc_class[coloc_nk] <- "CNBP+ macrophage & CD56+CD16- NK"

  tnk_spot_class <- rep("Others", nrow(abund))
  tnk_spot_class[tnk_spots] <- "T/NK cell"
  tnk_spot_class[m5_spots] <- "CNBP+ macrophage"

  # 1,000-permutation specificity test for ANXA1_FPR3 (Fig S13C)
  anxa_vec <- gene_df$ANXA1_FPR3
  obs_diff <- mean(anxa_vec[coloc_nk], na.rm = TRUE) - mean(anxa_vec[other_coloc_nk], na.rm = TRUE)
  n1 <- length(coloc_nk); n2 <- length(other_coloc_nk); N <- length(anxa_vec)
  perm_diffs <- numeric(1000)
  for (b in 1:1000) {
    idx <- sample.int(N, n1 + n2, replace = FALSE)
    perm_diffs[b] <- mean(anxa_vec[idx[1:n1]]) - mean(anxa_vec[idx[(n1 + 1):(n1 + n2)]])
  }
  perm_p <- (sum(perm_diffs >= obs_diff) + 1) / 1001
  perm_all[[gsm]] <- data.frame(sample = gsm, perm_diff = perm_diffs, observed_diff = obs_diff, perm_p = perm_p)

  enriched <- cbind(
    data.frame(
      spot_id = sp_ids,
      sample = gsm,
      mye_spot_class = mye_class,
      nk_coloc_class = nk_coloc_class,
      tnk_spot_class = tnk_spot_class,
      array_row = pos$array_row,
      array_col = pos$array_col,
      image_row = pos$image_row,
      image_col = pos$image_col,
      stringsAsFactors = FALSE
    ),
    abund,
    gene_df,
    gsva_df
  )
  write.csv(enriched, file.path(out_dir, sprintf("%s_spatial_enriched.csv", gsm)), row.names = FALSE)

  w_test <- function(vals, g1, g2) {
    if (length(g1) < 3 || length(g2) < 3) return(NA_real_)
    suppressWarnings(wilcox.test(vals[g1], vals[g2])$p.value)
  }
  stat_summary[[gsm]] <- list(
    n_spots = nrow(enriched),
    n_cnbp_spots = length(m5_spots),
    n_other_mye_spots = length(other_mye_spots),
    n_coloc_nk_spots = length(coloc_nk),
    wilcox_cnbp_cd68 = w_test(enriched$CNBP_CD68, m5_spots, other_mye_spots),
    wilcox_mhc2 = w_test(enriched$ssGSEA_MHC_class_II, m5_spots, other_mye_spots),
    wilcox_tcell = w_test(enriched$ssGSEA_T_cell_diff_immune, m5_spots, other_mye_spots),
    wilcox_glucose = w_test(enriched$ssGSEA_Glucose_metabolism, m5_spots, other_mye_spots),
    wilcox_pyruvate = w_test(enriched$ssGSEA_Pyruvate_metabolism, m5_spots, other_mye_spots),
    wilcox_anxa1_fpr3 = w_test(enriched$ANXA1_FPR3, coloc_nk, other_coloc_nk),
    perm_obs_diff = round(obs_diff, 4),
    perm_p = round(perm_p, 4)
  )
  cat(sprintf("  [%s] spots=%d | CNBP+=%d | coloc_NK=%d | perm_diff=%.4f (p=%.4f)\n",
              gsm, nrow(enriched), length(m5_spots), length(coloc_nk), obs_diff, perm_p))
}

write.csv(bind_rows(perm_all), file.path(out_dir, "anxa1_fpr3_permutation_1000.csv"), row.names = FALSE)
receipt <- list(
  step = "08a_spatial_rctd_gsva_permutation",
  deconvolution_mode = "spacexr::RCTD v2.2.1 (full mode, scaled x30; fallback from cell2location v0.1.5 Windows CPU VI deadlock)",
  excluded_external_cohort = c("RA3A", "RA3B", "RA6A", "RA6B (ImmPort SDY2213 login-gated)"),
  slides = stat_summary,
  elapsed_sec = round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
)
write_json(receipt, file.path(out_dir, "step08a_receipt.json"), auto_unbox = TRUE, pretty = TRUE)
cat(sprintf("=== Step 08a (RCTD + GSVA + Permutation) complete in %.1fs ===\n", receipt$elapsed_sec))
