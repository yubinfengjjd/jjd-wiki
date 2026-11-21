# Native Harmony PCA-space batch integration wrapper (harmony::RunHarmony + stats::prcomp).
# Backfills Cai et al., npj Precis Oncol 2026 & Li et al., JTM 2026 without heavy Seurat overhead.

run_harmony_integration <- function(counts_mat, col_data, batch_col = "sample", n_pcs = 15L, max_iter = 15L, seed = 42L) {
  if (!requireNamespace("harmony", quietly = TRUE)) stop("Missing required R package: harmony")
  set.seed(as.integer(seed))
  counts_mat <- as.matrix(counts_mat)
  lib <- pmax(colSums(counts_mat), 1)
  lognorm <- log1p(t(t(counts_mat) / lib * 10000))
  v <- apply(lognorm, 1, stats::var)
  keep <- which(v > 1e-8)
  pca <- stats::prcomp(t(lognorm[keep, , drop = FALSE]), center = TRUE, scale. = TRUE)
  k <- min(as.integer(n_pcs), ncol(pca$x))
  emb <- pca$x[, seq_len(k), drop = FALSE]
  harm <- harmony::RunHarmony(data_mat = emb, meta_data = col_data, vars_use = batch_col, max_iter = as.integer(max_iter), verbose = FALSE)
  out <- data.frame(cell_id = rownames(harm), batch = as.character(col_data[[batch_col]]), harm, check.names = FALSE, stringsAsFactors = FALSE)
  list(harmony_embeddings = out, raw_pca = emb)
}
