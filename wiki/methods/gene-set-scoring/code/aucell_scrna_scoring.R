# Native AUCell rank-based single-cell gene set activity scoring (Bioconductor AUCell).
# Calibrated shared-estimator upgrade (Cai et al., 2026 & Li et al., JTM 2026 & Wang et al., 2026):
#   - Supports sparse dgCMatrix directly (avoids dense as.matrix() OOM on large scRNA objects)
#   - Configurable auc_max_rank_frac production default 0.10
#   - Optional gmt_path to load KEGG metabolism / MSigDB GMT files directly (Seurat v5.6 compatible)
#   - Optional exclude_overlap_genes anti-circular de-overlapping dual sensitivity output + complete params_used

run_aucell_scrna_scoring <- function(expr_mat, gene_sets = NULL, auc_max_rank_frac = 0.10, gmt_path = NULL,
                                     assay_layer = NULL, use_sparse = TRUE, seed = 42L,
                                     exclude_overlap_genes = NULL, min_genes_per_set = 2L) {
  if (!requireNamespace("AUCell", quietly = TRUE)) stop("Missing required R package: AUCell")
  if (!requireNamespace("Matrix", quietly = TRUE)) stop("Missing required R package: Matrix")
  if (length(auc_max_rank_frac) != 1L || !is.numeric(auc_max_rank_frac) || !is.finite(auc_max_rank_frac) || auc_max_rank_frac <= 0 || auc_max_rank_frac > 1) {
    stop("auc_max_rank_frac must be in the interval (0, 1]")
  }
  if (!is.logical(use_sparse) || length(use_sparse) != 1L || is.na(use_sparse)) stop("use_sparse must be TRUE or FALSE")
  if (length(seed) != 1L || !is.numeric(seed) || !is.finite(seed)) stop("seed must be one finite numeric value")
  if (length(min_genes_per_set) != 1L || !is.numeric(min_genes_per_set) || !is.finite(min_genes_per_set) || min_genes_per_set < 1 || min_genes_per_set != floor(min_genes_per_set)) {
    stop("min_genes_per_set must be an integer >= 1")
  }
  seed <- as.integer(seed)
  min_genes_per_set <- as.integer(min_genes_per_set)

  assay_layer_used <- NULL
  if (inherits(expr_mat, "Seurat")) {
    if (!requireNamespace("SeuratObject", quietly = TRUE)) stop("Missing required R package: SeuratObject")
    layers <- SeuratObject::Layers(expr_mat)
    assay_layer_used <- if (is.null(assay_layer)) {
      if ("counts" %in% layers) "counts" else if ("data" %in% layers) "data" else stop("Seurat object has neither counts nor data layer")
    } else {
      if (!is.character(assay_layer) || length(assay_layer) != 1L || !nzchar(assay_layer)) stop("assay_layer must be one non-empty layer name")
      assay_layer
    }
    if (!(assay_layer_used %in% layers)) stop(sprintf("assay_layer '%s' is absent from the Seurat object", assay_layer_used))
    expr_mat <- SeuratObject::LayerData(expr_mat, layer = assay_layer_used)
  } else if (!is.null(assay_layer)) {
    stop("assay_layer is only valid when expr_mat is a Seurat object")
  }

  if (is.null(gene_sets) && !is.null(gmt_path)) {
    lines <- readLines(gmt_path, warn = FALSE)
    gene_sets <- lapply(strsplit(lines, "\t"), function(x) unique(x[-(1:2)][nzchar(x[-(1:2)])]))
    names(gene_sets) <- sapply(strsplit(lines, "\t"), `[`, 1L)
  }
  if (!is.list(gene_sets) || length(gene_sets) < 1L) stop("gene_sets must be a non-empty named list or supplied through gmt_path")
  if (is.null(names(gene_sets)) || any(!nzchar(names(gene_sets)))) stop("gene_sets must have non-empty names")

  if (isTRUE(use_sparse)) {
    mat_in <- if (inherits(expr_mat, "sparseMatrix")) expr_mat else Matrix::Matrix(as.matrix(expr_mat), sparse = TRUE)
  } else {
    mat_in <- as.matrix(expr_mat)
  }
  if (is.null(rownames(mat_in)) || is.null(colnames(mat_in))) stop("expr_mat must have gene row names and cell column names")

  gs_clean <- lapply(gene_sets, function(g) intersect(unique(as.character(g)), rownames(mat_in)))
  kept_mask <- vapply(gs_clean, length, integer(1)) >= min_genes_per_set
  dropped_sets <- names(gs_clean)[!kept_mask]
  gs_clean <- gs_clean[kept_mask]
  if (length(gs_clean) < 1L) stop(sprintf("no gene set has at least %d genes present in expr_mat", min_genes_per_set))

  set.seed(seed)
  rankings <- AUCell::AUCell_buildRankings(mat_in, plotStats = FALSE, verbose = FALSE)
  max_r <- max(1L, min(nrow(mat_in), as.integer(ceiling(auc_max_rank_frac * nrow(mat_in)))))
  auc_obj <- AUCell::AUCell_calcAUC(gs_clean, rankings, aucMaxRank = max_r, verbose = FALSE)
  mat <- t(as.matrix(AUCell::getAUC(auc_obj)))
  out <- data.frame(cell_id = rownames(mat), mat, check.names = FALSE, stringsAsFactors = FALSE)

  # Optional de-overlapping sensitivity branch (dual output without breaking primary data.frame contract)
  sens_df <- NULL
  overlap_audit <- NULL
  excl_enabled <- !is.null(exclude_overlap_genes)
  if (excl_enabled) {
    if (is.character(exclude_overlap_genes)) {
      excl_map <- stats::setNames(rep(list(unique(exclude_overlap_genes)), length(gs_clean)), names(gs_clean))
    } else if (is.list(exclude_overlap_genes)) {
      excl_map <- stats::setNames(lapply(names(gs_clean), function(nm) {
        if (nm %in% names(exclude_overlap_genes)) unique(as.character(exclude_overlap_genes[[nm]])) else character(0)
      }), names(gs_clean))
    } else {
      stop("exclude_overlap_genes must be a character vector or a named list")
    }
    gs_excl <- stats::setNames(lapply(names(gs_clean), function(nm) setdiff(gs_clean[[nm]], excl_map[[nm]])), names(gs_clean))
    excl_keep <- vapply(gs_excl, length, integer(1)) >= min_genes_per_set
    if (!any(excl_keep)) {
      stop(sprintf("Excluding overlap genes left zero gene sets with >= %d genes", min_genes_per_set))
    }
    auc_excl <- AUCell::AUCell_calcAUC(gs_excl[excl_keep], rankings, aucMaxRank = max_r, verbose = FALSE)
    mat_excl <- t(as.matrix(AUCell::getAUC(auc_excl)))
    sens_df <- data.frame(cell_id = rownames(mat_excl), mat_excl, check.names = FALSE, stringsAsFactors = FALSE)

    overlap_audit <- do.call(rbind, lapply(names(gs_clean), function(nm) {
      ov <- intersect(gs_clean[[nm]], excl_map[[nm]])
      cor_val <- if (nm %in% colnames(mat_excl)) {
        suppressWarnings(stats::cor(as.numeric(mat[, nm]), as.numeric(mat_excl[, nm]), method = "pearson"))
      } else NA_real_
      data.frame(
        gene_set = nm,
        n_genes_full = length(gs_clean[[nm]]),
        n_genes_excluded = length(ov),
        n_genes_sensitivity = length(gs_excl[[nm]]),
        scored_in_sensitivity = isTRUE(excl_keep[[nm]]),
        pearson_r_full_vs_excluded = as.numeric(cor_val),
        stringsAsFactors = FALSE
      )
    }))
    rownames(overlap_audit) <- NULL
    attr(out, "sensitivity_excluded_scores") <- sens_df
    attr(out, "overlap_audit") <- overlap_audit
  }

  attr(out, "params_used") <- list(
    auc_max_rank_frac = auc_max_rank_frac,
    auc_max_rank = max_r,
    auc_max_rank_effective = max_r,
    assay_layer = assay_layer_used,
    use_sparse = use_sparse,
    min_genes_per_set = min_genes_per_set,
    exclude_overlap_enabled = excl_enabled,
    n_genes = nrow(mat_in),
    n_cells = ncol(mat_in),
    n_sets_input = length(gene_sets),
    n_sets_retained = length(gs_clean),
    dropped_gene_sets = dropped_sets,
    seed = seed,
    aucell_version = as.character(utils::packageVersion("AUCell")),
    matrix_version = as.character(utils::packageVersion("Matrix")),
    estimator = "AUCell::AUCell_buildRankings + AUCell_calcAUC"
  )
  out
}
