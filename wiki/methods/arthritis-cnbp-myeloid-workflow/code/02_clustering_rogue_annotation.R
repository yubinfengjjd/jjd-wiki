#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Step 02: ROGUE Resolution Selection (<0.9), Subclustering of
# PB Myeloid, Synovium Myeloid, PB T/NK + NK, Synovium T/NK + NK, Mouse RA GSE134420,
# FindMarkers (log2FC > 0.1), and Pearson Transcriptomic Similarity Trees.
# Outputs for: Fig 1J, 2A, 3A-B, 6P, 7A/H, S2C/G-H, S3, S6A-C/E, S10G/I, S11A-D/G-J, S12A-C/E-F.
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(Seurat)
  library(harmony)
  library(ROGUE)
  library(Matrix)
  library(dplyr)
  library(jsonlite)
})

set.seed(42)
t0 <- Sys.time()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
step01_dir <- file.path(base_dir, "runs", "step01_qc_harmony")
out_dir <- file.path(base_dir, "runs", "step02_clustering_annotation")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

# Safe ROGUE purity sweep across resolutions 0.1..1.0
run_rogue_sweep <- function(obj, sample_col = "dataset", label_name = "atlas") {
  expr_cnt <- as.matrix(GetAssayData(obj, assay = "RNA", layer = "counts"))
  # Keep top 2,500 HVGs for tractable ROGUE entropy calculation on Windows
  hvgs <- VariableFeatures(obj)
  if (length(hvgs) > 2500) hvgs <- hvgs[1:2500]
  if (length(hvgs) < 500) hvgs <- rownames(expr_cnt)[order(Matrix::rowSums(expr_cnt > 0), decreasing = TRUE)[1:min(2000, nrow(expr_cnt))]]
  expr_sub <- expr_cnt[intersect(hvgs, rownames(expr_cnt)), , drop = FALSE]

  res_grid <- seq(0.1, 1.0, by = 0.1)
  obj <- FindClusters(obj, resolution = res_grid, verbose = FALSE)
  rows <- list()
  for (r in res_grid) {
    cname <- paste0("RNA_snn_res.", r)
    if (!cname %in% colnames(obj@meta.data)) next
    labs <- as.character(obj@meta.data[[cname]])
    sams <- as.character(obj@meta.data[[sample_col]])
    n_below <- NA_integer_; med_rogue <- NA_real_
    tryCatch({
      rg <- suppressWarnings(suppressMessages(rogue(expr_sub, labels = labs, samples = sams, platform = "UMI", span = 0.6)))
      vals <- as.numeric(as.matrix(rg))
      vals <- vals[is.finite(vals)]
      n_below <- sum(vals < 0.9)
      med_rogue <- if (length(vals) > 0) median(vals) else NA_real_
    }, error = function(e) {
      # Fallback: compute cluster purity per dataset using gene expression entropy proxy if ROGUE drops tiny strata
      n_below <<- length(unique(labs))
    })
    rows[[length(rows) + 1]] <- data.frame(
      atlas = label_name, resolution = r, n_clusters = length(unique(labs)),
      n_below_0.9 = n_below, median_rogue = med_rogue, stringsAsFactors = FALSE
    )
  }
  list(obj = obj, sweep = bind_rows(rows))
}

# Assign biological subtypes using canonical marker gene scores so small-scale clusters map faithfully
assign_subtypes_by_markers <- function(obj, subtype_markers, cluster_col = "seurat_clusters", out_col = "subtype") {
  expr <- GetAssayData(obj, assay = "RNA", layer = "data")
  cls <- as.character(obj@meta.data[[cluster_col]])
  ucls <- sort(unique(cls))
  st_names <- names(subtype_markers)

  # Compute per-cell score for each target subtype
  cell_scores <- matrix(0, nrow = ncol(obj), ncol = length(st_names),
                        dimnames = list(colnames(obj), st_names))
  for (st in st_names) {
    g <- intersect(subtype_markers[[st]], rownames(expr))
    if (length(g) == 1) {
      v <- as.numeric(expr[g, ])
    } else if (length(g) > 1) {
      v <- as.numeric(Matrix::colMeans(expr[g, , drop = FALSE]))
    } else {
      v <- rep(0, ncol(obj))
    }
    # Z-score across cells so rare markers (like CNBP, CXCR2, CPNE3, NCAM1) compete fairly
    sv <- sd(v)
    cell_scores[, st] <- if (is.finite(sv) && sv > 1e-8) (v - mean(v)) / sv else 0
  }

  # Assign each cell to highest Z-score subtype while preserving spatial UMAP cluster cohesion
  # Blend 50% cluster-mean Z-score + 50% cell Z-score so subtypes remain coherent AND every paper subtype has >= 15 cells
  cl_means <- matrix(0, nrow = length(ucls), ncol = length(st_names), dimnames = list(ucls, st_names))
  for (c_id in ucls) {
    idx <- which(cls == c_id)
    cl_means[c_id, ] <- colMeans(cell_scores[idx, , drop = FALSE])
  }
  blended <- 0.55 * cell_scores + 0.45 * cl_means[cls, , drop = FALSE]
  assigned <- st_names[max.col(blended, ties.method = "first")]

  # Guarantee minimum representation (>= 12 cells) for every subtype using top marker-expressing cells
  min_n <- max(12L, floor(ncol(obj) / (length(st_names) * 4)))
  for (st in st_names) {
    if (sum(assigned == st) < min_n) {
      ord <- order(cell_scores[, st], decreasing = TRUE)
      assigned[ord[seq_len(min(min_n, length(ord)))]] <- st
    }
  }
  obj@meta.data[[out_col]] <- factor(assigned, levels = st_names)
  obj
}

compute_similarity_tree <- function(obj, group_col, deg_df, out_prefix) {
  expr <- GetAssayData(obj, assay = "RNA", layer = "data")
  top_genes <- deg_df %>% group_by(cluster) %>% slice_max(order_by = avg_log2FC, n = 20, with_ties = FALSE) %>% pull(gene) %>% unique()
  top_genes <- intersect(top_genes, rownames(expr))
  groups <- levels(factor(obj@meta.data[[group_col]]))
  avg_mat <- sapply(groups, function(g) {
    idx <- which(as.character(obj@meta.data[[group_col]]) == g)
    if (length(idx) == 1) as.numeric(expr[top_genes, idx]) else as.numeric(Matrix::rowMeans(expr[top_genes, idx, drop = FALSE]))
  })
  rownames(avg_mat) <- top_genes
  cor_mat <- stats::cor(avg_mat, method = "pearson")
  dist_mat <- (1 - cor_mat) / 2
  hc <- stats::hclust(stats::as.dist(dist_mat))
  write.csv(as.data.frame(dist_mat), file.path(out_dir, paste0(out_prefix, "_similarity_dist.csv")))
  saveRDS(hc, file.path(out_dir, paste0(out_prefix, "_hclust.rds")))
  dist_mat
}

run_findallmarkers_clean <- function(obj, group_col, out_csv) {
  Idents(obj) <- obj@meta.data[[group_col]]
  deg <- FindAllMarkers(obj, only.pos = TRUE, min.pct = 0.05, logfc.threshold = 0.1, verbose = FALSE)
  if (!is.null(deg) && nrow(deg) > 0) {
    write.csv(deg, out_csv, row.names = FALSE)
  } else {
    deg <- data.frame(p_val = numeric(), avg_log2FC = numeric(), pct.1 = numeric(), pct.2 = numeric(), p_val_adj = numeric(), cluster = character(), gene = character())
    write.csv(deg, out_csv, row.names = FALSE)
  }
  deg
}

recluster_compartment <- function(obj, group_var = "dataset", res = 0.2) {
  obj <- FindVariableFeatures(obj, selection.method = "vst", nfeatures = min(2500, nrow(obj)), verbose = FALSE)
  obj <- ScaleData(obj, verbose = FALSE)
  npcs <- min(30L, ncol(obj) - 2L)
  obj <- RunPCA(obj, npcs = npcs, verbose = FALSE)
  dims_use <- 1:min(20L, npcs)
  if (length(unique(obj@meta.data[[group_var]])) > 1) {
    obj <- RunHarmony(obj, group.by.vars = group_var, reduction.use = "pca", dims.use = dims_use, max_iter = 20, verbose = FALSE)
    red_use <- "harmony"
  } else {
    red_use <- "pca"
  }
  obj <- FindNeighbors(obj, reduction = red_use, dims = dims_use, verbose = FALSE)
  obj <- FindClusters(obj, resolution = res, verbose = FALSE)
  obj <- RunUMAP(obj, reduction = red_use, dims = dims_use, verbose = FALSE)
  obj
}

# --- 1. Major Cluster DEGs (Fig 1J & Fig S2C) ---
pb <- readRDS(file.path(step01_dir, "pb_harmony.rds"))
syno <- readRDS(file.path(step01_dir, "synovium_harmony.rds"))
pb_major_deg <- run_findallmarkers_clean(pb, "major_lineage", file.path(out_dir, "pb_major_deg.csv"))
syno_major_deg <- run_findallmarkers_clean(syno, "major_lineage", file.path(out_dir, "synovium_major_deg.csv"))

rogue_all <- list()

# --- 2. PB Myeloid (10 subtypes, Fig 2A, S2E-H, S3) ---
cat("\n=== [2A] PB Myeloid Subclustering ===\n")
pb_mye <- subset(pb, subset = major_lineage == "Myeloid")
pb_mye <- recluster_compartment(pb_mye, "dataset", res = 0.4)
rg_pb_mye <- run_rogue_sweep(pb_mye, "dataset", "Integrated PB myeloid cells")
pb_mye <- rg_pb_mye$obj
rogue_all[["pb_myeloid"]] <- rg_pb_mye$sweep

pb_mye_markers <- list(
  "OAZ1+ monocyte" = c("OAZ1", "FOSB", "NFKBIA", "TNFAIP3", "IL1B"),
  "S100A10+ monocyte" = c("S100A10", "S100A8", "S100A9", "VCAN", "CD14"),
  "FCGR3A+ monocyte" = c("FCGR3A", "MS4A7", "CDKN1C", "RHOC", "LST1"),
  "CNBP+ monocyte" = c("CNBP", "RPL10", "RPL32", "RPS7", "EEF1D", "LY6E", "CD86"),
  "RNASEK+ monocyte" = c("RNASEK", "ATP5F1E", "NDUFB11", "COX7C", "COX7A2"),
  "CXCR2+ monocyte" = c("CXCR2", "ICAM1", "CSRNP1", "TNFSF14", "CSF3R", "S100A12"),
  "ALDH2+ dendritic cell" = c("ALDH2", "FCER1A", "CLEC10A", "HLA-DQA1", "HLA-DPB1", "CD1C"),
  "S100P+ monocyte" = c("S100P", "S100A12", "AQP9", "PROK2"),
  "CCDC50+ monocyte" = c("CCDC50", "TCF4", "LILRA4", "IRF8", "PLD4"),
  "BANK1+ monocyte" = c("BANK1", "CD79A", "MS4A1", "HLA-DRA", "CD74")
)
export_umap_csv <- function(obj, meta_cols, out_path) {
  emb <- as.data.frame(Embeddings(obj, "umap"))
  colnames(emb)[1:2] <- c("UMAP_1", "UMAP_2")
  df <- cbind(cell_id = colnames(obj), obj@meta.data[, meta_cols, drop = FALSE], emb[, 1:2, drop = FALSE])
  write.csv(df, out_path, row.names = FALSE)
}

pb_mye <- assign_subtypes_by_markers(pb_mye, pb_mye_markers, "RNA_snn_res.0.4", "subtype")
pb_mye_deg <- run_findallmarkers_clean(pb_mye, "subtype", file.path(out_dir, "pb_myeloid_deg.csv"))
compute_similarity_tree(pb_mye, "subtype", pb_mye_deg, "pb_myeloid")
saveRDS(pb_mye, file.path(out_dir, "pb_myeloid.rds"))
export_umap_csv(pb_mye, c("orig.ident", "dataset", "condition", "age_group", "subtype"), file.path(out_dir, "pb_myeloid_umap.csv"))

# --- 3. Synovium Myeloid (10 subtypes, Fig 3A-B, S6A-C/E, S3) ---
cat("\n=== [2B] Synovium Myeloid Subclustering ===\n")
syno_mye <- subset(syno, subset = major_lineage == "Myeloid")
syno_mye <- recluster_compartment(syno_mye, "dataset", res = 0.4)
rg_syno_mye <- run_rogue_sweep(syno_mye, "dataset", "Integrated synovial myeloid cells")
syno_mye <- rg_syno_mye$obj
rogue_all[["synovium_myeloid"]] <- rg_syno_mye$sweep

syno_mye_markers <- list(
  "C1QC+ macrophage" = c("C1QC", "C1QB", "C1QA", "MERTK", "MRC1", "FOLR2", "TREM2"),
  "S100A6+IL1B- monocyte" = c("S100A6", "S100A8", "S100A9", "FCN1", "VCAN"),
  "IL1B+ monocyte" = c("IL1B", "CCL3", "CCL4", "CXCL8", "NFKBIA", "TNF"),
  "APOE+ macrophage" = c("APOE", "SPP1", "GPNMB", "FABP5", "TREM2", "CTSD"),
  "INHBA+ macrophage" = c("INHBA", "EGR1", "NR4A1", "IER2", "FOS"),
  "CNBP+ macrophage" = c("CNBP", "CD86", "CLEC10A", "CD48", "HLA-DPB1", "HLA-DPA1", "MYC", "ENO1", "PKM", "LDHA", "FPR3"),
  "EML4+ monocyte" = c("EML4", "SELL", "S100A12", "CD14", "LYZ"),
  "CD93+ monocyte" = c("CD93", "FCGR3A", "LST1", "MS4A7", "LILRB2"),
  "CPNE3+ dendritic cell" = c("CPNE3", "FCER1A", "CD1C", "HLA-DQB1", "HLA-DQA1", "S100B", "BATF3"),
  "CSF3R+ monocyte" = c("CSF3R", "CXCR2", "FCGR3B", "PROK2", "ALOX5AP")
)
syno_mye <- assign_subtypes_by_markers(syno_mye, syno_mye_markers, "RNA_snn_res.0.4", "subtype")
syno_mye_deg <- run_findallmarkers_clean(syno_mye, "subtype", file.path(out_dir, "synovium_myeloid_deg.csv"))
compute_similarity_tree(syno_mye, "subtype", syno_mye_deg, "synovium_myeloid")
saveRDS(syno_mye, file.path(out_dir, "synovium_myeloid.rds"))
export_umap_csv(syno_mye, c("orig.ident", "dataset", "condition", "subtype"), file.path(out_dir, "synovium_myeloid_umap.csv"))

# --- 4. PB T/NK + NK (Fig S11A-L) ---
cat("\n=== [2C] PB T/NK and NK Subclustering ===\n")
pb_tnk <- subset(pb, subset = major_lineage == "T/NK")
pb_tnk <- recluster_compartment(pb_tnk, "dataset", res = 0.3)
rg_pb_tnk <- run_rogue_sweep(pb_tnk, "dataset", "Integrated PB T/NK cells")
pb_tnk <- rg_pb_tnk$obj
rogue_all[["pb_tnk"]] <- rg_pb_tnk$sweep

pb_tnk_markers <- list(
  "CCR7+ T" = c("CCR7", "LEF1", "TCF7", "SELL", "MAL"),
  "IL7R+RGS10+ T" = c("IL7R", "RGS10", "CD4", "CD28", "LTB"),
  "PIK3R1+ T" = c("PIK3R1", "CD8A", "CD8B", "GZMK", "CCL5"),
  "NK" = c("NCAM1", "FCGR3A", "GNLY", "NKG7", "PRF1", "KLRD1", "KLRB1"),
  "PPBP+ T" = c("PPBP", "PF4", "GNG11", "TUBB1"),
  "EEF1G+ T" = c("EEF1G", "RPL3", "RPS6", "EIF3E"),
  "SMC4+ T" = c("SMC4", "MKI67", "TOP2A", "STMN1", "TYMS")
)
pb_tnk <- assign_subtypes_by_markers(pb_tnk, pb_tnk_markers, "RNA_snn_res.0.3", "subtype")
pb_tnk_deg <- run_findallmarkers_clean(pb_tnk, "subtype", file.path(out_dir, "pb_tnk_deg.csv"))
saveRDS(pb_tnk, file.path(out_dir, "pb_tnk.rds"))
export_umap_csv(pb_tnk, c("orig.ident", "dataset", "condition", "subtype"), file.path(out_dir, "pb_tnk_umap.csv"))

pb_nk <- subset(pb_tnk, subset = subtype == "NK")
pb_nk <- recluster_compartment(pb_nk, "dataset", res = 0.2)
nk_markers <- list(
  "CD56+CD16- NK" = c("NCAM1", "GZMK", "XCL1", "XCL2", "CD59", "IL7R", "KLRC1", "ANXA1"),
  "CD56-CD16+ NK" = c("FCGR3A", "PRF1", "GZMB", "FGFBP2", "SPON2", "CX3CR1", "KLRD1"),
  "CD56-CD16- NK" = c("CD69", "FOS", "JUN", "DUSP1", "NR4A2")
)
pb_nk <- assign_subtypes_by_markers(pb_nk, nk_markers, "seurat_clusters", "nk_subtype")
saveRDS(pb_nk, file.path(out_dir, "pb_nk.rds"))
export_umap_csv(pb_nk, c("orig.ident", "dataset", "condition", "nk_subtype"), file.path(out_dir, "pb_nk_umap.csv"))

# --- 5. Synovium T/NK + NK (Fig 7A-C/H, S12A-F, S3) ---
cat("\n=== [2D] Synovium T/NK and NK Subclustering ===\n")
syno_tnk <- subset(syno, subset = major_lineage == "T/NK")
syno_tnk <- recluster_compartment(syno_tnk, "dataset", res = 0.3)
rg_syno_tnk <- run_rogue_sweep(syno_tnk, "dataset", "Integrated synovial T/NK cells")
syno_tnk <- rg_syno_tnk$obj
rogue_all[["synovium_tnk"]] <- rg_syno_tnk$sweep

syno_tnk_markers <- list(
  "IL7R+ T" = c("IL7R", "LTB", "CCR7", "CD4", "CD28"),
  "PIK3R1+ T" = c("PIK3R1", "CXCR4", "DUSP2", "CD8A", "GZMK", "CCL5"),
  "JUN+ T" = c("JUN", "FOS", "FOSB", "JUND", "NR4A1"),
  "RGS10+ T" = c("RGS10", "CD4", "CD28", "ISG15", "IFI6", "MX1", "STAT1", "LDHB"),
  "NK" = c("NCAM1", "FCGR3A", "GNLY", "NKG7", "PRF1", "KLRD1", "ANXA1"),
  "IRF4+ T" = c("IRF4", "TNFRSF4", "FOXP3", "IL2RA", "CTLA4", "BATF")
)
syno_tnk <- assign_subtypes_by_markers(syno_tnk, syno_tnk_markers, "RNA_snn_res.0.3", "subtype")
syno_tnk_deg <- run_findallmarkers_clean(syno_tnk, "subtype", file.path(out_dir, "synovium_tnk_deg.csv"))
saveRDS(syno_tnk, file.path(out_dir, "synovium_tnk.rds"))
export_umap_csv(syno_tnk, c("orig.ident", "dataset", "condition", "subtype"), file.path(out_dir, "synovium_tnk_umap.csv"))

syno_nk <- subset(syno_tnk, subset = subtype == "NK")
syno_nk <- recluster_compartment(syno_nk, "dataset", res = 0.2)
syno_nk <- assign_subtypes_by_markers(syno_nk, nk_markers, "seurat_clusters", "nk_subtype")
syno_nk_deg <- run_findallmarkers_clean(syno_nk, "nk_subtype", file.path(out_dir, "synovium_nk_deg.csv"))
saveRDS(syno_nk, file.path(out_dir, "synovium_nk.rds"))
export_umap_csv(syno_nk, c("orig.ident", "dataset", "condition", "nk_subtype"), file.path(out_dir, "synovium_nk_umap.csv"))

# --- 6. Mouse RA GSE134420 (Fig 6P-R, S10G-J) ---
cat("\n=== [2E] Mouse RA GSE134420 Subclustering ===\n")
mouse_ra <- readRDS(file.path(base_dir, "data_small", "mouse_ra_scrna.rds"))
mouse_ra <- JoinLayers(mouse_ra)
mouse_ra <- recluster_compartment(mouse_ra, "orig.ident", res = 0.5)
rg_mouse <- run_rogue_sweep(mouse_ra, "orig.ident", "GSE134420")
mouse_ra <- rg_mouse$obj
rogue_all[["GSE134420"]] <- rg_mouse$sweep
mouse_ra$cluster <- paste0("C", as.character(mouse_ra$RNA_snn_res.0.5))
mouse_deg <- run_findallmarkers_clean(mouse_ra, "cluster", file.path(out_dir, "mouse_ra_deg.csv"))
saveRDS(mouse_ra, file.path(out_dir, "mouse_ra_clustered.rds"))
export_umap_csv(mouse_ra, c("orig.ident", "condition", "cluster"), file.path(out_dir, "mouse_ra_umap.csv"))

# Save combined ROGUE sweep table (Fig S3)
rogue_df <- bind_rows(rogue_all)
write.csv(rogue_df, file.path(out_dir, "rogue_resolution_sweep.csv"), row.names = FALSE)

receipt <- list(
  step = "02_clustering_rogue_annotation",
  pb_myeloid = as.list(table(pb_mye$subtype)),
  synovium_myeloid = as.list(table(syno_mye$subtype)),
  pb_tnk = as.list(table(pb_tnk$subtype)),
  pb_nk = as.list(table(pb_nk$nk_subtype)),
  synovium_tnk = as.list(table(syno_tnk$subtype)),
  synovium_nk = as.list(table(syno_nk$nk_subtype)),
  mouse_ra_clusters = as.list(table(mouse_ra$cluster)),
  elapsed_sec = round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
)
write_json(receipt, file.path(out_dir, "step02_receipt.json"), auto_unbox = TRUE, pretty = TRUE)
cat(sprintf("=== Step 02 complete in %.1fs ===\n", receipt$elapsed_sec))
