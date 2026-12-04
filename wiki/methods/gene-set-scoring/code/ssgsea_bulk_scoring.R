# Native ssGSEA bulk / spatial (Visium sparse dgCMatrix) transcriptomic scoring (Bioconductor GSVA >= 1.50).
# Barbie 2009 empirical weighted rank-walk estimator; distinct from the GSVA kernel-density CDF estimator.
# Three-layer governance compliant: native sparse dgCMatrix support (Visium/scRNA without dense OOM),
# strict input validation, and complete params_used receipt with package versions.

run_ssgsea_bulk_scoring <- function(expr_mat, gene_sets, alpha = 0.25, normalize = TRUE,
                                    min_size = 5L, max_size = Inf, allow_sparse = TRUE) {
  if (!requireNamespace("GSVA", quietly = TRUE)) stop("Missing required R package: GSVA")
  if (!requireNamespace("Matrix", quietly = TRUE)) stop("Missing required R package: Matrix")
  if (length(alpha) != 1L || !is.numeric(alpha) || !is.finite(alpha) || alpha < 0) stop("alpha must be one finite numeric value >= 0")
  if (!is.logical(normalize) || length(normalize) != 1L || is.na(normalize)) stop("normalize must be TRUE or FALSE")
  if (!is.logical(allow_sparse) || length(allow_sparse) != 1L || is.na(allow_sparse)) stop("allow_sparse must be TRUE or FALSE")
  if (length(min_size) != 1L || !is.numeric(min_size) || !is.finite(min_size) || min_size < 1 || min_size != floor(min_size)) {
    stop("min_size must be an integer >= 1")
  }
  if (length(max_size) != 1L || !is.numeric(max_size) || is.na(max_size) || max_size < min_size) {
    stop("max_size must be numeric and >= min_size")
  }
  if (!is.list(gene_sets) || length(gene_sets) < 1L) stop("gene_sets must be a non-empty named list")
  if (is.null(names(gene_sets)) || any(!nzchar(names(gene_sets)))) stop("gene_sets must have non-empty names")
  if (is.null(rownames(expr_mat)) || is.null(colnames(expr_mat))) {
    stop("expr_mat must have non-NULL gene rownames and sample/spot colnames")
  }

  is_sparse_in <- inherits(expr_mat, "sparseMatrix")
  if (is_sparse_in && isTRUE(allow_sparse)) {
    mat_in <- methods::as(expr_mat, "dgCMatrix")
    input_mode <- "sparse_dgCMatrix"
  } else {
    mat_in <- as.matrix(expr_mat)
    storage.mode(mat_in) <- "double"
    input_mode <- "dense_matrix"
  }

  gs_clean <- lapply(gene_sets, function(g) intersect(unique(as.character(g)), rownames(mat_in)))
  lens <- vapply(gs_clean, length, integer(1))
  keep_mask <- lens >= as.integer(min_size) & lens <= max_size
  dropped_sets <- names(gs_clean)[!keep_mask]
  gs_clean <- gs_clean[keep_mask]
  if (length(gs_clean) < 1L) stop("no gene set remains after min_size/max_size filtering")

  param <- GSVA::ssgseaParam(
    mat_in, gs_clean, minSize = as.integer(min_size), maxSize = max_size,
    alpha = alpha, normalize = isTRUE(normalize)
  )
  scores <- GSVA::gsva(param, verbose = FALSE)
  scores_mat <- as.matrix(scores)
  out <- data.frame(sample = colnames(scores_mat), t(scores_mat), check.names = FALSE, stringsAsFactors = FALSE)
  attr(out, "params_used") <- list(
    alpha = alpha,
    normalize = normalize,
    min_size = as.integer(min_size),
    max_size = max_size,
    allow_sparse = allow_sparse,
    input_matrix_mode = input_mode,
    n_genes = nrow(mat_in),
    n_samples = ncol(mat_in),
    n_sets_input = length(gene_sets),
    n_sets_retained = length(gs_clean),
    dropped_gene_sets = dropped_sets,
    gsva_version = as.character(utils::packageVersion("GSVA")),
    matrix_version = as.character(utils::packageVersion("Matrix")),
    estimator = "ssGSEA (Barbie 2009)"
  )
  out
}
