# Single-threaded batchelor::fastMNN mutual nearest neighbors batch integration.
# Adapted from Cai et al., npj Precision Oncology 2026 (2026-cai-brca-stromal, Fig 4A EC lineage).
# Three-layer governance compliant: production defaults (n_dims=30L, k=20L, cos_norm=TRUE, subset_row=NULL),
# strict cell-key & finite-value guards, zero silent n_dims truncation, and complete params_used receipt.

run_fastmnn_batchelor <- function(lognorm_mat, batch_vec, n_dims = 30L, k = 20L,
                                  cos_norm = TRUE, subset_row = NULL, seed = 42L) {
  if (!requireNamespace("batchelor", quietly = TRUE)) stop("Missing required R package: batchelor")
  if (!requireNamespace("BiocParallel", quietly = TRUE)) stop("Missing required R package: BiocParallel")
  if (!requireNamespace("SingleCellExperiment", quietly = TRUE)) stop("Missing required R package: SingleCellExperiment")

  if (!is.numeric(n_dims) || length(n_dims) != 1L || !is.finite(n_dims) || n_dims < 2 || n_dims != floor(n_dims)) {
    stop("n_dims must be an integer >= 2")
  }
  if (!is.numeric(k) || length(k) != 1L || !is.finite(k) || k < 1 || k != floor(k)) {
    stop("k must be a positive integer")
  }
  if (!is.logical(cos_norm) || length(cos_norm) != 1L || is.na(cos_norm)) {
    stop("cos_norm must be TRUE or FALSE")
  }
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed)) {
    stop("seed must be a finite numeric value")
  }

  is_sp <- inherits(lognorm_mat, "sparseMatrix")
  if (is_sp) {
    mat <- Matrix::drop0(methods::as(methods::as(methods::as(lognorm_mat, "dMatrix"), "generalMatrix"), "CsparseMatrix"))
    if (any(!is.finite(mat@x))) stop("lognorm_mat contains NA, NaN, or Inf values")
  } else {
    mat <- as.matrix(lognorm_mat)
    if (!is.numeric(mat)) stop("lognorm_mat must be numeric")
    storage.mode(mat) <- "double"
    if (any(!is.finite(mat))) stop("lognorm_mat contains NA, NaN, or Inf values")
  }

  if (nrow(mat) < 2L || ncol(mat) < 4L) stop("lognorm_mat must have at least 2 genes and 4 cells")
  cell_ids <- colnames(mat)
  gene_ids <- rownames(mat)
  if (is.null(cell_ids) || anyNA(cell_ids) || any(!nzchar(trimws(cell_ids))) || anyDuplicated(cell_ids) > 0L) {
    stop("lognorm_mat must have unique non-empty cell column names")
  }
  if (is.null(gene_ids) || anyNA(gene_ids) || any(!nzchar(trimws(gene_ids))) || anyDuplicated(gene_ids) > 0L) {
    stop("lognorm_mat must have unique non-empty gene row names")
  }

  # Strict batch_vec alignment: named vectors must match colnames(lognorm_mat) with zero silent positional fallback
  b_names <- names(batch_vec)
  if (!is.null(b_names)) {
    if (anyNA(b_names) || any(!nzchar(trimws(b_names))) || anyDuplicated(b_names) > 0L) {
      stop("Named batch_vec contains missing or duplicate cell IDs")
    }
    miss_b <- setdiff(cell_ids, b_names)
    if (length(miss_b) > 0L) {
      stop(sprintf("Named batch_vec is missing %d cell IDs present in lognorm_mat (first: %s)", length(miss_b), miss_b[1]))
    }
    batch_aligned <- as.character(batch_vec[match(cell_ids, b_names)])
    key_source <- "named_batch_vec"
  } else {
    if (length(batch_vec) != ncol(mat)) {
      stop(sprintf("length(batch_vec) (%d) must equal ncol(lognorm_mat) (%d)", length(batch_vec), ncol(mat)))
    }
    batch_aligned <- as.character(batch_vec)
    key_source <- "positional"
  }
  if (anyNA(batch_aligned) || any(!nzchar(trimws(batch_aligned)))) {
    stop("batch_vec contains NA or empty batch labels")
  }
  batch_tab <- table(batch_aligned)
  if (length(batch_tab) < 2L) {
    stop(sprintf("fastMNN requires at least 2 distinct batches (found %d)", length(batch_tab)))
  }
  small_b <- names(batch_tab)[batch_tab < 2L]
  if (length(small_b) > 0L) {
    stop(sprintf("Each batch must contain at least 2 cells; too small: %s", paste(small_b, collapse = ", ")))
  }

  subset_row_use <- NULL
  n_features_used <- nrow(mat)
  if (!is.null(subset_row)) {
    if (is.character(subset_row)) {
      if (length(subset_row) < 2L || anyNA(subset_row) || any(!nzchar(trimws(subset_row)))) {
        stop("subset_row character vector must contain at least 2 non-empty gene names")
      }
      miss_g <- setdiff(subset_row, gene_ids)
      if (length(miss_g) > 0L) {
        stop(sprintf("subset_row contains %d gene(s) absent from rownames(lognorm_mat) (first: %s)", length(miss_g), miss_g[1]))
      }
      subset_row_use <- unique(subset_row)
      n_features_used <- length(subset_row_use)
    } else if (is.numeric(subset_row)) {
      if (length(subset_row) < 2L || any(!is.finite(subset_row)) || any(subset_row < 1) || any(subset_row > nrow(mat)) || any(subset_row != floor(subset_row))) {
        stop("Numeric subset_row must be valid row indices in 1..nrow(lognorm_mat)")
      }
      subset_row_use <- unique(as.integer(subset_row))
      n_features_used <- length(subset_row_use)
    } else if (is.logical(subset_row)) {
      if (length(subset_row) != nrow(mat) || anyNA(subset_row) || sum(subset_row) < 2L) {
        stop("Logical subset_row must match nrow(lognorm_mat), have no NA, and select >= 2 genes")
      }
      subset_row_use <- which(subset_row)
      n_features_used <- length(subset_row_use)
    } else {
      stop("subset_row must be NULL, character, numeric, or logical")
    }
  }

  max_dims_allowed <- min(n_features_used, ncol(mat) - 1L)
  if (as.integer(n_dims) > max_dims_allowed) {
    stop(sprintf(
      "Requested n_dims (%d) exceeds available dimensionality (%d features, %d cells -> limit %d); refusing silent truncation",
      as.integer(n_dims), n_features_used, ncol(mat), max_dims_allowed
    ))
  }
  min_batch_n <- min(as.integer(batch_tab))
  if (as.integer(k) >= min_batch_n) {
    stop(sprintf("Requested k (%d) must be strictly smaller than smallest batch size (%d)", as.integer(k), min_batch_n))
  }

  set.seed(as.integer(seed))
  mnn_out <- suppressMessages(batchelor::fastMNN(
    mat,
    batch = factor(batch_aligned),
    d = as.integer(n_dims),
    k = as.integer(k),
    cos.norm = isTRUE(cos_norm),
    subset.row = subset_row_use,
    BPPARAM = BiocParallel::SerialParam()
  ))
  emb <- SingleCellExperiment::reducedDim(mnn_out, "corrected")
  colnames(emb) <- paste0("MNN_", seq_len(ncol(emb)))
  params_used <- list(
    n_dims = as.integer(n_dims),
    k = as.integer(k),
    cos_norm = isTRUE(cos_norm),
    subset_row_provided = !is.null(subset_row_use),
    n_genes_input = nrow(mat),
    n_features_used = as.integer(n_features_used),
    n_cells = ncol(mat),
    n_batches = length(batch_tab),
    batch_sizes = as.list(as.integer(batch_tab)),
    batch_names = names(batch_tab),
    batch_alignment = key_source,
    input_is_sparse = is_sp,
    seed = as.integer(seed),
    batchelor_version = as.character(utils::packageVersion("batchelor")),
    sce_version = as.character(utils::packageVersion("SingleCellExperiment")),
    biocparallel_version = as.character(utils::packageVersion("BiocParallel")),
    estimator = "batchelor::fastMNN (single-threaded SerialParam)"
  )
  list(
    sce = mnn_out,
    corrected_embedding = data.frame(cell_id = rownames(emb), emb, check.names = FALSE, stringsAsFactors = FALSE),
    params_used = params_used
  )
}
