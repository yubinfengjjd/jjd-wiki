# Native CytoTRACE2 single-cell developmental potency (0-1) prediction wrapper.
# Adapted from Li et al., JTM 2026 (PMC13508459, Fig 2C & 4E).

run_cytotrace2_potency <- function(counts_mat, species = "human", seed = 42L) {
  if (!requireNamespace("CytoTRACE2", quietly = TRUE)) stop("Missing required R package: CytoTRACE2")
  counts_mat <- as.matrix(counts_mat)
  res <- suppressWarnings(CytoTRACE2::cytotrace2(
    input = counts_mat,
    species = species,
    is_seurat = FALSE,
    ncores = 1L,
    seed = as.integer(seed),
    parallelize_models = FALSE,
    parallelize_smoothing = FALSE
  ))
  data.frame(
    cell_id = rownames(res),
    CytoTRACE2_Score = as.numeric(res$CytoTRACE2_Score),
    CytoTRACE2_Potency = as.character(res$CytoTRACE2_Potency),
    CytoTRACE2_Relative = as.numeric(res$CytoTRACE2_Relative),
    stringsAsFactors = FALSE
  )
}
