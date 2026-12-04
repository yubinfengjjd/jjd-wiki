# spagene_spatial_lr.R — Native SpaGene ligand-receptor spatial colocalization & activity
# Source paper: pmc13788201 (npj Precision Oncology 2026;10:452, Fig. 4K)
# Tier-2 upgrade: exposed knn / perm / seed, preserved sparse dgCMatrix without dense
# coercion, forbade silent positional fallback when spot_col is non-NULL, strict finite
# non-negative count & coordinate guards, C-radix ordering, and params_used receipt.

run_spagene_spatial_lr <- function(counts_mat, coords_df, lr_pairs,
                                   x_col = "x", y_col = "y",
                                   spot_col = "spot_id",
                                   knn = 8L, perm = 500L, seed = 42L) {
  if (!requireNamespace("SpaGene", quietly = TRUE)) stop("Missing required R package: SpaGene")
  if (!requireNamespace("Matrix", quietly = TRUE)) stop("Missing required R package: Matrix")

  if (!(is.matrix(counts_mat) || inherits(counts_mat, "Matrix"))) {
    stop("counts_mat must be a matrix or Matrix object")
  }
  if (!is.data.frame(coords_df)) {
    stop("coords_df must be a data.frame")
  }
  if (!is.character(x_col) || length(x_col) != 1L || !is.character(y_col) || length(y_col) != 1L ||
      !all(c(x_col, y_col) %in% colnames(coords_df))) {
    stop("coords_df must contain valid x_col and y_col columns")
  }
  if (!is.data.frame(lr_pairs) || !all(c("ligand", "receptor") %in% colnames(lr_pairs)) || nrow(lr_pairs) < 1L) {
    stop("lr_pairs must be a non-empty data.frame with 'ligand' and 'receptor' columns")
  }
  if (!is.numeric(knn) || length(knn) != 1L || !is.finite(knn) || knn < 1 || abs(knn - round(knn)) > 1e-8) {
    stop("knn must be a finite integer >= 1")
  }
  if (!is.numeric(perm) || length(perm) != 1L || !is.finite(perm) || perm < 10 || abs(perm - round(perm)) > 1e-8) {
    stop("perm must be a finite integer >= 10")
  }
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed)) {
    stop("seed must be a finite integer")
  }

  rn <- rownames(counts_mat)
  cn <- colnames(counts_mat)
  if (is.null(rn) || any(is.na(rn)) || any(!nzchar(rn)) || anyDuplicated(rn) > 0L) {
    stop("counts_mat must have unique non-empty rownames (genes)")
  }
  if (is.null(cn) || any(is.na(cn)) || any(!nzchar(cn)) || anyDuplicated(cn) > 0L) {
    stop("counts_mat must have unique non-empty colnames (spots)")
  }

  # Preserve sparse dgCMatrix without dense as.matrix() coercion
  input_was_sparse <- inherits(counts_mat, "dgCMatrix")
  if (input_was_sparse) {
    expr_all <- counts_mat
  } else if (inherits(counts_mat, "Matrix")) {
    expr_all <- methods::as(counts_mat, "dgCMatrix")
  } else {
    if (!is.numeric(counts_mat)) stop("counts_mat must be numeric")
    expr_all <- Matrix::Matrix(counts_mat, sparse = TRUE)
    if (!inherits(expr_all, "dgCMatrix")) expr_all <- methods::as(expr_all, "dgCMatrix")
  }
  vals <- expr_all@x
  if (length(vals) > 0L && (any(!is.finite(vals)) || any(vals < 0))) {
    stop("counts_mat must contain finite non-negative expression values")
  }

  coord_rn <- rownames(coords_df)
  has_explicit_rn <- !is.null(coord_rn) &&
    !identical(coord_rn, as.character(seq_len(nrow(coords_df)))) &&
    (any(coord_rn %in% cn) || !all(grepl("^[0-9]+$", coord_rn)))

  if (!is.null(spot_col)) {
    if (!is.character(spot_col) || length(spot_col) != 1L || !nzchar(spot_col)) {
      stop("spot_col must be NULL or a non-empty character scalar")
    }
    if (!(spot_col %in% colnames(coords_df))) {
      stop(sprintf("Declared spot_col '%s' not found in coords_df (silent positional fallback is forbidden)", spot_col))
    }
    coord_ids <- as.character(coords_df[[spot_col]])
    if (any(is.na(coord_ids)) || any(!nzchar(coord_ids)) || anyDuplicated(coord_ids) > 0L) {
      stop(sprintf("coords_df[['%s']] must have unique non-empty spot IDs", spot_col))
    }
    if (has_explicit_rn && !identical(coord_rn, coord_ids)) {
      stop(sprintf("Conflicting spot IDs between rownames(coords_df) and coords_df[['%s']]", spot_col))
    }
    common <- intersect(cn, coord_ids)
    if (length(common) < 10L) {
      stop(sprintf("Fewer than 10 overlapping spots between counts_mat and coords_df[['%s']] (%d)", spot_col, length(common)))
    }
    common <- sort(common, method = "radix")
    expr <- expr_all[, common, drop = FALSE]
    coords_aligned <- coords_df[match(common, coord_ids), c(x_col, y_col), drop = FALSE]
    spot_alignment <- paste0("column:", spot_col)
  } else if (has_explicit_rn) {
    if (any(is.na(coord_rn)) || any(!nzchar(coord_rn)) || anyDuplicated(coord_rn) > 0L) {
      stop("rownames(coords_df) must have unique non-empty spot IDs")
    }
    common <- intersect(cn, coord_rn)
    if (length(common) < 10L) {
      stop(sprintf("Fewer than 10 overlapping spots between counts_mat and rownames(coords_df) (%d)", length(common)))
    }
    common <- sort(common, method = "radix")
    expr <- expr_all[, common, drop = FALSE]
    coords_aligned <- coords_df[match(common, coord_rn), c(x_col, y_col), drop = FALSE]
    spot_alignment <- "rownames"
  } else {
    if (ncol(expr_all) != nrow(coords_df)) {
      stop("When spot_col is NULL and coords_df has no rownames, ncol(counts_mat) must equal nrow(coords_df)")
    }
    if (ncol(expr_all) < 10L) {
      stop("At least 10 spots are required")
    }
    expr <- expr_all
    coords_aligned <- coords_df[, c(x_col, y_col), drop = FALSE]
    spot_alignment <- "positional_explicit_null_spot_col"
  }

  xv <- suppressWarnings(as.numeric(coords_aligned[[x_col]]))
  yv <- suppressWarnings(as.numeric(coords_aligned[[y_col]]))
  if (any(!is.finite(xv)) || any(!is.finite(yv))) {
    stop("Coordinate columns must contain finite numeric values")
  }
  loc <- cbind(xv, yv)
  colnames(loc) <- c(x_col, y_col)
  rownames(loc) <- colnames(expr)

  lp <- data.frame(
    ligand = as.character(lr_pairs$ligand),
    receptor = as.character(lr_pairs$receptor),
    stringsAsFactors = FALSE
  )
  if (any(is.na(lp$ligand)) || any(is.na(lp$receptor)) || any(!nzchar(lp$ligand)) || any(!nzchar(lp$receptor))) {
    stop("lr_pairs ligand and receptor entries must be non-empty strings")
  }
  pair_keys <- paste(lp$ligand, lp$receptor, sep = "_")
  lp <- lp[!duplicated(pair_keys), , drop = FALSE]
  n_pairs_input <- nrow(lp)
  present <- (lp$ligand %in% rownames(expr)) & (lp$receptor %in% rownames(expr))
  dropped_pairs <- paste(lp$ligand[!present], lp$receptor[!present], sep = "_")
  lp <- lp[present, , drop = FALSE]
  if (nrow(lp) < 1L) {
    stop("No ligand-receptor pairs have both genes present in rownames(counts_mat)")
  }
  rownames(lp) <- paste(lp$ligand, lp$receptor, sep = "_")

  knn_eff <- min(as.integer(round(knn)), ncol(expr) - 1L)
  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(as.integer(seed))

  lr_stats <- SpaGene::SpaGene_LR(
    expr = expr,
    location = loc,
    knn = knn_eff,
    perm = as.integer(round(perm)),
    LRpair = lp
  )
  lr_tbl <- data.frame(
    pair = rownames(lr_stats),
    lr_stats,
    row.names = NULL,
    stringsAsFactors = FALSE
  )
  lr_tbl <- lr_tbl[order(lr_tbl$pair, method = "radix"), , drop = FALSE]
  rownames(lr_tbl) <- NULL

  act_mat <- SpaGene::LRactivity(expr = expr, location = loc, knn = knn_eff, LRpair = lp)
  if (nrow(act_mat) == nrow(lp)) {
    rownames(act_mat) <- rownames(lp)
  }
  act_dense <- t(as.matrix(act_mat))
  act_dense <- act_dense[, order(colnames(act_dense), method = "radix"), drop = FALSE]
  act_df <- data.frame(
    spot_id = colnames(expr),
    x = loc[, 1L],
    y = loc[, 2L],
    act_dense,
    check.names = FALSE,
    row.names = NULL,
    stringsAsFactors = FALSE
  )
  act_df <- act_df[order(act_df$spot_id, method = "radix"), , drop = FALSE]
  rownames(act_df) <- NULL

  params_used <- list(
    x_col = x_col,
    y_col = y_col,
    spot_col = spot_col,
    spot_alignment = spot_alignment,
    knn = as.integer(round(knn)),
    knn_effective = as.integer(knn_eff),
    perm = as.integer(round(perm)),
    seed = as.integer(seed),
    input_was_sparse = isTRUE(input_was_sparse),
    sparse_preserved = isTRUE(inherits(expr, "dgCMatrix")),
    n_spots = as.integer(ncol(expr)),
    n_genes = as.integer(nrow(expr)),
    n_pairs_input = as.integer(n_pairs_input),
    n_pairs_retained = as.integer(nrow(lp)),
    dropped_pairs = as.character(dropped_pairs),
    spagene_version = as.character(utils::packageVersion("SpaGene")),
    matrix_version = as.character(utils::packageVersion("Matrix")),
    estimator = "SpaGene::SpaGene_LR + SpaGene::LRactivity"
  )

  list(
    lr_stats = lr_tbl,
    spot_activity = act_df,
    n_spots = ncol(expr),
    n_pairs = nrow(lp),
    params_used = params_used
  )
}
