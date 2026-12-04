# Native limma empirical Bayes bulk differential expression wrapper (lmFit + eBayes + topTable).
# Adapted from Li et al., JTM 2026 (PMC13508459, Step 02).
# Three-layer governance compliant: explicit ref_level/alt_level (zero hardcoded group names),
# optional covariate_cols/trend/robust, symmetric dual-entry sample_id/rownames alignment,
# finite-value & >=2-samples/arm guards, and complete params_used receipt.

run_limma_bulk_de <- function(expr_mat, col_data, group_col = "group",
                              ref_level = NULL, alt_level = NULL,
                              covariate_cols = NULL, sample_id_col = NULL,
                              trend = FALSE, robust = FALSE) {
  if (!requireNamespace("limma", quietly = TRUE)) stop("Missing required R package: limma")
  if (!is.data.frame(col_data) || nrow(col_data) == 0L) stop("col_data must be a non-empty data.frame")
  if (!is.character(group_col) || length(group_col) != 1L || is.na(group_col) || !nzchar(trimws(group_col))) {
    stop("group_col must be one non-empty column name")
  }
  if (!(group_col %in% colnames(col_data))) stop("Missing group_col in col_data: ", group_col)
  if (!is.character(ref_level) || length(ref_level) != 1L || is.na(ref_level) || !nzchar(trimws(ref_level))) {
    stop("ref_level must be explicitly provided as a non-empty character string")
  }
  if (!is.character(alt_level) || length(alt_level) != 1L || is.na(alt_level) || !nzchar(trimws(alt_level))) {
    stop("alt_level must be explicitly provided as a non-empty character string")
  }
  if (identical(ref_level, alt_level)) stop("ref_level and alt_level must be distinct")
  if (!is.logical(trend) || length(trend) != 1L || is.na(trend)) stop("trend must be TRUE or FALSE")
  if (!is.logical(robust) || length(robust) != 1L || is.na(robust)) stop("robust must be TRUE or FALSE")
  if (!is.null(covariate_cols)) {
    if (!is.character(covariate_cols) || length(covariate_cols) < 1L || anyNA(covariate_cols) || any(!nzchar(trimws(covariate_cols)))) {
      stop("covariate_cols must be NULL or a non-empty character vector")
    }
    miss_cov <- setdiff(covariate_cols, colnames(col_data))
    if (length(miss_cov) > 0L) stop("Missing covariate_cols in col_data: ", paste(miss_cov, collapse = ", "))
    if (group_col %in% covariate_cols) stop("covariate_cols must not include group_col")
  }

  expr_mat <- as.matrix(expr_mat)
  if (!is.numeric(expr_mat)) stop("expr_mat must be numeric")
  storage.mode(expr_mat) <- "double"
  if (nrow(expr_mat) < 2L || ncol(expr_mat) < 4L) stop("expr_mat must have at least 2 genes and 4 samples")
  if (any(!is.finite(expr_mat))) stop("expr_mat contains NA, NaN, or Inf values")

  sample_ids <- colnames(expr_mat)
  gene_ids <- rownames(expr_mat)
  if (is.null(sample_ids) || anyNA(sample_ids) || any(!nzchar(trimws(sample_ids))) || anyDuplicated(sample_ids) > 0L) {
    stop("expr_mat must have unique non-empty sample column names")
  }
  if (is.null(gene_ids) || anyNA(gene_ids) || any(!nzchar(trimws(gene_ids))) || anyDuplicated(gene_ids) > 0L) {
    stop("expr_mat must have unique non-empty gene row names")
  }

  # Symmetric dual-entry sample_id / explicit rownames alignment
  col_data <- as.data.frame(col_data, stringsAsFactors = FALSE)
  has_explicit_rn <- is.character(attr(col_data, "row.names"))
  key_source <- "positional"
  if (!is.null(sample_id_col)) {
    if (!is.character(sample_id_col) || length(sample_id_col) != 1L || !(sample_id_col %in% colnames(col_data))) {
      stop("Declared sample_id_col absent from col_data: ", paste(sample_id_col, collapse = ", "))
    }
    meta_ids <- as.character(col_data[[sample_id_col]])
    key_source <- paste0("column:", sample_id_col)
  } else if ("sample_id" %in% colnames(col_data) && !identical(group_col, "sample_id")) {
    meta_ids <- as.character(col_data[["sample_id"]])
    key_source <- "column:sample_id"
  } else if ("sample" %in% colnames(col_data) && !identical(group_col, "sample")) {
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

  grp_raw <- as.character(col_data[[group_col]])
  if (anyNA(grp_raw) || any(!nzchar(trimws(grp_raw)))) {
    stop(sprintf("group_col '%s' contains NA or empty values", group_col))
  }
  keep_s <- grp_raw %in% c(ref_level, alt_level)
  sub_meta <- col_data[keep_s, , drop = FALSE]
  sub_expr <- expr_mat[, rownames(sub_meta), drop = FALSE]
  n_ref <- sum(as.character(sub_meta[[group_col]]) == ref_level)
  n_alt <- sum(as.character(sub_meta[[group_col]]) == alt_level)
  if (n_ref < 2L || n_alt < 2L) {
    stop(sprintf("limma bulk DE requires >= 2 samples per arm (found %s=%d, %s=%d)", ref_level, n_ref, alt_level, n_alt))
  }

  contrast_col <- ".__rwiki_contrast_arm__"
  design_df <- data.frame(row.names = rownames(sub_meta))
  design_df[[contrast_col]] <- factor(as.character(sub_meta[[group_col]]), levels = c(ref_level, alt_level))
  cov_terms <- character(0)
  if (!is.null(covariate_cols)) {
    for (cv in covariate_cols) {
      v <- sub_meta[[cv]]
      if (anyNA(v) || (is.character(v) && any(!nzchar(trimws(v))))) {
        stop(sprintf("Covariate column '%s' contains NA or empty values", cv))
      }
      if (is.character(v) || is.logical(v)) v <- factor(v)
      if (is.factor(v) && nlevels(droplevels(v)) < 2L) {
        stop(sprintf("Covariate column '%s' has fewer than 2 levels within contrast samples", cv))
      }
      design_df[[cv]] <- v
      cov_terms <- c(cov_terms, cv)
    }
  }
  fml <- stats::as.formula(paste("~", paste(c(contrast_col, cov_terms), collapse = " + ")))
  design <- stats::model.matrix(fml, data = design_df)
  if (qr(design)$rank < ncol(design)) {
    stop(sprintf("limma design matrix (~ %s) is rank-deficient / collinear (%d < %d columns)",
                 paste(c(group_col, cov_terms), collapse = " + "), qr(design)$rank, ncol(design)))
  }
  coef_name <- paste0(contrast_col, alt_level)
  if (!(coef_name %in% colnames(design))) {
    stop(sprintf("Expected contrast coefficient '%s' absent from limma design matrix", coef_name))
  }

  fit <- limma::eBayes(limma::lmFit(sub_expr, design), trend = isTRUE(trend), robust = isTRUE(robust))
  res <- limma::topTable(fit, coef = coef_name, number = Inf, sort.by = "P")
  res$gene <- rownames(res)
  out <- res[, c("gene", "logFC", "AveExpr", "t", "P.Value", "adj.P.Val", "B")]
  rownames(out) <- NULL

  attr(out, "params_used") <- list(
    group_col = group_col,
    ref_level = ref_level,
    alt_level = alt_level,
    covariate_cols = covariate_cols,
    design_formula = paste("~", paste(c(group_col, cov_terms), collapse = " + ")),
    contrast_coef = coef_name,
    trend = isTRUE(trend),
    robust = isTRUE(robust),
    sample_id_alignment = key_source,
    n_genes = nrow(sub_expr),
    n_samples_ref = as.integer(n_ref),
    n_samples_alt = as.integer(n_alt),
    limma_version = as.character(utils::packageVersion("limma")),
    stats_version = as.character(utils::packageVersion("stats")),
    estimator = sprintf("limma::lmFit + eBayes(trend=%s, robust=%s) (%s vs %s)", trend, robust, alt_level, ref_level)
  )
  out
}
