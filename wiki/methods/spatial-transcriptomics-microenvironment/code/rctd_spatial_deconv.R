# Native spacexr::RCTD spatial transcriptomics cell-type deconvolution wrapper.
# Backfills Cai et al., npj Precis Oncol 2026 & Li et al., JTM 2026 (Fig 3).

run_rctd_spatial_deconv <- function(st_counts, st_coords, ref_counts, ref_celltypes, doublet_mode = "full", umi_min = 10L) {
  if (!requireNamespace("spacexr", quietly = TRUE)) stop("Missing required R package: spacexr")
  if (!requireNamespace("Matrix", quietly = TRUE)) stop("Missing required R package: Matrix")
  options(Matrix.warnDeprecatedCoerce = 0L)
  st_m <- Matrix::Matrix(as.matrix(st_counts), sparse = TRUE)
  ref_m <- Matrix::Matrix(as.matrix(ref_counts), sparse = TRUE)
  ct_fac <- factor(as.character(ref_celltypes))
  names(ct_fac) <- colnames(ref_m)
  ref_obj <- spacexr::Reference(ref_m, ct_fac, Matrix::colSums(ref_m), min_UMI = as.integer(umi_min))
  coords_df <- data.frame(x = as.numeric(st_coords$x), y = as.numeric(st_coords$y), row.names = colnames(st_m))
  puck <- spacexr::SpatialRNA(coords_df, st_m, Matrix::colSums(st_m))
  my_rctd <- suppressMessages(spacexr::create.RCTD(puck, ref_obj, max_cores = 1L, UMI_min = as.integer(umi_min), UMI_min_sigma = as.integer(umi_min), CELL_MIN_INSTANCE = 15L, fc_cutoff = 0.2, fc_cutoff_reg = 0.25))
  my_rctd <- suppressMessages(spacexr::run.RCTD(my_rctd, doublet_mode = doublet_mode))
  w <- as.matrix(spacexr::normalize_weights(my_rctd@results$weights))
  data.frame(barcode = rownames(w), w, check.names = FALSE, stringsAsFactors = FALSE)
}
