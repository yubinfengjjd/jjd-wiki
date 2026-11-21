# Native scDblFinder single-cell doublet detection wrapper (Bioconductor scDblFinder).
# Adapted from Li et al., JTM 2026 (PMC13508459, Step 01).

run_scdblfinder_doublet <- function(counts_mat, col_data, sample_col = "sample", seed = 42L) {
  if (!requireNamespace("scDblFinder", quietly = TRUE)) stop("Missing required R package: scDblFinder")
  if (!requireNamespace("SingleCellExperiment", quietly = TRUE)) stop("Missing required R package: SingleCellExperiment")
  set.seed(as.integer(seed))
  counts_mat <- as.matrix(counts_mat)
  storage.mode(counts_mat) <- "integer"
  sce <- SingleCellExperiment::SingleCellExperiment(assays = list(counts = counts_mat), colData = col_data)
  grp_counts <- table(as.character(col_data[[sample_col]]))
  use_samples <- if (length(grp_counts) > 1L && min(grp_counts) >= 50L) sample_col else NULL
  n_dims <- as.integer(min(10L, max(3L, floor(min(dim(counts_mat)) / 4L))))
  k_use <- as.integer(min(15L, max(5L, floor(ncol(counts_mat) / 8L))))
  sce <- suppressMessages(suppressWarnings(scDblFinder::scDblFinder(
    sce, samples = use_samples, dims = n_dims, k = k_use, verbose = FALSE
  )))
  data.frame(
    cell_id = colnames(sce),
    sample = as.character(col_data[[sample_col]]),
    scDblFinder_score = as.numeric(sce$scDblFinder.score),
    scDblFinder_class = as.character(sce$scDblFinder.class),
    stringsAsFactors = FALSE
  )
}
