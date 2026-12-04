# PROGENy pathway activity scoring and subcluster Z-score aggregation.
# Adapted from Cai et al., npj Precision Oncology 2026 (02_progeny_roe_cox.R).
# Three-layer governance compliant: organism %in% c('Human','Mouse') validation, strict cell-key alignment
# (symmetric dual-entry check with explicit n_cells_matched/dropped), >=1 PROGENy model gene overlap guard,
# finite-value validation, zero_var_pathways audit, and complete params_used receipt.

run_progeny_pathway_activity <- function(
  expr_mat,
  meta_df,
  cell_col = "cell",
  group_col = "subcluster",
  organism = "Human",
  top = 100L,
  perm = 1L
) {
  if (!requireNamespace("progeny", quietly = TRUE)) stop("Missing required R package: progeny")
  if (!is.data.frame(meta_df) || nrow(meta_df) == 0L) stop("meta_df must be a non-empty data.frame")
  if (!is.character(organism) || length(organism) != 1L || !(organism %in% c("Human", "Mouse"))) {
    stop("organism must be exactly 'Human' or 'Mouse'")
  }
  if (!is.numeric(top) || length(top) != 1L || !is.finite(top) || top < 1 || top != floor(top)) {
    stop("top must be a positive integer")
  }
  if (!is.numeric(perm) || length(perm) != 1L || !is.finite(perm) || perm < 1 || perm != floor(perm)) {
    stop("perm must be a positive integer")
  }

  for (col in c(cell_col, group_col)) {
    if (!is.character(col) || length(col) != 1L || !(col %in% colnames(meta_df))) {
      stop("Missing column in meta_df: ", paste(col, collapse = ", "))
    }
  }

  # Validate expression matrix (dense or sparse via Matrix::drop0)
  if (inherits(expr_mat, "sparseMatrix")) {
    sp <- Matrix::drop0(methods::as(methods::as(methods::as(expr_mat, "dMatrix"), "generalMatrix"), "CsparseMatrix"))
    if (any(!is.finite(sp@x))) stop("expr_mat contains NA, NaN, or Inf values")
    expr_mat <- as.matrix(sp)
  } else {
    expr_mat <- as.matrix(expr_mat)
    if (!is.numeric(expr_mat)) stop("expr_mat must be numeric")
    storage.mode(expr_mat) <- "double"
    if (any(!is.finite(expr_mat))) stop("expr_mat contains NA, NaN, or Inf values")
  }

  expr_cells <- colnames(expr_mat)
  expr_genes <- rownames(expr_mat)
  if (is.null(expr_cells) || anyNA(expr_cells) || any(!nzchar(trimws(expr_cells))) || anyDuplicated(expr_cells) > 0L) {
    stop("expr_mat must have unique non-empty cell column names")
  }
  if (is.null(expr_genes) || anyNA(expr_genes) || any(!nzchar(trimws(expr_genes))) || anyDuplicated(expr_genes) > 0L) {
    stop("expr_mat must have unique non-empty gene row names")
  }

  # Strict cell_col validation + symmetric explicit rownames check
  meta_df <- as.data.frame(meta_df, stringsAsFactors = FALSE)
  meta_ids <- as.character(meta_df[[cell_col]])
  if (anyNA(meta_ids) || any(!nzchar(trimws(meta_ids))) || anyDuplicated(meta_ids) > 0L) {
    stop(sprintf("meta_df[['%s']] contains missing or duplicate cell IDs", cell_col))
  }
  if (is.character(attr(meta_df, "row.names"))) {
    rn_ids <- rownames(meta_df)
    if (anyNA(rn_ids) || any(!nzchar(trimws(rn_ids))) || anyDuplicated(rn_ids) > 0L) {
      stop("meta_df contains missing or duplicate explicit rownames")
    }
    if (!identical(rn_ids, meta_ids)) {
      stop(sprintf("meta_df explicit rownames disagree with cell_col '%s'; refusing ambiguous alignment", cell_col))
    }
  }

  common_cells <- intersect(expr_cells, meta_ids)
  n_cells_dropped_expr <- length(expr_cells) - length(common_cells)
  n_cells_dropped_meta <- length(meta_ids) - length(common_cells)
  if (length(common_cells) < 5L) {
    stop(sprintf("Too few matched cells between expr_mat and meta_df (%d < 5)", length(common_cells)))
  }
  expr_sub <- expr_mat[, common_cells, drop = FALSE]
  meta_sub <- meta_df[match(common_cells, meta_ids), , drop = FALSE]
  groups <- as.character(meta_sub[[group_col]])
  if (anyNA(groups) || any(!nzchar(trimws(groups)))) {
    stop(sprintf("group_col '%s' contains NA or empty values", group_col))
  }

  # Verify >= 1 overlapping gene with PROGENy model before running
  model_mat <- progeny::getModel(organism = organism, top = as.integer(top))
  n_progeny_overlap <- length(intersect(rownames(expr_sub), rownames(model_mat)))
  if (n_progeny_overlap < 1L) {
    stop(sprintf("Zero overlapping genes between expr_mat and PROGENy %s (top=%d) model", organism, as.integer(top)))
  }

  raw_scores <- progeny::progeny(
    expr = expr_sub,
    scale = FALSE,
    organism = organism,
    top = as.integer(top),
    perm = as.integer(perm)
  )
  raw_scores <- as.matrix(raw_scores)

  zero_var_pathways <- character(0)
  z_scores <- matrix(NA_real_, nrow = nrow(raw_scores), ncol = ncol(raw_scores), dimnames = dimnames(raw_scores))
  for (j in seq_len(ncol(raw_scores))) {
    v <- raw_scores[, j]
    s <- stats::sd(v, na.rm = TRUE)
    if (is.na(s) || s < 1e-12) {
      zero_var_pathways <- c(zero_var_pathways, colnames(raw_scores)[j])
      z_scores[, j] <- 0
    } else {
      z_scores[, j] <- (v - mean(v, na.rm = TRUE)) / s
    }
  }

  uniq_groups <- sort(unique(groups))
  pathways <- colnames(z_scores)
  subcluster_mat <- matrix(NA_real_, nrow = length(uniq_groups), ncol = length(pathways),
                           dimnames = list(uniq_groups, pathways))
  for (g in uniq_groups) {
    idx <- which(groups == g)
    subcluster_mat[g, ] <- colMeans(z_scores[idx, , drop = FALSE], na.rm = TRUE)
  }

  cell_scores_df <- data.frame(
    cell = rownames(z_scores),
    group = groups,
    round(as.data.frame(z_scores, check.names = FALSE), 5),
    check.names = FALSE,
    stringsAsFactors = FALSE
  )
  colnames(cell_scores_df)[2] <- group_col

  subcluster_df <- data.frame(
    group = rownames(subcluster_mat),
    round(as.data.frame(subcluster_mat, check.names = FALSE), 5),
    check.names = FALSE,
    stringsAsFactors = FALSE
  )
  colnames(subcluster_df)[1] <- group_col

  params_used <- list(
    cell_col = cell_col,
    group_col = group_col,
    organism = organism,
    top = as.integer(top),
    perm = as.integer(perm),
    n_genes_input = nrow(expr_sub),
    n_progeny_genes_overlap = as.integer(n_progeny_overlap),
    n_cells_expr = length(expr_cells),
    n_cells_meta = length(meta_ids),
    n_cells_matched = length(common_cells),
    n_cells_dropped_expr = as.integer(n_cells_dropped_expr),
    n_cells_dropped_meta = as.integer(n_cells_dropped_meta),
    n_groups = length(uniq_groups),
    n_pathways = ncol(z_scores),
    zero_var_pathways = zero_var_pathways,
    progeny_version = as.character(utils::packageVersion("progeny")),
    estimator = sprintf("progeny::progeny (%s, top=%d, perm=%d) + per-pathway Z-score", organism, as.integer(top), as.integer(perm))
  )

  list(
    cell_scores = cell_scores_df,
    subcluster_zscore = subcluster_df,
    n_pathways = ncol(z_scores),
    params_used = params_used
  )
}
