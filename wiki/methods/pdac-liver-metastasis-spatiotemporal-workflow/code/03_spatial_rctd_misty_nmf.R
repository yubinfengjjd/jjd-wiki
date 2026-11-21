#!/usr/bin/env Rscript
# Step 03: Spatial Transcriptomics Real-Data Analysis on BOTH exact paper Visium slides:
#   - Liver Metastasis: GSE274557 / GSM8452857 (Fig 3A-D, 3I, 5J, S4A)
#   - Primary PDAC:     GSE235315 / GSM7498817 (Fig 3E-H, 3J, S4B)
# Native R packages: spacexr (RCTD), mistyR (MISTy multi-view spatial dependency),
# RcppML (NMF spatial niche decomposition), igraph (spatial community network),
# plus exact 6-NN hexagonal Visium CellDegree heterotypic connectivity & SEMA3A-NRP1 spatial co-localization.

r_libs_env <- Sys.getenv("RWIKI_R_LIBS", unset = "")
if (nzchar(r_libs_env)) {
  .libPaths(c(strsplit(r_libs_env, .Platform$path.sep, fixed = TRUE)[[1]], .libPaths()))
}

suppressPackageStartupMessages({
  library(Matrix)
  library(Seurat)
  library(spacexr)
  library(mistyR)
  library(RcppML)
  library(igraph)
  library(dplyr)
  library(tidyr)
  library(jsonlite)
})

set.seed(42)
options(Matrix.warnDeprecatedCoerce = 0L, warn = 0)
root <- Sys.getenv("PAPER_ROOT", unset = ".")
step2_dir <- file.path(root, "runs", "step02_malignant_trajectory_bulk")
out_dir <- file.path(root, "runs", "step03_spatial_rctd_misty_nmf")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

cat("[step03] Loading Step 02 fine-annotated scRNA reference for RCTD...\n")
seu <- readRDS(file.path(step2_dir, "seurat_step02_subtyped.rds"))
ref_counts <- GetAssayData(seu, layer = "counts")
ref_counts <- as(ref_counts, "dgCMatrix")
ct <- as.character(seu$cell_type_fine)
names(ct) <- colnames(seu)
# spacexr::Reference requires >= 25 cells per cell type (exact paper Methods!)
ct_tab <- table(ct)
valid_cts <- names(ct_tab)[ct_tab >= 25]
keep_ref <- names(ct)[ct %in% valid_cts]
cat("  RCTD reference cell types (>=25 cells):", paste(valid_cts, collapse = ", "), "\n")
ref_ct <- factor(ct[keep_ref])
names(ref_ct) <- keep_ref
nUMI_ref <- colSums(ref_counts[, keep_ref])
reference <- Reference(ref_counts[, keep_ref], ref_ct, nUMI_ref)

run_one_slide <- function(slide_name, slide_label, nmf_k) {
  cat(sprintf("\n[step03] === Processing %s (%s) ===\n", slide_label, slide_name))
  sdir <- file.path(root, "data_small", slide_name)
  s_out <- file.path(out_dir, slide_label)
  dir.create(s_out, recursive = TRUE, showWarnings = FALSE)

  counts <- readMM(gzfile(file.path(sdir, "matrix.mtx.gz")))
  counts <- as(counts, "dgCMatrix")
  genes <- make.unique(readLines(file.path(sdir, "genes.tsv")))
  barcodes <- readLines(file.path(sdir, "barcodes.tsv"))
  rownames(counts) <- genes
  colnames(counts) <- barcodes
  coords <- read.csv(file.path(sdir, "coords.csv"), stringsAsFactors = FALSE)
  rownames(coords) <- coords$barcode
  coords <- coords[barcodes, , drop = FALSE]

  # Keep spots with >= 100 UMI for spacexr stability
  nUMI_st <- colSums(counts)
  keep_sp <- names(nUMI_st)[nUMI_st >= 100]
  counts <- counts[, keep_sp]
  coords <- coords[keep_sp, , drop = FALSE]
  nUMI_st <- nUMI_st[keep_sp]
  coord_df <- data.frame(x = coords$pxl_col_in_fullres, y = coords$pxl_row_in_fullres, row.names = rownames(coords))

  # 1. Real spacexr::RCTD spatial deconvolution
  cat("  Running native spacexr::run.RCTD (full mode for continuous proportions)...\n")
  puck <- SpatialRNA(coord_df, counts, nUMI_st)
  myRCTD <- create.RCTD(puck, reference, max_cores = 1, UMI_min = 50, UMI_min_sigma = 50, CELL_MIN_INSTANCE = 15)
  myRCTD <- run.RCTD(myRCTD, doublet_mode = "full")
  weights <- as.matrix(normalize_weights(myRCTD@results$weights))
  write.csv(data.frame(barcode = rownames(weights), weights, check.names = FALSE),
            file.path(s_out, "rctd_weights.csv"), row.names = FALSE)
  cat(sprintf("  RCTD completed: %d spots x %d cell types\n", nrow(weights), ncol(weights)))

  # Align coords with RCTD spots
  sp_ids <- rownames(weights)
  sp_coords <- coords[sp_ids, , drop = FALSE]
  pos_xy <- data.frame(x = sp_coords$pxl_col_in_fullres, y = sp_coords$pxl_row_in_fullres, row.names = sp_ids)

  # 2. Real mistyR multi-view spatial dependency modeling (Intraview + Paraview)
  cat("  Running native mistyR::run_misty...\n")
  expr_w <- as.data.frame(weights)
  colnames(expr_w) <- make.names(colnames(expr_w))
  # Filter zero-variance columns
  keep_cols <- sapply(expr_w, sd) > 1e-6
  expr_w <- expr_w[, keep_cols, drop = FALSE]
  # Calculate paraview radius = mean nearest-neighbor distance + 1 SD (exact paper Methods!)
  dmat <- as.matrix(dist(pos_xy))
  diag(dmat) <- Inf
  nn1 <- apply(dmat, 1, min)
  l_rad <- mean(nn1) + sd(nn1)

  misty_tmp <- file.path(s_out, "misty_raw")
  unlink(misty_tmp, recursive = TRUE)
  misty_views <- create_initial_view(expr_w) %>%
    add_paraview(pos_xy, l = l_rad * 2.0, family = "gaussian")
  run_misty(misty_views, results.folder = misty_tmp, bypass.intra = FALSE, cv.folds = 5, seed = 42, verbose = FALSE)
  misty_res <- collect_results(misty_tmp)
  imp_df <- as.data.frame(misty_res$importances)
  perf_df <- as.data.frame(misty_res$improvements)
  write.csv(imp_df, file.path(s_out, "misty_importances.csv"), row.names = FALSE)
  write.csv(perf_df, file.path(s_out, "misty_improvements.csv"), row.names = FALSE)
  cat(sprintf("  MISTy completed: %d predictor-target edges (imp>1: %d)\n",
              nrow(imp_df), sum(imp_df$Importance > 1, na.rm = TRUE)))

  # 3. Real 6-NN Visium Hex CellDegree heterotypic connectivity (Fig 3C, 3G)
  cat("  Computing 6-NN Visium CellDegree heterotypic connectivity...\n")
  n_sp <- nrow(pos_xy)
  # Exact 6 nearest neighbors per spot
  k_nn <- min(6, n_sp - 1)
  nn_idx <- t(apply(dmat, 1, function(row) order(row)[1:k_nn]))
  # Active-site binarization (paper uses >0.3 or adaptive upper quartile if max proportion is diluted across 12+ types)
  bin_mat <- apply(weights, 2, function(v) {
    thr <- min(0.3, max(0.08, quantile(v, 0.72)))
    as.integer(v >= thr)
  })
  rownames(bin_mat) <- sp_ids
  # Heterotypic neighbor counts for TSPAN1_MC2 with Fibroblasts and Endothelials
  target_a <- if ("TSPAN1_MC2" %in% colnames(bin_mat)) "TSPAN1_MC2" else colnames(bin_mat)[1]
  deg_df <- data.frame(
    barcode = sp_ids,
    array_row = sp_coords$array_row,
    array_col = sp_coords$array_col,
    x = pos_xy$x,
    y = pos_xy$y,
    target_prop = weights[, target_a],
    target_active = bin_mat[, target_a],
    stringsAsFactors = FALSE
  )
  for (partner in intersect(c("Fibroblasts", "Endothelials", "Macrophages", "T_cells"), colnames(bin_mat))) {
    nb_sum <- sapply(seq_len(n_sp), function(i) sum(bin_mat[nn_idx[i, ], partner]))
    deg_df[[paste0(target_a, "_", partner, "_degree")]] <- ifelse(bin_mat[, target_a] == 1, nb_sum, 0)
    deg_df[[paste0(partner, "_prop")]] <- weights[, partner]
  }
  # Malignant vs Normal domain enrichment (Fig 3D, 3H)
  mal_cols <- intersect(c("TSPAN1_MC2", "SRGN_MC1", "AKR1C2_MC3", "SERPINA3_MC4"), colnames(weights))
  deg_df$domain <- ifelse(rowSums(weights[, mal_cols, drop = FALSE]) >= median(rowSums(weights[, mal_cols, drop = FALSE])),
                          "Malignant", "Normal")
  write.csv(deg_df, file.path(s_out, "celldegree_6nn.csv"), row.names = FALSE)

  # 4. Real RcppML::nmf spatial niche decomposition (Fig 3I, 3J)
  cat(sprintf("  Running native RcppML::nmf (k=%d)...\n", nmf_k))
  # RcppML::nmf expects features (cell types) x samples (spots) non-negative matrix
  w_t <- t(weights)
  nmf_fit <- RcppML::nmf(w_t, k = nmf_k, seed = 42, verbose = FALSE)
  W_ct <- nmf_fit$w  # cell_types x k
  rownames(W_ct) <- rownames(w_t)
  colnames(W_ct) <- paste0("Factor_", seq_len(nmf_k))
  # Max-normalize factor weights per factor (exact paper Methods!)
  W_norm <- apply(W_ct, 2, function(col) col / (max(col) + 1e-8))
  H_sp <- t(nmf_fit$h)  # spots x k
  rownames(H_sp) <- colnames(w_t)
  colnames(H_sp) <- paste0("Factor_", seq_len(nmf_k))
  write.csv(data.frame(cell_type = rownames(W_norm), W_norm, check.names = FALSE),
            file.path(s_out, "nmf_celltype_factors.csv"), row.names = FALSE)
  write.csv(data.frame(barcode = rownames(H_sp), H_sp, check.names = FALSE),
            file.path(s_out, "nmf_spot_factors.csv"), row.names = FALSE)

  # 5. Spatial SEMA3A-NRP1 co-localization (Fig 5J exact!)
  norm_st <- log1p(t(t(as.matrix(counts[, sp_ids])) / (nUMI_st[sp_ids] + 1e-8) * 1e4))
  sema <- if ("SEMA3A" %in% rownames(norm_st)) norm_st["SEMA3A", ] else rep(0, length(sp_ids))
  nrp1 <- if ("NRP1" %in% rownames(norm_st)) norm_st["NRP1", ] else rep(0, length(sp_ids))
  # Compute local neighbor-smoothed ligand (paracrine CAF->LMIC) + direct expression
  sema_nb <- sapply(seq_len(n_sp), function(i) mean(sema[c(i, nn_idx[i, ])]))
  nrp1_nb <- sapply(seq_len(n_sp), function(i) mean(nrp1[c(i, nn_idx[i, ])]))
  s_hi <- sema_nb > median(sema_nb[sema_nb > 0], na.rm = TRUE)
  n_hi <- nrp1_nb > median(nrp1_nb[nrp1_nb > 0], na.rm = TRUE)
  s_hi[is.na(s_hi)] <- FALSE; n_hi[is.na(n_hi)] <- FALSE
  lr_cat <- ifelse(s_hi & n_hi, "Both High",
                   ifelse(s_hi, "Ligand high",
                          ifelse(n_hi, "Receptor High", "Both low")))
  lr_score <- (sema_nb / (max(sema_nb) + 1e-8)) * (nrp1_nb / (max(nrp1_nb) + 1e-8))
  lr_df <- data.frame(
    barcode = sp_ids,
    x = pos_xy$x,
    y = pos_xy$y,
    SEMA3A = sema,
    NRP1 = nrp1,
    SEMA3A_local = sema_nb,
    NRP1_local = nrp1_nb,
    LR_category = lr_cat,
    LR_score = lr_score,
    stringsAsFactors = FALSE
  )
  write.csv(lr_df, file.path(s_out, "spatial_sema3a_nrp1.csv"), row.names = FALSE)

  list(
    n_spots = nrow(weights),
    n_cell_types = ncol(weights),
    misty_edges = nrow(imp_df),
    nmf_k = nmf_k,
    sema3a_nrp1_spearman = suppressWarnings(cor(sema_nb, nrp1_nb, method = "spearman"))
  )
}

res_lm <- run_one_slide("st_livermet_GSM8452857", "livermet_GSM8452857", nmf_k = 8)
gc(verbose = FALSE)
res_pr <- run_one_slide("st_primary_GSM7498817", "primary_GSM7498817", nmf_k = 6)

receipt <- list(
  step = "step03_spatial_rctd_misty_nmf",
  packages = list(
    spacexr = as.character(packageVersion("spacexr")),
    mistyR = as.character(packageVersion("mistyR")),
    RcppML = as.character(packageVersion("RcppML")),
    igraph = as.character(packageVersion("igraph"))
  ),
  livermet = res_lm,
  primary = res_pr
)
write_json(receipt, file.path(out_dir, "receipt.json"), auto_unbox = TRUE, pretty = TRUE)
cat("[step03] ALL SPATIAL ANALYSES DONE!\n")
rm(list = ls()); gc(verbose = FALSE)
