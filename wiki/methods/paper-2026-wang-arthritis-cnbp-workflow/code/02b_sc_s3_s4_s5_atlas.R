#!/usr/bin/env Rscript
# Item #133 Stage 5 Wave 1 — S3 (Cross-dataset Harmony), S4 (Major/Myeloid/TNK/NK Subclustering + ROGUE + Top20 Pearson Trees),
# and S5 (Ro/e + Donor-level Proportions + Paired/Clustered Permutation).
# Zero hardcoded paths: uses WORK_ROOT env var or current working directory.

suppressPackageStartupMessages({
  library(Seurat)
  library(harmony)
  library(lisi)
  library(tibble)
  library(dplyr)
  library(ROGUE)
  library(data.table)
  library(Matrix)
})

options(future.globals.maxSize = 64 * 1024^3)
set.seed(42)

WORK_ROOT <- Sys.getenv("WORK_ROOT", unset = getwd())
QC_DIR    <- file.path(WORK_ROOT, "qc_rds")
FULL_DIR  <- file.path(WORK_ROOT, "atlas_full")
OUT_DIR   <- file.path(WORK_ROOT, "transfer_wave1")
dir.create(FULL_DIR, recursive = TRUE, showWarnings = FALSE)
dir.create(OUT_DIR, recursive = TRUE, showWarnings = FALSE)

get_data_mat <- function(seu) {
  if (inherits(seu[["RNA"]], "Assay5")) {
    LayerData(seu, assay = "RNA", layer = "data")
  } else {
    GetAssayData(seu, assay = "RNA", slot = "data")
  }
}

# Aggregate S2 doublet rates & S3 intra-dataset LISI tables
agg_qc_tables <- function() {
  df_files <- list.files(QC_DIR, pattern = "_doublets\\.tsv$", full.names = TRUE)
  if (length(df_files) > 0) {
    dt_df <- rbindlist(lapply(df_files, fread), fill = TRUE)
    fwrite(dt_df, file.path(OUT_DIR, "doublet_rates.tsv"), sep = "\t")
    message(sprintf("[AGG] doublet_rates.tsv: %d samples", nrow(dt_df)))
  }
  lisi_files <- list.files(QC_DIR, pattern = "_lisi\\.tsv$", full.names = TRUE)
  if (length(lisi_files) > 0) {
    dt_lisi <- rbindlist(lapply(lisi_files, fread), fill = TRUE)
    # Summary per dataset & stage
    dt_sum <- dt_lisi[, .(
      n_cells = .N,
      median_iLISI = round(median(iLISI, na.rm = TRUE), 4),
      mean_iLISI = round(mean(iLISI, na.rm = TRUE), 4),
      iqr_iLISI = round(IQR(iLISI, na.rm = TRUE), 4)
    ), by = .(dataset, stage)]
    fwrite(dt_sum, file.path(OUT_DIR, "lisi_summary.tsv"), sep = "\t")
    # Also save downsampled cell-level LISI (up to 2000/dataset/stage) for SFig 1A violin/boxplot
    dt_sub <- dt_lisi[, .SD[sample(.N, min(.N, 2000L))], by = .(dataset, stage)]
    fwrite(dt_sub, file.path(OUT_DIR, "lisi_cells_thin.tsv"), sep = "\t")
    message(sprintf("[AGG] lisi_summary.tsv: %d rows", nrow(dt_sum)))
  }
}

# Build slimmed Iron Law 5 object (metadata + umap + key marker expression)
make_thin_rds <- function(seu, extra_genes = character(0)) {
  key_genes <- unique(c(
    "CD3D", "CD4", "CD8A", "IL7R", "CCR5", "CD69", "CD27", "PTPRC", "CCL5", "CXCR4",
    "NCAM1", "FCGR3A", "NKG7", "GNLY", "KLRD1", "PRF1", "GZMB",
    "CD19", "IGKC", "IGHG3", "IGHG1", "CD79A", "CD79B", "MS4A1",
    "CD163", "CD14", "ITGAX", "CD86", "ITGAM", "FCGR1A", "CD68", "LYZ", "S100A8", "S100A9",
    "CNBP", "MYC", "ENO1", "PKM", "LDHA", "LDHB", "ICAM1", "CSRNP1", "TNFSF14", "EML4",
    "RGS10", "CD28", "ANXA1", "FPR3", "KLF16", "ZNF513",
    "PDPN", "THY1", "PDGFRA", "EGFR", "MMP3", "PLA2G2A", "DCN", "COL3A1", "PRG4",
    "CD34", "PECAM1", "MCAM", "SELE", "TM4SF1", "VWF", "ACKR1", "FLT1",
    extra_genes
  ))
  mat <- get_data_mat(seu)
  present <- intersect(key_genes, rownames(mat))
  list(
    meta = seu@meta.data,
    umap = if ("umap" %in% names(seu@reductions)) Embeddings(seu, "umap") else NULL,
    umap_pre = if ("umap_pre" %in% names(seu@reductions)) Embeddings(seu, "umap_pre") else NULL,
    expr_key = if (length(present) > 0) Matrix::Matrix(mat[present, , drop = FALSE], sparse = TRUE) else NULL,
    n_cells = ncol(seu),
    n_genes = nrow(seu)
  )
}

# Marker-based major lineage annotation per cluster (avoids brittle hard-coded cluster IDs when datasets change)
annotate_major_clusters <- function(seu, res_col = "RNA_snn_res.0.1", is_synovium = FALSE) {
  markers <- list(
    "T/NK" = c("CD3D", "CD3E", "IL7R", "CD4", "CD8A", "NKG7", "GNLY", "NCAM1", "FCGR3A", "CCL5"),
    "Myeloid" = c("CD14", "CD163", "CD68", "LYZ", "S100A8", "S100A9", "ITGAX", "CD86", "FCGR1A", "FCGR3A"),
    "B" = c("CD19", "MS4A1", "CD79A", "CD79B", "IGKC", "IGHG1", "IGHG3")
  )
  if (is_synovium) {
    markers[["Stromal"]] <- c("PDPN", "THY1", "PDGFRA", "DCN", "COL3A1", "PRG4", "MMP3", "PLA2G2A")
    markers[["Endothelial"]] <- c("PECAM1", "VWF", "CD34", "ACKR1", "FLT1", "MCAM", "SELE", "TM4SF1")
  }
  mat <- get_data_mat(seu)
  cl_vec <- as.character(seu@meta.data[[res_col]])
  uniq_cl <- sort(unique(cl_vec))
  scores <- matrix(0, nrow = length(uniq_cl), ncol = length(markers), dimnames = list(uniq_cl, names(markers)))
  for (cl in uniq_cl) {
    idx <- which(cl_vec == cl)
    for (ct in names(markers)) {
      gs <- intersect(markers[[ct]], rownames(mat))
      if (length(gs) > 0) {
        scores[cl, ct] <- mean(Matrix::rowMeans(mat[gs, idx, drop = FALSE]))
      }
    }
  }
  assigned <- setNames(rep("Other", length(uniq_cl)), uniq_cl)
  for (cl in uniq_cl) {
    best_ct <- names(which.max(scores[cl, ]))
    if (scores[cl, best_ct] >= 0.25) {
      assigned[cl] <- best_ct
    }
  }
  message("  [MAJOR ANNO] Cluster -> Lineage mapping:")
  print(data.frame(cluster = uniq_cl, lineage = unname(assigned), round(scores, 3)))
  seu$cluster <- unname(assigned[cl_vec])
  seu
}

# Compute ROGUE across resolutions 0.1..1.0 (RNA@data layer, platform="UMI", span=0.6)
run_rogue_sweep <- function(seu, compartment_name, max_cells = 30000L) {
  if (nzchar(Sys.getenv("SKIP_INLINE_ROGUE", unset = ""))) {
    message(sprintf("  [ROGUE] Deferred to standalone 02c_rogue_sweep.R for %s (n=%d)", compartment_name, ncol(seu)))
    return(list(mats = list(), summary = data.frame(), chosen_res = "0.5"))
  }
  message(sprintf("  [ROGUE] Running sweep (res 0.1..1.0) for %s (n=%d)...", compartment_name, ncol(seu)))
  obj <- seu
  if (ncol(obj) > max_cells) {
    # Stratified subsample by dataset (double-precision arithmetic prevents 32-bit integer overflow on >100k cells)
    set.seed(42)
    keep_idx <- unlist(lapply(split(seq_len(ncol(obj)), obj$dataset), function(ii) {
      n_take <- max(100L, as.integer(round(as.numeric(length(ii)) * as.numeric(max_cells) / as.numeric(ncol(obj)))))
      sample(ii, min(length(ii), n_take))
    }))
    obj <- obj[, sort(keep_idx)]
  }
  expr_mat <- as.matrix(get_data_mat(obj))
  res_cols <- paste0("RNA_snn_res.", seq(0.1, 1.0, by = 0.1))
  res_cols <- intersect(res_cols, colnames(obj@meta.data))
  rogue_mats <- list()
  sum_rows <- list()
  for (rc in res_cols) {
    res_val <- sub("^RNA_snn_res\\.", "", rc)
    rog <- tryCatch({
      ROGUE::rogue(
        expr = expr_mat,
        labels = as.character(obj@meta.data[[rc]]),
        samples = as.character(obj$dataset),
        platform = "UMI",
        span = 0.6
      )
    }, error = function(e) {
      message(sprintf("    [WARN] ROGUE failed at %s: %s", rc, conditionMessage(e)))
      NULL
    })
    if (!is.null(rog)) {
      rogue_mats[[res_val]] <- rog
      vals <- as.numeric(as.matrix(rog))
      vals <- vals[!is.na(vals)]
      sum_rows[[res_val]] <- data.frame(
        compartment = compartment_name,
        resolution = as.numeric(res_val),
        n_clusters = length(unique(obj@meta.data[[rc]])),
        n_entries = length(vals),
        n_below_0.9 = sum(vals < 0.9),
        median_rogue = round(median(vals), 4),
        mean_rogue = round(mean(vals), 4)
      )
    }
  }
  list(mats = rogue_mats, summary = rbindlist(sum_rows, fill = TRUE))
}

# Top20 DEG Pearson (1-r)/2 distance tree (author ###synovium myeloid.r:59-105)
compute_similarity_tree <- function(seu, cluster_col) {
  Idents(seu) <- seu@meta.data[[cluster_col]]
  uni <- sort(unique(as.character(seu@meta.data[[cluster_col]])))
  if (length(uni) < 3) return(NULL)
  deg_list <- list()
  top_genes <- character(0)
  for (cl in uni) {
    d <- tryCatch(
      FindMarkers(seu, ident.1 = cl, only.pos = TRUE, logfc.threshold = 0.1, min.pct = 0.1, verbose = FALSE),
      error = function(e) NULL
    )
    if (!is.null(d) && nrow(d) > 0) {
      deg_list[[cl]] <- d
      lfc_col <- grep("avg_log2?FC", colnames(d), value = TRUE)[1]
      ord <- order(d[[lfc_col]], decreasing = TRUE)
      top_genes <- c(top_genes, rownames(d)[ord[seq_len(min(20L, nrow(d)))]])
    }
  }
  top_genes <- unique(top_genes)
  mat <- get_data_mat(seu)
  top_genes <- intersect(top_genes, rownames(mat))
  avg_mat <- sapply(uni, function(cl) {
    idx <- which(as.character(seu@meta.data[[cluster_col]]) == cl)
    Matrix::rowMeans(mat[top_genes, idx, drop = FALSE])
  })
  cor_mat <- cor(avg_mat, method = "pearson")
  dist_mat <- as.dist((1 - cor_mat) / 2)
  hc <- hclust(dist_mat)
  list(hclust = hc, cor_mat = cor_mat, dist_mat = as.matrix(dist_mat), top_genes = top_genes, deg_top = lapply(deg_list, head, 50))
}

# S5 Ro/e (original_paper_cell_level_replay_only) + complete Cartesian donor-level proportions (true zeros) + paired permutation + BH-FDR
compute_roe_and_donor_props <- function(seu, cluster_col, compartment_name) {
  tab <- table(seu$disease, seu@meta.data[[cluster_col]])
  chi <- suppressWarnings(chisq.test(tab))
  roe <- chi$observed / chi$expected

  # Complete Cartesian product donor x condition x cluster -> preserves true zeros (0 vs NA)
  md <- data.table(
    dataset = as.character(seu$dataset),
    donor_id = as.character(seu$donor_id),
    orig.ident = as.character(seu$orig.ident),
    disease = as.character(seu$disease),
    cluster = as.character(seu@meta.data[[cluster_col]])
  )
  denom <- md[, .(n_total = .N), by = .(dataset, donor_id, disease)]
  all_clusters <- sort(unique(md$cluster))
  grid <- denom[, .(cluster = all_clusters), by = .(dataset, donor_id, disease, n_total)]
  num <- md[, .(n_cl = .N), by = .(dataset, donor_id, disease, cluster)]
  props <- merge(grid, num, by = c("dataset", "donor_id", "disease", "cluster"), all.x = TRUE)
  props[is.na(n_cl), n_cl := 0L]
  props[, prop := n_cl / n_total]
  props[, is_true_zero := (n_cl == 0L)]
  props[, compartment := compartment_name]

  # Paired permutation for exchangeable paired cohorts (GSE205095: TNF vs Null within exact paired donor_id, preserving double-zero donors!)
  perm_rows <- list()
  if ("GSE205095" %in% unique(props$dataset)) {
    p205 <- copy(props[dataset == "GSE205095"])
    p205[, cond := ifelse(grepl("TNF", disease, ignore.case = TRUE), "TNF", "Null")]
    p205[, base_grp := ifelse(grepl("Healthy", disease, ignore.case = TRUE), "Healthy", "JIA")]
    for (cl in all_clusters) {
      sub <- dcast(p205[cluster == cl], donor_id ~ cond, value.var = "prop", fun.aggregate = mean)
      sub <- sub[!is.na(Null) & !is.na(TNF)]
      if (nrow(sub) >= 4) {
        diffs <- sub$TNF - sub$Null
        obs_mean <- mean(diffs)
        set.seed(42)
        n_perm <- 1000L
        perm_means <- replicate(n_perm, mean(diffs * sample(c(-1, 1), length(diffs), replace = TRUE)))
        p_perm <- (sum(abs(perm_means) >= abs(obs_mean)) + 1) / (n_perm + 1)
        perm_rows[[paste0("GSE205095_all_", cl)]] <- data.frame(
          compartment = compartment_name, dataset = "GSE205095", contrast = "TNF_vs_Null_paired_all8",
          cluster = cl, n_donors = nrow(sub), n_double_zero = sum(sub$TNF == 0 & sub$Null == 0),
          obs_mean_diff = obs_mean, perm_p = p_perm,
          inference_mode = "paired_sign_flip_permutation_1000", stringsAsFactors = FALSE
        )
      }
    }
  }
  # Flag n=2 cohorts as descriptive_only
  for (ds in unique(props$dataset)) {
    n_d <- length(unique(props[dataset == ds]$donor_id))
    if (n_d <= 2) {
      perm_rows[[paste0(ds, "_desc")]] <- data.frame(
        compartment = compartment_name, dataset = ds, contrast = "descriptive_only",
        cluster = "ALL", n_donors = n_d, n_double_zero = NA_integer_,
        obs_mean_diff = NA_real_, perm_p = NA_real_,
        inference_mode = "descriptive_only_n_le_2", stringsAsFactors = FALSE
      )
    }
  }
  perm_dt <- rbindlist(perm_rows, fill = TRUE)
  if (nrow(perm_dt) > 0 && "perm_p" %in% colnames(perm_dt)) {
    perm_dt[, fdr_bh := NA_real_]
    valid_idx <- which(!is.na(perm_dt$perm_p))
    if (length(valid_idx) > 0) {
      perm_dt[valid_idx, fdr_bh := p.adjust(perm_p, method = "BH"), by = .(dataset, contrast)]
    }
  }
  list(
    observed = chi$observed, expected = chi$expected, roe = roe, chisq_p = chi$p.value,
    roe_inference_note = "original_paper_cell_level_replay_only",
    donor_props = props, perm_stats = perm_dt
  )
}

# Build Tissue Atlas (PB or Synovium)
build_tissue_atlas <- function(tissue_tag, is_synovium = FALSE) {
  rds_files <- list.files(QC_DIR, pattern = paste0("_", tissue_tag, "\\.rds$"), full.names = TRUE)
  # Exclude GSE216884 if ever present (dropped per 4D dedup)
  rds_files <- rds_files[!grepl("GSE216884", basename(rds_files))]
  message(sprintf("\n================ Building %s Atlas from %d datasets ================", tissue_tag, length(rds_files)))
  print(basename(rds_files))
  if (length(rds_files) == 0) stop(paste("No qc_rds found for", tissue_tag))

  objs <- lapply(rds_files, function(fp) {
    o <- readRDS(fp)
    if (any(o$dataset == "GSE200815")) {
      o$disease <- ifelse(grepl("PsA", o$orig.ident, ignore.case = TRUE), "PsA",
                   ifelse(grepl("OA", o$orig.ident, ignore.case = TRUE), "OA",
                   ifelse(grepl("HC|Normal|Ctrl", o$orig.ident, ignore.case = TRUE), "Healthy", "RA")))
    }
    if (any(o$dataset == "GSE207633")) {
      o$disease <- ifelse(grepl("Healthy|Control|HC", o$orig.ident, ignore.case = TRUE), "Healthy", "JIA")
    }
    o
  })
  # Common gene intersection (author ###processing.r:188-196)
  common_genes <- rownames(objs[[1]])
  for (k in seq_along(objs)[-1]) {
    common_genes <- intersect(common_genes, rownames(objs[[k]]))
  }
  message(sprintf("  Common genes across %d %s datasets: %d", length(objs), tissue_tag, length(common_genes)))
  objs <- lapply(objs, function(x) x[common_genes, ])

  if (length(objs) == 1) {
    seu <- objs[[1]]
  } else {
    seu <- merge(objs[[1]], y = objs[-1])
    if (inherits(seu[["RNA"]], "Assay5")) seu <- JoinLayers(seu)
  }
  rm(objs); gc()

  seu <- NormalizeData(seu, normalization.method = "LogNormalize", scale.factor = 10000, verbose = FALSE)
  seu <- FindVariableFeatures(seu, selection.method = "vst", nfeatures = 3000, verbose = FALSE)
  seu <- ScaleData(seu, features = VariableFeatures(seu), verbose = FALSE)
  seu <- RunPCA(seu, npcs = 50, verbose = FALSE)
  seu <- harmony::RunHarmony(seu, group.by.vars = "dataset", reduction.use = "pca", max_iter = 20, verbose = FALSE)
  seu <- FindNeighbors(seu, reduction = "harmony", dims = 1:20, verbose = FALSE)
  seu <- FindClusters(seu, resolution = seq(0, 1, by = 0.1), verbose = FALSE)
  seu <- RunUMAP(seu, reduction = "harmony", dims = 1:20, verbose = FALSE)
  seu <- annotate_major_clusters(seu, res_col = "RNA_snn_res.0.1", is_synovium = is_synovium)

  saveRDS(seu, file.path(FULL_DIR, paste0(tolower(tissue_tag), "_harmony_full.rds")))
  saveRDS(make_thin_rds(seu), file.path(OUT_DIR, paste0(if (is_synovium) "syn" else "pb", "_harmony_thin.rds")))

  # ---- Subcluster Myeloid ----
  mye <- subset(seu, subset = cluster == "Myeloid")
  mye <- FindVariableFeatures(mye, selection.method = "vst", nfeatures = 3000, verbose = FALSE)
  mye <- ScaleData(mye, features = VariableFeatures(mye), verbose = FALSE)
  mye <- RunPCA(mye, npcs = 50, verbose = FALSE)
  mye <- harmony::RunHarmony(mye, group.by.vars = "dataset", reduction.use = "pca", max_iter = 20, verbose = FALSE)
  mye <- FindNeighbors(mye, reduction = "harmony", dims = 1:20, verbose = FALSE)
  mye <- FindClusters(mye, resolution = seq(0, 1, by = 0.1), verbose = FALSE)
  mye <- RunUMAP(mye, reduction = "harmony", dims = 1:20, verbose = FALSE)
  mye_res <- if (is_synovium) "RNA_snn_res.0.2" else "RNA_snn_res.0.1"
  mye$subcluster <- paste0(if (is_synovium) "SynMye_" else "PBMye_", mye@meta.data[[mye_res]])
  saveRDS(mye, file.path(FULL_DIR, paste0(if (is_synovium) "syn" else "pb", "_mye_full.rds")))
  saveRDS(make_thin_rds(mye), file.path(OUT_DIR, paste0(if (is_synovium) "syn" else "pb", "_mye_thin.rds")))

  rog_mye <- run_rogue_sweep(mye, paste0(tissue_tag, "_Myeloid"))
  tree_mye <- compute_similarity_tree(mye, "subcluster")
  roe_mye <- compute_roe_and_donor_props(mye, "subcluster", paste0(tissue_tag, "_Myeloid"))

  # ---- Subcluster T/NK ----
  tnk <- subset(seu, subset = cluster == "T/NK")
  tnk <- FindVariableFeatures(tnk, selection.method = "vst", nfeatures = 3000, verbose = FALSE)
  tnk <- ScaleData(tnk, features = VariableFeatures(tnk), verbose = FALSE)
  tnk <- RunPCA(tnk, npcs = 50, verbose = FALSE)
  tnk <- harmony::RunHarmony(tnk, group.by.vars = "dataset", reduction.use = "pca", max_iter = 20, verbose = FALSE)
  tnk <- FindNeighbors(tnk, reduction = "harmony", dims = 1:20, verbose = FALSE)
  tnk <- FindClusters(tnk, resolution = seq(0, 1, by = 0.1), verbose = FALSE)
  tnk <- RunUMAP(tnk, reduction = "harmony", dims = 1:20, verbose = FALSE)
  tnk$subcluster <- paste0(if (is_synovium) "SynTNK_" else "PBNK_", tnk$RNA_snn_res.0.1)
  saveRDS(tnk, file.path(FULL_DIR, paste0(if (is_synovium) "syn" else "pb", "_tnk_full.rds")))
  saveRDS(make_thin_rds(tnk), file.path(OUT_DIR, paste0(if (is_synovium) "syn" else "pb", "_tnk_thin.rds")))

  rog_tnk <- run_rogue_sweep(tnk, paste0(tissue_tag, "_TNK"))
  roe_tnk <- compute_roe_and_donor_props(tnk, "subcluster", paste0(tissue_tag, "_TNK"))

  list(
    n_cells = ncol(seu), n_mye = ncol(mye), n_tnk = ncol(tnk),
    rog_mye = rog_mye, rog_tnk = rog_tnk,
    tree_mye = tree_mye, roe_mye = roe_mye, roe_tnk = roe_tnk
  )
}

agg_qc_tables()
res_pb  <- build_tissue_atlas("PB", is_synovium = FALSE)
res_syn <- build_tissue_atlas("Synovium", is_synovium = TRUE)

# Save aggregated S1 ROGUE, S4 Similarity Trees, S5 Ro/e & Donor Prop Stats
rogue_res_list <- list(
  PB_Myeloid = res_pb$rog_mye$mats,
  PB_TNK = res_pb$rog_tnk$mats,
  Synovium_Myeloid = res_syn$rog_mye$mats,
  Synovium_TNK = res_syn$rog_tnk$mats
)
saveRDS(rogue_res_list, file.path(OUT_DIR, "rogue_res_list.rds"))
fwrite(rbindlist(list(res_pb$rog_mye$summary, res_pb$rog_tnk$summary, res_syn$rog_mye$summary, res_syn$rog_tnk$summary), fill = TRUE),
       file.path(OUT_DIR, "rogue_summary.tsv"), sep = "\t")

saveRDS(list(PB_Myeloid = res_pb$tree_mye, Synovium_Myeloid = res_syn$tree_mye),
        file.path(OUT_DIR, "similarity_trees.rds"))

saveRDS(list(
  PB_Myeloid = res_pb$roe_mye[c("observed", "expected", "roe", "chisq_p")],
  PB_TNK = res_pb$roe_tnk[c("observed", "expected", "roe", "chisq_p")],
  Synovium_Myeloid = res_syn$roe_mye[c("observed", "expected", "roe", "chisq_p")],
  Synovium_TNK = res_syn$roe_tnk[c("observed", "expected", "roe", "chisq_p")]
), file.path(OUT_DIR, "roe_tables.rds"))

fwrite(rbindlist(list(res_pb$roe_mye$donor_props, res_pb$roe_tnk$donor_props, res_syn$roe_mye$donor_props, res_syn$roe_tnk$donor_props), fill = TRUE),
       file.path(OUT_DIR, "donor_prop_by_cluster.tsv"), sep = "\t")
fwrite(rbindlist(list(res_pb$roe_mye$perm_stats, res_pb$roe_tnk$perm_stats, res_syn$roe_mye$perm_stats, res_syn$roe_tnk$perm_stats), fill = TRUE),
       file.path(OUT_DIR, "donor_prop_stats.tsv"), sep = "\t")

message(sprintf("\n[S3-S5 DONE] PB=%d (Mye=%d, TNK=%d) | Syn=%d (Mye=%d, TNK=%d)",
                res_pb$n_cells, res_pb$n_mye, res_pb$n_tnk, res_syn$n_cells, res_syn$n_mye, res_syn$n_tnk))
