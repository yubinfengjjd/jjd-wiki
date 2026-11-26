# spagene_spatial_lr.R — Native SpaGene ligand-receptor spatial colocalization & activity
# Source paper: pmc13788201 (npj Precision Oncology 2026;10:452, Fig. 4K)

run_spagene_spatial_lr <- function(counts_mat, coords_df, lr_pairs,
                                   x_col = "x", y_col = "y",
                                   spot_col = "spot_id") {
  stopifnot(is.matrix(counts_mat) || inherits(counts_mat, "Matrix"))
  stopifnot(is.data.frame(coords_df), all(c(x_col, y_col) %in% colnames(coords_df)))
  stopifnot(is.data.frame(lr_pairs), all(c("ligand", "receptor") %in% colnames(lr_pairs)))

  if (spot_col %in% colnames(coords_df)) {
    common <- intersect(colnames(counts_mat), as.character(coords_df[[spot_col]]))
    stopifnot(length(common) >= 10L)
    counts_mat <- counts_mat[, common, drop = FALSE]
    coords_df <- coords_df[match(common, as.character(coords_df[[spot_col]])), , drop = FALSE]
  } else {
    stopifnot(ncol(counts_mat) == nrow(coords_df))
  }

  expr <- Matrix::Matrix(as.matrix(counts_mat), sparse = TRUE)
  loc <- as.matrix(coords_df[, c(x_col, y_col), drop = FALSE])
  rownames(loc) <- colnames(expr)

  lp <- lr_pairs[, c("ligand", "receptor"), drop = FALSE]
  lp$ligand <- as.character(lp$ligand)
  lp$receptor <- as.character(lp$receptor)
  present <- (lp$ligand %in% rownames(expr)) & (lp$receptor %in% rownames(expr))
  lp <- lp[present, , drop = FALSE]
  stopifnot(nrow(lp) >= 1L)
  rownames(lp) <- paste(lp$ligand, lp$receptor, sep = "_")

  lr_stats <- SpaGene::SpaGene_LR(expr = expr, location = loc, LRpair = lp)
  lr_tbl <- data.frame(
    pair = rownames(lr_stats),
    lr_stats,
    row.names = NULL,
    stringsAsFactors = FALSE
  )

  act_mat <- SpaGene::LRactivity(expr = expr, location = loc, LRpair = lp)
  if (nrow(act_mat) == nrow(lp)) {
    rownames(act_mat) <- rownames(lp)
  }
  act_df <- data.frame(
    spot_id = colnames(expr),
    x = loc[, 1],
    y = loc[, 2],
    t(as.matrix(act_mat)),
    check.names = FALSE,
    row.names = NULL,
    stringsAsFactors = FALSE
  )

  list(lr_stats = lr_tbl, spot_activity = act_df, n_spots = ncol(expr), n_pairs = nrow(lp))
}
