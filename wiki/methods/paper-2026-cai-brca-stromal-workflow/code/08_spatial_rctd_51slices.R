# ============================================================
# Stage 5 Wave 2B - Script 08: RCTD deconvolution across 51 Visium slices
#   Builds rctd_sc_reference.rds + bayesprism_sc_reference.rds
#   (CAF+Endo+PVL+GSE176078-TME, deduplicated dgCMatrix, <=300 cells/type,
#    >=25 cells/type floor, canonical paper_label naming)
#   spacexr 2.2.1 doublet_mode="full", max_cores=1L, strictly serial
#   Fig 2J signatures | Fig 3B/3E | Fig 4J EC | Fig 6D-E/6G-H reconciliations
# Seed  : 42 | peak RSS target < 5.0 GB | rm();gc() after EVERY slice
# Spec  : runs/devin_spec_wave2b_rctd_bayesprism_cox.md
# ============================================================
set.seed(42)
.args <- commandArgs(FALSE)
.f <- grep("^--file=", .args, value = TRUE)
if (!length(.f) && "-f" %in% .args) {
  .f <- paste0("--file=", .args[which(.args == "-f")[1] + 1])
}
.src_dir <- if (length(.f)) {
  dirname(normalizePath(sub("^--file=", "", .f[1]), winslash = "/"))
} else {
  getwd()
}
source(file.path(.src_dir, "00_common.R"))

suppressPackageStartupMessages({
  library(Seurat)
  library(Matrix)
  library(data.table)
  library(jsonlite)
})

TAB_DIR <- file.path(PAPER_ROOT, "data_small", "tables")
OBJ_DIR <- file.path(PAPER_ROOT, "data_small", "objects")
RUN_DIR <- file.path(PAPER_ROOT, "runs")
RCTD_DIR <- file.path(OBJ_DIR, "rctd_full")          # <slice>_rctd_weights.rds + <slice>_rctd_s4.rds
RCTD_OBJ_DIR <- file.path(OBJ_DIR, "visium_rctd")    # seurat_visium_<slice>.rds with w_* metadata
dir.create(RCTD_DIR, recursive = TRUE, showWarnings = FALSE)
dir.create(RCTD_OBJ_DIR, recursive = TRUE, showWarnings = FALSE)
WIKI_LOG <- file.path(RUN_DIR, "wiki_stage5_calls.jsonl")

MANIFEST <- file.path(TAB_DIR, "spatial_51slices_manifest.tsv")
RCTD_REF_RDS <- file.path(OBJ_DIR, "rctd_sc_reference.rds")
BP_REF_RDS <- file.path(OBJ_DIR, "bayesprism_sc_reference.rds")
BENCH_ST <- file.path(TAB_DIR, "moesm7_st_fig3b_benchmark.tsv")
CAF_MARKERS <- file.path(TAB_DIR, "caf_markers_deg.tsv")

MAX_CELLS <- 300L          # spec efficiency cap per cell type
MIN_CELLS <- 25L           # spec floor (spacexr Reference requirement)

ANCHOR <- "C10_lpFib_ABCA8"     # Fig 3B/3E anchor (NEVER Fig 6D-E)
IFIB_CCL19 <- "C8_iFib_CCL19"   # Fig 6D-E anchor
EC_FIG4J <- c("C4_TipEC_PGF", "C5_VenEC_HIF1A", "C9_emtEC_COL1A1")
FIG3E_GENES <- c("LGALS9", "HAVCR2", "CD86", "CTLA4")
TLS_GENES <- c("CD19", "CD79A", "CCL19", "CXCL13")
FIG6DE_TARGETS <- list("CD8_T_pooled" = 0.607, "Memory.B" = 0.539, "GC.B" = 0.165)
CD8_POOL <- c("Cytotoxic_T", "Exhausted_T", "CD8_T", "CD8_GZMK_T", "IFIT1_T")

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

extract16 <- function(x) {
  m <- regexpr("[ACGT]{16}", x)
  ifelse(m > 0, regmatches(x, m), x)
}

# canonical paper_label maps (identical to step 07; MOESM7 universe)
CAF_PAPER_LABEL <- c(
  "C1_Fib_ACTA2"="C1_mFib_ACTA2","C2_Fib_HSPA6"="C2_ifnFib_HSPA6",
  "C3_Fib_PLA2G2A"="C3_lpFib_PLA2G2A","C4_Fib_BNC2"="C4_iFib_BNC2",
  "C5_Fib_CXCL8"="C5_iFib_CXCL8","C6_Fib_NFKB1"="C6_iFib_NFKB1",
  "C7_Fib_APOD"="C7_lpFib_APOD","C8_Fib_CCL19"="C8_iFib_CCL19",
  "C9_Fib_COL12A1"="C9_mFib_COL12A1","C10_Fib_ABCA8"="C10_lpFib_ABCA8",
  "C11_Fib_ENO1"="C11_tFib_ENO1","C12_Fib_CD74"="C12_apFib_CD74",
  "C13_Fib_LUM"="C13_lpFib_LUM","C14_Fib_A2M"="C14_tFib_A2M")
EC_PAPER_LABEL <- c(
  "C1_ArtECs_SEMA3G+"="C1_ArtEC_SEMA3G","C2_ArtECs_DLL4+"="C2_ArtEC_DLL4",
  "C3_CapECs_CD36+"="C3_CapEC_CD36","C4_tips_PGF+"="C4_TipEC_PGF",
  "C5_VenECs_HIF1A+"="C5_VenEC_HIF1A","C6_VenECs_CD74+"="C6_VenEC_CD74",
  "C7_tECs_DOCK4+"="C7_tEC_DOCK4","C8_emtECs_CD24+"="C8_emtEC_CD24",
  "C9_emtECs_COL1A1+"="C9_emtEC_COL1A1","C10_nECs_IL6+"="C10_nEC_IL6",
  "C11_nECs_HMOX1+"="C11_nEC_HMOX1","C12_LECs_CCL21+"="C12_LEC_CCL21")
PVL_PAPER_LABEL <- c(
  "C1_MLY9+SMC"="C1_SMC_MLY9","C2_FN1+SMC"="C2_SMC_FN1",
  "C3_MYH11+SMC"="C3_SMC_MYH11","C1_COL3A1+PC"="C1_tPC_COL3A1",
  "C2_CCL19+PC"="C2_tPC_CCL19","C3_CD74+PC"="C3_tPC_CD74",
  "C4_SEPT7+PC"="C4_tPC_SEPT7","C5_PRKG1+PC"="C5_tPC_PRKG1",
  "C6_CXCL8+PC"="C6_nPC_CXCL8","C7_GJA5+PC"="C7_nPC_GJA5")

# GSE176078 TME labels: celltype_subset-first for T/myeloid resolution
# (needed for MOESM7 Exhausted_T / Regulatory.T / DC_* / pDC reconciliation),
# subsets < 25 cells collapse back to their celltype_minor parent label.
TME_SUBSET_MAP <- c(
  "T_cells_c0_CD4+_CCR7" = "CD4_Naive_T",
  "T_cells_c1_CD4+_IL7R" = "CD4_Effector_T",
  "T_cells_c2_CD4+_T-regs_FOXP3" = "Regulatory.T",
  "T_cells_c3_CD4+_Tfh_CXCL13" = "CD4_Tfh",
  "T_cells_c4_CD8+_ZFP36" = "Cytotoxic_T",
  "T_cells_c7_CD8+_IFNG" = "Cytotoxic_T",
  "T_cells_c8_CD8+_LAG3" = "Exhausted_T",
  "T_cells_c5_CD8+_GZMK" = "CD8_T",
  "T_cells_c6_IFIT1" = "IFIT1_T",
  "T_cells_c9_NK_cells_AREG" = "NK",
  "T_cells_c10_NKT_cells_FCGR3A" = "NKT",
  "T_cells_c11_MKI67" = "Cycling_T",
  "Myeloid_c0_DC_LAMP3" = "DC_LAMP3",
  "Myeloid_c3_cDC1_CLEC9A" = "DC_CLEC9A",
  "Myeloid_c4_DCs_pDC_IRF7" = "pDC",
  "Myeloid_c11_cDC2_CD1C" = "DC_CD1C",
  "Myeloid_c1_LAM1_FABP5" = "M2_LAM1_FABP5",
  "Myeloid_c2_LAM2_APOE" = "M2_LAM2_APOE",
  "Myeloid_c9_Macrophage_2_CXCL10" = "M1_Mac_CXCL10",
  "Myeloid_c10_Macrophage_1_EGR1" = "Macrophage",
  "Myeloid_c12_Monocyte_1_IL1B" = "Monocyte",
  "Myeloid_c8_Monocyte_2_S100A9" = "Monocyte",
  "Myeloid_c7_Monocyte_3_FCGR3A" = "Monocyte",
  "Myeloid_c5_Macrophage_3_SIGLEC1" = "Macrophage",
  "Cycling_Myeloid" = "Cycling_Myeloid",
  "B cells Memory" = "Memory.B",
  "B cells Naive" = "Naive.B",
  "Plasmablasts" = "Plasma.B")
TME_MINOR_MAP <- c(
  "T cells CD4+" = "CD4_T", "T cells CD8+" = "CD8_T",
  "Macrophage" = "Macrophage", "Monocyte" = "Monocyte",
  "NK cells" = "NK", "NKT cells" = "NKT",
  "Cycling T-cells" = "Cycling_T", "DCs" = "DCs",
  "Cycling_Myeloid" = "Cycling_Myeloid",
  "B cells Memory" = "Memory.B", "B cells Naive" = "Naive.B",
  "Plasmablasts" = "Plasma.B")

# our label -> MOESM7[ST] benchmark row (only biologically defensible aliases)
ST_BENCH_ALIAS <- c(
  "Cytotoxic_T" = "Cytotoxic_T", "Exhausted_T" = "Exhausted_T",
  "Regulatory.T" = "Regulatory.T", "CD4_Naive_T" = "CD4_Naive_T",
  "CD4_Effector_T" = "CD4_Effector_T", "CD4_Tfh" = "CD4_Tfh",
  "NK" = "NK", "Memory.B" = "Memory.B", "Naive.B" = "Naive.B",
  "Plasma.B" = "Plasma.B", "Epi" = "Epi",
  "M2_LAM1_FABP5" = "M2", "M2_LAM2_APOE" = "M2", "M1_Mac_CXCL10" = "M1",
  "DC_LAMP3" = "DC_LAMP3", "DC_CD1C" = "DC_CD1C",
  "DC_CLEC9A" = "DC_CLEC9A", "pDC" = "pDC")

# Upstream Zenodo stromal objects store log1p(raw/total_counts*1e4) in the
# 'counts' slot (counts==data; verified: round(expm1(v)*total/1e4) -> exact
# integers, 0 deviations in ~175k sampled values). RCTD Reference() and
# BayesPrism need RAW INTEGER counts -> recover them. Cells whose
# meta.data$total_counts is NA (~30%) get a self-estimated per-cell scale
# g = min positive expm1(v) (valid when a raw count of 1 exists, i.e. nearly
# always at ~1k nnz/cell), refined by g/k for k=2..20 when min raw > 1;
# cells that fail the near-integer check are dropped and logged.
recover_int_counts <- function(o, src) {
  m <- get_layer(o, "counts")
  if (!inherits(m, "dgCMatrix")) m <- Matrix::Matrix(as.matrix(m), sparse = TRUE)
  if (!any(m@x - floor(m@x) != 0)) {
    return(list(m = m, drop = NULL, audit = data.frame(source = src,
      noninteger_detected = FALSE, n_cells = ncol(m), n_recovered_meta = 0L,
      n_recovered_estimated = 0L, n_dropped = 0L)))
  }
  tc <- suppressWarnings(as.numeric(o@meta.data$total_counts))
  if (length(tc) != ncol(m)) tc <- rep(NA_real_, ncol(m))
  ex <- expm1(m@x)
  rx <- numeric(length(ex)); drop <- logical(ncol(m))
  n_meta <- 0L; n_est <- 0L
  for (j in seq_len(ncol(m))) {
    p0 <- m@p[j] + 1L; p1 <- m@p[j + 1L]
    if (p1 < p0) next
    ev <- ex[p0:p1]
    if (is.finite(tc[j])) {
      rx[p0:p1] <- round(ev * tc[j] / 1e4)
      n_meta <- n_meta + 1L
    } else {
      g0 <- min(ev); rv <- NULL
      for (k in seq_len(20L)) {
        cand <- ev / (g0 / k)
        if (max(abs(cand - round(cand))) <= 1e-3) { rv <- round(cand); break }
      }
      if (!is.null(rv) && all(rv >= 1)) { rx[p0:p1] <- rv; n_est <- n_est + 1L }
      else drop[j] <- TRUE
    }
  }
  m@x <- rx
  audit <- data.frame(source = src, noninteger_detected = TRUE, n_cells = ncol(m),
                      n_recovered_meta = n_meta, n_recovered_estimated = n_est,
                      n_dropped = sum(drop))
  list(m = m[, !drop, drop = FALSE], drop = which(drop), audit = audit)
}

build_reference_labels <- function() {
  message("[ref] loading 4 lineage objects serially ...")
  caf <- readRDS(file.path(OBJ_DIR, "seurat_caf_unbiased.rds"))
  ec <- readRDS(file.path(OBJ_DIR, "seurat_ec_unbiased.rds"))
  mu <- readRDS(file.path(OBJ_DIR, "seurat_mural_unbiased.rds"))
  tme <- readRDS(file.path(OBJ_DIR, "seurat_gse176078_tme_ref.rds"))

  shared <- Reduce(intersect, list(rownames(caf), rownames(ec), rownames(mu), rownames(tme)))
  message(sprintf("[ref] shared genes across 4 objects: %d", length(shared)))
  stopifnot(length(shared) > 5000L)

  ref_recovery_audit <- list()
  take <- function(o, labels, src) {
    rec <- recover_int_counts(o, src)
    ref_recovery_audit[[src]] <<- rec$audit
    keep_idx <- setdiff(seq_len(ncol(o)), rec$drop)
    if (length(rec$drop)) {
      warning(sprintf("[ref] %s: dropping %d cells with unrecoverable counts", src, length(rec$drop)))
      rec$m@Dimnames[[2]] <- colnames(o)[keep_idx]
    }
    labels <- labels[keep_idx]
    m <- rec$m[shared, , drop = FALSE]
    cn <- paste0(src, "_", colnames(m)); colnames(m) <- cn
    names(labels) <- cn
    list(counts = m, labels = labels,
         donor = as.character(o@meta.data$orig.ident)[keep_idx],
         barcode = extract16(colnames(o))[keep_idx])
  }

  lbl_caf <- unname(CAF_PAPER_LABEL[as.character(caf$subclusters)])
  lbl_ec <- unname(EC_PAPER_LABEL[as.character(ec$subclusters)])
  lbl_mu <- unname(PVL_PAPER_LABEL[as.character(mu$subclusters)])
  stopifnot(!any(is.na(lbl_caf)), !any(is.na(lbl_ec)), !any(is.na(lbl_mu)))

  md <- tme@meta.data
  minor <- as.character(md$celltype_minor); subset <- as.character(md$celltype_subset)
  subset[is.na(subset)] <- ""
  subset_n <- table(subset[subset != ""])
  keep_sub <- names(subset_n)[subset_n >= MIN_CELLS]
  lbl_tme <- ifelse(subset %in% keep_sub,
                    unname(TME_SUBSET_MAP[subset]),
                    unname(TME_MINOR_MAP[minor]))
  lbl_tme[grepl("^Cancer", minor, ignore.case = TRUE)] <- "Epi"
  lbl_tme[is.na(lbl_tme)] <- paste0("unmapped_", minor[is.na(lbl_tme)])
  msg <- paste(sprintf("%s=%d", names(table(lbl_tme)), as.integer(table(lbl_tme))), collapse = "; ")
  message("[ref] TME labels (subset>=25 else minor; Cancer*->Epi): ", msg)
  rm(md, minor, subset, subset_n); invisible(gc(verbose = FALSE))

  parts <- list(
    take(caf, lbl_caf, "Fib"), take(ec, lbl_ec, "EC"),
    take(mu, lbl_mu, "Mural"), take(tme, lbl_tme, "TME"))
  rm(caf, ec, mu, tme, lbl_caf, lbl_ec, lbl_mu, lbl_tme); invisible(gc(verbose = FALSE))

  counts <- do.call(cbind, lapply(parts, `[[`, "counts"))
  labels <- unlist(lapply(parts, `[[`, "labels"), use.names = FALSE)
  names(labels) <- colnames(counts)
  dkey <- paste(unlist(lapply(parts, `[[`, "donor")),
                unlist(lapply(parts, `[[`, "barcode")), sep = "|")
  rm(parts); invisible(gc(verbose = FALSE))

  # dedup (donor|barcode), stromal-priority order preserved by cbind order
  dup <- duplicated(dkey)
  if (any(dup)) {
    message(sprintf("[ref] dropping %d duplicate (donor|barcode) cells", sum(dup)))
    counts <- counts[, !dup, drop = FALSE]; labels <- labels[!dup]
  }

  # stratified cap: <=300 cells/type
  keep <- unlist(lapply(unique(labels), function(ct) {
    idx <- which(labels == ct)
    if (length(idx) > MAX_CELLS) sample(idx, MAX_CELLS) else idx
  }))
  counts <- counts[, sort(keep), drop = FALSE]; labels <- labels[sort(keep)]
  tb <- table(labels)
  low <- tb[tb < MIN_CELLS]
  if (length(low)) warning("cell types below 25-cell floor: ", paste(sprintf("%s=%d", names(low), low), collapse = ", "))
  message(sprintf("[ref] final (all types): %d genes x %d cells | %d celltypes | min/type=%d max/type=%d",
                  nrow(counts), ncol(counts), length(tb), min(tb), max(tb)))

  # spacexr hard-min is CELL_MIN_INSTANCE=15 per type -> RCTD's reference must
  # drop types under it (create.RCTD errors otherwise). BayesPrism has no such
  # minimum, so its reference keeps the full label space (all 36 stromal
  # subclusters stay representable for the Cox block).
  bp <- list(counts = counts, celltypes = labels)
  tb_pre <- table(labels)
  tiny <- names(tb_pre)[tb_pre < 15]
  if (length(tiny)) {
    drop_idx <- which(labels %in% tiny)
    message(sprintf("[ref] RCTD ref drops %d cells of %d type(s) under min 15: %s",
                    length(drop_idx), length(tiny),
                    paste(sprintf("%s=%d", tiny, tb_pre[tiny]), collapse = ", ")))
    counts <- counts[, -drop_idx, drop = FALSE]; labels <- labels[-drop_idx]
  }
  meta <- list(max_cells = MAX_CELLS, min_cells = MIN_CELLS,
               n_genes_shared = length(shared), cells_per_type = as.list(as.integer(setNames(tb, names(tb)))),
               tme_label_rule = "celltype_subset if >=25 cells else celltype_minor; Cancer* -> Epi",
               below_25_floor = as.list(as.integer(setNames(low, names(low)))),
               rctd_dropped_under_15 = as.list(as.integer(setNames(tb_pre[tiny], tiny))),
               count_recovery_audit = ref_recovery_audit)
  list(rctd = list(counts = counts, celltypes = labels, meta = meta),
       bayesprism = list(counts = bp$counts, celltypes = bp$celltypes, meta = meta))
}

if (!file.exists(RCTD_REF_RDS) || !file.exists(BP_REF_RDS)) {
  t_ref <- proc.time()[3]
  refs <- build_reference_labels()
  saveRDS(refs$rctd, RCTD_REF_RDS)
  saveRDS(refs$bayesprism, BP_REF_RDS)   # same labels, minus types under spacexr's min-15
  ref_build <- refs$rctd
  rec_audit <- rbindlist(ref_build$meta$count_recovery_audit, fill = TRUE)
  fwrite(rec_audit, file.path(TAB_DIR, "ref_count_recovery_audit.tsv"), sep = "\t")
  log_wiki_call("08_ref_build", "wiki/methods/spatial-transcriptomics-microenvironment/code/rctd_spatial_deconv.R",
                "param_or_interface_adapt", "ok", proc.time()[3] - t_ref,
                sprintf("merged CAF+EC+Mural+GSE176078-TME reference; stratified cap=%d cells/type, floor>=%d; dedup donor|barcode; shared genes=%d; integer counts recovered for Zenodo stromal objects via round(expm1(v)*total_counts/1e4) + g-estimation for NA totals (see ref_count_recovery_audit.tsv); rctd ref drops types <15 cells, bayesprism ref keeps all",
                        MAX_CELLS, MIN_CELLS, ref_build$meta$n_genes_shared))
  rm(refs)
} else {
  message("[ref] references already built; loading.")
  ref_build <- readRDS(RCTD_REF_RDS)
}
ref_counts <- ref_build$counts
ref_ct <- as.character(ref_build$celltypes); names(ref_ct) <- colnames(ref_counts)
ref_labels <- sort(unique(ref_ct))
ref_meta <- ref_build$meta
stopifnot(ANCHOR %in% ref_labels, IFIB_CCL19 %in% ref_labels, "Exhausted_T" %in% ref_labels)
rm(ref_build); invisible(gc(verbose = FALSE))
if (nzchar(Sys.getenv("SKIP_RCTD"))) { message("[ref] rebuild-only mode (SKIP_RCTD)"); quit(save = "no") }

# ---- RCTD via wiki wrapper; sparse dgCMatrix passthrough (no dense as.matrix) ----
source(file.path(RWIKI_ROOT, "wiki/methods/spatial-transcriptomics-microenvironment/code/rctd_spatial_deconv.R"))

RCTD_PARAM_TAG <- "fc1.0_reg1.25_gc5e-4_gcr7.5e-4_umi100_c4"
run_rctd_spatial_deconv_sparse <- function(st_counts, st_coords, ref_counts, ref_celltypes,
                                           doublet_mode = "full", umi_min = 100L, max_cores = 4L) {
  # param_or_interface_adapt of wiki run_rctd_spatial_deconv():
  # sparse dgCMatrix passthrough + paired high-specificity marker thresholds (gene_cutoff=5e-4,
  # gene_cutoff_reg=7.5e-4, fc_cutoff=1.0, fc_cutoff_reg=1.25, UMI_min=100, UMI_min_sigma=300,
  # max_cores=4 for 16GB RAM safety) keeping gene_list_reg subset of gene_list_bulk,
  # all 51 slices and all >=15-cell reference populations intact.
  if (!requireNamespace("spacexr", quietly = TRUE)) stop("Missing required R package: spacexr")
  options(Matrix.warnDeprecatedCoerce = 0L)
  st_m <- if (inherits(st_counts, "dgCMatrix")) st_counts else Matrix::Matrix(as.matrix(st_counts), sparse = TRUE)
  ref_m <- if (inherits(ref_counts, "dgCMatrix")) ref_counts else Matrix::Matrix(as.matrix(ref_counts), sparse = TRUE)
  ct_fac <- factor(as.character(ref_celltypes))
  names(ct_fac) <- colnames(ref_m)
  ref_obj <- spacexr::Reference(ref_m, ct_fac, Matrix::colSums(ref_m), min_UMI = as.integer(umi_min))
  coords_df <- data.frame(x = as.numeric(st_coords$x), y = as.numeric(st_coords$y),
                          row.names = colnames(st_m))
  puck <- spacexr::SpatialRNA(coords_df, st_m, Matrix::colSums(st_m))
  my_rctd <- suppressMessages(spacexr::create.RCTD(
    puck, ref_obj, max_cores = as.integer(max_cores), UMI_min = as.integer(umi_min),
    UMI_min_sigma = 300L, CELL_MIN_INSTANCE = 15L,
    gene_cutoff = 0.0005, gene_cutoff_reg = 0.00075, fc_cutoff = 1.0, fc_cutoff_reg = 1.25))
  my_rctd <- suppressMessages(spacexr::run.RCTD(my_rctd, doublet_mode = doublet_mode))
  w <- as.matrix(spacexr::normalize_weights(my_rctd@results$weights))
  attr(w, "rctd_param_tag") <- RCTD_PARAM_TAG
  list(rctd = my_rctd, weights = w,
       n_reg_genes = length(my_rctd@internal_vars$gene_list_reg),
       n_bulk_genes = length(my_rctd@internal_vars$gene_list_bulk))
}

# ---- Fig 3E exact top-25% tie rule: q75 = quantile(w,0.75,type=7); q75>0 -> w>=q75; q75==0 -> w>0 ----
top_quartile_mask <- function(w) {
  q75 <- as.numeric(stats::quantile(w, 0.75, type = 7, na.rm = TRUE, names = FALSE))
  if (is.na(q75)) return(list(mask = rep(FALSE, length(w)), q75 = NA_real_))
  list(mask = if (q75 > 0) w >= q75 else w > 0, q75 = q75)
}

# ============================================================
# inputs + pre-locked slice selections (rules fixed a priori, before any result)
# ============================================================
manifest <- fread(MANIFEST)
stopifnot(nrow(manifest) == 51L)
bench_st <- fread(BENCH_ST)

# Fig 2J: 2 representative in-house slices (highest median UMI per tissue group, a priori)
inhouse <- manifest[tier == "TierB_inhouse"]
prim <- inhouse[startsWith(slice_id, "CA")]
ln <- inhouse[startsWith(slice_id, "LN")]
FIG2J_SLICES <- c(prim$slice_id[which.max(prim$median_umi)],
                  ln$slice_id[which.max(ln$median_umi)])
# Fig 4J: 6 representative slices = top-3 primary + top-3 LN in-house by median UMI
FIG4J_SLICES <- c(prim$slice_id[order(-prim$median_umi)][1:3],
                  ln$slice_id[order(-ln$median_umi)][1:3])
message("[lock] Fig2J slices: ", paste(FIG2J_SLICES, collapse = ", "),
        " | Fig4J slices: ", paste(FIG4J_SLICES, collapse = ", "))

# Fig 2J signature genes: top-10 markers per Fib subcluster (caf_markers_deg.tsv)
mk <- fread(CAF_MARKERS)
mk <- mk[p_val_adj < 0.05 & avg_log2FC > 0]
sig_dt <- mk[, .SD[order(-avg_log2FC)][seq_len(min(10L, .N))], by = cluster]
FIG2J_SIG <- split(sig_dt$gene, sig_dt$cluster)
names(FIG2J_SIG) <- unname(CAF_PAPER_LABEL[names(FIG2J_SIG)])
stopifnot(!any(is.na(names(FIG2J_SIG))), length(FIG2J_SIG) == 14L)
rm(mk, sig_dt)

# ============================================================
# pre-locked Fig 6D-E patient selection (approved plan.md line 34):
#   rank independent patients by mean(z(CD19), z(CD79A), z(CCL19), z(CXCL13))
#   (z-scored per gene across spots, averaged across the 4 TLS genes per spot,
#    then spot-weighted mean per patient; NOT post-hoc on deconvolution weights).
#   Note on in-house 8 slices (CAA..CAD, LNA..LND): Zenodo .qs & MOESM2 lack
#   verified patient IDs; they are explicitly tagged patient_mapping_status =
#   "unmapped_descriptive_only" and NEVER pooled as 8 independent patients in
#   formal patient-clustered inference (22 confirmed GSE210616 patients only).
# ============================================================
message("[lock] pre-pass: 4-gene TLS z-score mean(z(CD19), z(CD79A), z(CCL19), z(CXCL13)) ...")
tls_spot_list <- list()
for (i in seq_len(nrow(manifest))) {
  sl <- manifest$slice_id[i]
  tr <- manifest$tier[i]
  pid <- if (tr == "TierB_inhouse") paste0("inhouse_unmapped_", sl) else as.character(manifest$patient_id[i])
  o <- readRDS(manifest$rds_path[i])
  DefaultAssay(o) <- "Spatial"
  st_d <- get_layer(o, "data")
  gmat <- sapply(TLS_GENES, function(g) if (g %in% rownames(st_d)) as.numeric(st_d[g, ]) else rep(0, ncol(o)))
  tt <- if ("tissue_type" %in% colnames(o@meta.data)) unique(o@meta.data$tissue_type)[1] else NA_character_
  tls_spot_list[[i]] <- data.table(
    slice_id = sl, patient_id = pid, tier = tr, tissue_type = tt,
    CD19 = gmat[, "CD19"], CD79A = gmat[, "CD79A"],
    CCL19 = gmat[, "CCL19"], CXCL13 = gmat[, "CXCL13"]
  )
  rm(o, st_d, gmat); invisible(gc(verbose = FALSE))
}
tls_all <- rbindlist(tls_spot_list); rm(tls_spot_list); invisible(gc(verbose = FALSE))
z_safe <- function(v) { s <- stats::sd(v, na.rm = TRUE); if (!is.finite(s) || s == 0) rep(0, length(v)) else (v - mean(v, na.rm = TRUE)) / s }
tls_all[, `:=`(z_CD19 = z_safe(CD19), z_CD79A = z_safe(CD79A), z_CCL19 = z_safe(CCL19), z_CXCL13 = z_safe(CXCL13))]
tls_all[, tls_z4_mean := (z_CD19 + z_CD79A + z_CCL19 + z_CXCL13) / 4]
pt_tls <- tls_all[, .(
  tls_z4_mean = mean(tls_z4_mean, na.rm = TRUE),
  n_spots = .N,
  n_slices = uniqueN(slice_id),
  slices = paste(sort(unique(slice_id)), collapse = ";"),
  tier = tier[1],
  tissue_type = tissue_type[1],
  patient_mapping_status = ifelse(tier[1] == "TierB_inhouse", "unmapped_descriptive_only", "confirmed_independent_patient")
), by = patient_id][order(-tls_z4_mean, patient_id)]
rm(tls_all); invisible(gc(verbose = FALSE))
# Rank across all candidate units (or confirmed patients); select top-2 distinct units/patients
FIG6DE_PATIENTS <- pt_tls$patient_id[1:2]
FIG6DE_SLICES <- unlist(strsplit(pt_tls$slices[1:2], ";", fixed = TRUE))
S4_KEEP <- unique(c(inhouse$slice_id, FIG6DE_SLICES))
message(sprintf("[lock] Fig6D-E pre-locked top-2 by mean(z(CD19,CD79A,CCL19,CXCL13)): %s",
        paste(sprintf("%s(z4=%.3f, slices=%s)", FIG6DE_PATIENTS, pt_tls$tls_z4_mean[1:2], pt_tls$slices[1:2]), collapse = ", ")))
fwrite(cbind(data.frame(selection_rank = seq_len(nrow(pt_tls))), pt_tls),
       file.path(TAB_DIR, "fig6de_patient_tls_selection_audit.tsv"), sep = "\t")

# ============================================================
# per-slice RCTD loop (strictly serial; rm + gc every slice)
# ============================================================
message("[rctd] 51 slices ...")
per_slice_stats <- list()
fig3e_rows <- list()
fig2j_rows <- list()
fig4j_rows <- list()
weights_for_stats <- list()
slice_sec <- numeric(nrow(manifest))
failed <- character(0)

for (i in seq_len(nrow(manifest))) {
  sl <- manifest$slice_id[i]; tier <- manifest$tier[i]; pid <- manifest$patient_id[i]
  t0 <- proc.time()[3]
  obj <- tryCatch(readRDS(manifest$rds_path[i]), error = function(e) e)
  if (inherits(obj, "error")) { failed <- c(failed, sl); next }
  if (!(obj@active.assay %in% names(obj@assays))) DefaultAssay(obj) <- names(obj@assays)[1]
  DefaultAssay(obj) <- "Spatial"
  st_counts <- get_layer(obj, "counts")
  st_data <- get_layer(obj, "data")
  cd <- GetTissueCoordinates(obj)
  st_coords <- data.frame(x = cd$imagecol, y = cd$imagerow, row.names = rownames(cd))
  common_spots <- intersect(colnames(st_counts), rownames(st_coords))
  st_coords <- st_coords[common_spots, , drop = FALSE]
  st_counts <- st_counts[, common_spots, drop = FALSE]
  ttype <- unique(obj@meta.data$tissue_type)[1]
  tls4g <- if ("tls_score_4g" %in% colnames(obj@meta.data)) obj@meta.data$tls_score_4g else rep(NA_real_, ncol(obj))
  names(tls4g) <- colnames(obj)

  w_rds_path <- file.path(RCTD_DIR, paste0(sl, "_rctd_weights.rds"))
  s4_rds_path <- file.path(RCTD_DIR, paste0(sl, "_rctd_s4.rds"))
  vis_rds_path <- file.path(RCTD_OBJ_DIR, paste0("seurat_visium_", sl, ".rds"))
  res <- NULL
  w <- NULL
  loaded_ckpt <- FALSE
  if (file.exists(w_rds_path)) {
    w_prev <- tryCatch(readRDS(w_rds_path), error = function(e) NULL)
    if (!is.null(w_prev) && identical(attr(w_prev, "rctd_param_tag"), RCTD_PARAM_TAG)) {
      w <- w_prev
      loaded_ckpt <- TRUE
      if (!file.exists(vis_rds_path)) {
        m_idx <- match(rownames(obj@meta.data), rownames(w))
        for (ct in colnames(w)) obj@meta.data[[paste0("w_", ct)]] <- w[m_idx, ct]
        saveRDS(obj, vis_rds_path)
      }
      slice_sec[i] <- proc.time()[3] - t0
      message(sprintf("[slice] %d/%d %s loaded from checkpoint (%d spots)", i, nrow(manifest), sl, nrow(w)))
    }
  }
  if (!loaded_ckpt) {
    w_old_ref <- if (i == 1L && file.exists(w_rds_path)) tryCatch(readRDS(w_rds_path), error = function(e) NULL) else NULL
    t_w <- proc.time()[3]
    res <- tryCatch(
      run_rctd_spatial_deconv_sparse(st_counts, st_coords, ref_counts, ref_ct,
                                     doublet_mode = "full", umi_min = 100L, max_cores = 4L),
      error = function(e) e)
    slice_sec[i] <- proc.time()[3] - t0
    if (inherits(res, "error")) {
      log_wiki_call("08_spatial_rctd", "wiki/methods/spatial-transcriptomics-microenvironment/code/rctd_spatial_deconv.R",
                    "param_or_interface_adapt", paste0("error: ", conditionMessage(res)),
                    proc.time()[3] - t_w, sprintf("slice=%s sparse dgCMatrix passthrough; %s", sl, RCTD_PARAM_TAG))
      failed <- c(failed, sl)
      rm(obj, st_counts, st_data, cd, st_coords, tls4g); invisible(gc(verbose = FALSE)); next
    }
    w <- res$weights                                                       # spots x celltypes
    if (i == 1L) {
      conc_msg <- ""
      if (!is.null(w_old_ref) && is.matrix(w_old_ref)) {
        sh_sp <- intersect(rownames(w), rownames(w_old_ref))
        sh_ct <- intersect(colnames(w), colnames(w_old_ref))
        if (length(sh_sp) > 100L && length(sh_ct) > 10L) {
          r_all <- suppressWarnings(stats::cor(as.numeric(w[sh_sp, sh_ct]), as.numeric(w_old_ref[sh_sp, sh_ct]), method = "spearman"))
          r_anc <- if (ANCHOR %in% sh_ct) suppressWarnings(stats::cor(w[sh_sp, ANCHOR], w_old_ref[sh_sp, ANCHOR], method = "spearman")) else NA_real_
          conc_msg <- sprintf(" | concordance vs fc0.2: all_rho=%.3f anchor_rho=%.3f", r_all, r_anc)
          message(sprintf("[audit] CAA concordance vs fc0.2: all_rho=%.3f anchor_rho=%.3f (reg_genes=%d bulk_genes=%d)",
                          r_all, r_anc, res$n_reg_genes, res$n_bulk_genes))
        }
      }
      log_wiki_call("08_spatial_rctd", "wiki/methods/spatial-transcriptomics-microenvironment/code/rctd_spatial_deconv.R",
                    "param_or_interface_adapt", "ok", proc.time()[3] - t_w,
                    sprintf("sparse dgCMatrix passthrough; wiki toy defaults (fc=0.2/0.25, UMI_min=10, max_cores=1) caused 251min/slice blowup on 54 types -> tuned to high-specificity markers (gene_cutoff=5e-4, fc_cutoff=1.0, fc_cutoff_reg=1.25, UMI_min=100, UMI_min_sigma=300, max_cores=4; reg=%d bulk=%d); doublet_mode=full; %.1fs on CAA%s",
                            res$n_reg_genes, res$n_bulk_genes, proc.time()[3] - t_w, conc_msg))
    }
    message(sprintf("[slice] %d/%d %s done in %.0fs (%d spots | reg=%d bulk=%d)",
                    i, nrow(manifest), sl, slice_sec[i], nrow(w), res$n_reg_genes, res$n_bulk_genes))
    saveRDS(w, w_rds_path)
    if (sl %in% S4_KEEP) saveRDS(res$rctd, s4_rds_path)
    m_idx <- match(rownames(obj@meta.data), rownames(w))
    for (ct in colnames(w)) obj@meta.data[[paste0("w_", ct)]] <- w[m_idx, ct]
    saveRDS(obj, vis_rds_path)
  }

  weights_for_stats[[sl]] <- data.table(slice_id = sl, tier = tier, patient_id = pid,
                                        barcode = rownames(w), as.data.frame(w))

  # per-slice stats on all reference celltypes
  for (ct in colnames(w)) {
    v <- w[, ct]
    per_slice_stats[[length(per_slice_stats) + 1L]] <- data.frame(
      slice_id = sl, tier = tier, patient_id = pid, celltype = ct, n_spots = length(v),
      median_w = stats::median(v), iqr_w = stats::IQR(v),
      is_constant = (length(unique(v)) == 1L || stats::sd(v) == 0), stringsAsFactors = FALSE)
  }

  # Fig 3E: jointly-high lpFib x Exhausted_T spots (exact top-25% tie rule) + 4-gene expr
  if (ANCHOR %in% colnames(w) && "Exhausted_T" %in% colnames(w)) {
    m1 <- top_quartile_mask(w[, ANCHOR]); m2 <- top_quartile_mask(w[, "Exhausted_T"])
    gexpr <- function(g) if (g %in% rownames(st_data)) as.numeric(st_data[g, rownames(w)]) else NA_real_
    fig3e_rows[[sl]] <- data.frame(
      slice_id = sl, tier = tier, patient_id = pid, barcode = rownames(w),
      w_lpfib = w[, ANCHOR], w_exhausted_t = w[, "Exhausted_T"],
      q75_lpfib = m1$q75, q75_exhausted = m2$q75,
      tie_count_lpfib = if (!is.na(m1$q75) && m1$q75 > 0) sum(w[, ANCHOR] == m1$q75) else 0L,
      tie_count_exh = if (!is.na(m2$q75) && m2$q75 > 0) sum(w[, "Exhausted_T"] == m2$q75) else 0L,
      lpfib_high = m1$mask, exh_high = m2$mask, joint_high = m1$mask & m2$mask,
      LGALS9_expr = gexpr("LGALS9"), HAVCR2_expr = gexpr("HAVCR2"),
      CD86_expr = gexpr("CD86"), CTLA4_expr = gexpr("CTLA4"), stringsAsFactors = FALSE)
  }

  # Fig 2J: 14 Fib signature per-spot mean (raw signature-gene average of log-normalized data)
  if (sl %in% FIG2J_SLICES) {
    for (ct in names(FIG2J_SIG)) {
      gs <- intersect(FIG2J_SIG[[ct]], rownames(st_data))
      score <- if (length(gs)) colMeans(st_data[gs, rownames(w), drop = FALSE]) else rep(NA_real_, nrow(w))
      fig2j_rows[[length(fig2j_rows) + 1L]] <- data.frame(
        slice_id = sl, tissue_type = ttype, barcode = rownames(w),
        fib_subcluster = ct, n_signature_genes = length(gs),
        signature_mean_expr = as.numeric(score), stringsAsFactors = FALSE)
    }
  }

  # Fig 4J: EC weights on 6 representative slices (3 primary + 3 LN)
  if (sl %in% FIG4J_SLICES) {
    for (ct in intersect(EC_FIG4J, colnames(w))) {
      fig4j_rows[[length(fig4j_rows) + 1L]] <- data.frame(
        slice_id = sl, tissue_type = ttype, barcode = rownames(w),
        x = st_coords[rownames(w), "x"], y = st_coords[rownames(w), "y"],
        celltype = ct, weight = w[, ct],
        tile_id = paste0(sl, "|", ct), stringsAsFactors = FALSE)
    }
  }
  message(sprintf("    %s done | %d spots x %d celltypes | %.1fs", sl, nrow(w), ncol(w), proc.time()[3] - t0))
  rm(obj, st_counts, st_data, cd, st_coords, res, w, tls4g); invisible(gc(verbose = FALSE))
}
if (length(failed)) stop(sprintf("RCTD failed on %d slices: %s", length(failed), paste(failed, collapse = ",")))

weights_dt <- rbindlist(weights_for_stats, fill = TRUE); rm(weights_for_stats); invisible(gc(verbose = FALSE))
ps_stats <- rbindlist(per_slice_stats)
fwrite(ps_stats, file.path(TAB_DIR, "rctd_per_slice_stats.tsv"), sep = "\t")

# ============================================================
# Fig 3B: pooled descriptive Spearman vs anchor + per-slice stats (51 slices)
# ============================================================
message("[stats] Fig 3B pooled + per-slice Spearman vs ", ANCHOR, " ...")
wcols <- setdiff(colnames(weights_dt), c("slice_id", "tier", "patient_id", "barcode"))
const_map <- ps_stats[, .(n_const_slices = sum(is_constant),
                          const_slices = paste(slice_id[is_constant], collapse = ";")),
                      by = celltype]
per_slice_rho <- as.data.table(do.call(rbind, lapply(unique(weights_dt$slice_id), function(sl) {
  d <- weights_dt[weights_dt$slice_id == sl, ]
  do.call(rbind, lapply(setdiff(wcols, ANCHOR), function(ct) {
    v <- d[[ct]]; a <- d[[ANCHOR]]
    rho <- if (!is.finite(stats::sd(v, na.rm = TRUE)) || stats::sd(v, na.rm = TRUE) == 0 ||
               !is.finite(stats::sd(a, na.rm = TRUE)) || stats::sd(a, na.rm = TRUE) == 0) NA_real_ else
      suppressWarnings(cor(v, a, method = "spearman", use = "pairwise.complete.obs"))
    data.frame(slice_id = sl, celltype = ct, rho_vs_anchor = rho, stringsAsFactors = FALSE)
  }))
})))
fwrite(per_slice_rho, file.path(TAB_DIR, "rctd_per_slice_rho.tsv"), sep = "\t")
rho_sum <- per_slice_rho[, .(n_slices_evaluable = sum(!is.na(rho_vs_anchor)),
                             n_slices_positive_rho = sum(!is.na(rho_vs_anchor) & rho_vs_anchor > 0),
                             median_per_slice_rho = stats::median(rho_vs_anchor, na.rm = TRUE),
                             iqr_per_slice_rho = stats::IQR(rho_vs_anchor, na.rm = TRUE)),
                         by = celltype]
pooled <- do.call(rbind, lapply(wcols, function(ct) {
  cs <- unlist(strsplit(const_map$const_slices[const_map$celltype == ct], ";", fixed = TRUE))
  use <- weights_dt[!(weights_dt$slice_id %in% cs), ]
  rho <- if (ct == ANCHOR) 1 else suppressWarnings(cor(use[[ct]], use[[ANCHOR]], method = "spearman", use = "pairwise.complete.obs"))
  data.frame(celltype = ct, anchor = ANCHOR, pooled_spearman_rho = rho,
             n_spots_used = nrow(use), median_w = stats::median(use[[ct]], na.rm = TRUE),
             iqr_w = stats::IQR(use[[ct]], na.rm = TRUE), stringsAsFactors = FALSE)
}))
pooled <- merge(pooled, const_map[, c("celltype", "n_const_slices")], by = "celltype", all.x = TRUE)
pooled <- merge(pooled, rho_sum, by = "celltype", all.x = TRUE)
pooled$benchmark_celltype <- ifelse(pooled$celltype %in% names(ST_BENCH_ALIAS),
                                    unname(ST_BENCH_ALIAS[pooled$celltype]), pooled$celltype)
bench_j <- merge(pooled, bench_st[, c("celltype", "correlation", "bound_figure")],
                 by.x = "benchmark_celltype", by.y = "celltype", all.x = TRUE)
bench_j$benchmark_rho <- suppressWarnings(as.numeric(bench_j$correlation))
bench_j$delta_vs_benchmark <- bench_j$pooled_spearman_rho - bench_j$benchmark_rho
bench_j$sign_consistent_with_benchmark <- sign(bench_j$pooled_spearman_rho) == sign(bench_j$benchmark_rho)
bench_j$fig3b_role <- ifelse(bench_j$celltype %in%
  c("Cytotoxic_T", "Exhausted_T", "Regulatory.T", "Epi"), "spec_target", "context")
fwrite(bench_j, file.path(TAB_DIR, "spatial_51slices_abca8_correlations.tsv"), sep = "\t")

# ============================================================
# patient-clustered inference (BLOCKER 2B fix):
#   Formal patient-clustered inference ONLY on the 22 confirmed independent
#   GSE210616 patients (TierC_GSE210616_22patients). The 8 in-house slices
#   (CAA..CAD, LNA..LND) lack verified patient IDs in Zenodo .qs / MOESM2
#   and are retained strictly as slice-level descriptive (NEVER pooled as
#   8 independent patients into n=30).
# ============================================================
message("[stats] patient-clustered inference (22 confirmed GSE210616 patients + 8 in-house descriptive) ...")
weights_dt[, patient_id_clean := ifelse(tier == "TierB_inhouse", paste0("inhouse_unmapped_", slice_id), as.character(patient_id))]
pt_gse <- weights_dt[tier == "TierC_GSE210616", lapply(.SD, stats::median), by = list(patient_id = patient_id_clean, tier), .SDcols = wcols]
stopifnot(nrow(pt_gse) == 22L)
sl_ih  <- weights_dt[tier == "TierB_inhouse", lapply(.SD, stats::median), by = list(patient_id = patient_id_clean, tier), .SDcols = wcols]
pat_rows <- list()
for (ct in setdiff(wcols, ANCHOR)) {
  # 1) Formal patient-clustered inference: 22 confirmed independent GSE210616 patients
  d <- pt_gse[is.finite(pt_gse[[ct]]) & is.finite(pt_gse[[ANCHOR]]), ]
  sd_ct <- stats::sd(d[[ct]], na.rm = TRUE); sd_a <- stats::sd(d[[ANCHOR]], na.rm = TRUE)
  if (nrow(d) >= 5 && is.finite(sd_ct) && sd_ct > 0 && is.finite(sd_a) && sd_a > 0) {
    ctst <- suppressWarnings(cor.test(d[[ct]], d[[ANCHOR]], method = "spearman", exact = FALSE))
    pat_rows[[length(pat_rows) + 1L]] <- data.frame(
      scope = "TierC_GSE210616_22patients", inference_role = "formal_patient_clustered_primary",
      celltype = ct, anchor = ANCHOR, n_units = nrow(d), unit_type = "confirmed_patient",
      patient_median_spearman_rho = unname(ctst$estimate),
      p_value = ctst$p.value, stringsAsFactors = FALSE)
  }
  # 2) Descriptive slice-level summary for 8 in-house slices (patient ID unmapped in Zenodo/MOESM2)
  d_ih <- sl_ih[is.finite(sl_ih[[ct]]) & is.finite(sl_ih[[ANCHOR]]), ]
  sd_ct2 <- stats::sd(d_ih[[ct]], na.rm = TRUE); sd_a2 <- stats::sd(d_ih[[ANCHOR]], na.rm = TRUE)
  if (nrow(d_ih) >= 5 && is.finite(sd_ct2) && sd_ct2 > 0 && is.finite(sd_a2) && sd_a2 > 0) {
    rho_ih <- suppressWarnings(cor(d_ih[[ct]], d_ih[[ANCHOR]], method = "spearman"))
    pat_rows[[length(pat_rows) + 1L]] <- data.frame(
      scope = "TierB_inhouse_8slices_descriptive", inference_role = "descriptive_only_patient_unmapped",
      celltype = ct, anchor = ANCHOR, n_units = nrow(d_ih), unit_type = "unmapped_slice",
      patient_median_spearman_rho = unname(rho_ih),
      p_value = NA_real_, stringsAsFactors = FALSE)
  }
}
pat_rho <- rbindlist(pat_rows)
pat_rho[, p_adj_BH := ifelse(!is.na(p_value), p.adjust(p_value, method = "BH"), NA_real_), by = scope]
fwrite(pat_rho, file.path(TAB_DIR, "spatial_51slices_patient_clustered_stats.tsv"), sep = "\t")

# ============================================================
# Fig 3E write: per-spot joint-top-25% table + per-slice summary block
# ============================================================
fig3e <- rbindlist(fig3e_rows)
fig3e_summ <- fig3e[, .(n_spots = .N,
                        q75_lpfib = q75_lpfib[1], q75_exhausted = q75_exhausted[1],
                        tie_count_lpfib = tie_count_lpfib[1], tie_count_exh = tie_count_exh[1],
                        n_lpfib_high = sum(lpfib_high), n_exh_high = sum(exh_high),
                        n_jointly_high = sum(joint_high),
                        prop_jointly_high = sum(joint_high) / .N),
                    by = .(slice_id, tier, patient_id)]
fwrite(rbind(cbind(record_type = "slice_summary", fig3e_summ),
             cbind(record_type = "spot", fig3e), fill = TRUE),
       file.path(TAB_DIR, "fig3e_joint_top25_spots.tsv"), sep = "\t")

# ============================================================
# Fig 2J + Fig 4J writes
# ============================================================
fig2j <- rbindlist(fig2j_rows)
fwrite(fig2j, file.path(TAB_DIR, "fig2j_fib_signature_means.tsv"), sep = "\t")
fig4j <- rbindlist(fig4j_rows)
fwrite(fig4j, file.path(TAB_DIR, "fig4j_ec_spatial_6slices.tsv"), sep = "\t")
stopifnot(uniqueN(fig4j$tile_id) == 18L)

# ============================================================
# Fig 6D-E: C8_iFib_CCL19 vs TLS-associated populations (independent
# reconciliation vs main-text rho 0.607/0.539/0.165) + TLS gene expression
# ============================================================
message("[stats] Fig 6D-E + 6G-H reconciliations ...")
w6 <- copy(weights_dt)
cd8_cols <- intersect(CD8_POOL, wcols)
stopifnot(length(cd8_cols) > 0L)
w6[, CD8_T_pooled := rowSums(.SD), .SDcols = cd8_cols]
fig6_rows <- rbindlist(lapply(names(FIG6DE_TARGETS), function(ct) {
  target <- FIG6DE_TARGETS[[ct]]
  if (!(ct %in% colnames(w6)) || !(IFIB_CCL19 %in% colnames(w6))) {
    return(data.frame(scope = "pooled_all", comparison = paste0(IFIB_CCL19, "_vs_", ct),
                      computed_rho = NA_real_, target_rho = target, delta = NA_real_,
                      n_spots_used = NA_integer_,
                      note = "reference_label_missing", stringsAsFactors = FALSE))
  }
  cs <- unlist(strsplit(const_map$const_slices[const_map$celltype == ct], ";", fixed = TRUE))
  rows <- list()
  for (scp in c("pooled_all", "prelocked_2patient")) {
    use <- if (scp == "pooled_all") w6[!(w6$slice_id %in% cs), ] else
      w6[!(w6$slice_id %in% cs) & w6$slice_id %in% FIG6DE_SLICES, ]
    rho <- suppressWarnings(cor(use[[ct]], use[[IFIB_CCL19]], method = "spearman", use = "pairwise.complete.obs"))
    rows[[length(rows) + 1L]] <- data.frame(
      scope = scp, comparison = paste0(IFIB_CCL19, "_vs_", ct),
      computed_rho = rho, target_rho = target, delta = rho - target,
      n_spots_used = nrow(use), note = "pooled spot-level descriptive (spatial autocorrelation caveat)",
      stringsAsFactors = FALSE)
  }
  rbindlist(rows, fill = TRUE)
}), fill = TRUE)
# context rows: individual CD8-subtype weights vs iFib (no official target)
ctx_cts <- intersect(c(CD8_POOL, "Naive.B", "Plasma.B", "CD4_Naive_T", "CD4_Tfh", "Regulatory.T"), colnames(w6))
ctx_rows <- rbindlist(lapply(ctx_cts, function(ct) {
  rho <- suppressWarnings(cor(w6[[ct]], w6[[IFIB_CCL19]], method = "spearman", use = "pairwise.complete.obs"))
  data.frame(scope = "pooled_all", comparison = paste0(IFIB_CCL19, "_vs_", ct),
             computed_rho = rho, target_rho = NA_real_, delta = NA_real_,
             n_spots_used = nrow(w6), note = "context (no main-text target)", stringsAsFactors = FALSE)
}), fill = TRUE)
fig6_rows <- rbindlist(list(fig6_rows, ctx_rows), fill = TRUE)
# TLS marker expression vs iFib weight on pre-locked slices (spatial gene expr block)
tls_expr_rows <- list()
for (sl in FIG6DE_SLICES) {
  wmat <- readRDS(file.path(RCTD_DIR, paste0(sl, "_rctd_weights.rds")))
  obj <- readRDS(manifest$rds_path[manifest$slice_id == sl])
  DefaultAssay(obj) <- "Spatial"
  st_data <- get_layer(obj, "data")
  ge <- intersect(TLS_GENES, rownames(st_data))
  if (length(ge) && IFIB_CCL19 %in% colnames(wmat)) {
    tls4 <- colMeans(st_data[ge, rownames(wmat), drop = FALSE])
    tls_expr_rows[[sl]] <- data.frame(
      slice_id = sl, patient_id = manifest$patient_id[manifest$slice_id == sl],
      barcode = rownames(wmat), w_ifib_ccl19 = wmat[, IFIB_CCL19],
      tls4g_mean_expr = as.numeric(tls4),
      CD19_expr = if ("CD19" %in% ge) as.numeric(st_data["CD19", rownames(wmat)]) else NA_real_,
      CD79A_expr = if ("CD79A" %in% ge) as.numeric(st_data["CD79A", rownames(wmat)]) else NA_real_,
      CCL19_expr = if ("CCL19" %in% ge) as.numeric(st_data["CCL19", rownames(wmat)]) else NA_real_,
      CXCL13_expr = if ("CXCL13" %in% ge) as.numeric(st_data["CXCL13", rownames(wmat)]) else NA_real_,
      stringsAsFactors = FALSE)
    rho_tls <- suppressWarnings(cor(wmat[, IFIB_CCL19], tls4, method = "spearman"))
    fig6_rows <- rbindlist(list(fig6_rows, data.frame(
      scope = "prelocked_2patient", comparison = paste0(IFIB_CCL19, "_vs_TLS4g_expr_", sl),
      computed_rho = rho_tls, target_rho = NA_real_, delta = NA_real_,
      n_spots_used = nrow(wmat), note = "iFib weight vs mean(CD19,CD79A,CCL19,CXCL13) log-normalized expr",
      stringsAsFactors = FALSE)), fill = TRUE)
  }
  rm(wmat, obj, st_data); invisible(gc(verbose = FALSE))
}
fig6_rows$bound_figure <- "Fig 6D-E (C8_iFib_CCL19 vs TLS populations)"
fig6_rows$prelocked_patients <- paste(FIG6DE_PATIENTS, collapse = ";")
fwrite(fig6_rows, file.path(TAB_DIR, "fig6de_tls_correlations.tsv"), sep = "\t")
if (length(tls_expr_rows))
  fwrite(rbindlist(tls_expr_rows), file.path(TAB_DIR, "fig6de_tls_marker_expr.tsv"), sep = "\t")

# ============================================================
# Fig 6G-H: TipEC x TAM spatial (pre-locked slices + pooled)
# ============================================================
fig6gh_rows <- list()
for (sl in FIG6DE_SLICES) {
  wmat <- readRDS(file.path(RCTD_DIR, paste0(sl, "_rctd_weights.rds")))
  keep <- intersect(c("C4_TipEC_PGF", "Macrophage", "M2_LAM1_FABP5", "M2_LAM2_APOE",
                      "Monocyte", "DCs"), colnames(wmat))
  fig6gh_rows[[sl]] <- data.frame(
    slice_id = sl, patient_id = manifest$patient_id[manifest$slice_id == sl],
    barcode = rownames(wmat),
    w_C4_TipEC_PGF = if ("C4_TipEC_PGF" %in% keep) wmat[, "C4_TipEC_PGF"] else NA_real_,
    w_Macrophage = if ("Macrophage" %in% keep) wmat[, "Macrophage"] else NA_real_,
    w_M2_LAM1_FABP5 = if ("M2_LAM1_FABP5" %in% keep) wmat[, "M2_LAM1_FABP5"] else NA_real_,
    w_M2_LAM2_APOE = if ("M2_LAM2_APOE" %in% keep) wmat[, "M2_LAM2_APOE"] else NA_real_,
    w_Monocyte = if ("Monocyte" %in% keep) wmat[, "Monocyte"] else NA_real_,
    stringsAsFactors = FALSE)
  rm(wmat); invisible(gc(verbose = FALSE))
}
fig6gh <- rbindlist(fig6gh_rows)
# pooled + per-slice TipEC-vs-TAM Spearman summary block
tam_sum <- do.call(rbind, lapply(unique(weights_dt$slice_id), function(sl) {
  d <- weights_dt[weights_dt$slice_id == sl, ]
  tam <- if ("Macrophage" %in% wcols) d$Macrophage else NA_real_
  rho <- if ("C4_TipEC_PGF" %in% wcols && !is.null(tam) && stats::sd(tam) > 0)
    suppressWarnings(cor(d[["C4_TipEC_PGF"]], tam, method = "spearman")) else NA_real_
  data.frame(slice_id = sl, rho_tipEC_vs_Macrophage = rho, stringsAsFactors = FALSE)
}))
fig6gh_summ <- do.call(rbind, lapply(c("pooled_all", "prelocked_2patient"), function(scp) {
  use <- if (scp == "pooled_all") weights_dt else weights_dt[slice_id %in% FIG6DE_SLICES]
  data.frame(scope = scp,
             rho_tipEC_vs_Macrophage = suppressWarnings(cor(use[["C4_TipEC_PGF"]], use[["Macrophage"]], method = "spearman")),
             rho_tipEC_vs_M2_LAM1 = if ("M2_LAM1_FABP5" %in% wcols) suppressWarnings(cor(use[["C4_TipEC_PGF"]], use[["M2_LAM1_FABP5"]], method = "spearman")) else NA_real_,
             n_spots = nrow(use), stringsAsFactors = FALSE)
}))
fwrite(rbindlist(list(cbind(record_type = "spot", fig6gh),
                      cbind(record_type = "summary", as.data.table(fig6gh_summ))), fill = TRUE),
       file.path(TAB_DIR, "fig6gh_tipEC_tam_spatial.tsv"), sep = "\t")
fwrite(tam_sum, file.path(TAB_DIR, "fig6gh_tipEC_tam_per_slice_rho.tsv"), sep = "\t")

# ============================================================
# lightweight interface dogfooding: wiki visium_signature_spatial.R
# (q05-shift + L1-normalize signature weights; interface-tested ONLY --
#  never replaces RCTD abundance or Fig 2J raw signature averages)
# ============================================================
source(file.path(RWIKI_ROOT, "wiki/methods/spatial-transcriptomics-microenvironment/code/visium_signature_spatial.R"))
t_v <- proc.time()[3]
vsig <- tryCatch({
  d0 <- weights_dt[slice_id == FIG4J_SLICES[1],
                   c("barcode", ANCHOR, "Exhausted_T", "Cytotoxic_T"), with = FALSE]
  setnames(d0, c("barcode", paste0("score_", c("lpFib", "ExhT", "CytoT"))))
  run_visium_signature_spatial(d0, score_cols = paste0("score_", c("lpFib", "ExhT", "CytoT")),
                               zone_pair = c("score_lpFib", "score_ExhT"))
}, error = function(e) e)
log_wiki_call("08_signature_spatial", "wiki/methods/spatial-transcriptomics-microenvironment/code/visium_signature_spatial.R",
              "interface_check", if (inherits(vsig, "error")) paste0("error: ", conditionMessage(vsig)) else "ok",
              proc.time()[3] - t_v,
              sprintf("dogfooding ONLY: q05 shift + L1 normalization weights tested on slice %s (zone_summary rows=%d); NEVER replaces RCTD abundance or Fig 2J raw signature averages",
                      FIG4J_SLICES[1], if (inherits(vsig, "error")) 0L else nrow(vsig$zone_summary)))

receipt <- list(
  step = "08_spatial_rctd_51slices", script = "src/08_spatial_rctd_51slices.R",
  exit_code = 0L,
  finished_at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"), seed = 42,
  metrics = list(n_slices = nrow(manifest), n_spots_total = nrow(weights_dt),
                 n_reference_celltypes = length(ref_labels),
                 n_confirmed_patients_formal_inference = 22L,
                 n_inhouse_slices_descriptive_only = 8L,
                 elapsed_sec_per_slice = as.list(setNames(round(slice_sec, 1), manifest$slice_id)),
                 mean_sec_per_slice = round(mean(slice_sec), 1),
                 ref_meta = ref_meta,
                 anchor = ANCHOR, ifib_ccl19 = IFIB_CCL19,
                 fig2j_slices = FIG2J_SLICES, fig4j_slices = FIG4J_SLICES,
                 fig6de_prelocked_patients = FIG6DE_PATIENTS,
                 fig6de_prelocked_slices = FIG6DE_SLICES,
                 fig6de_patient_rule = "top-2 units by mean(z(CD19), z(CD79A), z(CCL19), z(CXCL13)) per approved plan.md line 34"),
  outputs = c(file.path(TAB_DIR, c("fig2j_fib_signature_means.tsv",
                                   "spatial_51slices_abca8_correlations.tsv",
                                   "spatial_51slices_patient_clustered_stats.tsv",
                                   "fig3e_joint_top25_spots.tsv",
                                   "fig4j_ec_spatial_6slices.tsv",
                                   "fig6de_tls_correlations.tsv",
                                   "fig6de_tls_marker_expr.tsv",
                                   "fig6de_patient_tls_selection_audit.tsv",
                                   "fig6gh_tipEC_tam_spatial.tsv",
                                   "fig6gh_tipEC_tam_per_slice_rho.tsv",
                                   "rctd_per_slice_stats.tsv",
                                   "rctd_per_slice_rho.tsv",
                                   "ref_count_recovery_audit.tsv")),
              file.path(RCTD_DIR, paste0(manifest$slice_id, "_rctd_weights.rds")),
              file.path(RCTD_DIR, paste0(S4_KEEP, "_rctd_s4.rds")),
              file.path(RCTD_OBJ_DIR, paste0("seurat_visium_", manifest$slice_id, ".rds")),
              RCTD_REF_RDS, BP_REF_RDS),
  wiki_log = WIKI_LOG, r_version = R.version.string)
write_json(receipt, file.path(RUN_DIR, "step08_spatial_rctd_receipt.json"),
           auto_unbox = TRUE, pretty = TRUE)
message("[done] RCTD 51-slice deconvolution complete.")
