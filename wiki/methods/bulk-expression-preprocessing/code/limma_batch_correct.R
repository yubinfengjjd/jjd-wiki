# Native limma::removeBatchEffect bulk expression batch correction wrapper.
# Adapted from Li et al., JTM 2026 (PMC13508459, Bulk Preprocessing).
# Three-layer governance compliant (CRITICAL fix): refuses silent design drop when group_col is absent,
# symmetric dual-entry sample_id/rownames alignment, finite-value & >=2-batch & batch-group rank/collinearity guards,
# and complete params_used receipt attached as attribute.

run_limma_batch_correct <- function(expr_mat, col_data, batch_col = "batch",
                                    group_col = NULL, sample_id_col = NULL) {
  if (!requireNamespace("limma", quietly = TRUE)) stop("Missing required R package: limma")
  if (!is.data.frame(col_data) || nrow(col_data) == 0L) stop("col_data must be a non-empty data.frame")
  if (!is.character(batch_col) || length(batch_col) != 1L || is.na(batch_col) || !nzchar(trimws(batch_col))) {
    stop("batch_col must be one non-empty column name")
  }
  if (!(batch_col %in% colnames(col_data))) {
    stop("Missing batch_col in col_data: ", batch_col)
  }
  if (!is.null(group_col)) {
    if (!is.character(group_col) || length(group_col) != 1L || is.na(group_col) || !nzchar(trimws(group_col))) {
      stop("group_col must be NULL or one non-empty column name")
    }
    if (!(group_col %in% colnames(col_data))) {
      stop(sprintf("Declared group_col '%s' is absent from col_data (refusing silent drop of biological design matrix)", group_col))
    }
  }

  expr_mat <- as.matrix(expr_mat)
  if (!is.numeric(expr_mat)) stop("expr_mat must be a numeric matrix")
  storage.mode(expr_mat) <- "double"
  if (nrow(expr_mat) < 1L || ncol(expr_mat) < 3L) stop("expr_mat must have at least 1 feature and 3 samples")
  if (any(!is.finite(expr_mat))) stop("expr_mat contains NA, NaN, or Inf values")

  sample_ids <- colnames(expr_mat)
  if (is.null(sample_ids) || anyNA(sample_ids) || any(!nzchar(trimws(sample_ids))) || anyDuplicated(sample_ids) > 0L) {
    stop("expr_mat must have unique non-empty sample column names")
  }

  # Symmetric dual-entry sample_id / rownames alignment (zero silent positional fallback)
  col_data <- as.data.frame(col_data, stringsAsFactors = FALSE)
  has_explicit_rn <- is.character(attr(col_data, "row.names"))
  key_source <- "positional"
  if (!is.null(sample_id_col)) {
    if (!is.character(sample_id_col) || length(sample_id_col) != 1L || !(sample_id_col %in% colnames(col_data))) {
      stop("Declared sample_id_col absent from col_data: ", paste(sample_id_col, collapse = ", "))
    }
    meta_ids <- as.character(col_data[[sample_id_col]])
    key_source <- paste0("column:", sample_id_col)
  } else if ("sample_id" %in% colnames(col_data) && !identical(batch_col, "sample_id") && !identical(group_col, "sample_id")) {
    meta_ids <- as.character(col_data[["sample_id"]])
    key_source <- "column:sample_id"
  } else if ("sample" %in% colnames(col_data) && !identical(batch_col, "sample") && !identical(group_col, "sample")) {
    meta_ids <- as.character(col_data[["sample"]])
    key_source <- "column:sample"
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
    miss_rn <- setdiff(sample_ids, rn_ids)
    if (length(miss_rn) > 0L) {
      stop(sprintf("col_data explicit rownames are missing %d sample IDs present in expr_mat (%s; first: %s)", length(miss_rn), key_source, miss_rn[1]))
    }
    if (!identical(rn_ids, meta_ids)) {
      stop(sprintf("col_data explicit rownames disagree with %s; refusing ambiguous alignment", key_source))
    }
  }

  if (!is.null(meta_ids)) {
    if (anyNA(meta_ids) || any(!nzchar(trimws(meta_ids))) || anyDuplicated(meta_ids) > 0L) {
      stop("col_data contains missing or duplicate sample IDs (", key_source, ")")
    }
    miss_s <- setdiff(sample_ids, meta_ids)
    if (length(miss_s) > 0L) {
      stop(sprintf("col_data is missing %d sample IDs present in expr_mat (%s; first: %s)", length(miss_s), key_source, miss_s[1]))
    }
    col_data <- col_data[match(sample_ids, meta_ids), , drop = FALSE]
  } else if (nrow(col_data) != ncol(expr_mat)) {
    stop(sprintf("nrow(col_data) (%d) must equal ncol(expr_mat) (%d)", nrow(col_data), ncol(expr_mat)))
  }
  rownames(col_data) <- sample_ids

  batch_raw <- as.character(col_data[[batch_col]])
  if (anyNA(batch_raw) || any(!nzchar(trimws(batch_raw)))) {
    stop(sprintf("batch_col '%s' contains NA or empty values", batch_col))
  }
  batch_fac <- factor(batch_raw)
  if (nlevels(batch_fac) < 2L) {
    stop(sprintf("batch_col '%s' requires at least 2 distinct batches (found %d)", batch_col, nlevels(batch_fac)))
  }

  design_preserved <- FALSE
  n_groups <- NA_integer_
  batch_group_full_rank <- TRUE
  if (!is.null(group_col)) {
    grp_raw <- as.character(col_data[[group_col]])
    if (anyNA(grp_raw) || any(!nzchar(trimws(grp_raw)))) {
      stop(sprintf("group_col '%s' contains NA or empty values", group_col))
    }
    grp_fac <- factor(grp_raw)
    if (nlevels(grp_fac) < 2L) {
      stop(sprintf("group_col '%s' requires at least 2 distinct biological levels (found %d)", group_col, nlevels(grp_fac)))
    }
    n_groups <- nlevels(grp_fac)
    design <- stats::model.matrix(~ grp_fac)
    full_mm <- stats::model.matrix(~ grp_fac + batch_fac)
    if (qr(full_mm)$rank < ncol(full_mm)) {
      stop(sprintf(
        "Batch ('%s') and biological group ('%s') are rank-deficient/confounded (rank %d < %d columns); refusing collinear batch removal",
        batch_col, group_col, qr(full_mm)$rank, ncol(full_mm)
      ))
    }
    corrected <- limma::removeBatchEffect(expr_mat, batch = batch_fac, design = design)
    design_preserved <- TRUE
  } else {
    corrected <- limma::removeBatchEffect(expr_mat, batch = batch_fac)
  }

  attr(corrected, "params_used") <- list(
    batch_col = batch_col,
    group_col = group_col,
    design_preserved = design_preserved,
    sample_id_alignment = key_source,
    n_genes = nrow(expr_mat),
    n_samples = ncol(expr_mat),
    n_batches = nlevels(batch_fac),
    n_groups = n_groups,
    batch_group_full_rank = batch_group_full_rank,
    limma_version = as.character(utils::packageVersion("limma")),
    stats_version = as.character(utils::packageVersion("stats")),
    estimator = if (design_preserved) "limma::removeBatchEffect (with biological design matrix)" else "limma::removeBatchEffect (no biological design matrix)"
  )
  corrected
}
