#!/usr/bin/env Rscript
# Item #133 Stage 5 Wave 1 — S1 (QC) + S2 (Native DoubletFinder: 50 PC, 3000 HVG, res=0.5, pN=0.25, 7.5% + modelHomotypic)
# + S3 Step 1 (Intra-dataset Harmony + lisi::compute_lisi)
# Zero hardcoded paths: uses WORK_ROOT env var or current working directory.
# Resumable: skips any dataset whose qc_rds/<key>.rds already exists.

suppressPackageStartupMessages({
  library(Seurat)
  library(DoubletFinder)
  library(harmony)
  library(lisi)
  library(data.table)
  library(Matrix)
  library(hdf5r)
})

options(future.globals.maxSize = 32 * 1024^3)
set.seed(42)

WORK_ROOT <- Sys.getenv("WORK_ROOT", unset = getwd())
DATA_DIR  <- file.path(WORK_ROOT, "data")
UNPACK_DIR <- file.path(WORK_ROOT, "tmp", "unpacked")
QC_DIR    <- file.path(WORK_ROOT, "qc_rds")
dir.create(UNPACK_DIR, recursive = TRUE, showWarnings = FALSE)
dir.create(QC_DIR, recursive = TRUE, showWarnings = FALSE)

# DoubletFinder v2.0.4+ vs v3 compatibility
df_paramSweep <- if (exists("paramSweep", where = asNamespace("DoubletFinder"), mode = "function")) {
  DoubletFinder::paramSweep
} else {
  DoubletFinder::paramSweep_v3
}
df_run <- if (exists("doubletFinder", where = asNamespace("DoubletFinder"), mode = "function")) {
  DoubletFinder::doubletFinder
} else {
  DoubletFinder::doubletFinder_v3
}

extract_counts <- function(obj_or_list) {
  if (is.list(obj_or_list)) {
    if ("Gene Expression" %in% names(obj_or_list)) return(obj_or_list[["Gene Expression"]])
    return(obj_or_list[[1]])
  }
  obj_or_list
}

# Run native DoubletFinder (50 PC, 3000 HVG, res=0.5, pN=0.25, 7.5% + modelHomotypic)
run_native_df <- function(seu, sample_label) {
  n_before <- ncol(seu)
  if (n_before < 100) {
    return(list(
      seu = seu,
      stats = data.frame(
        sample = sample_label, post_qc = n_before, singlets = n_before, doublets = 0L,
        doublet_rate = 0, pK = NA_real_,
        df_status = "too_few_cells_skipped", df_error_msg = "post_qc < 100 cells",
        stringsAsFactors = FALSE
      )
    ))
  }
  seu <- NormalizeData(seu, normalization.method = "LogNormalize", scale.factor = 10000, verbose = FALSE)
  seu <- FindVariableFeatures(seu, selection.method = "vst", nfeatures = 3000, verbose = FALSE)
  seu <- ScaleData(seu, features = VariableFeatures(seu), verbose = FALSE)
  npcs_use <- min(50L, ncol(seu) - 2L, length(VariableFeatures(seu)) - 1L)
  seu <- RunPCA(seu, npcs = npcs_use, verbose = FALSE)
  seu <- FindNeighbors(seu, reduction = "pca", dims = 1:npcs_use, verbose = FALSE)
  seu <- FindClusters(seu, resolution = 0.5, verbose = FALSE)
  seu <- RunUMAP(seu, reduction = "pca", dims = 1:npcs_use, verbose = FALSE)

  pK_val <- 0.09
  res_try <- tryCatch({
    sweep.res <- df_paramSweep(seu, PCs = 1:npcs_use, sct = FALSE)
    sweep.stats <- DoubletFinder::summarizeSweep(sweep.res, GT = FALSE)
    bcmvn <- DoubletFinder::find.pK(sweep.stats)
    pK_val <- as.numeric(as.character(bcmvn$pK[which.max(bcmvn$BCmetric)]))
    homotypic.prop <- DoubletFinder::modelHomotypic(seu@meta.data$seurat_clusters)
    nExp_poi <- round(0.075 * nrow(seu@meta.data))
    nExp_adj <- max(1L, round(nExp_poi * (1 - homotypic.prop)))
    seu_df <- df_run(seu, PCs = 1:npcs_use, pN = 0.25, pK = pK_val, nExp = nExp_adj, reuse.pANN = NULL, sct = FALSE)
    list(ok = TRUE, seu = seu_df, pK = pK_val, err = "")
  }, error = function(e) {
    msg <- conditionMessage(e)
    message(sprintf("  [WARN] DoubletFinder failed on %s: %s (keeping post-QC cells)", sample_label, msg))
    list(ok = FALSE, seu = seu, pK = NA_real_, err = msg)
  })

  seu <- res_try$seu
  pK_val <- res_try$pK
  df_cols <- grep("^DF\\.classifications", colnames(seu@meta.data), value = TRUE)
  if (isTRUE(res_try$ok) && length(df_cols) >= 1) {
    df_col <- df_cols[length(df_cols)]
    keep <- which(as.character(seu@meta.data[[df_col]]) == "Singlet")
    if (length(keep) > 0) {
      n_sing <- length(keep)
      n_doub <- n_before - n_sing
      seu <- seu[, keep]
      df_st <- "native_df_ok"
    } else {
      n_sing <- n_before
      n_doub <- 0L
      df_st <- "native_df_zero_singlets_kept"
    }
  } else {
    n_sing <- n_before
    n_doub <- 0L
    df_st <- "native_df_failed_kept"
  }
  list(
    seu = seu,
    stats = data.frame(
      sample = sample_label, post_qc = n_before, singlets = n_sing,
      doublets = n_doub, doublet_rate = round(n_doub / max(1, n_before), 4), pK = pK_val,
      df_status = df_st, df_error_msg = res_try$err,
      stringsAsFactors = FALSE
    )
  )
}

# Intra-dataset merge + Harmony(orig.ident) + LISI pre/post
intra_harmony_lisi <- function(seu_list, ds_key) {
  if (length(seu_list) == 1) {
    seu <- seu_list[[1]]
    if (is.null(seu@reductions$pca)) {
      seu <- NormalizeData(seu, verbose = FALSE)
      seu <- FindVariableFeatures(seu, nfeatures = 3000, verbose = FALSE)
      seu <- ScaleData(seu, features = VariableFeatures(seu), verbose = FALSE)
      seu <- RunPCA(seu, npcs = 50, verbose = FALSE)
      seu <- RunUMAP(seu, reduction = "pca", dims = 1:20, verbose = FALSE)
    }
    return(list(seu = seu, lisi = NULL))
  }
  seu <- merge(seu_list[[1]], y = seu_list[-1])
  if (inherits(seu[["RNA"]], "Assay5")) {
    seu <- JoinLayers(seu)
  }
  seu <- NormalizeData(seu, normalization.method = "LogNormalize", scale.factor = 10000, verbose = FALSE)
  seu <- FindVariableFeatures(seu, selection.method = "vst", nfeatures = 3000, verbose = FALSE)
  seu <- ScaleData(seu, features = VariableFeatures(seu), verbose = FALSE)
  seu <- RunPCA(seu, npcs = 50, verbose = FALSE)
  seu <- FindNeighbors(seu, reduction = "pca", dims = 1:20, verbose = FALSE)
  seu <- FindClusters(seu, resolution = 0.5, verbose = FALSE)
  seu <- RunUMAP(seu, reduction = "pca", dims = 1:20, verbose = FALSE)
  umap_pre <- Embeddings(seu, "umap")
  lisi_pre <- lisi::compute_lisi(umap_pre, seu@meta.data, c("orig.ident"))[, 1]

  seu <- harmony::RunHarmony(seu, group.by.vars = "orig.ident", reduction.use = "pca", max_iter = 20, verbose = FALSE)
  seu <- FindNeighbors(seu, reduction = "harmony", dims = 1:20, verbose = FALSE)
  seu <- FindClusters(seu, resolution = 0.5, verbose = FALSE)
  seu <- RunUMAP(seu, reduction = "harmony", dims = 1:20, verbose = FALSE)
  umap_post <- Embeddings(seu, "umap")
  lisi_post <- lisi::compute_lisi(umap_post, seu@meta.data, c("orig.ident"))[, 1]

  # Store pre-harmony UMAP for SFig 1B (GSE152805)
  seu[["umap_pre"]] <- CreateDimReducObject(embeddings = umap_pre, key = "UMAPPRE_", assay = "RNA")

  lisi_df <- data.frame(
    dataset = ds_key,
    stage = c(rep("merge", length(lisi_pre)), rep("harmony", length(lisi_post))),
    iLISI = c(lisi_pre, lisi_post)
  )
  list(seu = seu, lisi = lisi_df)
}

# Direct 10x triplet reader (handles genes.tsv.gz / features.tsv.gz, 1/2/3 cols, and Gene Expression filtering)
read_10x_triplet <- function(mtx_path, bc_path, ft_path) {
  mat <- Matrix::readMM(mtx_path)
  mat <- as(mat, "CsparseMatrix")
  bcs <- data.table::fread(bc_path, header = FALSE, sep = "\t", data.table = FALSE)[[1]]
  fts <- data.table::fread(ft_path, header = FALSE, sep = "\t", data.table = FALSE)
  gene_col <- if (ncol(fts) >= 2) 2L else 1L
  genes <- as.character(fts[[gene_col]])
  if (ncol(fts) >= 3 && any(fts[[3]] == "Gene Expression")) {
    keep_g <- which(fts[[3]] == "Gene Expression")
    mat <- mat[keep_g, , drop = FALSE]
    genes <- genes[keep_g]
  }
  rownames(mat) <- make.unique(gsub("_", "-", genes))
  colnames(mat) <- as.character(bcs)
  mat
}

# Unpack tar into directory and discover 10x samples (triplets or .h5)
load_geo_tar_samples <- function(tar_path, ds_name) {
  out_dir <- file.path(UNPACK_DIR, ds_name)
  if (!dir.exists(out_dir) || length(list.files(out_dir, recursive = TRUE)) == 0) {
    dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
    utils::untar(tar_path, exdir = out_dir)
  }
  all_files <- list.files(out_dir, full.names = TRUE, recursive = TRUE)
  subtars <- grep("\\.tar(\\.gz)?$", all_files, value = TRUE, ignore.case = TRUE)
  if (length(subtars) > 0) {
    for (st in subtars) {
      sub_ex <- file.path(dirname(st), sub("\\.tar(\\.gz)?$", "", basename(st), ignore.case = TRUE))
      if (!dir.exists(sub_ex) || length(list.files(sub_ex, recursive = TRUE)) == 0) {
        dir.create(sub_ex, recursive = TRUE, showWarnings = FALSE)
        utils::untar(st, exdir = sub_ex)
      }
    }
    all_files <- list.files(out_dir, full.names = TRUE, recursive = TRUE)
  }
  h5_files <- grep("\\.h5$", all_files, value = TRUE, ignore.case = TRUE)
  mtx_files <- grep("matrix\\.mtx(\\.gz)?$", all_files, value = TRUE, ignore.case = TRUE)

  samples <- list()
  if (length(h5_files) > 0 && length(mtx_files) == 0) {
    for (hf in sort(h5_files)) {
      bn <- basename(hf)
      sid <- sub("_filtered_feature_bc_matrix.*$|_raw_feature_bc_matrix.*$|\\.h5$", "", bn)
      counts <- extract_counts(Read10X_h5(hf))
      samples[[sid]] <- counts
    }
  } else if (length(mtx_files) > 0) {
    for (mf in sort(mtx_files)) {
      d <- dirname(mf)
      bn <- basename(mf)
      prefix <- sub("matrix\\.mtx(\\.gz)?$", "", bn, ignore.case = TRUE)
      sid <- sub("[_\\.]+$", "", prefix)
      if (!nzchar(sid)) sid <- basename(d)
      bc <- list.files(d, pattern = paste0("^", gsub("([\\W])", "\\\\\\1", prefix, perl = TRUE), "barcodes\\.tsv(\\.gz)?$"), full.names = TRUE)
      ft <- list.files(d, pattern = paste0("^", gsub("([\\W])", "\\\\\\1", prefix, perl = TRUE), "(features|genes)\\.tsv(\\.gz)?$"), full.names = TRUE)
      if (length(bc) == 0 || length(ft) == 0) next
      counts <- read_10x_triplet(mf, bc[1], ft[1])
      samples[[sid]] <- counts
    }
  }
  samples
}

# Exact Supplemental Table 2 QC spec + metadata mapping for discovery datasets
TISSUE_ONLY <- Sys.getenv("TISSUE_ONLY", unset = "")
DS_ONLY <- Sys.getenv("DS_ONLY", unset = "")
FORCE_REBUILD <- nzchar(Sys.getenv("FORCE_REBUILD", unset = ""))
process_discovery_dataset <- function(ds_name, tissue_filter, qc_spec, sample_meta_fn) {
  if (nzchar(TISSUE_ONLY) && tissue_filter != TISSUE_ONLY) return(invisible(NULL))
  if (nzchar(DS_ONLY) && !(ds_name %in% strsplit(DS_ONLY, ",")[[1]])) return(invisible(NULL))
  out_key <- paste0(ds_name, "_", tissue_filter)
  rds_out <- file.path(QC_DIR, paste0(out_key, ".rds"))
  if (file.exists(rds_out) && !FORCE_REBUILD) {
    message(sprintf("[SKIP] %s already exists", basename(rds_out)))
    return(invisible(NULL))
  }
  message(sprintf("\n================ Processing %s (%s) ================", ds_name, tissue_filter))
  t0 <- Sys.time()

  raw_samples <- NULL
  tar_path <- file.path(DATA_DIR, ds_name, paste0(ds_name, "_RAW.tar"))
  if (ds_name == "GSE155527") {
    fp <- file.path(DATA_DIR, "GSE155527", "GSE155527_8Sample.NormalizedCounts.txt.gz")
    if (!file.exists(fp)) { message("  [WAIT] GSE155527 not downloaded yet"); return(invisible(NULL)) }
    dt <- data.table::fread(fp)
    genes <- dt[[1]]
    mat <- as.matrix(dt[, -1, with = FALSE])
    rownames(mat) <- make.unique(as.character(genes))
    oa_cols <- grep("OA", colnames(mat), value = TRUE)
    mat <- Matrix::Matrix(mat[, oa_cols, drop = FALSE], sparse = TRUE)
    # Split by sample prefix (e.g. OA1_, OA2_, ...)
    sids <- sub("_.*$", "", colnames(mat))
    raw_samples <- split(colnames(mat), sids)
    raw_samples <- lapply(raw_samples, function(cols) mat[, cols, drop = FALSE])
  } else if (ds_name %in% c("E-MTAB-10948", "E-MTAB-8207")) {
    d_acc <- file.path(DATA_DIR, ds_name)
    mtxs <- list.files(d_acc, pattern = "\\.mtx(\\.gz)?$", full.names = TRUE, ignore.case = TRUE)
    if (length(mtxs) == 0) { message(sprintf("  [WAIT] %s matrices not downloaded yet", ds_name)); return(invisible(NULL)) }
    all_f <- list.files(d_acc, full.names = TRUE)
    raw_samples <- list()
    for (mf in sort(mtxs)) {
      bn <- basename(mf)
      prefix <- sub("(\\.?matrix)?\\.mtx(\\.gz)?$", "", bn, ignore.case = TRUE)
      sid <- sub("[_\\.]+$", "", prefix)
      bc <- all_f[grepl(paste0("^", gsub("([\\W])", "\\\\\\1", sid, perl = TRUE), "[_\\.]barcodes\\.tsv(\\.gz)?$"), basename(all_f), ignore.case = TRUE)]
      ft <- all_f[grepl(paste0("^", gsub("([\\W])", "\\\\\\1", sid, perl = TRUE), "[_\\.](features|genes)\\.tsv(\\.gz)?$"), basename(all_f), ignore.case = TRUE)]
      if (length(bc) == 0 || length(ft) == 0) next
      raw_samples[[sid]] <- read_10x_triplet(mf, bc[1], ft[1])
    }
  } else if (file.exists(tar_path)) {
    raw_samples <- load_geo_tar_samples(tar_path, ds_name)
  } else {
    message(sprintf("  [WAIT] %s input not ready yet", ds_name))
    return(invisible(NULL))
  }

  if (length(raw_samples) == 0) {
    message(sprintf("  [WARN] No readable samples in %s", ds_name))
    return(invisible(NULL))
  }

  seu_list <- list()
  df_stats <- list()
  for (sid in names(raw_samples)) {
    meta_info <- sample_meta_fn(sid)
    if (is.null(meta_info) || meta_info$tissue != tissue_filter) next
    counts <- raw_samples[[sid]]
    seu <- CreateSeuratObject(counts = counts, project = sid, min.cells = qc_spec$min_cells)
    seu <- RenameCells(seu, add.cell.id = sid)
    seu[["percent.mt"]] <- PercentageFeatureSet(seu, pattern = "^MT-")
    n_raw <- ncol(seu)
    if (qc_spec$apply_qc) {
      keep <- rep(TRUE, ncol(seu))
      if (!is.na(qc_spec$min_feat)) keep <- keep & (seu$nFeature_RNA > qc_spec$min_feat)
      if (!is.na(qc_spec$max_feat)) keep <- keep & (seu$nFeature_RNA < qc_spec$max_feat)
      if (!is.na(qc_spec$min_cnt))  keep <- keep & (seu$nCount_RNA > qc_spec$min_cnt)
      if (!is.na(qc_spec$max_cnt))  keep <- keep & (seu$nCount_RNA < qc_spec$max_cnt)
      if (!is.na(qc_spec$max_mt))   keep <- keep & (seu$percent.mt < qc_spec$max_mt)
      seu <- seu[, which(keep)]
    }
    if (ncol(seu) < 30) next
    if (qc_spec$apply_df) {
      res_df <- run_native_df(seu, sid)
      seu <- res_df$seu
      st <- res_df$stats
    } else {
      st <- data.frame(
        sample = sid, post_qc = ncol(seu), singlets = ncol(seu), doublets = 0L,
        doublet_rate = 0, pK = NA_real_,
        df_status = "pre_qc_skipped", df_error_msg = "pre-quality-controlled dataset per Supplemental Table 2",
        stringsAsFactors = FALSE
      )
    }
    st$dataset <- ds_name
    st$tissue <- tissue_filter
    st$raw_cells <- n_raw
    st$disease <- meta_info$disease
    st$donor_id <- meta_info$donor_id
    df_stats[[sid]] <- st

    seu$dataset <- ds_name
    seu$tissue <- tissue_filter
    seu$disease <- meta_info$disease
    seu$donor_id <- meta_info$donor_id
    seu_list[[sid]] <- seu
    message(sprintf("  [%s] %s (%s, donor=%s): raw=%d -> post_qc=%d -> singlets=%d (DF=%.1f%%)",
                    ds_name, sid, meta_info$disease, meta_info$donor_id, n_raw, st$post_qc, st$singlets, 100 * st$doublet_rate))
  }

  if (length(seu_list) == 0) {
    message(sprintf("  [WARN] 0 samples matched tissue=%s in %s", tissue_filter, ds_name))
    return(invisible(NULL))
  }

  res_h <- intra_harmony_lisi(seu_list, out_key)
  saveRDS(res_h$seu, rds_out)
  if (length(df_stats) > 0) {
    fwrite(rbindlist(df_stats, fill = TRUE), file.path(QC_DIR, paste0(out_key, "_doublets.tsv")), sep = "\t")
  }
  if (!is.null(res_h$lisi)) {
    fwrite(res_h$lisi, file.path(QC_DIR, paste0(out_key, "_lisi.tsv")), sep = "\t")
  }
  dt_sec <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
  message(sprintf("[DONE] %s: %d cells, %d samples, %.1f sec", out_key, ncol(res_h$seu), length(seu_list), dt_sec))
}

# ---- Run all available discovery datasets ----
# 1. GSE159117 (RA PBMC, quality-controlled)
process_discovery_dataset("GSE159117", "PB",
  list(min_cells = 0, apply_qc = FALSE, apply_df = FALSE),
  function(sid) list(tissue = "PB", disease = "RA", donor_id = "GSE159117_RA1"))

# 2. GSE205095 (JIA/HC PBMC Null/TNF, 8 paired donors x 2; strictly preserve 4 conditions: Healthy, Healthy+TNF, JIA, JIA+TNF)
process_discovery_dataset("GSE205095", "PB",
  list(min_cells = 3, apply_qc = TRUE, min_feat = 200, max_feat = 2000, min_cnt = NA, max_cnt = 7500, max_mt = 10, apply_df = TRUE),
  function(sid) {
    is_hc <- grepl("PACH", sid, ignore.case = TRUE)
    is_tnf <- grepl("TNF", sid, ignore.case = TRUE)
    dis <- if (is_hc && !is_tnf) "Healthy" else if (is_hc && is_tnf) "Healthy+TNF" else if (!is_hc && !is_tnf) "JIA" else "JIA+TNF"
    donor <- sub("_(Null|TNF).*$", "", sub("^GSM\\d+_", "", sid))
    list(tissue = "PB", disease = dis, donor_id = paste0("GSE205095_", donor))
  })

# 3. GSE211783 (GA Acute A1-A3 vs Remission B1-B3 PBMC)
process_discovery_dataset("GSE211783", "PB",
  list(min_cells = 3, apply_qc = TRUE, min_feat = 200, max_feat = 4500, min_cnt = NA, max_cnt = 25000, max_mt = 20, apply_df = TRUE),
  function(sid) {
    # A1-A3 = Acute GA, B1-B3 = Remission GA
    code <- sub("^GSM\\d+_", "", sid)
    donor_num <- sub("^[AB]", "", code)
    list(tissue = "PB", disease = "GA", donor_id = paste0("GSE211783_P", donor_num))
  })

# 4. GSE216883 (Deduplicated canonical copy of GSE216885; GSE216884 dropped per 4D audit!)
# Per MOESM2 & GEO: GSE216883 is AS (Ankylosing Spondylitis), NOT PsA!
# GSM6697222 = PB (AS), GSM6697223 = SF1 (AS), GSM6697224 = SF2 (AS)
process_discovery_dataset("GSE216883", "PB",
  list(min_cells = 3, apply_qc = TRUE, min_feat = 200, max_feat = 4000, min_cnt = NA, max_cnt = 20000, max_mt = 10, apply_df = TRUE),
  function(sid) {
    if (grepl("GSM6697222|PB", sid, ignore.case = TRUE)) return(list(tissue = "PB", disease = "AS", donor_id = "GSE216883_P1"))
    NULL
  })
process_discovery_dataset("GSE216883", "Synovium",
  list(min_cells = 3, apply_qc = TRUE, min_feat = 200, max_feat = 4000, min_cnt = NA, max_cnt = 20000, max_mt = 10, apply_df = TRUE),
  function(sid) {
    if (grepl("GSM6697223|SF1", sid, ignore.case = TRUE)) return(list(tissue = "Synovium", disease = "AS", donor_id = "GSE216883_P1"))
    if (grepl("GSM6697224|SF2", sid, ignore.case = TRUE)) return(list(tissue = "Synovium", disease = "AS", donor_id = "GSE216883_P2"))
    NULL
  })

# 5. GSE152805 (OA Synovium)
process_discovery_dataset("GSE152805", "Synovium",
  list(min_cells = 3, apply_qc = TRUE, min_feat = NA, max_feat = 7500, min_cnt = NA, max_cnt = 100000, max_mt = 15, apply_df = TRUE),
  function(sid) {
    if (grepl("S$", sid) || grepl("syn", sid, ignore.case = TRUE) || grepl("GSM462676[678]", sid)) {
      return(list(tissue = "Synovium", disease = "OA", donor_id = paste0("GSE152805_", sid)))
    }
    NULL
  })

# 6. GSE161500 (PsA Synovial fluid — GSM4908802/803/804; strictly PsA per MOESM2 & GEO, NOT OA!)
process_discovery_dataset("GSE161500", "Synovium",
  list(min_cells = 3, apply_qc = TRUE, min_feat = 200, max_feat = 5000, min_cnt = NA, max_cnt = 25000, max_mt = 25, apply_df = TRUE),
  function(sid) {
    list(tissue = "Synovium", disease = "PsA", donor_id = paste0("GSE161500_", sid))
  })

# 7. GSE181082 (OA/RA Synovium)
process_discovery_dataset("GSE181082", "Synovium",
  list(min_cells = 3, apply_qc = TRUE, min_feat = 200, max_feat = 7500, min_cnt = NA, max_cnt = 40000, max_mt = 25, apply_df = TRUE),
  function(sid) {
    dis <- if (grepl("OA", sid, ignore.case = TRUE)) "OA" else "RA"
    list(tissue = "Synovium", disease = dis, donor_id = paste0("GSE181082_", sid))
  })

# 8. GSE155527 (OA Synovium, quality-controlled normalized counts)
process_discovery_dataset("GSE155527", "Synovium",
  list(min_cells = 0, apply_qc = FALSE, apply_df = FALSE),
  function(sid) list(tissue = "Synovium", disease = "OA", donor_id = paste0("GSE155527_", sid)))

# 9. GSE200815 (PsA GSM6044087-091 + RA GSM6044092-095 Synovium)
process_discovery_dataset("GSE200815", "Synovium",
  list(min_cells = 3, apply_qc = TRUE, min_feat = 200, max_feat = NA, min_cnt = 200, max_cnt = NA, max_mt = 15, apply_df = TRUE),
  function(sid) {
    dis <- if (grepl("GSM604408[789]|GSM604409[01]|PsA", sid, ignore.case = TRUE)) "PsA" else if (grepl("OA", sid, ignore.case = TRUE)) "OA" else if (grepl("HC|Normal", sid, ignore.case = TRUE)) "Healthy" else "RA"
    list(tissue = "Synovium", disease = dis, donor_id = paste0("GSE200815_", sid))
  })

# 10. GSE207633 (JIA Active/Inactive + HC PBMC)
process_discovery_dataset("GSE207633", "PB",
  list(min_cells = 3, apply_qc = TRUE, min_feat = 200, max_feat = 6000, min_cnt = NA, max_cnt = 25000, max_mt = 20, apply_df = TRUE),
  function(sid) {
    dis <- if (grepl("Control|HC", sid, ignore.case = TRUE)) "Healthy" else "JIA"
    list(tissue = "PB", disease = dis, donor_id = paste0("GSE207633_", sid))
  })

# 11. E-MTAB-10948 (AS PB & SF, 2 paired donors AS01/AS02)
process_discovery_dataset("E-MTAB-10948", "PB",
  list(min_cells = 3, apply_qc = TRUE, min_feat = 200, max_feat = 4000, min_cnt = NA, max_cnt = 20000, max_mt = 10, apply_df = TRUE),
  function(sid) {
    if (grepl("PB", sid, ignore.case = TRUE)) return(list(tissue = "PB", disease = "AS", donor_id = sub("PB.*$", "", sid)))
    NULL
  })
process_discovery_dataset("E-MTAB-10948", "Synovium",
  list(min_cells = 3, apply_qc = TRUE, min_feat = 200, max_feat = 4000, min_cnt = NA, max_cnt = 20000, max_mt = 10, apply_df = TRUE),
  function(sid) {
    if (grepl("SF", sid, ignore.case = TRUE)) return(list(tissue = "Synovium", disease = "AS", donor_id = sub("SF.*$", "", sid)))
    NULL
  })

# 12. E-MTAB-8207 (PsA PBMC & SF)
process_discovery_dataset("E-MTAB-8207", "PB",
  list(min_cells = 3, apply_qc = TRUE, min_feat = 200, max_feat = 3500, min_cnt = NA, max_cnt = 20000, max_mt = 10, apply_df = TRUE),
  function(sid) {
    if (grepl("PBMC|PB", sid, ignore.case = TRUE)) return(list(tissue = "PB", disease = "PsA", donor_id = sub("_PBMC.*$", "", sid)))
    NULL
  })
process_discovery_dataset("E-MTAB-8207", "Synovium",
  list(min_cells = 3, apply_qc = TRUE, min_feat = 200, max_feat = 3500, min_cnt = NA, max_cnt = 20000, max_mt = 10, apply_df = TRUE),
  function(sid) {
    if (grepl("SF", sid, ignore.case = TRUE)) return(list(tissue = "Synovium", disease = "PsA", donor_id = sub("_SF.*$", "", sid)))
    NULL
  })

# ---- B1 Hard Machine Assertions on Disease Labels ----
all_dt_files <- list.files(QC_DIR, pattern = "_doublets\\.tsv$", full.names = TRUE)
if (length(all_dt_files) > 0) {
  comb_df <- rbindlist(lapply(all_dt_files, fread), fill = TRUE)
  if ("GSE216883" %in% comb_df$dataset) {
    dis_216 <- unique(comb_df[dataset == "GSE216883"]$disease)
    if (!identical(sort(dis_216), "AS")) stop(paste("B1 ASSERTION FAILED: GSE216883 disease must be AS, got:", paste(dis_216, collapse=",")))
  }
  if ("GSE161500" %in% comb_df$dataset) {
    dis_161 <- unique(comb_df[dataset == "GSE161500"]$disease)
    if (!identical(sort(dis_161), "PsA")) stop(paste("B1 ASSERTION FAILED: GSE161500 disease must be PsA, got:", paste(dis_161, collapse=",")))
  }
  if ("GSE205095" %in% comb_df$dataset) {
    dis_205 <- sort(unique(comb_df[dataset == "GSE205095"]$disease))
    exp_205 <- sort(c("Healthy", "Healthy+TNF", "JIA", "JIA+TNF"))
    if (!identical(dis_205, exp_205)) stop(paste("B1 ASSERTION FAILED: GSE205095 must preserve 4 conditions, got:", paste(dis_205, collapse=",")))
  }
  out_tr <- file.path(WORK_ROOT, "transfer_wave2")
  dir.create(out_tr, recursive = TRUE, showWarnings = FALSE)
  fwrite(comb_df, file.path(out_tr, "doublet_rates_audited.tsv"), sep = "\t")
  message("[B1 LABEL ASSERTIONS PASSED] GSE216883=AS, GSE161500=PsA, GSE205095={Healthy,Healthy+TNF,JIA,JIA+TNF}")
}

message("\n[ALL_READY_PASS_DONE] 02a_sc_s1_s2_per_dataset.R pass complete.")
