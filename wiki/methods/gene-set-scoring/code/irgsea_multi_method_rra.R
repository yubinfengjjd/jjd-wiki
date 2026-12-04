## Native irGSEA multi-method single-cell pathway scoring + bidirectional RRA integration
## Source provenance: pmc13788201 (npj Precision Oncology 2026;10:452, Step 02b)
## Three-layer governance compliant: preserves sparse dgCMatrix without dense coercion,
## production defaults min_cells=10L / min_genes_per_set=5L (tests override explicitly),
## parameterized kcdf/max_gs_size/ncores, symmetric cell_id alignment, dropped_gene_sets audit,
## and complete params_used receipt.

run_irgsea_multi_method_rra <- function(
    counts_mat,
    meta_df,
    gene_sets,
    group_col = "celltype",
    methods = c("AUCell", "UCell", "singscore", "ssgsea", "JASMINE", "AddModuleScore"),
    stratum_label = "all",
    donor_col = "patient_id",
    min_cells = 10L,
    min_genes_per_set = 5L,
    seed = 42L,
    kcdf = c("Gaussian", "Poisson"),
    max_gs_size = 500L,
    ncores = 1L,
    cell_id_col = NULL) {
  for (pkg in c("Seurat", "SeuratObject", "Matrix", "irGSEA")) {
    if (!requireNamespace(pkg, quietly = TRUE)) stop("Missing required R package: ", pkg)
  }
  kcdf <- match.arg(kcdf)
  if (!is.character(group_col) || length(group_col) != 1L || is.na(group_col) || !nzchar(trimws(group_col))) {
    stop("group_col must be a non-empty character string")
  }
  if (!is.character(methods) || length(methods) < 1L || anyNA(methods) || any(!nzchar(trimws(methods)))) {
    stop("methods must be a non-empty character vector")
  }
  if (!is.list(gene_sets) || length(gene_sets) < 2L || is.null(names(gene_sets)) || any(!nzchar(trimws(names(gene_sets))))) {
    stop("gene_sets must be a named list with >= 2 gene sets")
  }
  if (!is.numeric(min_cells) || length(min_cells) != 1L || !is.finite(min_cells) || min_cells < 1 || min_cells != floor(min_cells)) {
    stop("min_cells must be a positive integer")
  }
  if (!is.numeric(min_genes_per_set) || length(min_genes_per_set) != 1L || !is.finite(min_genes_per_set) || min_genes_per_set < 1 || min_genes_per_set != floor(min_genes_per_set)) {
    stop("min_genes_per_set must be a positive integer")
  }
  if (!is.numeric(max_gs_size) || length(max_gs_size) != 1L || !is.finite(max_gs_size) || max_gs_size < min_genes_per_set || max_gs_size != floor(max_gs_size)) {
    stop("max_gs_size must be an integer >= min_genes_per_set")
  }
  if (!is.numeric(ncores) || length(ncores) != 1L || !is.finite(ncores) || ncores < 1 || ncores != floor(ncores)) {
    stop("ncores must be a positive integer")
  }
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed)) {
    stop("seed must be a finite integer")
  }

  suppressPackageStartupMessages({
    library(Seurat)
    library(SeuratObject)
    library(Matrix)
    library(irGSEA)
  })
  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(as.integer(seed))

  input_was_sparse <- FALSE
  key_source <- "seurat_object"
  if (inherits(counts_mat, "Seurat")) {
    seu_in <- suppressWarnings(tryCatch(SeuratObject::JoinLayers(counts_mat), error = function(e) counts_mat))
    cts <- SeuratObject::LayerData(seu_in, assay = "RNA", layer = "counts")
    input_was_sparse <- inherits(cts, "sparseMatrix")
    if (input_was_sparse) {
      cts <- Matrix::drop0(methods::as(methods::as(methods::as(cts, "dMatrix"), "generalMatrix"), "CsparseMatrix"))
      if (any(!is.finite(cts@x))) stop("Seurat RNA counts contain non-finite values")
      if (any(cts@x < 0)) stop("Seurat RNA counts contain negative values")
    } else {
      m_num <- as.matrix(cts)
      storage.mode(m_num) <- "double"
      if (any(!is.finite(m_num)) || any(m_num < 0)) stop("Seurat RNA counts must be finite non-negative")
      cts <- Matrix::drop0(Matrix::Matrix(m_num, sparse = TRUE))
    }
    md <- as.data.frame(seu_in@meta.data, stringsAsFactors = FALSE)
  } else {
    if (!is.data.frame(meta_df) || nrow(meta_df) == 0L) stop("meta_df must be a non-empty data.frame")
    input_was_sparse <- inherits(counts_mat, "sparseMatrix")
    if (input_was_sparse) {
      cts <- Matrix::drop0(methods::as(methods::as(methods::as(counts_mat, "dMatrix"), "generalMatrix"), "CsparseMatrix"))
      if (any(!is.finite(cts@x))) stop("counts_mat contains non-finite values (NA/NaN/Inf)")
      if (any(cts@x < 0)) stop("counts_mat contains negative count values")
    } else {
      m_num <- as.matrix(counts_mat)
      if (!is.numeric(m_num)) stop("counts_mat must be numeric")
      storage.mode(m_num) <- "double"
      if (any(!is.finite(m_num))) stop("counts_mat contains non-finite values (NA/NaN/Inf)")
      if (any(m_num < 0)) stop("counts_mat contains negative count values")
      cts <- Matrix::drop0(Matrix::Matrix(m_num, sparse = TRUE))
    }
    cell_ids <- colnames(cts)
    gene_ids <- rownames(cts)
    if (is.null(cell_ids) || anyNA(cell_ids) || any(!nzchar(trimws(cell_ids))) || anyDuplicated(cell_ids) > 0L) {
      stop("counts_mat must have unique non-empty cell column names")
    }
    if (is.null(gene_ids) || anyNA(gene_ids) || any(!nzchar(trimws(gene_ids))) || anyDuplicated(gene_ids) > 0L) {
      stop("counts_mat must have unique non-empty gene row names")
    }

    md <- as.data.frame(meta_df, stringsAsFactors = FALSE)
    has_explicit_rn <- is.character(attr(md, "row.names"))
    if (!is.null(cell_id_col)) {
      if (!(cell_id_col %in% colnames(md))) stop("Declared cell_id_col absent from meta_df: ", cell_id_col)
      meta_ids <- as.character(md[[cell_id_col]])
      key_source <- paste0("column:", cell_id_col)
    } else if ("cell_id" %in% colnames(md)) {
      meta_ids <- as.character(md[["cell_id"]])
      key_source <- "column:cell_id"
    } else if (has_explicit_rn) {
      meta_ids <- rownames(md)
      key_source <- "rownames"
    } else {
      stop("meta_df must provide cell_id_col, a 'cell_id' column, or explicit cell rownames")
    }

    if (anyNA(meta_ids) || any(!nzchar(trimws(meta_ids))) || anyDuplicated(meta_ids) > 0L) {
      stop("meta_df contains missing or duplicate cell IDs (", key_source, ")")
    }
    if (has_explicit_rn && !identical(key_source, "rownames")) {
      rn_ids <- rownames(md)
      if (!identical(rn_ids, meta_ids)) {
        stop(sprintf("meta_df explicit rownames disagree with %s; refusing ambiguous alignment", key_source))
      }
    }
    miss_c <- setdiff(cell_ids, meta_ids)
    if (length(miss_c) > 0L) {
      stop(sprintf("meta_df is missing %d cell IDs present in counts_mat (%s; first: %s)", length(miss_c), key_source, miss_c[1L]))
    }
    md <- md[match(cell_ids, meta_ids), , drop = FALSE]
    rownames(md) <- cell_ids
  }

  if (ncol(cts) < 6L) stop("Need at least 6 cells for irGSEA scoring")
  if (!(group_col %in% colnames(md))) stop("group_col absent from metadata: ", group_col)
  grp_vals <- as.character(md[[group_col]])
  if (anyNA(grp_vals) || any(!nzchar(trimws(grp_vals)))) {
    stop(sprintf("Column '%s' contains NA or blank group labels", group_col))
  }
  if (length(unique(grp_vals)) < 2L) {
    stop(sprintf("Need >= 2 distinct groups in '%s' for RRA integration", group_col))
  }

  # Build clean Seurat v3-compatible RNA assay for irGSEA compatibility
  ass <- SeuratObject::CreateAssayObject(counts = cts)
  obj <- SeuratObject::CreateSeuratObject(counts = ass, assay = "RNA", meta.data = md)
  obj <- Seurat::NormalizeData(obj, normalization.method = "LogNormalize", scale.factor = 10000, verbose = FALSE)
  SeuratObject::DefaultAssay(obj) <- "RNA"
  obj[[group_col]] <- grp_vals
  SeuratObject::Idents(obj) <- group_col

  n_sets_input <- length(gene_sets)
  gs_matched <- lapply(gene_sets, function(g) intersect(unique(as.character(g)), rownames(obj)))
  gs_lens <- lengths(gs_matched)
  keep_gs <- gs_lens >= as.integer(min_genes_per_set) & gs_lens <= as.integer(max_gs_size)
  dropped_gene_sets <- sort(names(gs_matched)[!keep_gs])
  gs_use <- gs_matched[keep_gs]
  if (length(gs_use) < 2L) {
    stop(sprintf(
      "Fewer than 2 gene sets passed size bounds [%d, %d] (retained=%d, dropped=%d)",
      as.integer(min_genes_per_set), as.integer(max_gs_size), length(gs_use), length(dropped_gene_sets)
    ))
  }

  scored <- irGSEA::irGSEA.score(
    object = obj,
    assay = "RNA",
    slot = "data",
    seeds = as.integer(seed),
    ncores = as.integer(ncores),
    min.cells = as.integer(min_cells),
    min.feature = 0L,
    custom = TRUE,
    geneset = gs_use,
    msigdb = FALSE,
    minGSSize = 1L,
    maxGSSize = as.integer(max_gs_size),
    chunk = FALSE,
    method = methods,
    kcdf = kcdf,
    suppressWarning = TRUE
  )

  methods_ran <- intersect(methods, SeuratObject::Assays(scored))
  if (length(methods_ran) < length(methods)) {
    missing_m <- setdiff(methods, methods_ran)
    stop(sprintf(
      "irGSEA.score failed to generate assay(s): %s (check gene count >= 2500 for AddModuleScore control bins).",
      paste(missing_m, collapse = ", ")
    ))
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
    rra <- rra[order(as.character(rra$cluster), as.character(rra$direction), rra$pvalue, as.character(rra$Name)), , drop = FALSE]
    rownames(rra) <- NULL
    res_int$RRA <- rra
  }

  n_donors <- if (!is.null(donor_col) && donor_col %in% colnames(md)) length(unique(as.character(md[[donor_col]]))) else NA_integer_
  donor_collinear <- isTRUE(!is.na(n_donors) && n_donors < 2L)

  params_used <- list(
    group_col = group_col,
    donor_col = donor_col,
    stratum_label = as.character(stratum_label),
    methods_requested = as.character(methods),
    methods_used = as.character(methods_ran),
    min_cells = as.integer(min_cells),
    min_genes_per_set = as.integer(min_genes_per_set),
    max_gs_size = as.integer(max_gs_size),
    kcdf = kcdf,
    ncores = as.integer(ncores),
    seed = as.integer(seed),
    cell_id_alignment = key_source,
    input_was_sparse = input_was_sparse,
    sparse_preserved = inherits(cts, "dgCMatrix"),
    n_cells = ncol(obj),
    n_genes = nrow(obj),
    n_groups = length(unique(grp_vals)),
    n_gene_sets_input = as.integer(n_sets_input),
    n_gene_sets_retained = as.integer(length(gs_use)),
    dropped_gene_sets = dropped_gene_sets,
    n_rra_rows = nrow(rra),
    n_donors = if (is.na(n_donors)) NULL else as.integer(n_donors),
    donor_collinear_warning = donor_collinear,
    irgsea_version = as.character(utils::packageVersion("irGSEA")),
    seurat_version = as.character(utils::packageVersion("Seurat")),
    seuratobject_version = as.character(utils::packageVersion("SeuratObject")),
    matrix_version = as.character(utils::packageVersion("Matrix")),
    estimator = sprintf("irGSEA::irGSEA.score + irGSEA.integrate (RRA; %d methods; kcdf=%s)", length(methods_ran), kcdf)
  )

  list(
    irgsea_result = res_int,
    rra_table = rra,
    methods_used = methods_ran,
    stratum = as.character(stratum_label),
    n_cells = ncol(obj),
    n_groups = length(unique(grp_vals)),
    n_gene_sets = length(gs_use),
    n_donors = n_donors,
    donor_collinear_warning = donor_collinear,
    params_used = params_used
  )
}
