# Native destiny::DiffusionMap + Diffusion Pseudotime (DPT) trajectory manifold wrapper.
# Backfills Cai et al., npj Precis Oncol 2026 & Li et al., JTM 2026.

run_destiny_diffusionmap <- function(counts_mat, n_pcs = 12L, n_eigs = 4L, seed = 42L) {
  if (!requireNamespace("destiny", quietly = TRUE)) stop("Missing required R package: destiny")
  options(Matrix.warnDeprecatedCoerce = 0L)
  set.seed(as.integer(seed))
  counts_mat <- as.matrix(counts_mat)
  lib <- pmax(colSums(counts_mat), 1)
  lognorm <- log1p(t(t(counts_mat) / lib * 10000))
  v <- apply(lognorm, 1, stats::var)
  keep <- which(v > 1e-8)
  pca <- stats::prcomp(t(lognorm[keep, , drop = FALSE]), center = TRUE, scale. = TRUE)
  emb <- pca$x[, seq_len(min(as.integer(n_pcs), ncol(pca$x))), drop = FALSE]
  dm <- suppressWarnings(destiny::DiffusionMap(emb, n_eigs = as.integer(n_eigs), verbose = FALSE))
  ev <- destiny::eigenvectors(dm)[, seq_len(min(3L, as.integer(n_eigs))), drop = FALSE]
  dpt <- suppressWarnings(destiny::DPT(dm))
  dpt_v <- as.numeric(dpt$dpt)
  if (all(is.na(dpt_v))) dpt_v <- rank(ev[, 1]) / nrow(ev)
  data.frame(cell_id = rownames(emb), DC1 = ev[, 1], DC2 = ev[, 2], DPT = dpt_v, stringsAsFactors = FALSE)
}
