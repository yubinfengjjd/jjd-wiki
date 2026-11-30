# Single-threaded batchelor::fastMNN mutual nearest neighbors batch integration.
# Adapted from Cai et al., npj Precision Oncology 2026 (2026-cai-brca-stromal, Fig 4A EC lineage).

run_fastmnn_batchelor <- function(lognorm_mat, batch_vec, n_dims = 20L, k = 20L, seed = 42L) {
  if (!requireNamespace("batchelor", quietly = TRUE)) stop("Missing required R package: batchelor")
  if (!requireNamespace("BiocParallel", quietly = TRUE)) stop("Missing required R package: BiocParallel")
  set.seed(as.integer(seed))
  mat <- if (inherits(lognorm_mat, "Matrix")) lognorm_mat else as.matrix(lognorm_mat)
  mnn_out <- suppressMessages(batchelor::fastMNN(
    mat,
    batch = factor(as.character(batch_vec)),
    d = as.integer(n_dims),
    k = as.integer(k),
    BPPARAM = BiocParallel::SerialParam()
  ))
  emb <- SingleCellExperiment::reducedDim(mnn_out, "corrected")
  colnames(emb) <- paste0("MNN_", seq_len(ncol(emb)))
  list(
    sce = mnn_out,
    corrected_embedding = data.frame(cell_id = rownames(emb), emb, check.names = FALSE, stringsAsFactors = FALSE)
  )
}
