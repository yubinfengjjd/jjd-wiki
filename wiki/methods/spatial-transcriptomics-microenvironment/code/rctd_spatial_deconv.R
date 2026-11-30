# Native spacexr::RCTD spatial transcriptomics cell-type deconvolution wrapper.
# Calibrated upgrade (Cai et al., npj Precis Oncol 2026 & Li et al., JTM 2026):
#   - Sparse dgCMatrix passthrough (eliminates dense as.matrix() OOM on large cohorts)
#   - Configurable gene_cutoff / gene_cutoff_reg / fc_cutoff / fc_cutoff_reg / max_cores
#     (paired invariant: gene_cutoff <= gene_cutoff_reg, fc_cutoff <= fc_cutoff_reg)

run_rctd_spatial_deconv <- function(st_counts, st_coords, ref_counts, ref_celltypes,
                                    doublet_mode = "full", umi_min = 10L, umi_min_sigma = umi_min,
                                    fc_cutoff = 0.2, fc_cutoff_reg = 0.25,
                                    gene_cutoff = 1.25e-4, gene_cutoff_reg = 2e-4,
                                    cell_min_instance = 15L, max_cores = 1L) {
  if (!requireNamespace("spacexr", quietly = TRUE)) stop("Missing required R package: spacexr")
  if (!requireNamespace("Matrix", quietly = TRUE)) stop("Missing required R package: Matrix")
  stopifnot(gene_cutoff <= gene_cutoff_reg, fc_cutoff <= fc_cutoff_reg)
  options(Matrix.warnDeprecatedCoerce = 0L)
  st_m  <- if (inherits(st_counts,  "dgCMatrix")) st_counts  else Matrix::Matrix(as.matrix(st_counts),  sparse = TRUE)
  ref_m <- if (inherits(ref_counts, "dgCMatrix")) ref_counts else Matrix::Matrix(as.matrix(ref_counts), sparse = TRUE)
  ct_fac <- factor(as.character(ref_celltypes))
  names(ct_fac) <- colnames(ref_m)
  ref_obj <- spacexr::Reference(ref_m, ct_fac, Matrix::colSums(ref_m), min_UMI = as.integer(umi_min))
  coords_df <- data.frame(x = as.numeric(st_coords$x), y = as.numeric(st_coords$y), row.names = colnames(st_m))
  puck <- spacexr::SpatialRNA(coords_df, st_m, Matrix::colSums(st_m))
  my_rctd <- suppressMessages(spacexr::create.RCTD(
    puck, ref_obj, max_cores = as.integer(max_cores),
    UMI_min = as.integer(umi_min), UMI_min_sigma = as.integer(umi_min_sigma),
    CELL_MIN_INSTANCE = as.integer(cell_min_instance),
    gene_cutoff = gene_cutoff, gene_cutoff_reg = gene_cutoff_reg,
    fc_cutoff = fc_cutoff, fc_cutoff_reg = fc_cutoff_reg
  ))
  my_rctd <- suppressMessages(spacexr::run.RCTD(my_rctd, doublet_mode = doublet_mode))
  w <- as.matrix(spacexr::normalize_weights(my_rctd@results$weights))
  data.frame(barcode = rownames(w), w, check.names = FALSE, stringsAsFactors = FALSE)
}
