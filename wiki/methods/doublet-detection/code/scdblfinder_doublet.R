# Native scDblFinder single-cell doublet detection wrapper (Bioconductor scDblFinder).
# Adapted from Li et al., JTM 2026 (PMC13508459, Step 01).
# Three-layer governance compliant: production defaults (dims=20L, k=NULL, dbr=NULL, nfeatures=1000L,
# min_cells_per_sample=50L), zero hardcoded <=10/<=15 ceilings, refusal of silent cross-sample pooling
# (small_sample_policy = "error" | "skip"), pre-coercion non-negative integer validation,
# symmetric dual-entry cell_id/rownames alignment, and complete params_used receipt.

run_scdblfinder_doublet <- function(counts_mat, col_data, sample_col = "sample",
                                    cell_id_col = NULL,
                                    dims = 20L, k = NULL, dbr = NULL,
                                    nfeatures = 1000L,
                                    min_cells_per_sample = 50L,
                                    small_sample_policy = c("error", "skip"),
                                    seed = 42L) {
  if (!requireNamespace("scDblFinder", quietly = TRUE)) stop("Missing required R package: scDblFinder")
  if (!requireNamespace("SingleCellExperiment", quietly = TRUE)) stop("Missing required R package: SingleCellExperiment")
  small_sample_policy <- match.arg(small_sample_policy)

  if (!is.data.frame(col_data) || nrow(col_data) == 0L) stop("col_data must be a non-empty data.frame")
  if (!is.character(sample_col) || length(sample_col) != 1L || is.na(sample_col) || !nzchar(trimws(sample_col))) {
    stop("sample_col must be one non-empty column name")
  }
  if (!(sample_col %in% colnames(col_data))) stop("Missing sample_col in col_data: ", sample_col)
  if (!is.numeric(dims) || length(dims) != 1L || !is.finite(dims) || dims < 2 || dims != floor(dims)) {
    stop("dims must be an integer >= 2")
  }
  dims <- as.integer(dims)
  if (!is.null(k)) {
    if (!is.numeric(k) || length(k) != 1L || !is.finite(k) || k < 2 || k != floor(k)) {
      stop("k must be NULL or an integer >= 2")
    }
    k <- as.integer(k)
  }
  if (!is.null(dbr)) {
    if (!is.numeric(dbr) || length(dbr) != 1L || !is.finite(dbr) || dbr <= 0 || dbr >= 1) {
      stop("dbr must be NULL or a finite number in (0, 1)")
    }
    dbr <- as.numeric(dbr)
  }
  if (!is.numeric(nfeatures) || length(nfeatures) != 1L || !is.finite(nfeatures) || nfeatures < 10 || nfeatures != floor(nfeatures)) {
    stop("nfeatures must be an integer >= 10")
  }
  nfeatures <- as.integer(nfeatures)
  if (!is.numeric(min_cells_per_sample) || length(min_cells_per_sample) != 1L || !is.finite(min_cells_per_sample) ||
      min_cells_per_sample < 10 || min_cells_per_sample != floor(min_cells_per_sample)) {
    stop("min_cells_per_sample must be an integer >= 10")
  }
  min_cells_per_sample <- as.integer(min_cells_per_sample)
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed)) stop("seed must be a finite numeric value")
  seed <- as.integer(seed)

  # Pre-coercion strict non-negative integer count validation (preserving sparse dgCMatrix when supplied)
  input_was_sparse <- inherits(counts_mat, "sparseMatrix")
  if (input_was_sparse) {
    cnt_use <- Matrix::drop0(methods::as(methods::as(methods::as(counts_mat, "dMatrix"), "generalMatrix"), "CsparseMatrix"))
    if (any(!is.finite(cnt_use@x))) stop("counts_mat contains NA, NaN, or Inf values")
    if (any(cnt_use@x < 0)) stop("counts_mat contains negative values; scDblFinder requires non-negative integer raw counts")
    if (any(abs(cnt_use@x - round(cnt_use@x)) > 1e-8)) {
      stop("counts_mat contains non-integer floating-point values; scDblFinder requires raw integer counts")
    }
  } else {
    cnt_num <- as.matrix(counts_mat)
    if (!is.numeric(cnt_num)) stop("counts_mat must be numeric raw integer counts")
    storage.mode(cnt_num) <- "double"
    if (any(!is.finite(cnt_num))) stop("counts_mat contains NA, NaN, or Inf values")
    if (any(cnt_num < 0)) stop("counts_mat contains negative values; scDblFinder requires non-negative integer raw counts")
    if (any(abs(cnt_num - round(cnt_num)) > 1e-8)) {
      stop("counts_mat contains non-integer floating-point values; scDblFinder requires raw integer counts")
    }
    cnt_use <- cnt_num
    storage.mode(cnt_use) <- "integer"
  }

  cell_ids <- colnames(cnt_use)
  gene_ids <- rownames(cnt_use)
  if (is.null(cell_ids) || anyNA(cell_ids) || any(!nzchar(trimws(cell_ids))) || anyDuplicated(cell_ids) > 0L) {
    stop("counts_mat must have unique non-empty cell column names")
  }
  if (is.null(gene_ids) || anyNA(gene_ids) || any(!nzchar(trimws(gene_ids))) || anyDuplicated(gene_ids) > 0L) {
    stop("counts_mat must have unique non-empty gene row names")
  }

  # Symmetric dual-entry cell_id / explicit rownames alignment
  col_data <- as.data.frame(col_data, stringsAsFactors = FALSE)
  has_explicit_rn <- is.character(attr(col_data, "row.names"))
  key_source <- "positional"
  if (!is.null(cell_id_col)) {
    if (!(cell_id_col %in% colnames(col_data))) stop("Declared cell_id_col absent from col_data: ", cell_id_col)
    meta_ids <- as.character(col_data[[cell_id_col]])
    key_source <- paste0("column:", cell_id_col)
  } else if ("cell_id" %in% colnames(col_data) && !identical(sample_col, "cell_id")) {
    meta_ids <- as.character(col_data[["cell_id"]])
    key_source <- "column:cell_id"
  } else if (has_explicit_rn) {
    meta_ids <- rownames(col_data)
    key_source <- "rownames"
  } else {
    meta_ids <- NULL
  }

  if (!is.null(meta_ids) && has_explicit_rn && !identical(key_source, "rownames")) {
    rn_ids <- rownames(col_data)
    if (anyNA(rn_ids) || any(!nzchar(trimws(rn_ids))) || anyDuplicated(rn_ids) > 0L) {
      stop("col_data contains missing or duplicate explicit rownames (", key_source, ")")
    }
    miss_rn <- setdiff(cell_ids, rn_ids)
    if (length(miss_rn) > 0L) {
      stop(sprintf("col_data explicit rownames are missing %d cell IDs present in counts_mat (%s; first: %s)", length(miss_rn), key_source, miss_rn[1]))
    }
    if (!identical(rn_ids, meta_ids)) {
      stop(sprintf("col_data explicit rownames disagree with %s; refusing ambiguous alignment", key_source))
    }
  }

  if (!is.null(meta_ids)) {
    if (anyNA(meta_ids) || any(!nzchar(trimws(meta_ids))) || anyDuplicated(meta_ids) > 0L) {
      stop("col_data contains missing or duplicate cell IDs (", key_source, ")")
    }
    miss_c <- setdiff(cell_ids, meta_ids)
    if (length(miss_c) > 0L) {
      stop(sprintf("col_data is missing %d cell IDs present in counts_mat (%s; first: %s)", length(miss_c), key_source, miss_c[1]))
    }
    col_data <- col_data[match(cell_ids, meta_ids), , drop = FALSE]
  } else if (nrow(col_data) != ncol(cnt_use)) {
    stop(sprintf("nrow(col_data) (%d) must equal ncol(counts_mat) (%d)", nrow(col_data), ncol(cnt_use)))
  }
  rownames(col_data) <- cell_ids

  sam_vec <- as.character(col_data[[sample_col]])
  if (anyNA(sam_vec) || any(!nzchar(trimws(sam_vec)))) {
    stop(sprintf("sample_col '%s' contains NA or empty values", sample_col))
  }

  grp_counts <- table(sam_vec)
  small_sams <- names(grp_counts)[grp_counts < min_cells_per_sample]
  valid_sams <- names(grp_counts)[grp_counts >= min_cells_per_sample]
  if (length(small_sams) > 0L && identical(small_sample_policy, "error")) {
    stop(sprintf(
      "Sample(s) below min_cells_per_sample=%d: %s. Refusing silent cross-sample pooling (lower min_cells_per_sample explicitly or set small_sample_policy='skip')",
      min_cells_per_sample,
      paste(sprintf("%s(n=%d)", small_sams, as.integer(grp_counts[small_sams])), collapse = ", ")
    ))
  }
  if (length(valid_sams) == 0L) {
    stop(sprintf("No sample meets min_cells_per_sample=%d (max sample size=%d)", min_cells_per_sample, max(as.integer(grp_counts))))
  }

  min_valid_n <- min(as.integer(grp_counts[valid_sams]))
  max_dims_allowed <- min(nrow(cnt_use) - 1L, min_valid_n - 1L)
  if (dims > max_dims_allowed) {
    stop(sprintf(
      "Requested dims (%d) exceeds available dimensionality (genes=%d, min_valid_sample_cells=%d -> limit=%d); refusing silent truncation",
      dims, nrow(cnt_use), min_valid_n, max_dims_allowed
    ))
  }

  valid_idx <- which(sam_vec %in% valid_sams)
  sub_cnt <- cnt_use[, valid_idx, drop = FALSE]
  sub_cd <- col_data[valid_idx, , drop = FALSE]
  sce <- SingleCellExperiment::SingleCellExperiment(assays = list(counts = sub_cnt), colData = sub_cd)

  use_samples <- if (length(valid_sams) > 1L) sample_col else NULL
  nfeatures_eff <- min(nfeatures, nrow(sub_cnt))
  set.seed(seed)
  scdbl_args <- list(
    sce = sce,
    samples = use_samples,
    dims = dims,
    nfeatures = nfeatures_eff,
    verbose = FALSE
  )
  if (!is.null(k)) scdbl_args$k <- k
  if (!is.null(dbr)) scdbl_args$dbr <- dbr
  sce <- suppressMessages(suppressWarnings(do.call(scDblFinder::scDblFinder, scdbl_args)))

  score_all <- rep(NA_real_, length(cell_ids))
  class_all <- rep(NA_character_, length(cell_ids))
  status_all <- rep("skipped_small_sample", length(cell_ids))
  errmsg_all <- vapply(sam_vec, function(s) {
    if (s %in% valid_sams) NA_character_
    else sprintf("skipped: n_cells=%d < min_cells_per_sample=%d", as.integer(grp_counts[[s]]), min_cells_per_sample)
  }, character(1), USE.NAMES = FALSE)

  score_all[valid_idx] <- as.numeric(sce$scDblFinder.score)
  class_all[valid_idx] <- as.character(sce$scDblFinder.class)
  status_all[valid_idx] <- "scored"

  out <- data.frame(
    cell_id = cell_ids,
    sample = sam_vec,
    scDblFinder_score = score_all,
    scDblFinder_class = class_all,
    scdbl_status = status_all,
    scdbl_error_msg = errmsg_all,
    stringsAsFactors = FALSE
  )

  attr(out, "params_used") <- list(
    sample_col = sample_col,
    dims = dims,
    k = k,
    dbr = dbr,
    requested_nfeatures = nfeatures,
    effective_nfeatures = nfeatures_eff,
    min_cells_per_sample = min_cells_per_sample,
    small_sample_policy = small_sample_policy,
    per_sample_mode = !is.null(use_samples),
    cell_id_alignment = key_source,
    input_was_sparse = input_was_sparse,
    seed = seed,
    n_genes = nrow(cnt_use),
    n_cells_input = ncol(cnt_use),
    n_cells_scored = length(valid_idx),
    n_cells_skipped = ncol(cnt_use) - length(valid_idx),
    n_samples = length(grp_counts),
    n_samples_scored = length(valid_sams),
    n_samples_skipped = length(small_sams),
    skipped_samples = small_sams,
    scdblfinder_version = as.character(utils::packageVersion("scDblFinder")),
    sce_version = as.character(utils::packageVersion("SingleCellExperiment")),
    estimator = "scDblFinder::scDblFinder (per-sample doublet detection, no silent cross-sample pooling)"
  )
  out
}
