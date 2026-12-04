# Bulk / micro-region RNA-seq (PickSeq mrSEQ) differential expression using DESeq2.
# Adapted from Nirmal et al., Cancer Discovery 2022 (06_mrseq_deseq2_pca_gsea.R).
# Three-layer governance compliant: no paper-hardcoded group/level names, explicit ref_level/alt_level,
# optional covariate_cols design, strict pre-coercion non-negative integer count validation,
# symmetric dual-entry sample_id/rownames alignment, >=2 samples/arm guard, and complete params_used receipt.

run_deseq2_mrseq_de <- function(
  counts_mat,
  col_data,
  group_col = "group",
  ref_level = NULL,
  alt_level = NULL,
  covariate_cols = NULL,
  sample_id_col = NULL,
  min_row_sum = 10L,
  integer_tol = 0
) {
  if (!requireNamespace("DESeq2", quietly = TRUE)) {
    stop("Missing required R package: DESeq2")
  }
  if (!is.data.frame(col_data) || nrow(col_data) == 0L) {
    stop("col_data must be a non-empty data.frame")
  }
  if (!is.character(group_col) || length(group_col) != 1L || is.na(group_col) || !nzchar(trimws(group_col))) {
    stop("group_col must be one non-empty column name")
  }
  if (!(group_col %in% colnames(col_data))) {
    stop("Missing group_col in col_data: ", group_col)
  }
  if (!is.character(ref_level) || length(ref_level) != 1L || is.na(ref_level) || !nzchar(trimws(ref_level))) {
    stop("ref_level must be explicitly provided as a non-empty character string")
  }
  if (!is.character(alt_level) || length(alt_level) != 1L || is.na(alt_level) || !nzchar(trimws(alt_level))) {
    stop("alt_level must be explicitly provided as a non-empty character string")
  }
  if (identical(ref_level, alt_level)) {
    stop("ref_level and alt_level must be distinct")
  }
  if (!is.numeric(min_row_sum) || length(min_row_sum) != 1L || !is.finite(min_row_sum) || min_row_sum < 0 || min_row_sum != floor(min_row_sum)) {
    stop("min_row_sum must be a non-negative integer")
  }
  if (!is.numeric(integer_tol) || length(integer_tol) != 1L || !is.finite(integer_tol) || integer_tol < 0 || integer_tol >= 0.5) {
    stop("integer_tol must be a finite numeric value in [0, 0.5)")
  }
  if (!is.null(covariate_cols)) {
    if (!is.character(covariate_cols) || length(covariate_cols) < 1L || anyNA(covariate_cols) || any(!nzchar(trimws(covariate_cols)))) {
      stop("covariate_cols must be NULL or a non-empty character vector of column names")
    }
    miss_cov <- setdiff(covariate_cols, colnames(col_data))
    if (length(miss_cov) > 0L) {
      stop("Missing covariate_cols in col_data: ", paste(miss_cov, collapse = ", "))
    }
    if (group_col %in% covariate_cols) stop("covariate_cols must not include group_col")
  }

  # Strict pre-coercion non-negative integer raw-count validation:
  # Default integer_tol=0 rejects ANY non-exact integer (e.g. 162 - 1e-9);
  # when integer_tol > 0 is explicitly set, round() is used (NEVER silent trunc() downwards!).
  counts_num <- as.matrix(counts_mat)
  if (!is.numeric(counts_num)) stop("counts_mat must be numeric raw integer counts")
  storage.mode(counts_num) <- "double"
  if (nrow(counts_num) < 5L || ncol(counts_num) < 4L) {
    stop("counts_mat must have at least 5 genes and 4 samples")
  }
  if (any(!is.finite(counts_num))) {
    stop("counts_mat contains NA, NaN, or Inf values")
  }
  if (any(counts_num < 0)) {
    stop("counts_mat contains negative values; DESeq2 requires non-negative integer raw counts")
  }
  if (integer_tol == 0) {
    if (any(counts_num != trunc(counts_num))) {
      stop("counts_mat contains non-integer floating-point values (integer_tol=0); DESeq2 requires exact unnormalized integer raw counts")
    }
  } else {
    if (any(abs(counts_num - round(counts_num)) > integer_tol)) {
      stop(sprintf("counts_mat contains values deviating from integers by > integer_tol=%g", integer_tol))
    }
  }
  if (max(counts_num) > .Machine$integer.max) {
    stop("counts_mat exceeds R 32-bit integer maximum")
  }
  counts_int <- matrix(
    as.integer(round(counts_num)),
    nrow = nrow(counts_num),
    ncol = ncol(counts_num),
    dimnames = dimnames(counts_num)
  )

  sample_ids <- colnames(counts_int)
  gene_ids <- rownames(counts_int)
  if (is.null(sample_ids) || anyNA(sample_ids) || any(!nzchar(trimws(sample_ids))) || anyDuplicated(sample_ids) > 0L) {
    stop("counts_mat must have unique non-empty sample column names")
  }
  if (is.null(gene_ids) || anyNA(gene_ids) || any(!nzchar(trimws(gene_ids))) || anyDuplicated(gene_ids) > 0L) {
    stop("counts_mat must have unique non-empty gene row names")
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
      stop(sprintf("col_data explicit rownames are missing %d sample IDs present in counts_mat (%s; first: %s)", length(miss_rn), key_source, miss_rn[1]))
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
      stop(sprintf("col_data is missing %d sample IDs present in counts_mat (%s; first: %s)", length(miss_s), key_source, miss_s[1]))
    }
    col_data <- col_data[match(sample_ids, meta_ids), , drop = FALSE]
  } else if (nrow(col_data) != ncol(counts_int)) {
    stop(sprintf("nrow(col_data) (%d) must equal ncol(counts_mat) (%d)", nrow(col_data), ncol(counts_int)))
  }
  rownames(col_data) <- sample_ids

  grp_raw <- as.character(col_data[[group_col]])
  if (anyNA(grp_raw) || any(!nzchar(trimws(grp_raw)))) {
    stop(sprintf("group_col '%s' contains NA or empty values", group_col))
  }
  keep_s <- grp_raw %in% c(ref_level, alt_level)
  sub_meta <- col_data[keep_s, , drop = FALSE]
  sub_counts <- counts_int[, rownames(sub_meta), drop = FALSE]

  n_ref <- sum(as.character(sub_meta[[group_col]]) == ref_level)
  n_alt <- sum(as.character(sub_meta[[group_col]]) == alt_level)
  if (n_ref < 2L || n_alt < 2L) {
    stop(sprintf("DESeq2 contrast requires >= 2 samples per arm (found %s=%d, %s=%d)", ref_level, n_ref, alt_level, n_alt))
  }

  keep_g <- rowSums(sub_counts) >= as.integer(min_row_sum)
  sub_counts <- sub_counts[keep_g, , drop = FALSE]
  if (nrow(sub_counts) < 5L) {
    stop("Too few expressed genes after min_row_sum filtering")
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
  rhs <- c(cov_terms, contrast_col)
  fml <- stats::as.formula(paste("~", paste(rhs, collapse = " + ")))
  mm <- stats::model.matrix(fml, data = design_df)
  if (qr(mm)$rank < ncol(mm)) {
    stop(sprintf("DESeq2 design matrix (~ %s) is rank-deficient / collinear (%d < %d columns)",
                 paste(c(cov_terms, group_col), collapse = " + "), qr(mm)$rank, ncol(mm)))
  }

  dds <- suppressMessages(
    DESeq2::DESeqDataSetFromMatrix(
      countData = sub_counts,
      colData = design_df,
      design = fml
    )
  )
  dds <- suppressMessages(DESeq2::DESeq(dds, quiet = TRUE))
  res <- DESeq2::results(dds, contrast = c(contrast_col, alt_level, ref_level))

  res_df <- as.data.frame(res)
  res_df$gene_id <- rownames(res_df)
  res_df <- res_df[, c("gene_id", "baseMean", "log2FoldChange", "lfcSE", "stat", "pvalue", "padj")]
  res_df <- res_df[order(res_df$padj, res_df$pvalue, na.last = TRUE), , drop = FALSE]
  rownames(res_df) <- NULL

  norm_counts <- DESeq2::counts(dds, normalized = TRUE)
  log2_norm <- round(log2(norm_counts + 1), 5)

  display_fml <- paste("~", paste(c(cov_terms, group_col), collapse = " + "))
  params_used <- list(
    group_col = group_col,
    ref_level = ref_level,
    alt_level = alt_level,
    covariate_cols = covariate_cols,
    design_formula = display_fml,
    min_row_sum = as.integer(min_row_sum),
    integer_tol = as.numeric(integer_tol),
    sample_id_alignment = key_source,
    n_genes_input = nrow(counts_int),
    n_genes_tested = nrow(sub_counts),
    n_samples_input = ncol(counts_int),
    n_samples_ref = as.integer(n_ref),
    n_samples_alt = as.integer(n_alt),
    deseq2_version = as.character(utils::packageVersion("DESeq2")),
    estimator = sprintf("DESeq2 negative-binomial Wald (%s vs %s; design=%s)", alt_level, ref_level, display_fml)
  )

  list(
    results = res_df,
    log2_norm = log2_norm,
    size_factors = DESeq2::sizeFactors(dds),
    params_used = params_used
  )
}
