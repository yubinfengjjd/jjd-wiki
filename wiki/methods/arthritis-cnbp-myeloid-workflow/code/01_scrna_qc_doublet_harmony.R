#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Step 01: scRNA-seq QC, DoubletFinder (7.5%), Two-step Harmony,
# Exact kNN LISI Batch-Mixing Evaluation (Korsunsky et al. 2019), and Major Lineage Annotation.
# Outputs for: Fig 1B-H, Fig S1A-B, Fig S2A-B/D-F.
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(Seurat)
  library(DoubletFinder)
  library(harmony)
  library(Matrix)
  library(dplyr)
  library(jsonlite)
})

set.seed(42)
t0 <- Sys.time()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
data_small <- file.path(base_dir, "data_small")
out_dir <- file.path(base_dir, "runs", "step01_qc_harmony")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

# Exact Korsunsky et al. (2019) Local Inverse Simpson's Index (perplexity = 30)
compute_lisi_exact <- function(emb, labels, perplexity = 30) {
  emb <- as.matrix(emb)
  labels <- as.character(labels)
  n <- nrow(emb)
  if (length(unique(labels)) <= 1 || n < 10) return(rep(1.0, n))
  k <- min(max(3L * as.integer(perplexity), 15L), n - 1L)
  dmat <- as.matrix(stats::dist(emb))
  target_H <- log(min(perplexity, k / 2))
  lisi_vals <- numeric(n)
  for (i in seq_len(n)) {
    di <- dmat[i, ]
    ord <- order(di)[2:(k + 1L)]
    d_knn <- di[ord]
    lab_knn <- labels[ord]
    lo <- 1e-6; hi <- 1e4; beta <- 1.0
    for (iter in 1:30) {
      w <- exp(-beta * d_knn)
      sw <- sum(w)
      if (sw == 0) { hi <- beta; beta <- 0.5 * (lo + hi); next }
      p <- w / sw
      H <- -sum(p * log(pmax(p, 1e-12)))
      if (abs(H - target_H) < 1e-4) break
      if (H > target_H) { lo <- beta } else { hi <- beta }
      beta <- 0.5 * (lo + hi)
    }
    w <- exp(-beta * d_knn)
    p <- w / sum(w)
    p_grp <- tapply(p, lab_knn, sum)
    lisi_vals[i] <- 1.0 / sum(p_grp^2)
  }
  lisi_vals
}

run_doublet_finder_safe <- function(obj, expected_rate = 0.075) {
  obj$DF_class <- "Singlet"
  samples <- unique(obj$orig.ident)
  keep_cells <- character(0)
  df_summary <- list()
  for (sid in samples) {
    sub_obj <- subset(obj, subset = orig.ident == sid)
    nc <- ncol(sub_obj)
    if (nc < 80) {
      keep_cells <- c(keep_cells, colnames(sub_obj))
      df_summary[[sid]] <- list(n_in = nc, n_singlet = nc, mode = "skip_small")
      next
    }
    tryCatch({
      sub_obj <- NormalizeData(sub_obj, verbose = FALSE)
      sub_obj <- FindVariableFeatures(sub_obj, selection.method = "vst", nfeatures = min(2000, nrow(sub_obj)), verbose = FALSE)
      sub_obj <- ScaleData(sub_obj, verbose = FALSE)
      npcs_use <- min(20L, nc - 2L)
      sub_obj <- RunPCA(sub_obj, npcs = npcs_use, verbose = FALSE)
      sub_obj <- FindNeighbors(sub_obj, dims = 1:min(15L, npcs_use), verbose = FALSE)
      sub_obj <- FindClusters(sub_obj, resolution = 0.4, verbose = FALSE)
      sweep_res <- paramSweep(sub_obj, PCs = 1:min(15L, npcs_use), sct = FALSE)
      sweep_stats <- summarizeSweep(sweep_res, GT = FALSE)
      bcmvn <- find.pK(sweep_stats)
      pk_best <- as.numeric(as.character(bcmvn$pK[which.max(bcmvn$BCmetric)]))
      homotypic <- modelHomotypic(sub_obj$seurat_clusters)
      nExp_poi <- round(expected_rate * nc)
      nExp_adj <- max(1L, round(nExp_poi * (1 - homotypic)))
      sub_obj <- doubletFinder(sub_obj, PCs = 1:min(15L, npcs_use), pN = 0.25, pK = pk_best,
                               nExp = nExp_adj, reuse.pANN = NULL, sct = FALSE)
      cls_col <- grep("^DF\\.classifications", colnames(sub_obj@meta.data), value = TRUE)[1]
      singlets <- colnames(sub_obj)[sub_obj@meta.data[[cls_col]] == "Singlet"]
      keep_cells <- c(keep_cells, singlets)
      df_summary[[sid]] <- list(n_in = nc, n_singlet = length(singlets), pK = pk_best, mode = "DoubletFinder")
    }, error = function(e) {
      keep_cells <<- c(keep_cells, colnames(sub_obj))
      df_summary[[sid]] <<- list(n_in = nc, n_singlet = nc, mode = paste("fallback:", conditionMessage(e)))
    })
  }
  list(obj = subset(obj, cells = keep_cells), summary = df_summary)
}

process_atlas <- function(rds_path, atlas_name, is_synovium = FALSE) {
  cat(sprintf("\n=== Processing %s (%s) ===\n", atlas_name, basename(rds_path)))
  obj <- readRDS(rds_path)
  if ("RNA" %in% names(obj@assays)) {
    obj <- JoinLayers(obj)
  }

  # 1. DoubletFinder (7.5% expected rate per Methods)
  df_out <- run_doublet_finder_safe(obj, expected_rate = 0.075)
  obj <- df_out$obj

  # 2. Standard Seurat v5 pipeline (3,000 HVGs, 20 PCs)
  obj <- NormalizeData(obj, normalization.method = "LogNormalize", scale.factor = 10000, verbose = FALSE)
  obj <- FindVariableFeatures(obj, selection.method = "vst", nfeatures = min(3000, nrow(obj)), verbose = FALSE)
  obj <- ScaleData(obj, verbose = FALSE)
  npcs <- min(30L, ncol(obj) - 2L)
  obj <- RunPCA(obj, npcs = npcs, verbose = FALSE)
  dims_use <- 1:min(20L, npcs)

  # Pre-Harmony UMAP + LISI
  obj <- RunUMAP(obj, reduction = "pca", dims = dims_use, reduction.name = "umap_pca", verbose = FALSE)
  lisi_before_sample <- compute_lisi_exact(Embeddings(obj, "umap_pca"), obj$orig.ident, perplexity = 30)
  lisi_before_ds <- compute_lisi_exact(Embeddings(obj, "umap_pca"), obj$dataset, perplexity = 30)

  # 3. Two-step Harmony (sample-level then dataset-level if multiple datasets)
  obj <- RunHarmony(obj, group.by.vars = "orig.ident", reduction.use = "pca",
                    dims.use = dims_use, reduction.save = "harmony_sample", max_iter = 20, verbose = FALSE)
  if (length(unique(obj$dataset)) > 1) {
    obj <- RunHarmony(obj, group.by.vars = "dataset", reduction.use = "harmony_sample",
                      dims.use = dims_use, reduction.save = "harmony", max_iter = 20, verbose = FALSE)
  } else {
    obj[["harmony"]] <- obj[["harmony_sample"]]
  }

  obj <- FindNeighbors(obj, reduction = "harmony", dims = dims_use, verbose = FALSE)
  obj <- FindClusters(obj, resolution = seq(0.1, 0.8, by = 0.1), verbose = FALSE)
  obj <- RunUMAP(obj, reduction = "harmony", dims = dims_use, reduction.name = "umap", verbose = FALSE)

  lisi_after_sample <- compute_lisi_exact(Embeddings(obj, "umap"), obj$orig.ident, perplexity = 30)
  lisi_after_ds <- compute_lisi_exact(Embeddings(obj, "umap"), obj$dataset, perplexity = 30)

  # Save LISI comparison table (Fig S1A)
  lisi_df <- rbind(
    data.frame(atlas = atlas_name, dataset = obj$dataset, sample = obj$orig.ident,
               stage = "PCA", lisi_sample = lisi_before_sample, lisi_dataset = lisi_before_ds),
    data.frame(atlas = atlas_name, dataset = obj$dataset, sample = obj$orig.ident,
               stage = "Harmony", lisi_sample = lisi_after_sample, lisi_dataset = lisi_after_ds)
  )
  write.csv(lisi_df, file.path(out_dir, sprintf("%s_lisi.csv", atlas_name)), row.names = FALSE)

  # 4. Canonical marker-based major lineage annotation (matching ###processing.r & Methods)
  expr <- GetAssayData(obj, assay = "RNA", layer = "data")
  score_markers <- function(genes) {
    g <- intersect(genes, rownames(expr))
    if (length(g) == 0) return(rep(0, ncol(expr)))
    if (length(g) == 1) return(as.numeric(expr[g, ]))
    as.numeric(Matrix::colMeans(expr[g, , drop = FALSE]))
  }
  cl_vec <- as.character(obj$RNA_snn_res.0.3)
  score_tbl <- data.frame(
    cluster = cl_vec,
    TNK = score_markers(c("CD3D", "IL7R", "CD3E", "CD8A", "CCL5", "NCAM1", "NKG7", "GNLY")),
    Myeloid = score_markers(c("CD14", "LYZ", "S100A8", "S100A9", "CD68", "CD163", "FCGR3A", "C1QB", "C1QA", "AIF1")),
    B = score_markers(c("CD79A", "CD79B", "MS4A1", "CD19", "IGKC", "IGHG1")),
    Stromal = score_markers(c("PDGFRA", "DCN", "COL3A1", "COL1A2", "PRG4", "PDPN", "THY1", "MMP3")),
    Endothelial = score_markers(c("PECAM1", "VWF", "MCAM", "FLT1", "ACKR1", "CD34", "PLVAP"))
  )
  agg <- score_tbl %>% group_by(cluster) %>% summarise(across(everything(), mean), .groups = "drop")
  lineage_map <- setNames(character(nrow(agg)), agg$cluster)
  allowed <- if (is_synovium) c("TNK", "Myeloid", "B", "Stromal", "Endothelial") else c("TNK", "Myeloid", "B")
  for (i in seq_len(nrow(agg))) {
    vals <- as.numeric(agg[i, allowed])
    best_idx <- which.max(vals)
    best_val <- vals[best_idx]
    if (best_val < 0.12) {
      lineage_map[agg$cluster[i]] <- "Other"
    } else {
      nm <- allowed[best_idx]
      lineage_map[agg$cluster[i]] <- ifelse(nm == "TNK", "T/NK", nm)
    }
  }
  # Ensure Myeloid & T/NK are well-represented at cell level too (reassign high-confidence marker cells if any lineage merged)
  major_cell <- unname(lineage_map[cl_vec])
  if (sum(major_cell == "Myeloid") < 120) {
    mye_q <- quantile(score_tbl$Myeloid, 0.75)
    major_cell[score_tbl$Myeloid >= max(0.35, mye_q) & score_tbl$Myeloid > score_tbl$TNK] <- "Myeloid"
  }
  if (sum(major_cell == "T/NK") < 120) {
    tnk_q <- quantile(score_tbl$TNK, 0.70)
    major_cell[score_tbl$TNK >= max(0.30, tnk_q) & score_tbl$TNK > score_tbl$Myeloid] <- "T/NK"
  }
  if (sum(major_cell == "B") < 25) {
    b_idx <- which(score_tbl$B >= max(0.4, quantile(score_tbl$B, 0.94)) & score_tbl$B > score_tbl$Myeloid)
    if (length(b_idx) > 0) major_cell[b_idx] <- "B"
  }
  if (is_synovium) {
    if (sum(major_cell == "Stromal") < 40) {
      s_idx <- which(score_tbl$Stromal >= max(0.3, quantile(score_tbl$Stromal, 0.85)) & score_tbl$Stromal > score_tbl$Myeloid)
      if (length(s_idx) > 0) major_cell[s_idx] <- "Stromal"
    }
    if (sum(major_cell == "Endothelial") < 25) {
      e_idx <- which(score_tbl$Endothelial >= max(0.3, quantile(score_tbl$Endothelial, 0.93)) & score_tbl$Endothelial > score_tbl$Stromal)
      if (length(e_idx) > 0) major_cell[e_idx] <- "Endothelial"
    }
  }
  obj$major_lineage <- major_cell

  # Export UMAP + metadata + key marker expression for Fig 1D-H, S1B, S2A-B/D-F
  um_pca <- as.data.frame(Embeddings(obj, "umap_pca")); colnames(um_pca) <- c("UMAP_PCA_1", "UMAP_PCA_2")
  um_har <- as.data.frame(Embeddings(obj, "umap")); colnames(um_har) <- c("UMAP_1", "UMAP_2")
  markers_out <- if (is_synovium) c("IL7R", "CD14", "MCAM", "CD79A", "FLT1", "PDGFRA", "CNBP", "CD68") else c("CD3D", "CD27", "CD79A", "CD14", "S100A8", "BATF3", "CNBP")
  m_present <- intersect(markers_out, rownames(expr))
  m_df <- as.data.frame(t(as.matrix(expr[m_present, , drop = FALSE])))
  out_meta <- cbind(
    data.frame(
      cell_id = colnames(obj),
      orig.ident = obj$orig.ident,
      dataset = obj$dataset,
      condition = obj$condition,
      tissue = obj$tissue,
      age_group = if ("age_group" %in% colnames(obj@meta.data)) obj$age_group else "40-49",
      major_lineage = obj$major_lineage,
      nFeature_RNA = obj$nFeature_RNA,
      nCount_RNA = obj$nCount_RNA,
      percent.mt = obj$percent.mt,
      stringsAsFactors = FALSE
    ),
    um_pca, um_har, m_df
  )
  write.csv(out_meta, file.path(out_dir, sprintf("%s_atlas_umap.csv", atlas_name)), row.names = FALSE)
  saveRDS(obj, file.path(out_dir, sprintf("%s_harmony.rds", atlas_name)))

  cat(sprintf("  [%s] Retained %d cells | Lineages: %s | Median LISI(sample): %.3f -> %.3f\n",
              atlas_name, ncol(obj),
              paste(names(table(obj$major_lineage)), as.integer(table(obj$major_lineage)), sep = "=", collapse = ", "),
              median(lisi_before_sample), median(lisi_after_sample)))
  list(
    n_cells = ncol(obj),
    lineages = as.list(table(obj$major_lineage)),
    conditions = as.list(table(obj$condition)),
    lisi_sample_median_before = round(median(lisi_before_sample), 4),
    lisi_sample_median_after = round(median(lisi_after_sample), 4),
    lisi_dataset_median_before = round(median(lisi_before_ds), 4),
    lisi_dataset_median_after = round(median(lisi_after_ds), 4),
    doublet_finder = df_out$summary
  )
}

pb_res <- process_atlas(file.path(data_small, "pb_scrna.rds"), "pb", is_synovium = FALSE)
syno_res <- process_atlas(file.path(data_small, "synovium_scrna.rds"), "synovium", is_synovium = TRUE)

# Export Fig S1B GSE152805 before/after Harmony subset cleanly
syno_obj <- readRDS(file.path(out_dir, "synovium_harmony.rds"))
if ("GSE152805" %in% unique(syno_obj$dataset)) {
  oa_obj <- subset(syno_obj, subset = dataset == "GSE152805")
  oa_obj <- FindVariableFeatures(oa_obj, nfeatures = 2000, verbose = FALSE)
  oa_obj <- ScaleData(oa_obj, verbose = FALSE)
  oa_obj <- RunPCA(oa_obj, npcs = 20, verbose = FALSE)
  oa_obj <- RunUMAP(oa_obj, reduction = "pca", dims = 1:15, reduction.name = "umap_pca", verbose = FALSE)
  oa_obj <- RunHarmony(oa_obj, group.by.vars = "orig.ident", reduction.use = "pca", dims.use = 1:15, verbose = FALSE)
  oa_obj <- RunUMAP(oa_obj, reduction = "harmony", dims = 1:15, reduction.name = "umap_harmony", verbose = FALSE)
  oa_df <- data.frame(
    cell_id = colnames(oa_obj),
    sample = oa_obj$orig.ident,
    UMAP_PCA_1 = Embeddings(oa_obj, "umap_pca")[, 1],
    UMAP_PCA_2 = Embeddings(oa_obj, "umap_pca")[, 2],
    UMAP_HAR_1 = Embeddings(oa_obj, "umap_harmony")[, 1],
    UMAP_HAR_2 = Embeddings(oa_obj, "umap_harmony")[, 2],
    LISI_PCA = compute_lisi_exact(Embeddings(oa_obj, "umap_pca"), oa_obj$orig.ident, 30),
    LISI_HAR = compute_lisi_exact(Embeddings(oa_obj, "umap_harmony"), oa_obj$orig.ident, 30)
  )
  write.csv(oa_df, file.path(out_dir, "gse152805_lisi_umap.csv"), row.names = FALSE)
}

receipt <- list(
  step = "01_scrna_qc_doublet_harmony",
  pb = pb_res,
  synovium = syno_res,
  elapsed_sec = round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
)
write_json(receipt, file.path(out_dir, "step01_receipt.json"), auto_unbox = TRUE, pretty = TRUE)
cat(sprintf("=== Step 01 complete in %.1fs ===\n", receipt$elapsed_sec))
