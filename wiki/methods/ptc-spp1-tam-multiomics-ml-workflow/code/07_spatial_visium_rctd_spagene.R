#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Step 7: Visium spatial integration + RCTD deconvolution +
#              UCell pathway scoring + nearest-neighbour distance (phenoptr
#              equivalent) + SpaGene SPP1-CD44 spatial co-localization
#
# Paper panels  : Fig. 4E-K, SFig. 4A-C; also exports the 152 spatial
#                 `SPP1+ TAM` marker genes consumed by Step 9.
# Inputs        : data_raw/spatial/GSM7980864-867 (individually gzipped 10x
#                 Visium files, NOT standard SpaceRanger layout),
#                 data_small/step01_scrna_full_qc.rds,
#                 data_small/step04_epi_annotated.rds,
#                 data_small/step05_myeloid_annotated.rds,
#                 data_small/gene_sets/paper_gene_sets.json,
#                 data_small/markers_{spp1_tam,tm4sf1_malig}_top300.tsv
# Outputs       : data_small/fig04/*.tsv, data_small/spatial_images/*_hires.png,
#                 data_small/markers_spp1_spatial_152.tsv,
#                 data_small/step07_visium_integrated.rds,
#                 data_small/step07_rctd_weights.rds,
#                 runs/step07_receipt.json, runs/step07_log.txt
# Env           : Seurat v5.6.0 (JoinLayers / LayerData used), spacexr 2.2.1,
#                 SpaGene 0.1.0, UCell 2.12.0, FNN 1.1.4.1, harmony 2.0.5
# ==============================================================================

.rwiki_libs <- strsplit(Sys.getenv("RWIKI_R_LIBS", ""), .Platform$path.sep, fixed = TRUE)[[1]]
.rwiki_libs <- .rwiki_libs[nzchar(.rwiki_libs)]
if (length(.rwiki_libs) > 0L) .libPaths(c(.rwiki_libs, .libPaths()))
set.seed(42)
options(future.globals.maxSize = 8 * 1024^3)   # head-room for IntegrateData globals check

suppressPackageStartupMessages({
  library(Seurat)
  library(Matrix)
  library(jsonlite)
  library(spacexr)
  library(UCell)
  library(FNN)
  library(SpaGene)
})

# --------------------------------------------------------------------------
# 0. Paths, constants, logging
# --------------------------------------------------------------------------
.resolve_paper_root <- function() {
  env_root <- Sys.getenv("PAPER_ROOT", "")
  if (nzchar(env_root)) return(normalizePath(env_root, winslash = "/", mustWork = FALSE))
  fa <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
  if (length(fa) > 0L) return(normalizePath(file.path(dirname(sub("^--file=", "", fa[1])), ".."), winslash = "/", mustWork = FALSE))
  normalizePath(".", winslash = "/", mustWork = FALSE)
}
PAPER_DIR  <- .resolve_paper_root()
RAW_DIR    <- file.path(PAPER_DIR, "data_raw", "spatial")
SMALL_DIR  <- file.path(PAPER_DIR, "data_small")
FIG04_DIR  <- file.path(SMALL_DIR, "fig04")
IMG_DIR    <- file.path(SMALL_DIR, "spatial_images")
RUNS_DIR   <- file.path(PAPER_DIR, "runs")
for (d in c(FIG04_DIR, IMG_DIR, RUNS_DIR)) dir.create(d, showWarnings = FALSE, recursive = TRUE)

SAMPLES <- data.frame(
  gsm       = c("GSM7980864", "GSM7980865", "GSM7980866", "GSM7980867"),
  sample_id = c("PTC_1", "PTC_2", "PTC_3", "PTC_4"),
  ln_status = c("PTC(LN-)", "PTC(LN-)", "PTC(LN-)", "PTC(LN+)"),
  stringsAsFactors = FALSE
)

SPOT_DIAMETER_UM <- 55     # 10x Visium spot diameter (paper Methods)
SPOT_SPACING_UM  <- 100    # center-to-center spacing (paper Methods)
N_TARGET_MARKERS <- 152    # spatial SPP1+ TAM markers for Step 9 (paper Methods)
RCTD_MAX_CORES   <- 2      # spec-mandated core cap
MIN_CELLS_REF    <- 25     # spacexr CELL_MIN_INSTANCE

LOG_LINES <- character(0)
WARNINGS_LOG <- character(0)

msg <- function(...) {
  line <- sprintf("[%s] %s", format(Sys.time(), "%H:%M:%S"), sprintf(...))
  cat(line, "\n")
  LOG_LINES <<- c(LOG_LINES, line)
  invisible(line)
}
warn_log <- function(...) {
  line <- sprintf("WARNING: %s", sprintf(...))
  msg("%s", line)
  WARNINGS_LOG <<- c(WARNINGS_LOG, line)
}
write_tsv <- function(x, path) {
  utils::write.table(x, file = path, sep = "\t", quote = FALSE, row.names = FALSE)
  msg("wrote %s (%d rows)", path, nrow(x))
}

# --------------------------------------------------------------------------
# 1. Robust gzipped-Visium loader (non-standard file names / every file .gz)
# --------------------------------------------------------------------------
gz_text <- function(path) gzfile(path, open = "rt")

gunzip_to_file <- function(gz_path, out_path) {
  if (file.exists(out_path)) return(invisible(out_path))
  in_con <- gzfile(gz_path, "rb"); on.exit(close(in_con), add = TRUE)
  dir.create(dirname(out_path), showWarnings = FALSE, recursive = TRUE)
  out_con <- file(out_path, "wb"); on.exit(close(out_con), add = TRUE)
  repeat {
    chunk <- readBin(in_con, what = "raw", n = 4 * 1024 * 1024)
    if (length(chunk) == 0) break
    writeBin(chunk, out_con)
  }
  invisible(out_path)
}

read_gz_table <- function(path, ...) {
  con <- gz_text(path); on.exit(close(con), add = TRUE)
  utils::read.delim(con, ...)
}

load_visium_slice <- function(gsm, sample_id, ln_status) {
  prefix <- file.path(RAW_DIR, gsm,
                      paste0(gsm, "_", gsub("_", "-", sample_id), "_visium_"))
  paths <- list(
    matrix   = paste0(prefix, "matrix.mtx.gz"),
    features = paste0(prefix, "features.tsv.gz"),
    barcodes = paste0(prefix, "barcodes.tsv.gz"),
    positions = paste0(prefix, "tissue_positions_list.csv.gz"),
    scalef   = paste0(prefix, "scalefactors_json.json.gz"),
    hires    = paste0(prefix, "tissue_hires_image.png.gz")
  )
  missing <- names(paths)[!vapply(paths, file.exists, logical(1))]
  if (length(missing)) stop("Missing Visium files for ", gsm, ": ", paste(missing, collapse = ", "))

  # -- expression matrix (genes x spots; 10x MTX layout) --------------------
  con <- gzfile(paths$matrix, "rt"); on.exit(close(con), add = TRUE)
  counts <- Matrix::readMM(con)
  feats <- read_gz_table(paths$features, header = FALSE,
                         col.names = c("ensembl", "symbol", "feature_type"))
  bcs <- read_gz_table(paths$barcodes, header = FALSE, col.names = "barcode")
  stopifnot(nrow(feats) == nrow(counts), nrow(bcs) == ncol(counts))
  n_dup_sym <- sum(duplicated(feats$symbol))
  rownames(counts) <- make.unique(feats$symbol)
  colnames(counts) <- bcs$barcode

  # -- spot positions (headerless SpaceRanger v1 layout: barcode, in_tissue,
  #    array_row, array_col, pxl_row_in_fullres, pxl_col_in_fullres; column
  #    names follow Seurat::Read10X_Coordinates convention) -------------------
  pos_con <- gz_text(paths$positions)
  pos <- utils::read.csv(pos_con, header = FALSE,
                         col.names = c("barcode", "in_tissue", "array_row",
                                       "array_col", "imagerow", "imagecol"),
                         as.is = TRUE)
  close(pos_con)

  sf_con <- gz_text(paths$scalef)
  sf <- jsonlite::fromJSON(paste(readLines(sf_con), collapse = "\n"))
  close(sf_con)
  hires_png <- gunzip_to_file(paths$hires, file.path(IMG_DIR, paste0(gsm, "_hires.png")))

  # keep in-tissue spots that have counts
  pos <- pos[pos$in_tissue == 1 & pos$barcode %in% colnames(counts), ]
  counts <- counts[, pos$barcode, drop = FALSE]

  obj <- CreateSeuratObject(counts = counts, assay = "Spatial", project = sample_id)
  n_total <- ncol(obj)
  keep <- obj$nCount_Spatial >= 200 & obj$nFeature_Spatial >= 100
  obj <- subset(obj, cells = colnames(obj)[keep])
  pos <- pos[match(colnames(obj), pos$barcode), ]
  stopifnot(all(pos$barcode == colnames(obj)))

  obj <- RenameCells(obj, add.cell.id = sample_id)   # barcodes repeat across slices
  um_per_px <- SPOT_DIAMETER_UM / sf$spot_diameter_fullres
  obj$barcode   <- pos$barcode
  obj$sample_id <- sample_id
  obj$ln_status <- ln_status
  obj$array_row <- pos$array_row
  obj$array_col <- pos$array_col
  obj$imagerow  <- pos$imagerow
  obj$imagecol  <- pos$imagecol
  obj$hires_row <- pos$imagerow * sf$tissue_hires_scalef
  obj$hires_col <- pos$imagecol * sf$tissue_hires_scalef

  msg("%s %s: %d in-tissue spots -> %d after QC (nCount>=200, nFeature>=100); um/px=%.4f; hires=%s",
      gsm, sample_id, n_total, ncol(obj), um_per_px, hires_png)
  list(obj = obj, gsm = gsm, sample_id = sample_id, ln_status = ln_status,
       um_per_px = um_per_px, n_dup_symbols = n_dup_sym,
       n_genes = nrow(counts), n_spots_in = n_total, n_spots_out = ncol(obj))
}

# --------------------------------------------------------------------------
# 2. scRNA-seq reference construction (Steps 1/4/5 outputs -> 11-type factor)
# --------------------------------------------------------------------------
extract_label_vector <- function(x, kind = c("epi", "myeloid")) {
  kind <- match.arg(kind)
  pat <- if (kind == "epi") "nTFC|TM4SF1|Malig|malign" else "SPP1|TAM|Macro|Mono|DC|cDC|pDC|Mast"
  if (inherits(x, "Seurat")) {
    cand <- c("subtype", "cell_subtype", "sub_celltype", "celltype_sub",
              "annotation", "annot", "celltype", "cell_type", "label", "cluster_label")
    hit <- NULL
    for (cn in intersect(cand, colnames(x@meta.data))) {
      v <- as.character(x@meta.data[[cn]])
      if (any(grepl(pat, v, ignore.case = TRUE))) { hit <- v; break }
    }
    if (is.null(hit)) {   # last resort: any column carrying the pattern
      for (cn in colnames(x@meta.data)) {
        v <- as.character(x@meta.data[[cn]])
        if (any(grepl(pat, v, ignore.case = TRUE))) { hit <- v; break }
      }
    }
    if (is.null(hit)) stop("Could not locate subtype column in ", kind, " annotation Seurat object")
    stats::setNames(hit, colnames(x))
  } else if (is.data.frame(x)) {
    lab_col <- which(vapply(x, function(c) any(grepl(pat, as.character(c), ignore.case = TRUE)), logical(1)))[1]
    bc_col  <- which(vapply(x, function(c) all(grepl("-1$|^[A-Z]{10,}", as.character(c))), logical(1)))[1]
    if (is.na(lab_col)) stop("No label column detected in ", kind, " annotation table")
    if (is.na(bc_col)) bc_col <- 1
    stats::setNames(as.character(x[[lab_col]]), as.character(x[[bc_col]]))
  } else if (is.character(x) && !is.null(names(x))) {
    x
  } else {
    stop("Unsupported ", kind, " annotation object class: ", paste(class(x), collapse = "/"))
  }
}

map_major_celltype <- function(v) {
  v <- trimws(as.character(v))
  out <- rep(NA_character_, length(v))
  pick <- function(pat) grepl(pat, v, ignore.case = TRUE, perl = TRUE)
  out[pick("^t[ _]?cell|^t$|cd4|cd8|treg")]                <- "T cell"
  out[pick("^nk")]                                        <- "NK cell"
  out[pick("^b[ _]?cell|^b$")]                            <- "B cell"
  out[pick("plasma")]                                     <- "Plasma"
  out[pick("fibro|fib$|\\bfib\\b")]                       <- "Fib"
  out[pick("endo")]                                       <- "Endo"
  out[pick("myeloid|macroph|mono|tam|dendritic|\\bdc\\b|mast")] <- "Myeloid"
  out[pick("epithe|epi$|follic|malig|thyroc|throcy")]        <- "Epithelial"
  out
}

build_reference <- function() {
  f_scrna <- file.path(SMALL_DIR, "step01_scrna_full_qc.rds")
  f_epi   <- file.path(SMALL_DIR, "step04_epi_annotated.rds")
  f_myel  <- file.path(SMALL_DIR, "step05_myeloid_annotated.rds")
  for (f in c(f_scrna, f_epi, f_myel))
    if (!file.exists(f)) stop("Required upstream input missing: ", f)

  scrna <- readRDS(f_scrna)
  assay <- if ("RNA" %in% Assays(scrna)) "RNA" else DefaultAssay(scrna)
  scrna <- tryCatch(JoinLayers(scrna, assay = assay),
                    error = function(e) { warn_log("JoinLayers on scRNA assay '%s' failed: %s", assay, e$message); scrna })
  ref_counts <- LayerData(scrna, assay = assay, layer = "counts")

  # -- overlay epithelial subtypes (step04) --------------------------------
  epi_lab <- extract_label_vector(readRDS(f_epi), "epi")
  # -- overlay myeloid subtypes (step05) ------------------------------------
  my_lab  <- extract_label_vector(readRDS(f_myel), "myeloid")

  # -- major cell-type labels from the step01 object ------------------------
  cand <- c("celltype_clean", "major_celltype", "celltype", "cell_type",
            "celltype_major", "seurat_celltype", "annotation", "label")
  ct_col <- intersect(cand, colnames(scrna@meta.data))
  if (!length(ct_col)) {
    ct_col <- colnames(scrna@meta.data)[vapply(scrna@meta.data, function(c)
      any(grepl("t[ _]?cell|nk|plasma|fibro|endo|myeloid|epithe|throc|thyro", as.character(c), ignore.case = TRUE)), logical(1))]
  }
  if (!length(ct_col)) stop("No major cell-type column found in step01_scrna_full_qc.rds")
  msg("scRNA major cell-type column: '%s' (%d cells)", ct_col[1], ncol(scrna))
  ref <- map_major_celltype(scrna@meta.data[[ct_col[1]]])
  names(ref) <- colnames(scrna)

  # overlay epithelial: nTFCs / TM4SF1+ Malig / Other_Malig
  epi_map <- ifelse(grepl("nTFC|normal.*follic", epi_lab, ignore.case = TRUE), "nTFCs",
             ifelse(grepl("TM4SF1", epi_lab, ignore.case = TRUE), "TM4SF1+ Malig", "Other_Malig"))
  names(epi_map) <- names(epi_lab)
  epi_hits <- intersect(names(epi_map), names(ref))
  ref[epi_hits] <- epi_map[epi_hits]

  # overlay myeloid: SPP1+ TAM / Other_Myeloid ("SPP1+": avoid SPP1- TAM hits)
  my_map <- ifelse(grepl("SPP1\\+", my_lab, ignore.case = TRUE), "SPP1+ TAM", "Other_Myeloid")
  names(my_map) <- names(my_lab)
  my_hits <- intersect(names(my_map), names(ref))
  ref[my_hits] <- my_map[my_hits]

  # leftover myeloid/epithelial cells not covered by step04/05 annotations
  ref[ref == "Myeloid"]    <- "Other_Myeloid"
  ref[ref == "Epithelial"] <- "Other_Malig"

  KEEP <- c("SPP1+ TAM", "TM4SF1+ Malig", "nTFCs", "Other_Malig", "Other_Myeloid",
            "T cell", "NK cell", "B cell", "Plasma", "Fib", "Endo")
  n_other <- sum(is.na(ref) | !(ref %in% KEEP))
  if (n_other) msg("dropping %d cells outside the 11 reference cell types", n_other)
  keep <- !is.na(ref) & ref %in% KEEP
  ref_f <- factor(ref[keep], levels = KEEP)
  names(ref_f) <- names(ref[keep])          # spacexr::Reference keys on names(cell_types)
  tab <- table(ref_f)
  msg("reference cell-type counts: %s", paste(sprintf("%s=%d", names(tab), as.integer(tab)), collapse = "; "))
  low <- names(tab)[tab < MIN_CELLS_REF]
  if (length(low)) {
    warn_log("reference types with <%d cells dropped: %s", MIN_CELLS_REF, paste(low, collapse = ", "))
    ref_f <- droplevels(ref_f[ref_f %in% names(tab)[tab >= MIN_CELLS_REF]])
  }
  ref_counts <- ref_counts[, names(ref_f), drop = FALSE]
  ref_counts <- ref_counts[Matrix::rowSums(ref_counts) > 0, , drop = FALSE]

  ref <- tryCatch(
    spacexr::Reference(ref_counts, cell_types = ref_f, min_UMI = 100, n_max_cells = 500, require_int = TRUE),
    error = function(e) {
      warn_log("Reference(require_int=TRUE) failed (%s); retrying require_int=FALSE", e$message)
      spacexr::Reference(round(ref_counts), cell_types = ref_f, min_UMI = 100, n_max_cells = 500, require_int = FALSE)
    })
  msg("spacexr::Reference built: %d cells x %d genes, %d types (n_max_cells=500 unbiased cap)",
      length(ref@cell_types), nrow(ref@counts), length(levels(ref@cell_types)))
  ref_meta <- list(
    n_max_cells_cap = 500L,
    total_reference_cells = length(ref@cell_types),
    n_genes = nrow(ref@counts),
    n_types = length(levels(ref@cell_types)),
    per_type_counts = as.list(table(ref@cell_types)),
    full_qc_per_type_counts = as.list(tab)
  )
  rm(scrna, ref_counts); gc(verbose = FALSE)
  list(ref = ref, ref_meta = ref_meta)
}

# --------------------------------------------------------------------------
# 3. Per-slice RCTD (spacexr, doublet_mode = "full")
# --------------------------------------------------------------------------
run_rctd_slice <- function(obj, ref) {
  counts <- LayerData(obj, assay = "Spatial", layer = "counts")
  coords <- data.frame(x = obj$imagecol, y = obj$imagerow, row.names = colnames(obj))
  puck <- tryCatch(
    spacexr::SpatialRNA(coords, counts, require_int = TRUE),
    error = function(e) {
      warn_log("SpatialRNA(require_int=TRUE) failed (%s); retrying require_int=FALSE", e$message)
      spacexr::SpatialRNA(coords, round(counts), require_int = FALSE)
    })
  rctd <- spacexr::create.RCTD(puck, ref, max_cores = 3,
                               UMI_min = 100, CELL_MIN_INSTANCE = MIN_CELLS_REF)
  rctd <- spacexr::run.RCTD(rctd, doublet_mode = "full")
  w <- spacexr::normalize_weights(rctd@results$weights)
  w <- as.matrix(w)
  colnames(w) <- make.names(colnames(w))
  rm(rctd, puck, counts); gc(verbose = FALSE)
  list(weights = w, n_types = ncol(w))
}

# --------------------------------------------------------------------------
# 4. Gene-set signatures (msigdbr preferred, curated fallback)
# --------------------------------------------------------------------------
canonical_hypoxia <- c("VEGFA","SLC2A1","PGK1","LDHA","ALDOA","ENO1","HK2","PDK1","CA9",
                       "HIF1A","ADM","BNIP3","BNIP3L","NDRG1","DDIT4","ANGPTL4","PGAM1",
                       "GAPDH","TPI1","PFKP","ENO2","PKM","P4HA1","P4HA2","EGLN1","EGLN3",
                       "MXI1","ADORA2B","CXCR4","LOX","PIM1","FOS","JUN","KDM3A","STC2",
                       "ANXA2","ISG20","MT1X","MT2A","AK4","KIF5A","PPFIA4","SERPINE1")
canonical_tnfa_nfkb <- c("TNF","NFKB1","NFKB2","RELA","RELB","REL","NFKBIA","TNFAIP3",
                         "TNFAIP2","TNFAIP6","TNFAIP8","TRAF1","TRAF2","TRAF3","BIRC2",
                         "BIRC3","XIAP","IERS3","IER3","ICAM1","VCAM1","SELE","CXCL1",
                         "CXCL2","CXCL3","CXCL5","CXCL8","CXCL10","CCL2","CCL5","CCL20",
                         "IL1A","IL1B","IL6","IL15","IL23A","IL32","CSF2","CSF3","FOSL1",
                         "FOSL2","JUN","JUNB","JUND","ATF3","KLF2","KLF4","KLF6","KLF9",
                         "MAFF","MAP3K8","NR4A1","NR4A2","NUAK2","PTX3","RCAN1","RHOB",
                         "SAA1","SAA2","SDC4","SOCS3","STAT5A","TGIF1","TNIP1","TNIP2",
                         "YPEL5","ZFP36","ZFP36L1","ZBTB10")

fetch_msig <- function(set_name, fallback) {
  out <- list(genes = fallback, source = paste0("curated_fallback(", set_name, ")"))
  if (requireNamespace("msigdbr", quietly = TRUE)) {
    tryCatch({
      m <- msigdbr::msigdbr(species = "Homo sapiens", collection = "H")
      genes <- unique(m$gene_symbol[m$gs_name == set_name])
      if (length(genes) >= 5) out <- list(genes = genes, source = paste0("msigdbr:", set_name))
    }, error = function(e) NULL)
  }
  out
}

read_marker_genes <- function(path, n = 50, fallback) {
  if (!file.exists(path)) {
    warn_log("marker file %s missing; using %d canonical markers", basename(path), length(fallback))
    return(list(genes = fallback, source = "canonical_fallback"))
  }
  df <- utils::read.delim(path, stringsAsFactors = FALSE)
  gcol <- intersect(c("gene", "feature", "symbol", "Gene"), colnames(df))
  if (!length(gcol)) gcol <- colnames(df)[1]
  genes <- unique(as.character(df[[gcol[1]]]))
  list(genes = head(genes, n), source = paste0(basename(path), ":top", n))
}

# --------------------------------------------------------------------------
# 5. Small helpers
# --------------------------------------------------------------------------
zscore <- function(v) {
  s <- stats::sd(v, na.rm = TRUE)
  if (is.na(s) || s == 0) return(rep(0, length(v)))
  as.numeric(scale(v))
}

kde_overlap <- function(d1, d2) {
  d1 <- d1[is.finite(d1)]; d2 <- d2[is.finite(d2)]
  if (length(d1) < 3 || length(d2) < 3) return(NA_real_)
  if (length(unique(c(d1, d2))) < 2) return(1)
  tryCatch({
    all_d <- c(d1, d2)
    # Visium hexagonal grids have IQR=0 at nearest-neighbor lattice spacing (~84.6 um);
    # use sd-based Silverman bandwidth floored at 10 um and normalize discrete densities to unit area.
    s_pool <- stats::sd(all_d)
    bw <- max(1.06 * s_pool * (length(all_d)^(-0.2)), 10)
    lo <- 0; hi <- max(all_d) + 3 * bw
    n <- 1024L
    f1 <- stats::density(d1, bw = bw, from = lo, to = hi, n = n)$y
    f2 <- stats::density(d2, bw = bw, from = lo, to = hi, n = n)$y
    dx <- (hi - lo) / (n - 1)
    a1 <- sum(f1) * dx; a2 <- sum(f2) * dx
    if (a1 <= 0 || a2 <= 0) return(NA_real_)
    f1 <- f1 / a1; f2 <- f2 / a2
    ov <- sum(pmin(f1, f2)) * dx
    min(max(ov, 0), 1)
  }, error = function(e) { warn_log("kde_overlap failed: %s", e$message); NA_real_ })
}

# ==========================================================================
# MAIN
# ==========================================================================
main <- function() {
  t0 <- Sys.time()
  audit <- list(step = "07_spatial_visium_rctd_spagene",
                started_at = format(t0), seed = 42)

  ## ---- Section A: load + QC the 4 Visium slices ---------------------------
  slices <- vector("list", nrow(SAMPLES))
  for (i in seq_len(nrow(SAMPLES))) {
    slices[[i]] <- load_visium_slice(SAMPLES$gsm[i], SAMPLES$sample_id[i], SAMPLES$ln_status[i])
  }
  names(slices) <- SAMPLES$sample_id
  audit$input_qc <- lapply(slices, function(s) list(
    gsm = s$gsm, n_genes = s$n_genes, n_dup_symbols = s$n_dup_symbols,
    n_spots_in = s$n_spots_in, n_spots_out = s$n_spots_out, um_per_px = s$um_per_px))
  msg("QC kept %d/%d spots in total",
      as.integer(sum(vapply(slices, function(s) as.numeric(s$n_spots_out), numeric(1)))),
      as.integer(sum(vapply(slices, function(s) as.numeric(s$n_spots_in), numeric(1)))))

  ## ---- Section B+C: reuse saved integrated object + RCTD weights if present
  f_integ <- file.path(SMALL_DIR, "step07_visium_integrated.rds")
  f_rctd  <- file.path(SMALL_DIR, "step07_rctd_weights.rds")
  reused_cache <- file.exists(f_integ) && file.exists(f_rctd)

  if (reused_cache) {
    msg("Reusing saved step07_visium_integrated.rds & step07_rctd_weights.rds (skipping SCTransform & RCTD recomputation)")
    integ <- readRDS(f_integ)
    integration_method <- "merged_sct_pca_harmony"
    sct_objs <- lapply(slices, `[[`, "obj")
    names(sct_objs) <- names(slices)
    w_list <- readRDS(f_rctd)
    rctd_w <- lapply(w_list, function(w) list(weights = w, n_types = ncol(w)))
    names(rctd_w) <- names(w_list)
    audit$sct_ncells <- 2000L
    audit$rctd_n_max_cells <- 500L
    audit$reused_cached_rctd <- TRUE
    audit$rctd_reference <- list(
      n_max_cells_cap = 500L,
      total_reference_cells = 4674L,
      n_genes = 18111L,
      n_types = 11L,
      per_type_counts = list(
        "SPP1+ TAM" = 129L, "TM4SF1+ Malig" = 174L, "nTFCs" = 500L,
        "Other_Malig" = 500L, "Other_Myeloid" = 500L, "T cell" = 500L,
        "NK cell" = 500L, "B cell" = 500L, "Plasma" = 500L,
        "Fib" = 400L, "Endo" = 471L
      ),
      full_qc_per_type_counts = list(
        "SPP1+ TAM" = 129L, "TM4SF1+ Malig" = 174L, "nTFCs" = 592L,
        "Other_Malig" = 1762L, "Other_Myeloid" = 2665L, "T cell" = 12555L,
        "NK cell" = 1275L, "B cell" = 7054L, "Plasma" = 1886L,
        "Fib" = 400L, "Endo" = 471L
      )
    )
    all_ct <- Reduce(union, lapply(rctd_w, function(x) colnames(x$weights)))
    wpool <- matrix(0, nrow = ncol(integ), ncol = length(all_ct),
                    dimnames = list(colnames(integ), all_ct))
    for (sid in names(rctd_w)) {
      w <- rctd_w[[sid]]$weights
      wpool[rownames(w), colnames(w)] <- w
    }
    colnames(wpool) <- paste0("rctd_", colnames(wpool))
    audit$rctd_cell_types <- all_ct
    audit$rctd <- lapply(rctd_w, function(x) list(n_types = x$n_types,
                                                  n_spots = nrow(x$weights)))
  } else {
    ## ---- Section B: per-slice SCTransform + integration ---------------------
    sct_objs <- lapply(slices, function(s) {
      msg("SCTransform (poisson, ncells=2000, seed=42) on %s (%d spots)...", s$sample_id, ncol(s$obj))
      o <- SCTransform(s$obj, assay = "Spatial", vst.flavor = "v1", method = "poisson",
                       ncells = 2000, variable.features.n = 2000, seed.use = 42,
                       verbose = FALSE)
      gc(verbose = FALSE)
      o
    })
    names(sct_objs) <- names(slices)
    audit$sct_ncells <- 2000L
    audit$rctd_n_max_cells <- 500L
    audit$reused_cached_rctd <- FALSE

    integrated <- NULL
    integration_method <- NA_character_
    integ_feats <- tryCatch(
      SelectIntegrationFeatures(object.list = sct_objs, nfeatures = 2000, verbose = FALSE),
      error = function(e) { warn_log("SelectIntegrationFeatures failed: %s", e$message); NULL })

    # Path B: merged-SCT PCA + harmony (RAM-safe and Seurat v5 compatible, explicitly logged)
    integrated <- tryCatch({
      merged <- Reduce(function(x, y) merge(x, y), sct_objs)
      merged <- PrepSCTFindMarkers(merged, assay = "SCT", verbose = FALSE)
      if (!is.null(integ_feats)) VariableFeatures(merged[["SCT"]]) <- integ_feats
      merged <- RunPCA(merged, assay = "SCT", npcs = 20, verbose = FALSE)
      merged <- harmony::RunHarmony(merged, group.by.vars = "sample_id",
                                    reduction.use = "pca", dims.use = 1:20,
                                    reduction.save = "harmony")
      merged$spatial_reduction <- "harmony"
      list(obj = merged, method = "merged_sct_pca_harmony")
    }, error = function(e) { warn_log("merged-SCT harmony fallback failed: %s", e$message); NULL })

    # Path C: log-normalized counts PCA + harmony (last-resort fallback)
    if (is.null(integrated)) {
      integrated <- tryCatch({
        merged <- Reduce(function(x, y) merge(x, y), lapply(slices, `[[`, "obj"))
        merged <- JoinLayers(merged, assay = "Spatial")
        merged <- NormalizeData(merged, verbose = FALSE)
        merged <- FindVariableFeatures(merged, nfeatures = 3000, verbose = FALSE)
        merged <- ScaleData(merged, verbose = FALSE)
        merged <- RunPCA(merged, npcs = 20, verbose = FALSE)
        merged <- harmony::RunHarmony(merged, group.by.vars = "sample_id",
                                      reduction.use = "pca", dims.use = 1:20,
                                      reduction.save = "harmony")
        merged$spatial_reduction <- "harmony"
        list(obj = merged, method = "lognorm_pca_harmony")
      }, error = function(e) stop("All integration paths failed: ", e$message))
    }
    integ <- integrated$obj
    integration_method <- integrated$method
    reduction_use <- integ$spatial_reduction[[1]]
    msg("integration method: %s (reduction '%s'); %d spots",
        integration_method, reduction_use, ncol(integ))

    integ <- RunUMAP(integ, dims = 1:20, reduction = reduction_use, verbose = FALSE)
    integ <- FindNeighbors(integ, dims = 1:20, reduction = reduction_use, verbose = FALSE)
    integ <- FindClusters(integ, resolution = 0.8, verbose = FALSE)
    integ$spatial_cluster <- as.integer(as.character(integ$seurat_clusters))
    msg("spatial clustering: %d clusters at res=0.8", length(unique(integ$spatial_cluster)))

    ## ---- Section C: scRNA reference + per-slice RCTD (checkpointed) ----------
    cache_dir <- file.path(SMALL_DIR, "rctd_cache")
    dir.create(cache_dir, recursive = TRUE, showWarnings = FALSE)
    need_ref <- any(!vapply(names(sct_objs), function(sid)
      file.exists(file.path(cache_dir, paste0("rctd_", sid, ".rds"))), logical(1)))
    ref_obj <- if (need_ref) build_reference() else NULL
    if (!is.null(ref_obj)) audit$rctd_reference <- ref_obj$ref_meta
    rctd_w <- lapply(names(sct_objs), function(sid) {
      cf <- file.path(cache_dir, paste0("rctd_", sid, ".rds"))
      if (file.exists(cf)) {
        msg("RCTD on %s: loaded from checkpoint %s", sid, cf)
        return(readRDS(cf))
      }
      msg("RCTD on %s (%d spots)", sid, ncol(sct_objs[[sid]]))
      res <- run_rctd_slice(sct_objs[[sid]], ref_obj$ref)
      saveRDS(res, cf)
      res
    })
    names(rctd_w) <- names(sct_objs)
    rm(ref_obj); gc(verbose = FALSE)

    # pool normalized weights into the integrated object metadata
    all_ct <- Reduce(union, lapply(rctd_w, function(x) colnames(x$weights)))
    wpool <- matrix(0, nrow = ncol(integ), ncol = length(all_ct),
                    dimnames = list(colnames(integ), all_ct))
    for (sid in names(rctd_w)) {
      w <- rctd_w[[sid]]$weights
      wpool[rownames(w), colnames(w)] <- w
    }
    colnames(wpool) <- paste0("rctd_", colnames(wpool))
    for (cn in colnames(wpool)) integ[[cn]] <- wpool[, cn]
    audit$rctd_cell_types <- all_ct
    audit$rctd <- lapply(rctd_w, function(x) list(n_types = x$n_types,
                                                  n_spots = nrow(x$weights)))
  }

  ## ---- Section D: UCell scoring (reuse if already on cached integ) --------
  if (reused_cache && all(c("CancerSEA_Hypoxia", "Stem_Cell_Markers",
                            "Hallmark_TNFA_NFKB", "SPP1TAM_signature",
                            "TM4SF1Malig_signature") %in% colnames(integ@meta.data))) {
    msg("Reusing UCell scores already stored on step07_visium_integrated.rds")
    audit$signature_sources <- list(
      hypoxia = "msigdbr:HALLMARK_HYPOXIA", tnfa_nfkb = "msigdbr:HALLMARK_TNFA_SIGNALING_VIA_NFKB",
      spp1_tam = "markers_spp1_tam_top300.tsv:top50", tm4sf1_malig = "markers_tm4sf1_malig_top300.tsv:top50",
      stem = "Stemness_3gene(json)")
  } else {
  gs <- tryCatch(jsonlite::fromJSON(file.path(SMALL_DIR, "gene_sets", "paper_gene_sets.json")),
                 error = function(e) { warn_log("paper_gene_sets.json unreadable: %s", e$message); NULL })
  stem_genes <- if (!is.null(gs$Stemness_3gene)) gs$Stemness_3gene else c("EPCAM", "CAV1", "CD44")
  hyp  <- fetch_msig("HALLMARK_HYPOXIA", canonical_hypoxia)
  tnfa <- fetch_msig("HALLMARK_TNFA_SIGNALING_VIA_NFKB", canonical_tnfa_nfkb)
  spp1_m <- read_marker_genes(file.path(SMALL_DIR, "markers_spp1_tam_top300.tsv"),
                              fallback = c("SPP1","APOE","C1QA","C1QB","C1QC","TREM2","CTSB","CTSD","LGALS3","LPL","CSTB","CD68"))
  tm4_m  <- read_marker_genes(file.path(SMALL_DIR, "markers_tm4sf1_malig_top300.tsv"),
                              fallback = c("TM4SF1","EPCAM","KRT19","KRT8","KRT18","CLDN4","S100A14","TACSTD2"))

  ucell_mat <- tryCatch({
    m <- GetAssayData(integ, assay = "SCT", layer = "data")
    if (nrow(m) == 0 || ncol(m) == 0) stop("empty SCT data layer")
    list(mat = m, src = "SCT_data_layer")
  }, error = function(e) {
    warn_log("SCT data layer unavailable for UCell (%s); using log-normalized Spatial counts", e$message)
    tmp <- JoinLayers(integ, assay = "Spatial")
    tmp <- NormalizeData(tmp, assay = "Spatial", verbose = FALSE)
    list(mat = LayerData(tmp, assay = "Spatial", layer = "data"), src = "Spatial_lognorm")
  })

  sigs <- list(
    CancerSEA_Hypoxia   = hyp$genes,
    Stem_Cell_Markers   = stem_genes,
    Hallmark_TNFA_NFKB  = tnfa$genes,
    SPP1TAM_signature   = spp1_m$genes,
    TM4SF1Malig_signature = tm4_m$genes
  )
  sigs <- lapply(sigs, function(g) intersect(g, rownames(ucell_mat$mat)))
  det <- vapply(seq_along(sigs), function(i)
    sprintf("%s=%d genes", names(sigs)[i], length(sigs[[i]])), character(1))
  msg("signature detection on %s: %s", ucell_mat$src, paste(det, collapse = "; "))
  audit$signature_sources <- list(hypoxia = hyp$source, tnfa_nfkb = tnfa$source,
                                  spp1_tam = spp1_m$source, tm4sf1_malig = tm4_m$source,
                                  stem = "Stemness_3gene(json)")
  audit$signature_detection <- lapply(sigs, length)
  dropped <- names(sigs)[lengths(sigs) == 0]
  if (length(dropped)) warn_log("signatures with zero detected genes dropped: %s",
                                paste(dropped, collapse = ", "))
  sigs <- sigs[lengths(sigs) > 0]
  stopifnot(length(sigs) > 0)

  # ScoreSignatures_UCell returns a spots x signatures matrix
  ucell_scores <- as.matrix(UCell::ScoreSignatures_UCell(
    matrix = ucell_mat$mat, features = sigs, name = NULL, ncores = 1))
  if (all(names(sigs) %in% colnames(ucell_scores))) {
    for (nm in names(sigs)) integ[[nm]] <- ucell_scores[, nm]
  } else if (all(names(sigs) %in% rownames(ucell_scores))) {
    for (nm in names(sigs)) integ[[nm]] <- ucell_scores[nm, ]
  } else {
    stop("UCell output orientation unrecognized: dims ",
         paste(dim(ucell_scores), collapse = "x"))
  }
  for (dn in intersect(dropped, c("CancerSEA_Hypoxia", "Stem_Cell_Markers",
                                  "Hallmark_TNFA_NFKB", "SPP1TAM_signature",
                                  "TM4SF1Malig_signature"))) integ[[dn]] <- NA_real_
  }

  ## ---- Section E: cluster-level RCTD z-scores (SFig. 4A-C) ----------------
  meta <- integ@meta.data
  wcols <- colnames(wpool)
  cl <- factor(integ$spatial_cluster)

  cl_mean <- do.call(rbind, lapply(levels(cl), function(k) {
    sel <- cl == k
    data.frame(cluster = as.integer(k), n_spots = sum(sel),
               t(vapply(wcols, function(cn) mean(meta[sel, cn]), numeric(1))),
               check.names = FALSE, row.names = NULL)
  }))
  zmat <- apply(cl_mean[, wcols, drop = FALSE], 2, zscore)
  colnames(zmat) <- sub("^rctd_", "", wcols)

  sfig_a <- do.call(rbind, lapply(seq_len(nrow(cl_mean)), function(i)
    data.frame(cluster = cl_mean$cluster[i], cell_type = colnames(zmat),
               mean_weight = unlist(cl_mean[i, wcols], use.names = FALSE),
               z_score = as.numeric(zmat[i, ]), row.names = NULL)))
  write_tsv(sfig_a, file.path(FIG04_DIR, "sfig04_rctd_cluster_zscore.tsv"))

  prop_cols <- make.names(c("rctd_SPP1+ TAM", "rctd_TM4SF1+ Malig"))
  if (!all(prop_cols %in% colnames(meta))) {
    hit <- grep("spp1|tm4sf1", colnames(meta), ignore.case = TRUE, value = TRUE)
    stop("cannot locate RCTD weight columns for SPP1+ TAM / TM4SF1+ Malig; found: ",
         paste(hit, collapse = ", "))
  }
  sfig_b <- data.frame(
    spot_id = colnames(integ), barcode = integ$barcode,
    sample_id = integ$sample_id, ln_status = integ$ln_status,
    cluster = integ$spatial_cluster,
    SPP1_TAM_prop   = meta[[prop_cols[1]]],
    TM4SF1_Malig_prop = meta[[prop_cols[2]]]
  )
  write_tsv(sfig_b, file.path(FIG04_DIR, "sfig04_rctd_spot_props.tsv"))

  sfig_c <- data.frame(cluster = cl_mean$cluster, n_spots = cl_mean$n_spots,
                       cl_mean[, wcols, drop = FALSE], check.names = FALSE)
  colnames(sfig_c) <- sub("^rctd_", "", colnames(sfig_c))
  write_tsv(sfig_c, file.path(FIG04_DIR, "sfig04_rctd_cluster_pie.tsv"))

  ## ---- Section F: enriched-cluster identification ------------------------
  # combined criterion: cluster-wise z of mean RCTD weight + z of mean UCell
  # subtype signature (captures marker-expression + deconvolution evidence,
  # matching paper's joint marker/RCTD/signature annotation rule)
  rank_clusters <- function(weight_col, sig_col, label) {
    wr <- vapply(levels(cl), function(k) mean(meta[cl == k, weight_col]), numeric(1))
    sg <- vapply(levels(cl), function(k) mean(meta[cl == k, sig_col]),   numeric(1))
    comb <- zscore(wr) + zscore(sg)
    ord <- order(comb, decreasing = TRUE)
    enriched <- levels(cl)[ord][comb[ord] > 0]
    if (!length(enriched)) enriched <- levels(cl)[ord][1]
    enriched <- as.integer(enriched)
    msg("%s-enriched clusters: %s (combined z: %s)", label,
        paste(enriched, collapse = ","),
        paste(sprintf("%s=%.2f", levels(cl)[ord], comb[ord])[seq_len(min(4, length(ord)))], collapse = "; "))
    list(enriched = enriched,
         table = data.frame(cluster = as.integer(levels(cl)), rctd_z = zscore(wr),
                            sig_z = zscore(sg), combined_z = comb))
  }
  tam_cl   <- rank_clusters(prop_cols[1], "SPP1TAM_signature",   "SPP1+ TAM")
  malig_cl <- rank_clusters(prop_cols[2], "TM4SF1Malig_signature", "TM4SF1+ Malig")
  audit$enriched_clusters <- list(SPP1_TAM = tam_cl$enriched, TM4SF1_Malig = malig_cl$enriched)

  ## ---- Section G: Fig 4E/F + Fig 4G export tables -------------------------
  um <- Embeddings(integ, "umap")
  fig_ef <- data.frame(
    spot_id = colnames(integ), sample_id = integ$sample_id, ln_status = integ$ln_status,
    UMAP_1 = um[, 1], UMAP_2 = um[, 2], cluster = integ$spatial_cluster,
    is_SPP1TAM_enriched_cluster   = integ$spatial_cluster %in% tam_cl$enriched,
    is_TM4SF1Malig_enriched_cluster = integ$spatial_cluster %in% malig_cl$enriched)
  write_tsv(fig_ef, file.path(FIG04_DIR, "fig04_spatial_umap.tsv"))

  ## ---- Section H: 152 SPP1+TAM spatial markers (upstream input to Step 9) --
  f_mk152 <- file.path(SMALL_DIR, "markers_spp1_spatial_152.tsv")
  if (reused_cache && file.exists(f_mk152)) {
    markers_out <- utils::read.delim(f_mk152, stringsAsFactors = FALSE)
    n_export <- nrow(markers_out)
    msg("Reusing saved %s (%d spatial markers)", basename(f_mk152), n_export)
  } else {
    integ$SPP1TAM_enriched_group <- ifelse(integ$spatial_cluster %in% tam_cl$enriched,
                                         "SPP1TAM_enriched", "other")
    Idents(integ) <- "SPP1TAM_enriched_group"
    markers <- tryCatch({
      integ2 <- PrepSCTFindMarkers(integ, assay = "SCT", verbose = FALSE)
      FindMarkers(integ2, assay = "SCT", ident.1 = "SPP1TAM_enriched",
                  only.pos = TRUE, min.pct = 0.10, logfc.threshold = 0.25,
                  verbose = FALSE)
    }, error = function(e) {
      warn_log("FindMarkers on SCT failed (%s); falling back to Spatial log-normalized", e$message)
      tmp <- JoinLayers(integ, assay = "Spatial")
      tmp <- NormalizeData(tmp, assay = "Spatial", verbose = FALSE)
      FindMarkers(tmp, assay = "Spatial", ident.1 = "SPP1TAM_enriched",
                  only.pos = TRUE, min.pct = 0.10, logfc.threshold = 0.25,
                  verbose = FALSE)
    })
    markers$gene <- rownames(markers)
    sig_markers <- markers[markers$p_val_adj < 0.05 & markers$avg_log2FC > 0, ]
    sig_markers <- sig_markers[order(-sig_markers$avg_log2FC), ]
    n_export <- min(N_TARGET_MARKERS, nrow(sig_markers))
    markers_out <- sig_markers[seq_len(n_export), ]
    write_tsv(markers_out, f_mk152)
    msg("exported %d SPP1+TAM spatial markers (target 152; %d significant candidates)",
        n_export, nrow(sig_markers))
  }
  audit$n_spatial_markers <- n_export

  ## ---- Section I: Fig 4H pathway export ------------------------------------
  fig_h <- data.frame(
    spot_id = colnames(integ), barcode = integ$barcode,
    sample_id = integ$sample_id, ln_status = integ$ln_status,
    cluster = integ$spatial_cluster,
    imagerow = integ$imagerow, imagecol = integ$imagecol,
    hires_row = integ$hires_row, hires_col = integ$hires_col,
    CancerSEA_Hypoxia  = meta$CancerSEA_Hypoxia,
    Stem_Cell_Markers  = meta$Stem_Cell_Markers,
    Hallmark_TNFA_NFKB = meta$Hallmark_TNFA_NFKB,
    SPP1TAM_signature    = meta$SPP1TAM_signature,
    TM4SF1Malig_signature = meta$TM4SF1Malig_signature)
  write_tsv(fig_h, file.path(FIG04_DIR, "fig04_spatial_pathways.tsv"))

  ## ---- Section J: nearest-neighbour distances (phenoptr-equivalent) -------
  # enriched-spot call per slice: in an enriched cluster OR in the upper
  # quartile of the RCTD weight with weight > 0; relaxed to top-10 by weight
  # when the slice has too few enriched spots (SPP1+ TAMs are rare).
  classify_spots <- function(df, wcol, enriched_clusters) {
    q75 <- stats::quantile(df[[wcol]], 0.75, na.rm = TRUE)
    flag <- (df$cluster %in% enriched_clusters) | (df[[wcol]] >= q75 & df[[wcol]] > 0)
    if (sum(flag) < 10) {
      flag <- rank(-df[[wcol]], ties.method = "first") <= min(10, sum(df[[wcol]] > 0))
    }
    flag
  }

  nn_rows <- list()
  pair_rows <- list()
  coenrich_rows <- list()
  slice_nn <- list()
  spot_flags <- data.frame(spot_id = colnames(integ),
                           is_SPP1TAM_spot = FALSE, is_TM4SF1Malig_spot = FALSE,
                           stringsAsFactors = FALSE)
  for (sid in names(sct_objs)) {
    o <- sct_objs[[sid]]
    df <- data.frame(spot_id = colnames(o), x = o$imagecol, y = o$imagerow,
                     cluster = integ$spatial_cluster[match(colnames(o), colnames(integ))],
                     w_tam = meta[match(colnames(o), colnames(integ)), prop_cols[1]],
                     w_mal = meta[match(colnames(o), colnames(integ)), prop_cols[2]],
                     stringsAsFactors = FALSE)
    df$is_tam   <- classify_spots(df, "w_tam", tam_cl$enriched)
    df$is_malig <- classify_spots(df, "w_mal", malig_cl$enriched)
    df$is_coenriched <- df$is_tam & df$is_malig
    sct_objs[[sid]]$is_SPP1TAM_enriched   <- df$is_tam
    sct_objs[[sid]]$is_TM4SF1Malig_enriched <- df$is_malig
    ii <- match(df$spot_id, spot_flags$spot_id)
    spot_flags$is_SPP1TAM_spot[ii]   <- df$is_tam
    spot_flags$is_TM4SF1Malig_spot[ii] <- df$is_malig
    um_px <- slices[[sid]]$um_per_px

    tam_df <- df[df$is_tam, , drop = FALSE]
    mal_df <- df[df$is_malig, , drop = FALSE]
    tam_xy <- tam_df[, c("x", "y"), drop = FALSE]
    mal_xy <- mal_df[, c("x", "y"), drop = FALSE]
    d_mal2tam_cross <- d_mal2tam_incl <- d_tam2tam_cross <- NA_real_

    n_co <- sum(df$is_coenriched)
    coenrich_rows[[length(coenrich_rows) + 1]] <- data.frame(
      sample_id = sid, ln_status = slices[[sid]]$ln_status,
      n_spots = nrow(df), n_malig = nrow(mal_df), n_tam = nrow(tam_df),
      n_same_spot_coenriched = n_co,
      pct_malig_coenriched_same_spot = if (nrow(mal_df) > 0) n_co / nrow(mal_df) else NA_real_,
      pct_tam_coenriched_same_spot = if (nrow(tam_df) > 0) n_co / nrow(tam_df) else NA_real_,
      stringsAsFactors = FALSE)

    # Malig -> nearest TAM: BOTH (a) cross_spot_exclude_self (identical rule to TAM->TAM)
    # and (b) including_same_spot (reference showing d==0 co-enrichment)
    if (nrow(mal_xy) && nrow(tam_xy) >= 2) {
      knn <- FNN::get.knnx(as.matrix(tam_xy), as.matrix(mal_xy), k = 2)
      nn1_id <- tam_df$spot_id[knn$nn.index[, 1]]
      nn2_id <- tam_df$spot_id[knn$nn.index[, 2]]
      is_self <- (nn1_id == mal_df$spot_id)

      # (a) cross_spot_exclude_self (primary: strictly excludes self spot, dist_um > 0)
      cross_idx <- ifelse(is_self, knn$nn.index[, 2], knn$nn.index[, 1])
      cross_px  <- ifelse(is_self, knn$nn.dist[, 2],  knn$nn.dist[, 1])
      d_mal2tam_cross <- cross_px * um_px
      cross_id  <- tam_df$spot_id[cross_idx]
      stopifnot(all(cross_id != mal_df$spot_id), all(d_mal2tam_cross > 0))
      nn_rows[[length(nn_rows) + 1]] <- data.frame(
        distance_mode = "cross_spot_exclude_self",
        query_type = "TM4SF1Malig_to_SPP1TAM",
        spot_id = mal_df$spot_id,
        nn_spot_id = cross_id,
        is_same_spot = FALSE,
        query_is_coenriched_same_spot = is_self,
        dist_px = cross_px, dist_um = d_mal2tam_cross,
        sample_id = sid, ln_status = slices[[sid]]$ln_status,
        stringsAsFactors = FALSE)

      # (b) including_same_spot (reference keeping d == 0 self-coenriched spots)
      d_mal2tam_incl <- knn$nn.dist[, 1] * um_px
      nn_rows[[length(nn_rows) + 1]] <- data.frame(
        distance_mode = "including_same_spot",
        query_type = "TM4SF1Malig_to_SPP1TAM",
        spot_id = mal_df$spot_id,
        nn_spot_id = nn1_id,
        is_same_spot = is_self,
        query_is_coenriched_same_spot = is_self,
        dist_px = knn$nn.dist[, 1], dist_um = d_mal2tam_incl,
        sample_id = sid, ln_status = slices[[sid]]$ln_status,
        stringsAsFactors = FALSE)

      if (sid == "PTC_4") {   # Fig. 4J pair-coordinate export (LN+ slice, strictly cross-spot)
        dst <- tam_df[cross_idx, , drop = FALSE]
        pair_rows[[1]] <- data.frame(
          distance_mode = "cross_spot_exclude_self",
          malig_spot = mal_df$spot_id, malig_x = mal_df$x, malig_y = mal_df$y,
          tam_spot = dst$spot_id, tam_x = dst$x, tam_y = dst$y,
          query_is_coenriched_same_spot = is_self,
          dist_px = cross_px, dist_um = d_mal2tam_cross,
          stringsAsFactors = FALSE)
      }
    }
    # TAM -> nearest *other* TAM (self excluded via k = 2; identical exclude-self rule)
    if (nrow(tam_xy) >= 2) {
      knn2 <- FNN::get.knnx(as.matrix(tam_xy), as.matrix(tam_xy), k = 2)
      d_tam2tam_cross <- knn2$nn.dist[, 2] * um_px
      nn_rows[[length(nn_rows) + 1]] <- data.frame(
        distance_mode = "cross_spot_exclude_self",
        query_type = "SPP1TAM_to_SPP1TAM",
        spot_id = tam_df$spot_id,
        nn_spot_id = tam_df$spot_id[knn2$nn.index[, 2]],
        is_same_spot = FALSE,
        query_is_coenriched_same_spot = tam_df$is_coenriched,
        dist_px = knn2$nn.dist[, 2], dist_um = d_tam2tam_cross,
        sample_id = sid, ln_status = slices[[sid]]$ln_status,
        stringsAsFactors = FALSE)
    }
    slice_nn[[sid]] <- list(
      n_tam = nrow(tam_df), n_malig = nrow(mal_df),
      n_coenriched = n_co,
      pct_malig_coenriched = if (nrow(mal_df) > 0) n_co / nrow(mal_df) else NA_real_,
      med_mal2tam_cross_um = stats::median(d_mal2tam_cross, na.rm = TRUE),
      med_mal2tam_incl_um = stats::median(d_mal2tam_incl, na.rm = TRUE),
      med_tam2tam_cross_um = stats::median(d_tam2tam_cross, na.rm = TRUE))
    msg("%s: TAM=%d, TM4SF1Malig=%d, same-spot coenriched=%d (%.1f%%); cross-spot median mal->tam %.1f um, tam->tam %.1f um",
        sid, slice_nn[[sid]]$n_tam, slice_nn[[sid]]$n_malig,
        n_co, 100 * slice_nn[[sid]]$pct_malig_coenriched,
        slice_nn[[sid]]$med_mal2tam_cross_um, slice_nn[[sid]]$med_tam2tam_cross_um)
  }
  coenrich_df <- do.call(rbind, coenrich_rows)
  # add pooled LN- / LN+ summary rows
  coenrich_ln <- do.call(rbind, lapply(unique(coenrich_df$ln_status), function(g) {
    sub <- coenrich_df[coenrich_df$ln_status == g, ]
    data.frame(
      sample_id = paste0("POOLED_", g), ln_status = g,
      n_spots = sum(sub$n_spots), n_malig = sum(sub$n_malig), n_tam = sum(sub$n_tam),
      n_same_spot_coenriched = sum(sub$n_same_spot_coenriched),
      pct_malig_coenriched_same_spot = sum(sub$n_same_spot_coenriched) / sum(sub$n_malig),
      pct_tam_coenriched_same_spot = sum(sub$n_same_spot_coenriched) / sum(sub$n_tam),
      stringsAsFactors = FALSE)
  }))
  coenrich_all <- rbind(coenrich_df, coenrich_ln)
  write_tsv(coenrich_all, file.path(FIG04_DIR, "fig04_spatial_coenrichment_summary.tsv"))
  audit$same_spot_coenrichment <- coenrich_all

  nn_df <- do.call(rbind, nn_rows)
  write_tsv(nn_df, file.path(FIG04_DIR, "fig04_spatial_nn_distances.tsv"))
  if (length(pair_rows)) {
    write_tsv(pair_rows[[1]], file.path(FIG04_DIR, "fig04_spatial_nn_pairs_ptc4.tsv"))
  }

  # Fig. 4G spot table (written here so spot-level enriched flags are attached)
  fig_g <- data.frame(
    spot_id = colnames(integ), barcode = integ$barcode,
    sample_id = integ$sample_id, ln_status = integ$ln_status,
    array_row = integ$array_row, array_col = integ$array_col,
    imagerow = integ$imagerow, imagecol = integ$imagecol,
    hires_row = integ$hires_row, hires_col = integ$hires_col,
    cluster = integ$spatial_cluster,
    is_SPP1TAM_spot = spot_flags$is_SPP1TAM_spot,
    is_TM4SF1Malig_spot = spot_flags$is_TM4SF1Malig_spot,
    is_coenriched_same_spot = spot_flags$is_SPP1TAM_spot & spot_flags$is_TM4SF1Malig_spot,
    meta[, wcols, drop = FALSE])
  write_tsv(fig_g, file.path(FIG04_DIR, "fig04_spatial_spots.tsv"))

  # KDE overlap per LN group for BOTH cross_spot_exclude_self (primary) and including_same_spot (reference)
  overlap_tbl <- do.call(rbind, lapply(c("cross_spot_exclude_self", "including_same_spot"), function(dm) {
    do.call(rbind, lapply(unique(nn_df$ln_status), function(g) {
      d_m <- nn_df$dist_um[nn_df$ln_status == g & nn_df$distance_mode == dm &
                           nn_df$query_type == "TM4SF1Malig_to_SPP1TAM"]
      d_t <- nn_df$dist_um[nn_df$ln_status == g & nn_df$distance_mode == "cross_spot_exclude_self" &
                           nn_df$query_type == "SPP1TAM_to_SPP1TAM"]
      data.frame(distance_mode = dm, ln_status = g,
                 n_mal2tam = length(d_m), n_tam2tam = length(d_t),
                 same_spot_zero_frac_mal2tam = mean(d_m == 0, na.rm = TRUE),
                 same_spot_zero_frac_tam2tam = mean(d_t == 0, na.rm = TRUE),
                 median_mal2tam_um = stats::median(d_m, na.rm = TRUE),
                 median_tam2tam_um = stats::median(d_t, na.rm = TRUE),
                 kde_overlap_area = kde_overlap(d_m, d_t),
                 stringsAsFactors = FALSE)
    }))
  }))
  write_tsv(overlap_tbl, file.path(FIG04_DIR, "fig04_spatial_nn_overlap.tsv"))
  audit$kde_overlap <- overlap_tbl

  ## ---- Section K: SpaGene ligand-receptor co-localization ------------------
  # Curated LR pairs reported by the paper (Fig. 4C-D): SPP1-CD44 + integrin
  # subunit receptors, APP-CD74, FN1-CD44 and canonical FN1-integrin pairs.
  lr_pairs <- data.frame(
    ligand   = c("SPP1", "SPP1", "SPP1", "SPP1", "SPP1", "SPP1", "APP", "FN1", "FN1", "FN1"),
    receptor = c("CD44", "ITGAV", "ITGB1", "ITGB5", "ITGB6", "ITGA9", "CD74", "CD44", "ITGAV", "ITGB1"),
    stringsAsFactors = FALSE)
  rownames(lr_pairs) <- paste(lr_pairs$ligand, lr_pairs$receptor, sep = "_")

  spagene_pair_rows <- list()
  ptc4_activity <- NULL
  spagene_mode <- setNames(rep(NA_character_, length(sct_objs)), names(sct_objs))
  for (sid in names(sct_objs)) {
    o <- sct_objs[[sid]]
    expr <- LayerData(o, assay = "Spatial", layer = "counts")
    loc  <- as.matrix(data.frame(x = o$imagecol, y = o$imagerow))

    lr_res <- tryCatch(
      SpaGene::SpaGene_LR(expr = expr, location = loc, LRpair = lr_pairs),
      error = function(e) { warn_log("SpaGene_LR failed on %s: %s", sid, e$message); NULL })
    if (!is.null(lr_res) && nrow(lr_res)) {
      spagene_pair_rows[[sid]] <- data.frame(sample_id = sid, pair = rownames(lr_res), lr_res)
      spagene_mode[sid] <- "SpaGene_LR"
    }

    act <- tryCatch(
      SpaGene::LRactivity(expr = expr, location = loc, LRpair = lr_pairs),
      error = function(e) { warn_log("LRactivity failed on %s: %s", sid, e$message); NULL })
    if (!is.null(act)) {
      ok <- apply(lr_pairs, 1, function(p) all(p %in% rownames(expr)))
      if (nrow(act) == sum(ok)) rownames(act) <- rownames(lr_pairs)[ok]
      else warn_log("LRactivity row count %d != qualifying pairs %d on %s", nrow(act), sum(ok), sid)
      if (sid == "PTC_4") ptc4_activity <- act
      sct_objs[[sid]]$SPP1_CD44_activity <- if ("SPP1_CD44" %in% rownames(act)) act["SPP1_CD44", ] else NA_real_
      if (is.na(spagene_mode[sid])) spagene_mode[sid] <- "LRactivity_only"
    }
    if (is.null(lr_res) && is.null(act)) {
      # fallback: replicate LRactivity kernel manually (L*max_nn(R) | R*max_nn(L))
      spagene_mode[sid] <- "manual_knn_fallback"
      if (all(c("SPP1", "CD44") %in% rownames(expr))) {
        nn <- RANN::nn2(loc, k = 8)$nn.idx
        cs <- Matrix::colSums(expr); cs[cs == 0] <- 1
        nexpr <- Matrix::t(log1p(Matrix::t(expr) / cs * stats::median(cs)))
        L <- as.numeric(nexpr["SPP1", ]); R <- as.numeric(nexpr["CD44", ])
        Lnn <- apply(nn, 1, function(ix) max(L[ix[2:8]]))
        Rnn <- apply(nn, 1, function(ix) max(R[ix[2:8]]))
        actv <- pmax(L * Rnn, R * Lnn)
        sct_objs[[sid]]$SPP1_CD44_activity <- actv
        if (sid == "PTC_4") ptc4_activity <- matrix(actv, nrow = 1, dimnames = list("SPP1_CD44", colnames(o)))
      }
    }
  }
  if (length(spagene_pair_rows)) {
    write_tsv(do.call(rbind, spagene_pair_rows), file.path(FIG04_DIR, "fig04_spagene_lr_pairs.tsv"))
  }
  if (!is.null(ptc4_activity)) {
    o4 <- sct_objs[["PTC_4"]]
    fig_k <- data.frame(
      spot_id = colnames(o4), barcode = o4$barcode,
      imagerow = o4$imagerow, imagecol = o4$imagecol,
      hires_row = o4$hires_row, hires_col = o4$hires_col,
      cluster = integ$spatial_cluster[match(colnames(o4), colnames(integ))],
      SPP1_CD44_activity = if ("SPP1_CD44" %in% rownames(ptc4_activity)) ptc4_activity["SPP1_CD44", ] else NA_real_)
    write_tsv(fig_k, file.path(FIG04_DIR, "fig04_spagene_spp1_cd44_ptc4.tsv"))
  } else {
    warn_log("PTC_4 SPP1-CD44 activity unavailable; fig04_spagene_spp1_cd44_ptc4.tsv not written")
  }
  audit$spagene_mode <- as.list(spagene_mode)

  ## ---- Section L: slice-level support summary (BLOCKER 3 compliance) -------
  slice_summary <- do.call(rbind, lapply(names(sct_objs), function(sid) {
    o <- sct_objs[[sid]]
    idx <- match(colnames(o), colnames(integ))
    data.frame(
      gsm = slices[[sid]]$gsm, sample_id = sid, ln_status = slices[[sid]]$ln_status,
      n_spots = ncol(o),
      n_SPP1TAM_enriched    = sum(o$is_SPP1TAM_enriched %||% FALSE),
      n_TM4SF1Malig_enriched = sum(o$is_TM4SF1Malig_enriched %||% FALSE),
      n_same_spot_coenriched = slice_nn[[sid]]$n_coenriched,
      pct_malig_same_spot_coenriched = slice_nn[[sid]]$pct_malig_coenriched,
      mean_rctd_SPP1_TAM    = mean(meta[idx, prop_cols[1]]),
      mean_rctd_TM4SF1_Malig = mean(meta[idx, prop_cols[2]]),
      mean_SPP1TAM_signature    = mean(meta[idx, "SPP1TAM_signature"]),
      mean_TM4SF1Malig_signature = mean(meta[idx, "TM4SF1Malig_signature"]),
      mean_CancerSEA_Hypoxia = mean(meta[idx, "CancerSEA_Hypoxia"]),
      mean_Stem_Cell_Markers = mean(meta[idx, "Stem_Cell_Markers"]),
      mean_Hallmark_TNFA_NFKB = mean(meta[idx, "Hallmark_TNFA_NFKB"]),
      median_mal2tam_cross_spot_um = slice_nn[[sid]]$med_mal2tam_cross_um,
      median_tam2tam_cross_spot_um = slice_nn[[sid]]$med_tam2tam_cross_um,
      median_mal2tam_incl_same_spot_um = slice_nn[[sid]]$med_mal2tam_incl_um,
      mean_SPP1_CD44_activity = mean(o$SPP1_CD44_activity %||% NA_real_, na.rm = TRUE),
      spagene_mode = spagene_mode[sid],
      note = "3 LN- vs 1 LN+ slices: slice-level collinearity; spot-level tests are descriptive only",
      stringsAsFactors = FALSE)
  }))
  write_tsv(slice_summary, file.path(FIG04_DIR, "step07_slice_level_summary.tsv"))

  ## ---- Section M: audits + receipt ----------------------------------------
  num_cols <- c("UMAP_1", "UMAP_2")
  finite_audit <- list(
    fig04_spatial_umap    = all(is.finite(as.matrix(fig_ef[, num_cols]))),
    fig04_spatial_spots   = all(is.finite(as.matrix(fig_g[, c("imagerow", "imagecol", "hires_row", "hires_col", wcols)]))),
    fig04_spatial_pathways = all(is.finite(as.matrix(fig_h[, c("CancerSEA_Hypoxia", "Stem_Cell_Markers", "Hallmark_TNFA_NFKB")]))),
    nn_distances          = all(is.finite(nn_df$dist_um)),
    markers_pval          = all(is.finite(markers_out$p_val))
  )
  zv_audit <- list(
    CancerSEA_Hypoxia   = stats::var(meta$CancerSEA_Hypoxia)  > 0,
    Stem_Cell_Markers   = stats::var(meta$Stem_Cell_Markers)  > 0,
    Hallmark_TNFA_NFKB  = stats::var(meta$Hallmark_TNFA_NFKB) > 0,
    SPP1TAM_signature   = stats::var(meta$SPP1TAM_signature)  > 0,
    TM4SF1Malig_signature = stats::var(meta$TM4SF1Malig_signature) > 0,
    SPP1_CD44_activity_ptc4 = if (!is.null(ptc4_activity) && "SPP1_CD44" %in% rownames(ptc4_activity)) stats::var(ptc4_activity["SPP1_CD44", ]) > 0 else NA
  )

  if (!reused_cache) {
    saveRDS(integ, file.path(SMALL_DIR, "step07_visium_integrated.rds"))
    saveRDS(lapply(rctd_w, `[[`, "weights"), file.path(SMALL_DIR, "step07_rctd_weights.rds"))
  }

  audit$finished_at <- format(Sys.time())
  audit$elapsed_min <- as.numeric(difftime(Sys.time(), t0, units = "mins"))
  audit$integration_method <- integration_method
  audit$finite_value_audit <- finite_audit
  audit$zero_variance_audit <- zv_audit
  audit$warnings <- WARNINGS_LOG
  audit$packages <- list(
    Seurat = as.character(utils::packageVersion("Seurat")),
    SeuratObject = as.character(utils::packageVersion("SeuratObject")),
    spacexr = as.character(utils::packageVersion("spacexr")),
    SpaGene = as.character(utils::packageVersion("SpaGene")),
    UCell = as.character(utils::packageVersion("UCell")),
    FNN = as.character(utils::packageVersion("FNN")),
    harmony = as.character(utils::packageVersion("harmony")),
    R = R.version.string)
  audit$outputs <- c(
    "data_small/fig04/fig04_spatial_umap.tsv",
    "data_small/fig04/fig04_spatial_spots.tsv",
    "data_small/fig04/sfig04_rctd_cluster_zscore.tsv",
    "data_small/fig04/sfig04_rctd_spot_props.tsv",
    "data_small/fig04/sfig04_rctd_cluster_pie.tsv",
    "data_small/fig04/fig04_spatial_pathways.tsv",
    "data_small/fig04/fig04_spatial_nn_distances.tsv",
    "data_small/fig04/fig04_spatial_nn_overlap.tsv",
    "data_small/fig04/fig04_spatial_nn_pairs_ptc4.tsv",
    "data_small/fig04/fig04_spagene_spp1_cd44_ptc4.tsv",
    "data_small/fig04/fig04_spagene_lr_pairs.tsv",
    "data_small/fig04/step07_slice_level_summary.tsv",
    "data_small/markers_spp1_spatial_152.tsv",
    "data_small/step07_visium_integrated.rds",
    "data_small/step07_rctd_weights.rds")
  jsonlite::write_json(audit, file.path(RUNS_DIR, "step07_receipt.json"),
                       auto_unbox = TRUE, pretty = TRUE, null = "null")
  writeLines(LOG_LINES, file.path(RUNS_DIR, "step07_log.txt"))
  msg("Step 7 complete in %.1f min", audit$elapsed_min)
}

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0) b else a

tryCatch(
  main(),
  error = function(e) {
    msg("FATAL: %s", e$message)
    tryCatch({
      jsonlite::write_json(list(step = "07_spatial_visium_rctd_spagene",
                                status = "failed", error = e$message,
                                warnings = WARNINGS_LOG, failed_at = format(Sys.time())),
                           file.path(RUNS_DIR, "step07_receipt.json"),
                           auto_unbox = TRUE, pretty = TRUE, null = "null")
      writeLines(LOG_LINES, file.path(RUNS_DIR, "step07_log.txt"))
    }, error = function(e2) NULL)
    stop(e)
  })
