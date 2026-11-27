## ============================================================================
## pmc13788201 · Step 01 — scRNA-seq per-sample QC, scDblFinder + decontX,
## Harmony integration and annotation of the 8 canonical Fig. 1B-D lineages.
## npj Precis Oncol (2026) 10:452 — Methods pp. 13-14.
##
## Pipeline (paper-faithful order):
##   10x matrix -> cell filter (nFeature_RNA >= 200, nCount_RNA >= 500,
##   percent.mt <= 20 computed BEFORE MT/Ribo/ncRNA gene removal) ->
##   scDblFinder (dbr.per1k = 0.01, singlets kept) -> decontX (exclude
##   contamination > 0.2, keep rounded decontaminated counts) -> drop
##   MT/Ribo/ncRNA genes -> merge 5 samples -> JoinLayers -> NormalizeData ->
##   3000 HVGs -> PCA(30) -> harmony::RunHarmony(sample_id, dims.use 1:20) ->
##   UMAP / neighbors / clusters (res 1.0) on harmony -> marker-score cluster
##   annotation -> FindAllMarkers + presto::wilcoxauc.
##
## Two-layer unbiased contract: every statistical table (counts, composition)
## is computed on the FULL QC object; a stratified without-replacement display
## subset (max 2500 cells, seed 42, tissue_group x celltype, ZERO marker
## conditioning) is saved only for display/heavy downstream modules.
## ============================================================================

.rwiki_libs <- strsplit(Sys.getenv("RWIKI_R_LIBS", ""), .Platform$path.sep, fixed = TRUE)[[1]]
.rwiki_libs <- .rwiki_libs[nzchar(.rwiki_libs)]
if (length(.rwiki_libs) > 0L) .libPaths(c(.rwiki_libs, .libPaths()))
set.seed(42)

suppressPackageStartupMessages({
  library(Seurat)
  library(SeuratObject)
  library(Matrix)
  library(SingleCellExperiment)
  library(scDblFinder)
  library(decontX)
  library(harmony)
  library(presto)
  library(data.table)
  library(jsonlite)
})

T0 <- Sys.time()

.resolve_paper_root <- function() {
  env_root <- Sys.getenv("PAPER_ROOT", "")
  if (nzchar(env_root)) return(normalizePath(env_root, winslash = "/", mustWork = FALSE))
  fa <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
  if (length(fa) > 0L) return(normalizePath(file.path(dirname(sub("^--file=", "", fa[1])), ".."), winslash = "/", mustWork = FALSE))
  normalizePath(".", winslash = "/", mustWork = FALSE)
}
PROJ <- .resolve_paper_root()
RAW  <- file.path(PROJ, "data_raw", "scrna", "extracted")
DS   <- file.path(PROJ, "data_small")
FIG1 <- file.path(DS, "fig01")
RUNS <- file.path(PROJ, "runs")
dir.create(FIG1, recursive = TRUE, showWarnings = FALSE)
dir.create(RUNS, recursive = TRUE, showWarnings = FALSE)

MAX_DISPLAY_CELLS <- 2500L
SEED <- 42L

## ---- verified on-disk sample contract --------------------------------------
SAMPLES <- data.frame(
  dir_name     = c("A20231222_01", "A20231222_02", "A20240129_01",
                   "A20240911-WY-P", "A20240911-WY-T"),
  sample_id    = c("Patient 01# Tumor(LN-)", "Patient 01# ANT",
                   "Patient 02# Tumor(LN+)", "Patient 03# ANT",
                   "Patient 03# Tumor(LN-)"),
  patient_id   = c("Patient 01", "Patient 01", "Patient 02",
                   "Patient 03", "Patient 03"),
  tissue_group = c("Tumor(LN-)", "ANT", "Tumor(LN+)", "ANT", "Tumor(LN-)"),
  ln_status    = c("LN-", "ANT", "LN+", "ANT", "LN-"),
  paired_group = c("P01_pair", "P01_pair", "P02_unpaired",
                   "P03_pair", "P03_pair"),
  stringsAsFactors = FALSE
)

TGROUP_ORDER <- c("ANT", "Tumor(LN-)", "Tumor(LN+)")
CT_ORDER <- c("T cell", "NK cell", "B cell", "Plasma",
              "Throcytes", "Myeloid", "Fib", "Endo")

## ---- canonical marker panel (Fig. 1B-D annotation, CellMarker 2.0-aligned) --
MARKERS <- list(
  "T cell"    = c("CD3D", "CD3E", "CD3G", "CD247"),
  "NK cell"   = c("NKG7", "GNLY", "KLRD1", "KLRF1"),
  "B cell"    = c("MS4A1", "CD79A", "CD79B", "IGHD"),
  "Plasma"    = c("SDC1", "MZB1", "JCHAIN", "IGHG1"),
  "Throcytes" = c("EPCAM", "KRT8", "KRT18", "KRT19", "TG", "TPO",
                  "TFF3", "PAX8", "TSHR", "SLC26A4"),
  "Myeloid"   = c("LYZ", "S100A8", "S100A9", "CD14", "CD68", "FCGR3A",
                  "TYROBP", "C1QA", "SPP1"),
  "Fib"       = c("COL1A1", "COL1A2", "COL3A1", "ACTA2", "DCN", "LUM"),
  "Endo"      = c("PECAM1", "CD34", "CDH5", "VWF", "CLDN5")
)

## Fig. 1C feature-UMAP genes (9)
FEATURE9 <- c("CD3D", "NKG7", "MS4A1", "SDC1", "EPCAM", "TPO",
              "LYZ", "COL1A1", "VWF")

## Fig. 1D dot-plot panel — 30 canonical markers across the 8 lineages
DOTPLOT30 <- list(
  "T cell"    = c("CD3D", "CD3E", "CD3G"),
  "NK cell"   = c("NKG7", "GNLY", "KLRD1"),
  "B cell"    = c("MS4A1", "CD79A", "CD79B"),
  "Plasma"    = c("SDC1", "MZB1", "JCHAIN"),
  "Throcytes" = c("EPCAM", "KRT8", "KRT19", "TG", "TPO", "PAX8"),
  "Myeloid"   = c("LYZ", "S100A8", "S100A9", "CD68", "C1QA", "SPP1"),
  "Fib"       = c("COL1A1", "COL3A1", "DCN"),
  "Endo"      = c("PECAM1", "VWF", "CDH5")
)
DOTPLOT30_GENES <- unique(unlist(DOTPLOT30))
stopifnot(length(DOTPLOT30_GENES) == 30L)

## Gene-exclusion regexes per Methods ("mitochondrial, ribosomal, and
## non-coding RNA-related genes were excluded")
RX_MT   <- "^MT-"
RX_RIBO <- "^RP[SL]"
RX_NCRNA <- paste0("^LINC|^LOC[0-9]|-AS[0-9]|^MIR|^SNOR|^RNU|",
                   "^MALAT1|^NEAT1|^AC[0-9]{5}|^AL[0-9]{5}|^AP[0-9]{5}")

write_tsv <- function(x, path) {
  data.table::fwrite(as.data.frame(x), path, sep = "\t", quote = FALSE)
  message("  wrote ", basename(path), " (", nrow(x), " rows)")
}

## ============================================================================
## 1. Per-sample QC
## ============================================================================
message("== Step 01: per-sample QC ==")

qc_one <- function(dir_name, meta_row) {
  m <- Seurat::Read10X(file.path(RAW, dir_name), gene.column = 2,
                       unique.features = TRUE)
  if (is.list(m)) m <- m[[1]]
  m <- m[!duplicated(rownames(m)), , drop = FALSE]

  n_genes_raw <- nrow(m)
  n_cells_raw <- ncol(m)

  seu <- CreateSeuratObject(counts = m, project = meta_row$sample_id,
                            min.cells = 0, min.features = 0)
  seu[["percent.mt"]] <- PercentageFeatureSet(seu, pattern = RX_MT)

  keep <- seu$nFeature_RNA >= 200 &
    seu$nCount_RNA >= 500 & seu$percent.mt <= 20
  counts1 <- m[, colnames(seu)[keep], drop = FALSE]
  n_after_basic <- ncol(counts1)

  ## doublet detection — expected doublet rate 1% per 1k captured cells
  sce <- SingleCellExperiment(assays = list(counts = counts1))
  sce <- scDblFinder::scDblFinder(sce, dbr.per1k = 0.01, verbose = FALSE)
  dbl_class <- sce$scDblFinder.class
  names(dbl_class) <- colnames(sce)
  singlet_cells <- colnames(counts1)[dbl_class[colnames(counts1)] == "singlet"]
  counts2 <- counts1[, singlet_cells, drop = FALSE]
  n_after_dbl <- ncol(counts2)
  n_doublets <- n_after_basic - n_after_dbl

  ## ambient RNA decontamination on singlet raw counts
  dx <- decontX::decontX(counts2)
  contam <- as.numeric(dx$contamination)   # same cell order as counts2
  keep_idx <- which(contam <= 0.2)
  n_excl_contam <- n_after_dbl - length(keep_idx)
  counts3 <- round(dx$decontXcounts[, keep_idx, drop = FALSE])
  counts3 <- counts3[Matrix::rowSums(counts3) > 0, , drop = FALSE]

  ## MT / ribosomal / ncRNA gene exclusion (AFTER percent.mt was computed)
  g <- rownames(counts3)
  is_mt   <- grepl(RX_MT, g)
  is_ribo <- grepl(RX_RIBO, g)
  is_nc   <- grepl(RX_NCRNA, g)
  counts4 <- counts3[!(is_mt | is_ribo | is_nc), , drop = FALSE]

  list(
    counts = counts4,
    receipt = list(
      dir_name = dir_name,
      sample_id = meta_row$sample_id,
      patient_id = meta_row$patient_id,
      tissue_group = meta_row$tissue_group,
      ln_status = meta_row$ln_status,
      paired_group = meta_row$paired_group,
      n_genes_raw = n_genes_raw,
      n_cells_raw = n_cells_raw,
      n_cells_after_basic_filter = n_after_basic,
      n_doublets_removed = n_doublets,
      n_cells_after_singlet = n_after_dbl,
      n_cells_excluded_decontx_gt_0.2 = n_excl_contam,
      n_cells_final = ncol(counts4),
      n_genes_removed_mt = sum(is_mt),
      n_genes_removed_ribosomal = sum(is_ribo),
      n_genes_removed_ncrna = sum(is_nc),
      n_genes_final = nrow(counts4),
      counts_source = "round(decontXcounts) of retained singlet cells"
    )
  )
}

seu_list <- vector("list", nrow(SAMPLES))
receipts <- vector("list", nrow(SAMPLES))
for (i in seq_len(nrow(SAMPLES))) {
  r <- SAMPLES[i, ]
  message("  QC ", r$dir_name, " -> ", r$sample_id)
  res <- qc_one(r$dir_name, r)
  receipts[[i]] <- res$receipt

  seu <- CreateSeuratObject(counts = res$counts, project = r$sample_id)
  seu$sample_id    <- r$sample_id
  seu$patient_id   <- r$patient_id
  seu$tissue_group <- r$tissue_group
  seu$ln_status    <- r$ln_status
  seu$paired_group <- r$paired_group
  seu_list[[i]] <- seu
}
names(seu_list) <- SAMPLES$dir_name

## ============================================================================
## 2. Merge + Harmony integration + clustering (FULL unbiased QC object)
## ============================================================================
message("== Step 01: merge + Harmony + clustering ==")

obj <- merge(seu_list[[1]], y = seu_list[-1],
             add.cell.ids = SAMPLES$dir_name, project = "pmc13788201_scrna")
obj <- SeuratObject::JoinLayers(obj)
rm(seu_list)
gc(verbose = FALSE)

obj$tissue_group <- factor(obj$tissue_group, levels = TGROUP_ORDER)

obj <- NormalizeData(obj, verbose = FALSE)
obj <- FindVariableFeatures(obj, nfeatures = 3000, verbose = FALSE)
obj <- ScaleData(obj, verbose = FALSE)
obj <- RunPCA(obj, npcs = 30, verbose = FALSE)
obj <- harmony::RunHarmony(obj, group.by.vars = "sample_id",
                           reduction.use = "pca", dims.use = 1:20,
                           verbose = FALSE)
obj <- RunUMAP(obj, reduction = "harmony", dims = 1:20, verbose = FALSE)
obj <- FindNeighbors(obj, reduction = "harmony", dims = 1:20, verbose = FALSE)
obj <- FindClusters(obj, resolution = 1.0, verbose = FALSE)
gc(verbose = FALSE)

## ============================================================================
## 3. Deterministic cluster -> lineage annotation by canonical marker scoring
## ============================================================================
message("== Step 01: cluster annotation ==")

genes_union <- unique(unlist(MARKERS))
genes_present <- intersect(genes_union, rownames(obj))
genes_missing <- setdiff(genes_union, rownames(obj))

dat_marker <- LayerData(obj, assay = "RNA", layer = "data")[
  genes_present, , drop = FALSE]
cl <- obj$seurat_clusters
mm <- model.matrix(~ 0 + cl)
colnames(mm) <- levels(cl)
avg_expr <- as.matrix(dat_marker %*% mm)
avg_expr <- t(t(avg_expr) / colSums(mm))           # mean log-norm per cluster
z_expr <- t(scale(t(avg_expr)))                    # per-gene z across clusters
z_expr[!is.finite(z_expr)] <- 0

score_mat <- sapply(names(MARKERS), function(ct) {
  gs <- intersect(MARKERS[[ct]], rownames(z_expr))
  s <- colMeans(z_expr[gs, , drop = FALSE])
  if (ct == "NK cell") {
    t3 <- intersect(c("CD3D", "CD3E"), rownames(z_expr))
    s <- s - colMeans(z_expr[t3, , drop = FALSE])  # high NK & low CD3 rule
  }
  s
})
rownames(score_mat) <- colnames(z_expr)

assigned <- colnames(score_mat)[max.col(score_mat, ties.method = "first")]
names(assigned) <- rownames(score_mat)
stopifnot(all(assigned %in% CT_ORDER))

cluster_annot <- data.frame(
  seurat_clusters = rownames(score_mat),
  assigned_celltype = assigned,
  score_mat,
  check.names = FALSE
)
write_tsv(cluster_annot,
          file.path(DS, "step01_cluster_annotation_scores.tsv"))

obj$celltype <- factor(unname(assigned[as.character(obj$seurat_clusters)]),
                       levels = CT_ORDER)
stopifnot(!any(is.na(obj$celltype)))
obj$celltype_clean <- factor(ifelse(obj$celltype == "Throcytes",
                                    "Thyrocytes",
                                    as.character(obj$celltype)),
                             levels = sub("Throcytes", "Thyrocytes", CT_ORDER))
Idents(obj) <- "celltype"

## ============================================================================
## 4. Cluster markers: FindAllMarkers + presto::wilcoxauc (paper criteria)
## ============================================================================
message("== Step 01: FindAllMarkers + wilcoxauc ==")

fam <- FindAllMarkers(obj, only.pos = TRUE, min.pct = 0.25,
                      logfc.threshold = 0.25, verbose = FALSE)
fam_sig <- fam[fam$p_val_adj < 0.05, ]
write_tsv(fam, file.path(DS, "step01_findallmarkers.tsv"))

wx <- tryCatch(
  presto::wilcoxauc(obj, "celltype"),
  error = function(e) {
    message("  wilcoxauc on Seurat object failed (", conditionMessage(e),
            "); retrying on LayerData matrix")
    presto::wilcoxauc(
      LayerData(obj, assay = "RNA", layer = "data"),
      as.character(obj$celltype))
  })
write_tsv(wx, file.path(DS, "step01_wilcoxauc.tsv"))

## ============================================================================
## 5. FULL QC outputs (all statistics on the unbiased object)
## ============================================================================
message("== Step 01: FULL QC exports ==")

saveRDS(obj, file.path(DS, "step01_scrna_full_qc.rds"))

meta <- obj@meta.data
meta$cell <- rownames(meta)

counts_long <- aggregate(cell ~ tissue_group + patient_id + sample_id +
                           ln_status + paired_group + celltype,
                         data = meta, FUN = length)
counts_long <- counts_long[order(counts_long$tissue_group,
                                 counts_long$sample_id,
                                 counts_long$celltype), ]
names(counts_long)[ncol(counts_long)] <- "n_cells"
write_tsv(counts_long, file.path(DS, "step01_full_qc_cell_counts.tsv"))

comp_sample <- aggregate(
  cell ~ sample_id + patient_id + tissue_group + ln_status +
    paired_group + celltype, data = meta, FUN = length)
names(comp_sample)[ncol(comp_sample)] <- "n_cells"
tot <- aggregate(n_cells ~ sample_id, comp_sample, sum)
names(tot)[2] <- "sample_total"
comp_sample <- merge(comp_sample, tot, by = "sample_id")
comp_sample$proportion <- comp_sample$n_cells / comp_sample$sample_total
write_tsv(comp_sample, file.path(FIG1, "fig01_composition_sample.tsv"))

comp_tissue <- aggregate(cell ~ tissue_group + celltype, data = meta,
                         FUN = length)
names(comp_tissue)[ncol(comp_tissue)] <- "n_cells"
tot_t <- aggregate(n_cells ~ tissue_group, comp_tissue, sum)
names(tot_t)[2] <- "tissue_total"
comp_tissue <- merge(comp_tissue, tot_t, by = "tissue_group")
comp_tissue$proportion <- comp_tissue$n_cells / comp_tissue$tissue_total
write_tsv(comp_tissue, file.path(FIG1, "fig01_composition_tissue.tsv"))

## ---- fig01_umap_cells.tsv: full-QC UMAP coords + meta + 9 feature genes ----
feat9_present <- intersect(FEATURE9, rownames(obj))
feat9_missing <- setdiff(FEATURE9, rownames(obj))
umap <- as.data.frame(Embeddings(obj, "umap"))
names(umap) <- c("UMAP_1", "UMAP_2")
expr9 <- as.data.frame(t(as.matrix(
  LayerData(obj, assay = "RNA", layer = "data")[feat9_present, ,
                                                drop = FALSE])))
umap_cells <- data.frame(
  cell = rownames(meta),
  umap[rownames(meta), , drop = FALSE],
  seurat_clusters = as.character(meta$seurat_clusters),
  celltype = as.character(meta$celltype),
  celltype_clean = as.character(meta$celltype_clean),
  sample_id = meta$sample_id,
  patient_id = meta$patient_id,
  tissue_group = as.character(meta$tissue_group),
  ln_status = meta$ln_status,
  paired_group = meta$paired_group,
  expr9[rownames(meta), , drop = FALSE],
  check.names = FALSE
)
write_tsv(umap_cells, file.path(FIG1, "fig01_umap_cells.tsv"))
rm(umap_cells, expr9, umap)
gc(verbose = FALSE)

## ---- fig01_dotplot_markers.tsv: avg / scaled / pct for the 30 markers ------
dp_present <- intersect(DOTPLOT30_GENES, rownames(obj))
dp_missing <- setdiff(DOTPLOT30_GENES, rownames(obj))
ct_factor <- obj$celltype
mm_ct <- model.matrix(~ 0 + ct_factor)
colnames(mm_ct) <- levels(ct_factor)

dat_dp <- LayerData(obj, assay = "RNA", layer = "data")[dp_present, ,
                                                      drop = FALSE]
cnt_dp <- LayerData(obj, assay = "RNA", layer = "counts")[dp_present, ,
                                                        drop = FALSE]
avg_dp <- as.matrix(dat_dp %*% mm_ct)
avg_dp <- t(t(avg_dp) / colSums(mm_ct))
pct_dp <- as.matrix((cnt_dp > 0) %*% mm_ct) * 100
pct_dp <- t(t(pct_dp) / colSums(mm_ct))
scaled_dp <- t(scale(t(avg_dp)))
scaled_dp[!is.finite(scaled_dp)] <- 0

gene2lineage <- rep(names(DOTPLOT30), lengths(DOTPLOT30))
names(gene2lineage) <- unlist(DOTPLOT30)

dp_tab <- do.call(rbind, lapply(levels(ct_factor), function(ct) {
  data.frame(
    gene = dp_present,
    lineage_group = unname(gene2lineage[dp_present]),
    celltype = ct,
    avg_exp = avg_dp[dp_present, ct],
    scaled_exp = scaled_dp[dp_present, ct],
    pct_exp = pct_dp[dp_present, ct],
    row.names = NULL
  )
}))
write_tsv(dp_tab, file.path(FIG1, "fig01_dotplot_markers.tsv"))

## ============================================================================
## 6. Stratified WITHOUT-REPLACEMENT display subset (seed 42, max 2500)
##    Stratified by tissue_group x celltype — ZERO marker conditioning.
## ============================================================================
message("== Step 01: stratified display subset ==")

meta$stratum <- paste(as.character(meta$tissue_group),
                      as.character(meta$celltype), sep = "||")
strat <- split(meta$cell, meta$stratum)
N <- nrow(meta)
target <- min(MAX_DISPLAY_CELLS, N)
raw_quota <- target * lengths(strat) / N
quota <- floor(raw_quota)
rem <- target - sum(quota)
if (rem > 0) {
  frac <- raw_quota - quota
  ord <- order(-frac, names(strat))
  quota[ord[seq_len(rem)]] <- quota[ord[seq_len(rem)]] + 1
}
quota <- pmin(quota, lengths(strat))

set.seed(SEED)
display_cells <- unlist(mapply(
  function(cells, k) if (k > 0) sample(cells, size = k, replace = FALSE),
  strat, quota, SIMPLIFY = FALSE), use.names = FALSE)
stopifnot(!anyDuplicated(display_cells))

obj_display <- subset(obj, cells = display_cells)
saveRDS(obj_display, file.path(DS, "step01_scrna_display_2500.rds"))
message("  display subset: ", length(display_cells), " cells / ",
        length(strat), " strata")

## ============================================================================
## 7. Panel data audit (no masking, no artificial noise)
## ============================================================================
message("== Step 01: audit + receipt ==")

all_requested <- unique(c(genes_union, FEATURE9, DOTPLOT30_GENES))
all_found <- intersect(all_requested, rownames(obj))

feat9_detection <- sapply(feat9_present, function(g) {
  mean(LayerData(obj, assay = "RNA", layer = "counts")[g, ] > 0)
})
dp_detection <- sapply(dp_present, function(g) {
  mean(LayerData(obj, assay = "RNA", layer = "counts")[g, ] > 0)
})
dp_zero_var <- dp_present[
  apply(avg_dp[dp_present, , drop = FALSE], 1, function(x) var(x) == 0)]

umap_emb <- Embeddings(obj, "umap")
audit <- list(
  generated_at = format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"),
  seed = SEED,
  gene_mapping = list(
    n_markers_requested = length(all_requested),
    n_markers_found = length(all_found),
    mapping_rate = length(all_found) / length(all_requested),
    missing_canonical_markers = genes_missing,
    missing_feature9 = feat9_missing,
    missing_dotplot30 = dp_missing
  ),
  detection_rate = list(
    feature9_nonzero_fraction = as.list(round(feat9_detection, 6)),
    dotplot30_nonzero_fraction = as.list(round(dp_detection, 6))
  ),
  value_audit = list(
    umap_coords_all_finite = all(is.finite(umap_emb)),
    dotplot_avg_exp_finite = all(is.finite(avg_dp)),
    dotplot_zero_variance_genes = dp_zero_var,
    n_cells_full_qc = ncol(obj),
    n_genes_full_qc = nrow(obj)
  ),
  annotation_audit = list(
    n_clusters = length(levels(obj$seurat_clusters)),
    cluster_to_celltype_table = file.path(
      "data_small", "step01_cluster_annotation_scores.tsv"),
    canonical_types_observed = names(table(as.character(obj$celltype))),
    canonical_types_absent = setdiff(CT_ORDER, as.character(obj$celltype)),
    nk_rule = "NK score = mean(NK markers z) - mean(CD3D,CD3E z)",
    annotation_method = paste0(
      "per-gene z-score of cluster mean log-normalized expression; ",
      "cluster assigned argmax over 8 canonical marker sets; ",
      "ties resolved by first column order")
  ),
  sampling_audit = list(
    display_cells = ncol(obj_display),
    stratification = "tissue_group x celltype, proportional allocation,",
    sampling_method = "without replacement, seed 42",
    marker_expression_conditioning = FALSE
  ),
  data_integrity = list(
    artificial_noise_added = FALSE,
    artificial_masking = FALSE,
    biased_expression_sampling = FALSE
  )
)
jsonlite::write_json(audit,
                     file.path(FIG1, "fig01_panel_data_audit.json"),
                     auto_unbox = TRUE, pretty = TRUE, digits = NA)

## ============================================================================
## 8. QC attrition receipt
## ============================================================================
receipt <- list(
  step = "01_scrna_qc_harmony",
  generated_at = format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"),
  seed = SEED,
  r_version = R.version.string,
  package_versions = list(
    Seurat = as.character(packageVersion("Seurat")),
    SeuratObject = as.character(packageVersion("SeuratObject")),
    scDblFinder = as.character(packageVersion("scDblFinder")),
    decontX = as.character(packageVersion("decontX")),
    harmony = as.character(packageVersion("harmony")),
    presto = as.character(packageVersion("presto"))
  ),
  parameters = list(
    cell_filter = "nFeature_RNA >= 200 & nCount_RNA >= 500 & percent.mt <= 20",
    percent_mt_computed_before_gene_exclusion = TRUE,
    scDblFinder = "dbr.per1k = 0.01 (1% per 1k cells), singlets kept",
    decontX = "exclude contamination > 0.2; counts = round(decontXcounts)",
    gene_exclusion = list(mt = RX_MT, ribosomal = RX_RIBO, ncrna = RX_NCRNA),
    normalization = "NormalizeData LogNormalize",
    hvg = "FindVariableFeatures nfeatures = 3000",
    pca = "RunPCA npcs = 30",
    harmony = "RunHarmony group.by.vars = sample_id, dims.use = 1:20",
    umap_neighbors = "dims = 1:20 on harmony reduction",
    clustering = "FindClusters resolution = 1.0",
    marker_criteria = "pct.1 > 0.25, |avg_log2FC| > 0.25, BH padj < 0.05"
  ),
  per_sample = receipts,
  merged = list(
    n_cells_full_qc = ncol(obj),
    n_genes_full_qc = nrow(obj),
    n_clusters_res1 = length(levels(obj$seurat_clusters)),
    cells_per_celltype = as.list(table(as.character(obj$celltype))),
    cells_per_tissue_group = as.list(table(as.character(obj$tissue_group)))
  ),
  outputs = list(
    full_qc_rds = "data_small/step01_scrna_full_qc.rds",
    display_rds = "data_small/step01_scrna_display_2500.rds",
    cell_counts_tsv = "data_small/step01_full_qc_cell_counts.tsv",
    fig01_dir = "data_small/fig01/"
  ),
  runtime_seconds = as.numeric(difftime(Sys.time(), T0, units = "secs"))
)
jsonlite::write_json(receipt, file.path(RUNS, "step01_qc_receipt.json"),
                     auto_unbox = TRUE, pretty = TRUE, digits = NA)

message("== Step 01 done: ", ncol(obj), " cells x ", nrow(obj),
        " genes; ", length(levels(obj$seurat_clusters)), " clusters ==")
