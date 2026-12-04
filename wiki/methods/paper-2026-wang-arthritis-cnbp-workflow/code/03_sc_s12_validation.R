#!/usr/bin/env Rscript
# Item #133 Stage 5 Wave 1 — S12 Independent Validation scRNA/snRNA Preprocessing
# Cohorts: GSE134420 (mouse RA), GSE211584 (mouse OA), GSE243917 (human snRNA myeloid),
#          E-MTAB-8322 (human RA/UA/HC synovium), GSE277596 (human PsA SPID-seq).
# Zero hardcoded paths: uses WORK_ROOT env var or current working directory.

suppressPackageStartupMessages({
  library(Seurat)
  library(harmony)
  library(ROGUE)
  library(data.table)
  library(Matrix)
  library(hdf5r)
})

options(future.globals.maxSize = 32 * 1024^3)
set.seed(42)

WORK_ROOT  <- Sys.getenv("WORK_ROOT", unset = getwd())
DATA_DIR   <- file.path(WORK_ROOT, "data")
UNPACK_DIR <- file.path(WORK_ROOT, "tmp", "unpacked_val")
OUT_DIR    <- file.path(WORK_ROOT, "transfer_wave1")
FULL_DIR   <- file.path(WORK_ROOT, "atlas_full")
dir.create(UNPACK_DIR, recursive = TRUE, showWarnings = FALSE)
dir.create(OUT_DIR, recursive = TRUE, showWarnings = FALSE)
dir.create(FULL_DIR, recursive = TRUE, showWarnings = FALSE)

get_data_mat <- function(seu) {
  if (inherits(seu[["RNA"]], "Assay5")) LayerData(seu, assay = "RNA", layer = "data")
  else GetAssayData(seu, assay = "RNA", slot = "data")
}

extract_counts <- function(obj_or_list) {
  if (is.list(obj_or_list)) {
    if ("Gene Expression" %in% names(obj_or_list)) return(obj_or_list[["Gene Expression"]])
    return(obj_or_list[[1]])
  }
  obj_or_list
}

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

load_tar_10x_val <- function(tar_path, ds_name) {
  out_dir <- file.path(UNPACK_DIR, ds_name)
  if (!dir.exists(out_dir) || length(list.files(out_dir, recursive = TRUE)) == 0) {
    dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
    utils::untar(tar_path, exdir = out_dir)
  }
  all_files <- list.files(out_dir, full.names = TRUE, recursive = TRUE)
  h5_files <- grep("\\.h5$", all_files, value = TRUE, ignore.case = TRUE)
  mtx_files <- grep("matrix\\.mtx(\\.gz)?$", all_files, value = TRUE, ignore.case = TRUE)
  samples <- list()
  if (length(h5_files) > 0 && length(mtx_files) == 0) {
    for (hf in sort(h5_files)) {
      sid <- sub("_filtered_feature_bc_matrix.*$|\\.h5$", "", basename(hf))
      samples[[sid]] <- extract_counts(Read10X_h5(hf))
    }
  } else if (length(mtx_files) > 0) {
    for (mf in sort(mtx_files)) {
      d <- dirname(mf)
      prefix <- sub("matrix\\.mtx(\\.gz)?$", "", basename(mf), ignore.case = TRUE)
      sid <- sub("[_\\.]+$", "", prefix)
      if (!nzchar(sid)) sid <- basename(d)
      bc <- list.files(d, pattern = paste0("^", gsub("([\\W])", "\\\\\\1", prefix, perl = TRUE), "barcodes\\.tsv(\\.gz)?$"), full.names = TRUE)
      ft <- list.files(d, pattern = paste0("^", gsub("([\\W])", "\\\\\\1", prefix, perl = TRUE), "(features|genes)\\.tsv(\\.gz)?$"), full.names = TRUE)
      if (length(bc) == 0 || length(ft) == 0) next
      samples[[sid]] <- read_10x_triplet(mf, bc[1], ft[1])
    }
  }
  samples
}

make_val_thin <- function(seu, species = "Homo", ds_name = "") {
  key_genes <- if (species == "Mus") {
    c("Cnbp", "Cd68", "Cd14", "Lyz2", "S100a8", "S100a9", "Itgam", "Cd163", "Cd86", "Myc", "Eno1", "Pkm", "Ldha", "Ldhb", "Anxa1", "Fpr2", "Cd3d", "Nkg7")
  } else {
    c("CNBP", "CD68", "CD14", "LYZ", "S100A8", "S100A9", "ITGAM", "CD163", "CD86", "MYC", "ENO1", "PKM", "LDHA", "LDHB", "ANXA1", "FPR3", "CD3D", "NKG7", "NCAM1", "FCGR3A")
  }
  mat <- get_data_mat(seu)
  present <- intersect(key_genes, rownames(mat))
  list(
    dataset = ds_name,
    species = species,
    meta = seu@meta.data,
    umap = if ("umap" %in% names(seu@reductions)) Embeddings(seu, "umap") else NULL,
    expr_key = if (length(present) > 0) Matrix::Matrix(mat[present, , drop = FALSE], sparse = TRUE) else NULL,
    n_cells = ncol(seu),
    n_genes = nrow(seu)
  )
}

run_val_rogue <- function(seu, ds_name, max_cells = 15000L) {
  obj <- seu
  if (ncol(obj) > max_cells) {
    set.seed(42)
    obj <- obj[, sample(seq_len(ncol(obj)), max_cells)]
  }
  expr_mat <- as.matrix(get_data_mat(obj))
  res_cols <- intersect(paste0("RNA_snn_res.", seq(0.1, 1.0, by = 0.1)), colnames(obj@meta.data))
  rows <- list()
  for (rc in res_cols) {
    rv <- sub("^RNA_snn_res\\.", "", rc)
    rog <- tryCatch(
      ROGUE::rogue(expr = expr_mat, labels = as.character(obj@meta.data[[rc]]),
                   samples = as.character(obj$orig.ident), platform = "UMI", span = 0.6),
      error = function(e) NULL
    )
    if (!is.null(rog)) {
      vals <- as.numeric(as.matrix(rog)); vals <- vals[!is.na(vals)]
      rows[[rv]] <- data.frame(
        dataset = ds_name, resolution = as.numeric(rv),
        n_clusters = length(unique(obj@meta.data[[rc]])),
        n_below_0.9 = sum(vals < 0.9),
        median_rogue = round(median(vals), 4)
      )
    }
  }
  rbindlist(rows, fill = TRUE)
}

val_thin <- list()
val_summary <- list()
val_rogue <- list()

# 1. GSE134420 (Mus RA synovium; Supp Table 2: min.cells=5, nCount<10000, nFeature<3000, mt<5)
t134 <- file.path(DATA_DIR, "GSE134420", "GSE134420_RAW.tar")
if (file.exists(t134)) {
  message("\n=== S12-scRNA: GSE134420 (Mus RA) ===")
  out134 <- file.path(UNPACK_DIR, "GSE134420")
  if (!dir.exists(out134) || length(list.files(out134, recursive = TRUE)) == 0) {
    dir.create(out134, recursive = TRUE, showWarnings = FALSE)
    utils::untar(t134, exdir = out134)
  }
  txt_files <- sort(list.files(out134, pattern = "\\.txt\\.gz$", full.names = TRUE, recursive = TRUE))
  samps <- list()
  for (tf in txt_files) {
    sid <- sub("_Seurat_count_matrix.*$|\\.txt\\.gz$", "", basename(tf))
    dt <- data.table::fread(tf)
    g <- make.unique(gsub("_", "-", as.character(dt[[1]])))
    m <- Matrix::Matrix(as.matrix(dt[, -1, with = FALSE]), sparse = TRUE)
    rownames(m) <- g
    samps[[sid]] <- m
  }
  if (length(samps) > 0) {
    objs <- lapply(names(samps), function(sid) {
      s <- CreateSeuratObject(counts = samps[[sid]], project = sid, min.cells = 5)
      s <- RenameCells(s, add.cell.id = sid)
      s[["percent.mt"]] <- PercentageFeatureSet(s, pattern = "^mt-|^MT-")
      subset(s, subset = nCount_RNA < 10000 & nFeature_RNA < 3000 & percent.mt < 5)
    })
    seu <- if (length(objs) > 1) { m <- merge(objs[[1]], y = objs[-1]); if (inherits(m[["RNA"]], "Assay5")) JoinLayers(m) else m } else objs[[1]]
    seu <- NormalizeData(seu, verbose = FALSE) |> FindVariableFeatures(nfeatures = 3000, verbose = FALSE) |>
      ScaleData(verbose = FALSE) |> RunPCA(npcs = 30, verbose = FALSE)
    if (length(unique(seu$orig.ident)) > 1) {
      seu <- harmony::RunHarmony(seu, group.by.vars = "orig.ident", reduction.use = "pca", max_iter = 20, verbose = FALSE)
      seu <- FindNeighbors(seu, reduction = "harmony", dims = 1:20, verbose = FALSE) |>
        FindClusters(resolution = seq(0.1, 1.0, by = 0.1), verbose = FALSE) |>
        RunUMAP(reduction = "harmony", dims = 1:20, verbose = FALSE)
    } else {
      seu <- FindNeighbors(seu, dims = 1:20, verbose = FALSE) |>
        FindClusters(resolution = seq(0.1, 1.0, by = 0.1), verbose = FALSE) |>
        RunUMAP(dims = 1:20, verbose = FALSE)
    }
    saveRDS(seu, file.path(FULL_DIR, "val_GSE134420_full.rds"))
    val_thin[["GSE134420"]] <- make_val_thin(seu, "Mus", "GSE134420")
    val_rogue[["GSE134420"]] <- run_val_rogue(seu, "GSE134420")
    val_summary[["GSE134420"]] <- data.frame(
      dataset = "GSE134420", species = "Mus", n_samples = length(unique(seu$orig.ident)),
      n_cells = ncol(seu), n_genes = nrow(seu),
      cnbp_present = "Cnbp" %in% rownames(seu),
      cnbp_pct_pos = if ("Cnbp" %in% rownames(seu)) round(100 * mean(get_data_mat(seu)["Cnbp", ] > 0), 2) else NA_real_,
      status = "processed_ok"
    )
    message(sprintf("  [OK] GSE134420: %d cells, %d samples", ncol(seu), length(unique(seu$orig.ident))))
  }
}

# 2. GSE211584 (Mus OA knee synovium; Supp Table 2: min.cells=10, nFeature 200-6000, mt<5)
t211 <- file.path(DATA_DIR, "GSE211584", "GSE211584_RAW.tar")
if (file.exists(t211)) {
  message("\n=== S12-scRNA: GSE211584 (Mus OA) ===")
  samps <- load_tar_10x_val(t211, "GSE211584")
  if (length(samps) > 0) {
    objs <- lapply(names(samps), function(sid) {
      s <- CreateSeuratObject(counts = samps[[sid]], project = sid, min.cells = 10)
      s <- RenameCells(s, add.cell.id = sid)
      s[["percent.mt"]] <- PercentageFeatureSet(s, pattern = "^mt-|^MT-")
      subset(s, subset = nFeature_RNA > 200 & nFeature_RNA < 6000 & percent.mt < 5)
    })
    objs <- objs[vapply(objs, ncol, numeric(1)) >= 30]
    seu <- if (length(objs) > 1) { m <- merge(objs[[1]], y = objs[-1]); if (inherits(m[["RNA"]], "Assay5")) JoinLayers(m) else m } else objs[[1]]
    seu <- NormalizeData(seu, verbose = FALSE) |> FindVariableFeatures(nfeatures = 3000, verbose = FALSE) |>
      ScaleData(verbose = FALSE) |> RunPCA(npcs = 30, verbose = FALSE)
    if (length(unique(seu$orig.ident)) > 1) {
      seu <- harmony::RunHarmony(seu, group.by.vars = "orig.ident", reduction.use = "pca", max_iter = 20, verbose = FALSE)
      seu <- FindNeighbors(seu, reduction = "harmony", dims = 1:20, verbose = FALSE) |>
        FindClusters(resolution = c(0.1, 0.2, 0.5), verbose = FALSE) |>
        RunUMAP(reduction = "harmony", dims = 1:20, verbose = FALSE)
    }
    saveRDS(seu, file.path(FULL_DIR, "val_GSE211584_full.rds"))
    val_thin[["GSE211584"]] <- make_val_thin(seu, "Mus", "GSE211584")
    val_summary[["GSE211584"]] <- data.frame(
      dataset = "GSE211584", species = "Mus", n_samples = length(unique(seu$orig.ident)),
      n_cells = ncol(seu), n_genes = nrow(seu),
      cnbp_present = "Cnbp" %in% rownames(seu),
      cnbp_pct_pos = if ("Cnbp" %in% rownames(seu)) round(100 * mean(get_data_mat(seu)["Cnbp", ] > 0), 2) else NA_real_,
      status = "processed_ok"
    )
    message(sprintf("  [OK] GSE211584: %d cells, %d samples", ncol(seu), length(unique(seu$orig.ident))))
  }
}

# 3. GSE277596 (Homo PsA SPID-seq metadata + donor-level audit summary)
m27q <- file.path(DATA_DIR, "GSE277596", "GSE277596_metadata_q.txt.gz")
if (file.exists(m27q)) {
  message("\n=== S12-scRNA: GSE277596 (Homo PsA SPID-seq metadata + donor audit) ===")
  dtq <- fread(m27q)
  psa_dt <- dtq[Diagnosis == "PsA"]
  val_thin[["GSE277596_meta"]] <- list(
    dataset = "GSE277596",
    total_wells = nrow(dtq),
    psa_cells = nrow(psa_dt),
    unique_pids_total = length(unique(dtq$PID[!is.na(dtq$PID) & dtq$PID != ""])),
    unique_pids_psa = length(unique(psa_dt$PID[!is.na(psa_dt$PID) & psa_dt$PID != ""])),
    unique_amp_batches = length(unique(dtq$Amp_batch_ID)),
    pop_table = as.data.frame(table(dtq$Diagnosis, dtq$Populations, useNA = "ifany"))
  )
  val_summary[["GSE277596"]] <- data.frame(
    dataset = "GSE277596", species = "Homo",
    n_samples = length(unique(dtq$Amp_batch_ID)),
    n_cells = nrow(psa_dt), n_genes = NA_integer_,
    cnbp_present = NA, cnbp_pct_pos = NA_real_,
    status = sprintf("metadata_audited_unique_PID_PsA=%d_total=%d",
                     val_thin[["GSE277596_meta"]]$unique_pids_psa,
                     val_thin[["GSE277596_meta"]]$unique_pids_total)
  )
}

# 4. E-MTAB-8322 (Homo RA/UA/HC synovium, if processed matrices downloaded)
d8322 <- file.path(DATA_DIR, "E-MTAB-8322")
if (dir.exists(d8322)) {
  mtx8322 <- list.files(d8322, pattern = "matrix\\.mtx(\\.gz)?$", full.names = TRUE, recursive = TRUE)
  if (length(mtx8322) > 0) {
    message(sprintf("\n=== S12-scRNA: E-MTAB-8322 (%d matrices found) ===", length(mtx8322)))
    objs <- list()
    for (mf in sort(mtx8322)) {
      d <- dirname(mf)
      prefix <- sub("matrix\\.mtx(\\.gz)?$", "", basename(mf), ignore.case = TRUE)
      sid <- sub("[_\\.]+$", "", prefix)
      bc <- list.files(d, pattern = paste0("^", gsub("([\\W])", "\\\\\\1", prefix, perl = TRUE), "barcodes\\.tsv(\\.gz)?$"), full.names = TRUE)
      ft <- list.files(d, pattern = paste0("^", gsub("([\\W])", "\\\\\\1", prefix, perl = TRUE), "(features|genes)\\.tsv(\\.gz)?$"), full.names = TRUE)
      if (length(bc) == 0 || length(ft) == 0) next
      stage_d <- file.path(UNPACK_DIR, "_stage_EMTAB8322", sid)
      dir.create(stage_d, recursive = TRUE, showWarnings = FALSE)
      file.copy(mf, file.path(stage_d, "matrix.mtx.gz"), overwrite = TRUE)
      file.copy(bc[1], file.path(stage_d, "barcodes.tsv.gz"), overwrite = TRUE)
      file.copy(ft[1], file.path(stage_d, if (grepl("genes", basename(ft[1]))) "genes.tsv.gz" else "features.tsv.gz"), overwrite = TRUE)
      cnt <- tryCatch(extract_counts(Read10X(data.dir = stage_d)), error = function(e) NULL)
      if (!is.null(cnt) && ncol(cnt) >= 30) {
        s <- CreateSeuratObject(counts = cnt, project = sid, min.cells = 3)
        s <- RenameCells(s, add.cell.id = sid)
        objs[[sid]] <- s
      }
    }
    if (length(objs) > 0) {
      seu <- if (length(objs) > 1) { m <- merge(objs[[1]], y = objs[-1]); if (inherits(m[["RNA"]], "Assay5")) JoinLayers(m) else m } else objs[[1]]
      seu <- NormalizeData(seu, verbose = FALSE) |> FindVariableFeatures(nfeatures = 3000, verbose = FALSE) |>
        ScaleData(verbose = FALSE) |> RunPCA(npcs = 30, verbose = FALSE)
      if (length(unique(seu$orig.ident)) > 1) {
        seu <- harmony::RunHarmony(seu, group.by.vars = "orig.ident", reduction.use = "pca", max_iter = 20, verbose = FALSE)
        seu <- FindNeighbors(seu, reduction = "harmony", dims = 1:20, verbose = FALSE) |>
          FindClusters(resolution = seq(0.1, 1.0, by = 0.1), verbose = FALSE) |>
          RunUMAP(reduction = "harmony", dims = 1:20, verbose = FALSE)
      }
      saveRDS(seu, file.path(FULL_DIR, "val_EMTAB8322_full.rds"))
      val_thin[["E-MTAB-8322"]] <- make_val_thin(seu, "Homo", "E-MTAB-8322")
      val_rogue[["E-MTAB-8322"]] <- run_val_rogue(seu, "E-MTAB-8322")
      val_summary[["E-MTAB-8322"]] <- data.frame(
        dataset = "E-MTAB-8322", species = "Homo", n_samples = length(unique(seu$orig.ident)),
        n_cells = ncol(seu), n_genes = nrow(seu),
        cnbp_present = "CNBP" %in% rownames(seu),
        cnbp_pct_pos = if ("CNBP" %in% rownames(seu)) round(100 * mean(get_data_mat(seu)["CNBP", ] > 0), 2) else NA_real_,
        status = "processed_ok"
      )
      message(sprintf("  [OK] E-MTAB-8322: %d cells, %d samples", ncol(seu), length(unique(seu$orig.ident))))
    }
  }
}

saveRDS(val_thin, file.path(OUT_DIR, "val_sc_thin.rds"))
if (length(val_summary) > 0) fwrite(rbindlist(val_summary, fill = TRUE), file.path(OUT_DIR, "val_sc_summary.tsv"), sep = "\t")
if (length(val_rogue) > 0) fwrite(rbindlist(val_rogue, fill = TRUE), file.path(OUT_DIR, "val_sc_rogue.tsv"), sep = "\t")
message("[S12-scRNA DONE] Wrote val_sc_thin.rds and val_sc_summary.tsv")
