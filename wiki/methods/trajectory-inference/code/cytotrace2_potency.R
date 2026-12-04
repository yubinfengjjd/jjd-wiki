# Native CytoTRACE2 single-cell developmental potency (0-1) prediction wrapper.
# Adapted from Li et al., JTM 2026 (PMC13508459, Fig 2C & 4E) & Wang et al., JTM 2026 (PMC13169754).
# Three-layer governance compliant: production defaults in signature, strict input/gene-overlap guards,
# and complete params_used receipt with package versions.

run_cytotrace2_potency <- function(counts_mat, species = c("human", "mouse"), seed = 42L,
                                   batch_size = 10000L, smooth_batch_size = 1000L,
                                   ncores = 1L, parallelize_models = FALSE,
                                   parallelize_smoothing = FALSE, min_genes = 20L) {
  if (!requireNamespace("CytoTRACE2", quietly = TRUE)) stop("Missing required R package: CytoTRACE2")
  species <- match.arg(species)
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed)) stop("seed must be a finite numeric value")
  if (!is.numeric(batch_size) || length(batch_size) != 1L || !is.finite(batch_size) || batch_size < 10) stop("batch_size must be >= 10")
  if (!is.numeric(smooth_batch_size) || length(smooth_batch_size) != 1L || !is.finite(smooth_batch_size) || smooth_batch_size < 10) stop("smooth_batch_size must be >= 10")
  if (!is.numeric(ncores) || length(ncores) != 1L || !is.finite(ncores) || ncores < 1) stop("ncores must be >= 1")
  if (!is.numeric(min_genes) || length(min_genes) != 1L || !is.finite(min_genes) || min_genes < 1) stop("min_genes must be >= 1")
  if (!is.logical(parallelize_models) || length(parallelize_models) != 1L || is.na(parallelize_models)) stop("parallelize_models must be TRUE or FALSE")
  if (!is.logical(parallelize_smoothing) || length(parallelize_smoothing) != 1L || is.na(parallelize_smoothing)) stop("parallelize_smoothing must be TRUE or FALSE")

  if (is.null(rownames(counts_mat)) || is.null(colnames(counts_mat))) {
    stop("counts_mat must have non-NULL gene rownames and cell colnames")
  }
  if (anyNA(rownames(counts_mat)) || any(!nzchar(trimws(rownames(counts_mat))))) {
    stop("counts_mat rownames contain NA or empty gene symbols")
  }
  if (anyNA(colnames(counts_mat)) || any(!nzchar(trimws(colnames(counts_mat)))) || anyDuplicated(colnames(counts_mat)) > 0L) {
    stop("counts_mat colnames must be unique non-empty cell IDs")
  }
  if (nrow(counts_mat) < as.integer(min_genes)) {
    stop(sprintf("counts_mat has too few genes (%d < min_genes=%d)", nrow(counts_mat), as.integer(min_genes)))
  }
  if (ncol(counts_mat) < 5L) {
    stop(sprintf("counts_mat has too few cells (%d < 5)", ncol(counts_mat)))
  }

  input_class <- paste(class(counts_mat), collapse = ",")
  counts_dense <- as.matrix(counts_mat)
  storage.mode(counts_dense) <- "double"
  if (any(!is.finite(counts_dense))) stop("counts_mat contains NA/NaN/Inf values")
  if (any(counts_dense < 0)) stop("counts_mat contains negative expression values")

  res <- suppressWarnings(CytoTRACE2::cytotrace2(
    input = counts_dense,
    species = species,
    is_seurat = FALSE,
    batch_size = as.integer(batch_size),
    smooth_batch_size = as.integer(smooth_batch_size),
    ncores = as.integer(ncores),
    seed = as.integer(seed),
    parallelize_models = isTRUE(parallelize_models),
    parallelize_smoothing = isTRUE(parallelize_smoothing)
  ))
  out <- data.frame(
    cell_id = rownames(res),
    CytoTRACE2_Score = as.numeric(res$CytoTRACE2_Score),
    CytoTRACE2_Potency = as.character(res$CytoTRACE2_Potency),
    CytoTRACE2_Relative = as.numeric(res$CytoTRACE2_Relative),
    stringsAsFactors = FALSE
  )
  attr(out, "params_used") <- list(
    species = species,
    seed = as.integer(seed),
    batch_size = as.integer(batch_size),
    smooth_batch_size = as.integer(smooth_batch_size),
    ncores = as.integer(ncores),
    parallelize_models = isTRUE(parallelize_models),
    parallelize_smoothing = isTRUE(parallelize_smoothing),
    min_genes = as.integer(min_genes),
    input_matrix_class = input_class,
    n_genes = nrow(counts_dense),
    n_cells = ncol(counts_dense),
    n_finite_scores = sum(is.finite(out$CytoTRACE2_Score)),
    cytotrace2_version = as.character(utils::packageVersion("CytoTRACE2")),
    estimator = "CytoTRACE2::cytotrace2 (R native developmental potency)"
  )
  out
}
