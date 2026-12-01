# ============================================================
# Stage 5 Wave 1B - Script 1: 51 Visium ST preprocessing
#   Tier B: 8 Zenodo in-house .qs (CAA-CAD, LNA-LND)
#   Tier C: 43 GEO GSE210616 external slices (22 TNBC patients)
# Seed  : 42 | strictly one slice per iteration | peak RSS < 5.0 GB
# Spec  : runs/devin_spec_wave1b_st_tcga_gse176.md
# ============================================================
set.seed(42)
.args <- commandArgs(FALSE)
.f <- grep("^--file=", .args, value = TRUE)
.src_dir <- if (length(.f)) {
  dirname(normalizePath(sub("^--file=", "", .f[1]), winslash = "/"))
} else {
  file.path(Sys.getenv("PAPER_ROOT"), "src")
}
source(file.path(.src_dir, "00_common.R"))

suppressPackageStartupMessages({
  library(Seurat)
  library(Matrix)
  library(qs)
  library(data.table)
  library(png)
  library(jsonlite)
})

TAB_DIR <- file.path(PAPER_ROOT, "data_small", "tables")
OBJ_DIR <- file.path(PAPER_ROOT, "data_small", "objects")
RUN_DIR <- file.path(PAPER_ROOT, "runs")
WIKI_LOG <- file.path(RUN_DIR, "wiki_stage5_calls.jsonl")
OBJ_TIERB <- file.path(OBJ_DIR, "visium_inhouse")
OBJ_TIERC <- file.path(OBJ_DIR, "visium_gse210616")
dir.create(OBJ_TIERB, recursive = TRUE, showWarnings = FALSE)
dir.create(OBJ_TIERC, recursive = TRUE, showWarnings = FALSE)

ZEN_DIR <- file.path(PAPER_ROOT, "data_raw", "zenodo_19562239")
GSE_DIR <- file.path(PAPER_ROOT, "data_raw", "gse210616")
MOESM7  <- file.path(PAPER_ROOT, "intake", "supp", "41698_2026_1718_MOESM7_ESM.xlsx")

FIB_MARKERS <- c("COL1A1", "COL1A2", "DCN")                       # SFig 3A
TLS_MARKERS <- c("CD19", "CD79A", "CCL19", "CXCL13")            # Fig 6D-E TLS 4-gene score
LR_MARKERS  <- c("CCR7", "CD8A", "CD3E", "CCL14", "CCR1")       # SFig 6B-C
ALL_MARKERS <- c(FIB_MARKERS, TLS_MARKERS, LR_MARKERS)

# ---------- helpers ----------
log_wiki_call <- function(step, wiki_path, disposition, status, elapsed_sec, adaptation_note) {
  rec <- list(step = step, wiki_path = wiki_path, disposition = disposition,
              status = status, elapsed_sec = round(elapsed_sec, 2),
              adaptation_note = adaptation_note)
  cat(toJSON(rec, auto_unbox = TRUE), "\n", file = WIKI_LOG, append = TRUE)
}

get_layer <- function(obj, layer) {
  tryCatch(SeuratObject::GetAssayData(obj, layer = layer),
           error = function(e) SeuratObject::GetAssayData(obj, slot = layer))
}

gunzip_to <- function(src, dest) {
  con <- gzfile(src, "rb"); on.exit(close(con))
  x <- readBin(con, "raw", n = 500e6)
  writeBin(x, dest)
  invisible(dest)
}

# z-scored mean of a gene set across spots on the normalized data layer
score_geneset <- function(norm_mat, genes) {
  g <- intersect(genes, rownames(norm_mat))
  if (length(g) == 0L) return(rep(NA_real_, ncol(norm_mat)))
  z <- vapply(g, function(gg) {
    v <- as.numeric(norm_mat[gg, ])
    s <- stats::sd(v)
    if (is.na(s) || s == 0) rep(0, length(v)) else as.numeric(scale(v))
  }, numeric(ncol(norm_mat)))
  rowMeans(z)
}

# per-gene summary on normalized data layer
marker_summary <- function(norm_mat, genes, slice_id, tier, patient_id) {
  do.call(rbind, lapply(genes, function(gg) {
    present <- gg %in% rownames(norm_mat)
    v <- if (present) as.numeric(norm_mat[gg, ]) else rep(NA_real_, ncol(norm_mat))
    data.frame(slice_id = slice_id, tier = tier, patient_id = patient_id, gene = gg,
               gene_present = present,
               mean_expr = mean(v, na.rm = TRUE), median_expr = stats::median(v, na.rm = TRUE),
               pct_expr = mean(v > 0, na.rm = TRUE),
               stringsAsFactors = FALSE)
  }))
}

# strip heavy slots to keep the persisted object lightweight
lighten <- function(obj) {
  obj@reductions <- list()
  obj@graphs <- list()
  try(obj@neighbors <- list(), silent = TRUE)
  try(obj@misc <- list(), silent = TRUE)
  try(obj@commands <- list(), silent = TRUE)
  try(obj@tools <- list(), silent = TRUE)
  if ("SCT" %in% names(obj@assays)) {                            # drop dense scale.data, keep counts+data
    try(obj[["SCT"]] <- SeuratObject::SetAssayData(
      obj[["SCT"]], layer = "scale.data", new.data = matrix(nrow = 0, ncol = 0)), silent = TRUE)
    try(obj[["SCT"]]@scale.data <- matrix(nrow = 0, ncol = 0), silent = TRUE)
  }
  obj
}

manifest_rows <- list()
summary_rows <- list()

# ============================================================
# TIER B: 8 Zenodo in-house Visium .qs  (strictly serial)
# ============================================================
message("[TierB] 8 in-house Zenodo slices ...")
qs_files <- sort(list.files(ZEN_DIR, pattern = "_ST-umap\\.qs$", full.names = TRUE))
stopifnot(length(qs_files) == 8L)

for (qf in qs_files) {
  slice_id <- sub("_ST-umap\\.qs$", "", basename(qf))           # CAA..CAD, LNA..LND
  t0 <- proc.time()[3]
  message(sprintf("    %s : qread ...", slice_id))
  obj <- qread(qf, nthreads = 1L)

  # Seurat v4 default-assay quirk: active.assay='SCT' but only 'Spatial' exists
  if (!(obj@active.assay %in% names(obj@assays))) {
    DefaultAssay(obj) <- names(obj@assays)[1]                  # -> Spatial
  }
  stopifnot(inherits(obj, "Seurat"))

  # verify H&E image slot + tissue coordinates
  stopifnot(length(obj@images) > 0L)
  coords <- GetTissueCoordinates(obj)
  stopifnot(nrow(coords) == ncol(obj))
  img_name <- names(obj@images)[1]

  # normalize on Spatial; SCTransform only when small & fast, raw Spatial counts always kept
  obj <- NormalizeData(obj, assay = "Spatial", verbose = FALSE)
  n_spots <- ncol(obj)
  sct_status <- "skipped_nspots>=5000"
  if (n_spots < 5000L) {
    sct_status <- tryCatch({
      obj <- SCTransform(obj, assay = "Spatial", verbose = FALSE)
      DefaultAssay(obj) <- "Spatial"                            # keep Spatial default for RCTD
      "ok"
    }, error = function(e) paste0("error: ", conditionMessage(e)))
    if (grepl("^error", sct_status)) {
      message(sprintf("    %s : SCTransform failed (%s); continuing with NormalizeData only",
                      slice_id, sct_status))
      DefaultAssay(obj) <- "Spatial"
    }
  }
  obj <- FindVariableFeatures(obj, assay = "Spatial", selection.method = "vst",
                              nfeatures = 2000, verbose = FALSE)

  counts <- get_layer(obj, "counts")
  norm   <- get_layer(obj, "data")
  stopifnot(inherits(counts, "dgCMatrix"))
  int_dev <- max(abs(counts@x - round(counts@x)))               # raw integer counts retained
  stopifnot(int_dev < 1e-6)

  patient_id <- slice_id                                        # one section per in-house patient
  tissue_type <- if (startsWith(slice_id, "LN")) "lymph_node_met" else "primary_tumor"

  tls_spot <- score_geneset(norm, TLS_MARKERS)
  fib_spot <- score_geneset(norm, FIB_MARKERS)
  obj$slice_id <- slice_id; obj$tier <- "TierB_inhouse"
  obj$patient_id <- patient_id; obj$tissue_type <- tissue_type
  obj$tls_score_4g <- tls_spot; obj$fib_marker_score_3g <- fib_spot

  rds_path <- file.path(OBJ_TIERB, paste0(slice_id, ".rds"))
  saveRDS(lighten(obj), rds_path)

  ncnt <- colSums(counts); nfeat <- colSums(counts > 0)
  manifest_rows[[slice_id]] <- data.frame(
    slice_id = slice_id, tier = "TierB_inhouse", patient_id = patient_id,
    n_spots = n_spots, median_umi = stats::median(ncnt), median_genes = stats::median(nfeat),
    has_image = TRUE, tls_score_mean = mean(tls_spot, na.rm = TRUE), rds_path = rds_path,
    stringsAsFactors = FALSE)
  qc_row <- data.frame(slice_id = slice_id, tier = "TierB_inhouse", n_in_tissue = n_spots,
                       has_hires_img = TRUE, sct_status = sct_status, image_name = img_name,
                       stringsAsFactors = FALSE)
  summary_rows[[paste0(slice_id, "_qc")]] <- qc_row
  summary_rows[[slice_id]] <- marker_summary(norm, ALL_MARKERS, slice_id, "TierB_inhouse", patient_id)

  message(sprintf("    %s done | spots=%d medianUMI=%.0f medianGenes=%.0f tls=%.3f sct=%s | %.1fs",
                  slice_id, n_spots, stats::median(ncnt), stats::median(nfeat),
                  mean(tls_spot, na.rm = TRUE), sct_status, proc.time()[3] - t0))
  rm(obj, counts, norm, coords, ncnt, nfeat, tls_spot, fib_spot)
  invisible(gc(verbose = FALSE))
}

# ============================================================
# TIER C: 43 GSE210616 Visium slices (strictly serial)
# ============================================================
message("[TierC] 43 GSE210616 slices ...")
gsm_meta <- fromJSON(file.path(GSE_DIR, "samples_metadata.json"))
stopifnot(nrow(gsm_meta) == 43L)
tmp_root <- file.path(tempdir(), "visium_gse210616_spatial")
dir.create(tmp_root, recursive = TRUE, showWarnings = FALSE)

for (i in seq_len(nrow(gsm_meta))) {
  gsm <- gsm_meta$gsm[i]; patient_id <- gsm_meta$patient_id[i]
  t0 <- proc.time()[3]
  gdir <- file.path(GSE_DIR, gsm)
  f_all <- list.files(gdir, full.names = TRUE)
  f_h5   <- grep("filtered_feature_bc_matrix\\.h5$", f_all, value = TRUE)
  f_pos  <- grep("tissue_positions_list\\.csv\\.gz$", f_all, value = TRUE)
  f_sf   <- grep("scalefactors_json\\.json\\.gz$", f_all, value = TRUE)
  f_img  <- grep("tissue_hires_image\\.png\\.gz$", f_all, value = TRUE)
  stopifnot(length(f_h5) == 1L, length(f_pos) == 1L, length(f_sf) == 1L)

  # spaceranger-standard spatial dir for native Read10X_Image
  sdir <- file.path(tmp_root, gsm, "spatial")
  dir.create(sdir, recursive = TRUE, showWarnings = FALSE)
  gunzip_to(f_pos, file.path(sdir, "tissue_positions_list.csv"))
  gunzip_to(f_sf,  file.path(sdir, "scalefactors_json.json"))
  has_hires <- length(f_img) == 1L
  if (has_hires) gunzip_to(f_img, file.path(sdir, "tissue_hires_image.png"))

  counts <- Seurat::Read10X_h5(f_h5)                            # sparse dgCMatrix only
  stopifnot(inherits(counts, "dgCMatrix"))

  img_obj <- tryCatch(
    Seurat::Read10X_Image(image.dir = sdir, image.name = "tissue_hires_image.png",
                          assay = "Spatial", slice = gsm, filter.matrix = TRUE,
                          image.type = "VisiumV1"),
    error = function(e) e)
  img_status <- "ok"
  if (inherits(img_obj, "error")) {
    img_status <- paste0("error: ", conditionMessage(img_obj))
    img_obj <- NULL
  }

  # n_in_tissue among barcodes matching the count matrix
  pos <- read.csv(file.path(sdir, "tissue_positions_list.csv"), header = FALSE,
                  col.names = c("barcode", "in_tissue", "array_row", "array_col",
                                "pxl_row_in_fullres", "pxl_col_in_fullres"),
                  colClasses = c("character", rep("integer", 5)))
  pos_m <- pos[pos$barcode %in% colnames(counts), , drop = FALSE]
  n_in_tissue <- sum(pos_m$in_tissue == 1L)

  obj <- CreateSeuratObject(counts = counts, assay = "Spatial", project = gsm)
  if (!is.null(img_obj)) {
    img_obj <- img_obj[Cells(obj)]
    obj[[gsm]] <- img_obj
  }
  obj <- NormalizeData(obj, assay = "Spatial", verbose = FALSE)
  obj <- FindVariableFeatures(obj, assay = "Spatial", selection.method = "vst",
                              nfeatures = 2000, verbose = FALSE)

  norm <- get_layer(obj, "data")
  tls_spot <- score_geneset(norm, TLS_MARKERS)
  fib_spot <- score_geneset(norm, FIB_MARKERS)
  obj$slice_id <- gsm; obj$tier <- "TierC_GSE210616"
  obj$patient_id <- patient_id; obj$tissue_type <- "primary_tumor"
  obj$tls_score_4g <- tls_spot; obj$fib_marker_score_3g <- fib_spot
  obj$n_in_tissue <- n_in_tissue

  rds_path <- file.path(OBJ_TIERC, paste0(gsm, ".rds"))
  saveRDS(lighten(obj), rds_path)

  ncnt <- obj$nCount_Spatial; nfeat <- obj$nFeature_Spatial
  manifest_rows[[gsm]] <- data.frame(
    slice_id = gsm, tier = "TierC_GSE210616", patient_id = patient_id,
    n_spots = ncol(obj), median_umi = stats::median(ncnt), median_genes = stats::median(nfeat),
    has_image = !is.null(img_obj), tls_score_mean = mean(tls_spot, na.rm = TRUE),
    rds_path = rds_path, stringsAsFactors = FALSE)
  summary_rows[[paste0(gsm, "_qc")]] <- data.frame(
    slice_id = gsm, tier = "TierC_GSE210616", n_in_tissue = n_in_tissue,
    has_hires_img = has_hires, sct_status = "not_run_tierC", image_name = img_status,
    stringsAsFactors = FALSE)
  summary_rows[[gsm]] <- marker_summary(norm, ALL_MARKERS, gsm, "TierC_GSE210616", patient_id)

  message(sprintf("    %s (%s) done | spots=%d in_tissue=%d medianUMI=%.0f medianGenes=%.0f tls=%.3f img=%s | %.1fs",
                  gsm, patient_id, ncol(obj), n_in_tissue, stats::median(ncnt),
                  stats::median(nfeat), mean(tls_spot, na.rm = TRUE), img_status,
                  proc.time()[3] - t0))
  rm(obj, counts, norm, ncnt, nfeat, tls_spot, fib_spot, pos, pos_m, img_obj)
  unlink(file.path(tmp_root, gsm), recursive = TRUE)
  invisible(gc(verbose = FALSE))
}
unlink(tmp_root, recursive = TRUE)

# ============================================================
# 51-slice manifest + per-slice QC + marker summary
# ============================================================
message("[outputs] manifest + QC + marker summary ...")
manifest <- rbindlist(manifest_rows)
stopifnot(nrow(manifest) == 51L)
fwrite(manifest, file.path(TAB_DIR, "spatial_51slices_manifest.tsv"), sep = "\t")

qc_rows <- rbindlist(summary_rows[grepl("_qc$", names(summary_rows))])
fwrite(qc_rows, file.path(TAB_DIR, "visium_51slices_qc.tsv"), sep = "\t")

mkr <- rbindlist(summary_rows[!grepl("_qc$", names(summary_rows))])
fwrite(mkr, file.path(TAB_DIR, "visium_spatial_marker_summary.tsv"), sep = "\t")

# ============================================================
# MOESM7 extraction (ST bound to Fig 3B ONLY; Bulk bound to Fig 3A)
# ============================================================
message("[outputs] MOESM7 ST/Bulk benchmark tables ...")
moesm7_st <- as.data.frame(readxl::read_excel(MOESM7, sheet = "ST"))
moesm7_st <- moesm7_st[!is.na(moesm7_st$celltype), , drop = FALSE]
moesm7_st$bound_figure <- "Fig 3B (ABCA8+ lpFib ONLY)"           # STRICT: not Fig 6D-E
moesm7_st$anchor <- "C10_lpFib_ABCA8"
fwrite(moesm7_st, file.path(TAB_DIR, "moesm7_st_fig3b_benchmark.tsv"), sep = "\t")

moesm7_bulk <- as.data.frame(readxl::read_excel(MOESM7, sheet = "Bulk"))
moesm7_bulk <- moesm7_bulk[!is.na(moesm7_bulk$celltype), , drop = FALSE]
colnames(moesm7_bulk)[colnames(moesm7_bulk) == "C10_lpFib_ABCA8"] <- "correlation"
moesm7_bulk$bound_figure <- "Fig 3A (TCGA bulk BayesPrism)"
moesm7_bulk$anchor <- "C10_lpFib_ABCA8"
fwrite(moesm7_bulk, file.path(TAB_DIR, "moesm7_bulk_fig3a_benchmark.tsv"), sep = "\t")

# ============================================================
# verify all 51 .rds readable + receipt
# ============================================================
message("[verify] re-checking all 51 .rds ...")
rds_ok <- vapply(manifest$rds_path, function(p) {
  file.exists(p) && tryCatch({ o <- readRDS(p); inherits(o, "Seurat") }, error = function(e) FALSE)
}, logical(1))

receipt <- list(
  step = "04_wave1_visium_51slices", script = "src/04_wave1_visium_51slices.R",
  finished_at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"), seed = 42,
  metrics = list(
    n_slices_total = nrow(manifest),
    n_slices_tierB_inhouse = sum(manifest$tier == "TierB_inhouse"),
    n_slices_tierC_gse210616 = sum(manifest$tier == "TierC_GSE210616"),
    total_spots_51 = sum(manifest$n_spots),
    n_patients_gse210616 = length(unique(manifest$patient_id[manifest$tier == "TierC_GSE210616"])),
    n_patients_inhouse = length(unique(manifest$patient_id[manifest$tier == "TierB_inhouse"])),
    all_51_rds_verified = all(rds_ok),
    median_spots_per_slice = stats::median(manifest$n_spots),
    tls_score_mean_range = range(manifest$tls_score_mean, na.rm = TRUE),
    moesm7_st_rows = nrow(moesm7_st), moesm7_bulk_rows = nrow(moesm7_bulk)),
  outputs = c(file.path(TAB_DIR, c("spatial_51slices_manifest.tsv", "visium_51slices_qc.tsv",
                                   "visium_spatial_marker_summary.tsv",
                                   "moesm7_st_fig3b_benchmark.tsv", "moesm7_bulk_fig3a_benchmark.tsv")),
              manifest$rds_path),
  r_version = R.version.string,
  packages = sapply(c("Seurat", "SeuratObject", "sctransform", "qs", "png", "jsonlite",
                      "data.table", "readxl", "Matrix"),
                    function(p) tryCatch(as.character(packageVersion(p)), error = function(e) NA))
)
write_json(receipt, file.path(RUN_DIR, "step04_visium51_receipt.json"),
           auto_unbox = TRUE, pretty = TRUE)
message(sprintf("[done] 51 slices | total_spots=%d | all_rds_ok=%s",
                sum(manifest$n_spots), all(rds_ok)))
stopifnot(all(rds_ok))
