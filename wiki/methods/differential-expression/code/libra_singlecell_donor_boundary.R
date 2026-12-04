## Native Libra single-cell DE with donor-collinearity boundary enforcement & sign self-check
## Source provenance: pmc13788201 (npj Precision Oncology 2026;10:452, Step 05b)
## Three-layer governance compliant: explicit case_label/ref_label (zero paper-hardcoded labels),
## production defaults min_cells=10L/min_reps=2L, sparse dgCMatrix preservation (zero needless densification),
## symmetric dual-entry cell_id/rownames alignment, post-filter empty-arm guard, and complete params_used receipt.

run_libra_singlecell_donor_boundary <- function(
    counts_mat,
    meta_df,
    replicate_col = "replicate",
    cell_type_col = "cell_type",
    label_col = "label",
    case_label = NULL,
    ref_label = NULL,
    cell_id_col = NULL,
    min_cells = 10L,
    min_reps = 2L,
    logfc_threshold = 0.5,
    padj_threshold = 0.05) {
  for (pkg in c("Matrix", "Seurat", "SeuratObject", "Libra")) {
    if (!requireNamespace(pkg, quietly = TRUE)) stop("Missing required R package: ", pkg)
  }
  if (!is.data.frame(meta_df) || nrow(meta_df) == 0L) stop("meta_df must be a non-empty data.frame")
  if (!is.character(case_label) || length(case_label) != 1L || is.na(case_label) || !nzchar(trimws(case_label))) {
    stop("case_label must be explicitly provided as a non-empty character string")
  }
  if (!is.character(ref_label) || length(ref_label) != 1L || is.na(ref_label) || !nzchar(trimws(ref_label))) {
    stop("ref_label must be explicitly provided as a non-empty character string")
  }
  if (identical(case_label, ref_label)) stop("case_label and ref_label must be distinct")
  if (!is.numeric(min_cells) || length(min_cells) != 1L || !is.finite(min_cells) || min_cells < 1 || min_cells != floor(min_cells)) {
    stop("min_cells must be a positive integer")
  }
  if (!is.numeric(min_reps) || length(min_reps) != 1L || !is.finite(min_reps) || min_reps < 1 || min_reps != floor(min_reps)) {
    stop("min_reps must be a positive integer")
  }
  if (!is.numeric(logfc_threshold) || length(logfc_threshold) != 1L || !is.finite(logfc_threshold) || logfc_threshold < 0) {
    stop("logfc_threshold must be a non-negative finite numeric value")
  }
  if (!is.numeric(padj_threshold) || length(padj_threshold) != 1L || !is.finite(padj_threshold) || padj_threshold <= 0 || padj_threshold > 1) {
    stop("padj_threshold must be in (0, 1]")
  }

  suppressPackageStartupMessages({
    library(Matrix)
    library(Seurat)
    library(SeuratObject)
    library(Libra)
  })

  # Preserve sparse dgCMatrix without unnecessary dense conversion
  input_was_sparse <- inherits(counts_mat, "sparseMatrix")
  if (input_was_sparse) {
    cts <- Matrix::drop0(methods::as(methods::as(methods::as(counts_mat, "dMatrix"), "generalMatrix"), "CsparseMatrix"))
    if (any(!is.finite(cts@x))) stop("counts_mat contains NA, NaN, or Inf values")
    if (any(cts@x < 0)) stop("counts_mat contains negative values; single-cell counts must be non-negative")
  } else {
    m_num <- as.matrix(counts_mat)
    if (!is.numeric(m_num)) stop("counts_mat must be numeric")
    storage.mode(m_num) <- "double"
    if (any(!is.finite(m_num))) stop("counts_mat contains NA, NaN, or Inf values")
    if (any(m_num < 0)) stop("counts_mat contains negative values; single-cell counts must be non-negative")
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
  miss_cols <- setdiff(c(replicate_col, cell_type_col, label_col), colnames(md))
  if (length(miss_cols) > 0L) stop("Missing required column(s) in meta_df: ", paste(miss_cols, collapse = ", "))

  # Symmetric dual-entry cell_id / explicit rownames alignment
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
    if (anyNA(rn_ids) || any(!nzchar(trimws(rn_ids))) || anyDuplicated(rn_ids) > 0L) {
      stop("meta_df contains missing or duplicate explicit rownames (", key_source, ")")
    }
    if (!identical(rn_ids, meta_ids)) {
      stop(sprintf("meta_df explicit rownames disagree with %s; refusing ambiguous alignment", key_source))
    }
  }
  miss_c <- setdiff(cell_ids, meta_ids)
  if (length(miss_c) > 0L) {
    stop(sprintf("meta_df is missing %d cell IDs present in counts_mat (%s; first: %s)", length(miss_c), key_source, miss_c[1]))
  }
  md <- md[match(cell_ids, meta_ids), , drop = FALSE]
  rownames(md) <- cell_ids

  for (chk_c in c(replicate_col, cell_type_col, label_col)) {
    v <- as.character(md[[chk_c]])
    if (anyNA(v) || any(!nzchar(trimws(v)))) stop(sprintf("Column '%s' contains NA or empty values", chk_c))
  }

  n_cells_input <- ncol(cts)
  keep_lbl <- as.character(md[[label_col]]) %in% c(ref_label, case_label)
  cts <- cts[, keep_lbl, drop = FALSE]
  md <- md[keep_lbl, , drop = FALSE]
  n_cells_case <- sum(as.character(md[[label_col]]) == case_label)
  n_cells_ref <- sum(as.character(md[[label_col]]) == ref_label)
  if (n_cells_case == 0L || n_cells_ref == 0L) {
    stop(sprintf("Post-filter contrast arm is empty (%s=%d cells, %s=%d cells)", case_label, n_cells_case, ref_label, n_cells_ref))
  }
  if (n_cells_case < as.integer(min_cells) || n_cells_ref < as.integer(min_cells)) {
    stop(sprintf("Insufficient cells after filtering (%s=%d, %s=%d; min_cells=%d)", case_label, n_cells_case, ref_label, n_cells_ref, as.integer(min_cells)))
  }

  donors_case <- sort(unique(as.character(md[[replicate_col]][as.character(md[[label_col]]) == case_label])))
  donors_ref  <- sort(unique(as.character(md[[replicate_col]][as.character(md[[label_col]]) == ref_label])))
  if (length(donors_case) < as.integer(min_reps) || length(donors_ref) < as.integer(min_reps)) {
    stop(sprintf("Insufficient replicates per arm (%s=%d, %s=%d; min_reps=%d)", case_label, length(donors_case), ref_label, length(donors_ref), as.integer(min_reps)))
  }
  donor_collinear <- (length(donors_case) < 2L) || (length(donors_ref) < 2L)
  inference_scope <- if (donor_collinear) "descriptive_singlecell_only" else "multi_donor_singlecell_check_pseudobulk"

  libra_meta <- data.frame(
    replicate = as.character(md[[replicate_col]]),
    cell_type = as.character(md[[cell_type_col]]),
    label = factor(as.character(md[[label_col]]), levels = c(ref_label, case_label)),
    row.names = rownames(md),
    stringsAsFactors = FALSE
  )

  de_df <- as.data.frame(Libra::run_de(
    input = cts,
    meta = libra_meta,
    replicate_col = "replicate",
    cell_type_col = "cell_type",
    label_col = "label",
    min_cells = as.integer(min_cells),
    min_reps = as.integer(min_reps),
    min_features = 1L,
    de_family = "singlecell",
    de_method = "wilcox",
    de_type = "singlecell",
    n_threads = 1L
  ), stringsAsFactors = FALSE)
  if (nrow(de_df) == 0L) stop("Libra::run_de returned 0 tested genes after filtering")

  # Purely sparse CPM & log1p normalization (never densifies counts matrix)
  lib_sz <- pmax(Matrix::colSums(cts), 1)
  cpm_mat <- cts %*% Matrix::Diagonal(x = 10000 / lib_sz)
  cpm_mat <- Matrix::drop0(cpm_mat)
  rownames(cpm_mat) <- rownames(cts)
  colnames(cpm_mat) <- colnames(cts)
  dmat <- cpm_mat
  dmat@x <- log1p(dmat@x)
  dmat <- Matrix::drop0(dmat)

  # Strictly compute pct_case, pct_ref, delta_pct, linear-mean log2FC (Seurat::FoldChange parity),
  # auxiliary log-mean diff, donor counts, and sign alignment PER cell_type x gene x arm
  de_df$pct_case <- NA_real_
  de_df$pct_ref <- NA_real_
  de_df$delta_pct <- NA_real_
  de_df$linear_log2fc_case_vs_ref <- NA_real_
  de_df$empirical_diff_case_minus_ref <- NA_real_
  de_df$avg_logFC_raw_libra <- de_df$avg_logFC
  de_df$n_donors_case_ct <- NA_integer_
  de_df$n_donors_ref_ct <- NA_integer_

  ct_vec <- as.character(libra_meta$cell_type)
  lbl_vec <- as.character(libra_meta$label)
  rep_vec <- as.character(libra_meta$replicate)
  de_cts <- unique(as.character(de_df$cell_type))
  per_ct_sign_cor <- list()
  per_ct_sign_flipped <- list()
  per_ct_donor_counts <- list()
  any_sign_flipped <- FALSE

  for (ct in de_cts) {
    row_idx <- which(as.character(de_df$cell_type) == ct)
    pos_idx <- which(ct_vec == ct & lbl_vec == case_label)
    neg_idx <- which(ct_vec == ct & lbl_vec == ref_label)
    if (length(pos_idx) < 1L || length(neg_idx) < 1L) {
      stop(sprintf("Cell type '%s' lacks cells in one contrast arm (%s=%d, %s=%d)", ct, case_label, length(pos_idx), ref_label, length(neg_idx)))
    }
    genes_ct <- as.character(de_df$gene[row_idx])
    pct_pos <- Matrix::rowMeans(dmat[genes_ct, pos_idx, drop = FALSE] > 0)
    pct_neg <- Matrix::rowMeans(dmat[genes_ct, neg_idx, drop = FALSE] > 0)
    mean_pos <- Matrix::rowMeans(dmat[genes_ct, pos_idx, drop = FALSE])
    mean_neg <- Matrix::rowMeans(dmat[genes_ct, neg_idx, drop = FALSE])
    emp_diff <- unname(as.numeric(mean_pos - mean_neg))

    # Exact Seurat::FoldChange linear-mean ratio log2((sum(expm1(data_case)) + 1)/n_case) - log2((sum(expm1(data_ref)) + 1)/n_ref)
    # Never conflated with mean(log1p) difference, which can invert sign on skewed sparse-high vs ubiquitous-low genes!
    cpm_pos <- (Matrix::rowSums(cpm_mat[genes_ct, pos_idx, drop = FALSE]) + 1) / length(pos_idx)
    cpm_neg <- (Matrix::rowSums(cpm_mat[genes_ct, neg_idx, drop = FALSE]) + 1) / length(neg_idx)
    lin_lfc <- unname(as.numeric(log2(cpm_pos) - log2(cpm_neg)))

    de_df$pct_case[row_idx] <- unname(as.numeric(pct_pos))
    de_df$pct_ref[row_idx] <- unname(as.numeric(pct_neg))
    de_df$delta_pct[row_idx] <- unname(as.numeric(pct_pos - pct_neg))
    de_df$linear_log2fc_case_vs_ref[row_idx] <- lin_lfc
    de_df$empirical_diff_case_minus_ref[row_idx] <- emp_diff

    n_dc_ct <- length(unique(rep_vec[pos_idx]))
    n_dr_ct <- length(unique(rep_vec[neg_idx]))
    de_df$n_donors_case_ct[row_idx] <- as.integer(n_dc_ct)
    de_df$n_donors_ref_ct[row_idx] <- as.integer(n_dr_ct)
    per_ct_donor_counts[[ct]] <- list(n_donors_case = as.integer(n_dc_ct), n_donors_ref = as.integer(n_dr_ct))

    # Align Libra avg_logFC orientation strictly within THIS cell_type against exact linear-mean FoldChange (case vs ref)
    raw_lfc <- de_df$avg_logFC_raw_libra[row_idx]
    dot_ct <- sum(raw_lfc * lin_lfc, na.rm = TRUE)
    agree_score <- sum(sign(raw_lfc) * sign(lin_lfc), na.rm = TRUE)
    cor_ct <- suppressWarnings(stats::cor(raw_lfc, lin_lfc, use = "complete.obs"))
    flip_ct <- (is.finite(dot_ct) && dot_ct < 0) ||
      ((!is.finite(dot_ct) || dot_ct == 0) && is.finite(cor_ct) && cor_ct < 0) ||
      ((!is.finite(dot_ct) || dot_ct == 0) && !is.finite(cor_ct) && agree_score < 0)
    if (flip_ct) {
      de_df$avg_logFC[row_idx] <- -raw_lfc
      any_sign_flipped <- TRUE
    }
    per_ct_sign_flipped[[ct]] <- isTRUE(flip_ct)
    per_ct_sign_cor[[ct]] <- suppressWarnings(stats::cor(de_df$avg_logFC[row_idx], lin_lfc, use = "complete.obs"))
  }

  de_df$contrast <- paste0(case_label, "_vs_", ref_label)
  de_df$p_val_adj_BH <- stats::p.adjust(de_df$p_val, method = "BH")
  de_df$significant <- abs(de_df$avg_logFC) > logfc_threshold & de_df$p_val_adj < padj_threshold
  de_df$inference_scope <- inference_scope
  de_df$p_value_scope <- "descriptive_cell_level_wilcoxon"
  de_df$donor_design_note <- sprintf(
    "descriptive single-cell Wilcoxon (overall case=%d donors, ref=%d donors; per-cell-type donor counts in n_donors_*_ct); nominal cell-level P/FDR are descriptive and not generalizable donor-level inference",
    length(donors_case), length(donors_ref)
  )
  de_df <- de_df[order(de_df$p_val_adj, -abs(de_df$avg_logFC)), , drop = FALSE]
  rownames(de_df) <- NULL
  aligned_cor <- suppressWarnings(stats::cor(de_df$avg_logFC, de_df$linear_log2fc_case_vs_ref, use = "complete.obs"))
  sign_flipped <- any_sign_flipped

  params_used <- list(
    replicate_col = replicate_col,
    cell_type_col = cell_type_col,
    label_col = label_col,
    case_label = case_label,
    ref_label = ref_label,
    min_cells = as.integer(min_cells),
    min_reps = as.integer(min_reps),
    logfc_threshold = as.numeric(logfc_threshold),
    padj_threshold = as.numeric(padj_threshold),
    cell_id_alignment = key_source,
    input_was_sparse = input_was_sparse,
    sparse_preserved = inherits(cts, "dgCMatrix") && inherits(dmat, "dgCMatrix"),
    n_cells_input = n_cells_input,
    n_cells_retained = ncol(cts),
    n_cells_case = as.integer(n_cells_case),
    n_cells_ref = as.integer(n_cells_ref),
    n_donors_case = length(donors_case),
    n_donors_ref = length(donors_ref),
    per_celltype_donor_counts = per_ct_donor_counts,
    donor_collinear_warning = donor_collinear,
    inference_scope = inference_scope,
    inference_unit = "cell_level_descriptive_wilcoxon",
    p_value_disclosure = "Libra singlecell Wilcoxon P/FDR are cell-level descriptive metrics; donor-level inference requires pseudobulk DE",
    sign_alignment_scope = "per_cell_type",
    sign_alignment_reference = "linear_mean_log2fc_pseudocount1",
    sign_flipped = sign_flipped,
    per_celltype_sign_flipped = per_ct_sign_flipped,
    per_celltype_sign_cor = per_ct_sign_cor,
    aligned_sign_cor = aligned_cor,
    n_genes_tested = nrow(de_df),
    libra_version = as.character(utils::packageVersion("Libra")),
    matrix_version = as.character(utils::packageVersion("Matrix")),
    seurat_version = as.character(utils::packageVersion("Seurat")),
    estimator = sprintf("Libra::run_de (singlecell descriptive wilcox; %s vs %s; per-cell-type orientation; scope=%s)", case_label, ref_label, inference_scope)
  )

  list(
    de_table = de_df,
    n_donors_case = length(donors_case),
    n_donors_ref = length(donors_ref),
    donor_collinear_warning = donor_collinear,
    inference_scope = inference_scope,
    sign_flipped = sign_flipped,
    aligned_sign_cor = aligned_cor,
    params_used = params_used
  )
}
