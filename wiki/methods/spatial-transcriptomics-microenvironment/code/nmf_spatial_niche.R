# Native RcppML::nmf spatial niche decomposition on spot x cell-type proportion matrices.
# Adapted from Li et al., JTM 2026 (PMC13508459, Fig 3I/J).

run_nmf_spatial_niche <- function(prop_mat, k = 6L, seed = 42L) {
  if (!requireNamespace("RcppML", quietly = TRUE)) stop("Missing required R package: RcppML")
  prop_mat <- as.matrix(prop_mat)
  storage.mode(prop_mat) <- "double"
  prop_mat[prop_mat < 0] <- 0
  fit <- RcppML::nmf(t(prop_mat), k = as.integer(k), seed = as.integer(seed), verbose = FALSE)
  W <- fit$w
  rownames(W) <- colnames(prop_mat)
  colnames(W) <- paste0("Factor_", seq_len(ncol(W)))
  W_norm <- apply(W, 2, function(col) col / (max(col) + 1e-8))
  H <- t(fit$h)
  rownames(H) <- rownames(prop_mat)
  colnames(H) <- paste0("Factor_", seq_len(ncol(H)))
  list(celltype_factors = data.frame(cell_type = rownames(W_norm), W_norm, check.names = FALSE, stringsAsFactors = FALSE),
       spot_factors = data.frame(barcode = rownames(H), H, check.names = FALSE, stringsAsFactors = FALSE))
}
