## Native irGSEA multi-method single-cell pathway scoring + bidirectional RRA integration
## Source provenance: pmc13788201 (npj Precision Oncology 2026;10:452, Step 02b)
## Supports Hallmark 6-method mode (AUCell/UCell/singscore/ssgsea/JASMINE/AddModuleScore)
## and CancerSEA 5-method mode (without JASMINE), Seurat v5 JoinLayers compatibility,
## bidirectional up/down retention, and per-stratum BH-FDR adjustment.

run_irgsea_multi_method_rra <- function(
    counts_mat,
    meta_df,
    gene_sets,
    group_col = "celltype",
    methods = c("AUCell", "UCell", "singscore", "ssgsea", "JASMINE", "AddModuleScore"),
    stratum_label = "all",
    donor_col = "patient_id",
    min_cells = 3L,
    min_genes_per_set = 3L,
    seed = 42L) {
  suppressPackageStartupMessages({
    library(Seurat)
    library(SeuratObject)
    library(Matrix)
    library(irGSEA)
  })
  set.seed(as.integer(seed))

  if (inherits(counts_mat, "Seurat")) {
    seu_in <- suppressWarnings(tryCatch(SeuratObject::JoinLayers(counts_mat), error = function(e) counts_mat))
    cts <- SeuratObject::LayerData(seu_in, assay = "RNA", layer = "counts")
    md <- seu_in@meta.data
  } else {
    cts <- methods::as(as.matrix(counts_mat), "dgCMatrix")
    md <- as.data.frame(meta_df, stringsAsFactors = FALSE)
    if ("cell_id" %in% colnames(md)) {
      rownames(md) <- as.character(md$cell_id)
    }
    shared <- intersect(colnames(cts), rownames(md))
    stopifnot(length(shared) >= 6L)
    cts <- cts[, shared, drop = FALSE]
    md <- md[shared, , drop = FALSE]
  }
  stopifnot(group_col %in% colnames(md))

  # Build clean Seurat v3-compatible RNA assay for irGSEA compatibility
  ass <- SeuratObject::CreateAssayObject(counts = cts)
  obj <- SeuratObject::CreateSeuratObject(counts = ass, assay = "RNA", meta.data = md)
  obj <- Seurat::NormalizeData(obj, normalization.method = "LogNormalize", scale.factor = 10000, verbose = FALSE)
  SeuratObject::DefaultAssay(obj) <- "RNA"
  obj[[group_col]] <- as.character(obj@meta.data[[group_col]])
  SeuratObject::Idents(obj) <- group_col

  gs_use <- lapply(gene_sets, function(g) intersect(unique(as.character(g)), rownames(obj)))
  gs_use <- gs_use[lengths(gs_use) >= as.integer(min_genes_per_set)]
  stopifnot(length(gs_use) >= 2L)

  scored <- irGSEA::irGSEA.score(
    object = obj,
    assay = "RNA",
    slot = "data",
    seeds = as.integer(seed),
    ncores = 1L,
    min.cells = as.integer(min_cells),
    min.feature = 0L,
    custom = TRUE,
    geneset = gs_use,
    msigdb = FALSE,
    minGSSize = 1L,
    maxGSSize = 500L,
    chunk = FALSE,
    method = methods,
    kcdf = "Gaussian",
    suppressWarning = TRUE
  )

  methods_ran <- intersect(methods, SeuratObject::Assays(scored))
  if (length(methods_ran) < length(methods)) {
    missing_m <- setdiff(methods, methods_ran)
    stop(sprintf("irGSEA.score failed to generate assay(s): %s (check gene count >= 2500 for AddModuleScore control bins).", paste(missing_m, collapse = ", ")))
  }

  res_int <- irGSEA::irGSEA.integrate(
    object = scored,
    group.by = group_col,
    method = methods_ran
  )

  rra <- as.data.frame(res_int$RRA, stringsAsFactors = FALSE)
  if (nrow(rra) > 0L) {
    rra$padj_BH <- stats::p.adjust(rra$pvalue, method = "BH")
    rra$stratum <- as.character(stratum_label)
    res_int$RRA <- rra
  }

  n_donors <- if (donor_col %in% colnames(md)) length(unique(as.character(md[[donor_col]]))) else NA_integer_
  list(
    irgsea_result = res_int,
    rra_table = rra,
    methods_used = methods,
    stratum = as.character(stratum_label),
    n_cells = ncol(obj),
    n_groups = length(unique(as.character(md[[group_col]]))),
    n_gene_sets = length(gs_use),
    n_donors = n_donors,
    donor_collinear_warning = isTRUE(!is.na(n_donors) && n_donors < 2L)
  )
}
