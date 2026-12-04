# Native spacexr::RCTD spatial transcriptomics cell-type deconvolution wrapper.
# Calibrated upgrade (Cai et al., npj Precis Oncol 2026 & Li et al., JTM 2026):
#   - Production defaults decoupled from tiny fixture thresholds (umi_min = 100L,
#     fc_cutoff = 0.5, fc_cutoff_reg = 0.75, cell_min_instance = 25L)
#   - Sparse dgCMatrix passthrough (eliminates dense as.matrix() OOM on large cohorts)
#   - Strict exact non-negative integer count validation & explicit spot/cell alignment
#   - Deterministic seeding and structured params_used audit receipt (attr "params_used")

.validate_rctd_counts <- function(mat, label) {
  if (!(is.matrix(mat) || inherits(mat, "Matrix"))) {
    stop(sprintf("%s must be a matrix or Matrix object", label))
  }
  if (nrow(mat) < 1L || ncol(mat) < 1L) {
    stop(sprintf("%s must be non-empty", label))
  }
  rn <- rownames(mat)
  cn <- colnames(mat)
  if (is.null(rn) || any(is.na(rn)) || any(!nzchar(rn)) || anyDuplicated(rn) > 0L) {
    stop(sprintf("%s must have unique non-empty rownames (genes)", label))
  }
  if (is.null(cn) || any(is.na(cn)) || any(!nzchar(cn)) || anyDuplicated(cn) > 0L) {
    stop(sprintf("%s must have unique non-empty colnames (spots/cells)", label))
  }
  was_sparse <- inherits(mat, "dgCMatrix")
  if (was_sparse) {
    m <- mat
  } else if (inherits(mat, "Matrix")) {
    m <- methods::as(mat, "dgCMatrix")
  } else {
    if (!is.numeric(mat)) {
      stop(sprintf("%s must contain numeric counts", label))
    }
    m <- Matrix::Matrix(mat, sparse = TRUE)
    if (!inherits(m, "dgCMatrix")) {
      m <- methods::as(m, "dgCMatrix")
    }
  }
  vals <- m@x
  if (length(vals) > 0L) {
    if (any(!is.finite(vals)) || any(vals < 0)) {
      stop(sprintf("%s must contain finite non-negative integer counts", label))
    }
    if (any(abs(vals - round(vals)) > 1e-8)) {
      stop(sprintf("%s must contain exact non-negative integer raw counts (found non-integer values)", label))
    }
  }
  list(mat = m, was_sparse = was_sparse)
}

.align_rctd_coords <- function(st_coords, spot_ids, coord_cols, spot_id_col) {
  if (!is.data.frame(st_coords)) {
    stop("st_coords must be a data.frame")
  }
  if (!is.character(coord_cols) || length(coord_cols) != 2L || any(is.na(coord_cols)) || any(!nzchar(coord_cols))) {
    stop("coord_cols must be a length-2 character vector")
  }
  if (!all(coord_cols %in% colnames(st_coords))) {
    stop(sprintf("st_coords missing coord_cols: %s", paste(setdiff(coord_cols, colnames(st_coords)), collapse = ", ")))
  }
  rn <- rownames(st_coords)
  has_explicit_rn <- !is.null(rn) &&
    !identical(rn, as.character(seq_len(nrow(st_coords)))) &&
    (any(rn %in% spot_ids) || !all(grepl("^[0-9]+$", rn)))

  key_col <- NULL
  if (!is.null(spot_id_col)) {
    if (!is.character(spot_id_col) || length(spot_id_col) != 1L || !nzchar(spot_id_col)) {
      stop("spot_id_col must be NULL or a non-empty character scalar")
    }
    if (!(spot_id_col %in% colnames(st_coords))) {
      stop(sprintf("Declared spot_id_col '%s' not found in st_coords", spot_id_col))
    }
    key_col <- spot_id_col
  } else if ("barcode" %in% colnames(st_coords)) {
    key_col <- "barcode"
  } else if ("spot_id" %in% colnames(st_coords)) {
    key_col <- "spot_id"
  }

  alignment <- NULL
  if (!is.null(key_col)) {
    ids <- as.character(st_coords[[key_col]])
    if (any(is.na(ids)) || any(!nzchar(ids)) || anyDuplicated(ids) > 0L) {
      stop(sprintf("st_coords[['%s']] must have unique non-empty spot IDs", key_col))
    }
    if (has_explicit_rn && !identical(rn, ids)) {
      stop(sprintf("Conflicting spot IDs between rownames(st_coords) and st_coords[['%s']]", key_col))
    }
    idx <- match(spot_ids, ids)
    if (any(is.na(idx))) {
      stop("st_coords is missing spot IDs present in colnames(st_counts)")
    }
    aligned <- st_coords[idx, coord_cols, drop = FALSE]
    alignment <- paste0("column:", key_col)
  } else if (has_explicit_rn) {
    if (any(is.na(rn)) || any(!nzchar(rn)) || anyDuplicated(rn) > 0L) {
      stop("rownames(st_coords) must be unique non-empty spot IDs")
    }
    idx <- match(spot_ids, rn)
    if (any(is.na(idx))) {
      stop("rownames(st_coords) is missing spot IDs present in colnames(st_counts)")
    }
    aligned <- st_coords[idx, coord_cols, drop = FALSE]
    alignment <- "rownames"
  } else {
    if (nrow(st_coords) != length(spot_ids)) {
      stop("st_coords without spot IDs must have nrow(st_coords) == ncol(st_counts)")
    }
    aligned <- st_coords[, coord_cols, drop = FALSE]
    alignment <- "positional"
  }

  x <- suppressWarnings(as.numeric(aligned[[coord_cols[1L]]]))
  y <- suppressWarnings(as.numeric(aligned[[coord_cols[2L]]]))
  if (any(!is.finite(x)) || any(!is.finite(y))) {
    stop("st_coords coordinate columns must contain finite numeric values")
  }
  coords_df <- data.frame(x = x, y = y, row.names = spot_ids)
  list(coords_df = coords_df, alignment = alignment)
}

run_rctd_spatial_deconv <- function(st_counts, st_coords, ref_counts, ref_celltypes,
                                    doublet_mode = "full", umi_min = 100L, umi_min_sigma = umi_min,
                                    fc_cutoff = 0.5, fc_cutoff_reg = 0.75,
                                    gene_cutoff = 1.25e-4, gene_cutoff_reg = 2e-4,
                                    cell_min_instance = 25L, max_cores = 1L,
                                    coord_cols = c("x", "y"), spot_id_col = NULL, seed = 42L) {
  if (!requireNamespace("spacexr", quietly = TRUE)) stop("Missing required R package: spacexr")
  if (!requireNamespace("Matrix", quietly = TRUE)) stop("Missing required R package: Matrix")

  if (!is.character(doublet_mode) || length(doublet_mode) != 1L || !(doublet_mode %in% c("full", "doublet", "multi"))) {
    stop("doublet_mode must be one of 'full', 'doublet', 'multi'")
  }
  if (!is.numeric(umi_min) || length(umi_min) != 1L || !is.finite(umi_min) || umi_min < 0) {
    stop("umi_min must be a finite non-negative integer")
  }
  if (!is.numeric(umi_min_sigma) || length(umi_min_sigma) != 1L || !is.finite(umi_min_sigma) || umi_min_sigma < 0) {
    stop("umi_min_sigma must be a finite non-negative integer")
  }
  if (!is.numeric(cell_min_instance) || length(cell_min_instance) != 1L || !is.finite(cell_min_instance) || cell_min_instance < 1) {
    stop("cell_min_instance must be an integer >= 1")
  }
  if (!is.numeric(max_cores) || length(max_cores) != 1L || !is.finite(max_cores) || max_cores < 1) {
    stop("max_cores must be an integer >= 1")
  }
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed)) {
    stop("seed must be a finite integer")
  }
  if (!is.numeric(gene_cutoff) || !is.numeric(gene_cutoff_reg) ||
      length(gene_cutoff) != 1L || length(gene_cutoff_reg) != 1L ||
      !is.finite(gene_cutoff) || !is.finite(gene_cutoff_reg) ||
      gene_cutoff < 0 || gene_cutoff > gene_cutoff_reg) {
    stop("Paired invariant violated: require 0 <= gene_cutoff <= gene_cutoff_reg")
  }
  if (!is.numeric(fc_cutoff) || !is.numeric(fc_cutoff_reg) ||
      length(fc_cutoff) != 1L || length(fc_cutoff_reg) != 1L ||
      !is.finite(fc_cutoff) || !is.finite(fc_cutoff_reg) ||
      fc_cutoff < 0 || fc_cutoff > fc_cutoff_reg) {
    stop("Paired invariant violated: require 0 <= fc_cutoff <= fc_cutoff_reg")
  }

  old_opt <- getOption("Matrix.warnDeprecatedCoerce")
  options(Matrix.warnDeprecatedCoerce = 0L)
  on.exit(options(Matrix.warnDeprecatedCoerce = old_opt), add = TRUE)

  st_chk <- .validate_rctd_counts(st_counts, "st_counts")
  ref_chk <- .validate_rctd_counts(ref_counts, "ref_counts")
  st_m <- st_chk$mat
  ref_m <- ref_chk$mat

  coord_res <- .align_rctd_coords(st_coords, colnames(st_m), coord_cols, spot_id_col)
  coords_df <- coord_res$coords_df

  ct_raw <- as.character(ref_celltypes)
  ct_names <- names(ref_celltypes)
  if (!is.null(ct_names)) {
    if (any(is.na(ct_names)) || any(!nzchar(ct_names)) || anyDuplicated(ct_names) > 0L) {
      stop("Named ref_celltypes must have unique non-empty cell names")
    }
    idx <- match(colnames(ref_m), ct_names)
    if (any(is.na(idx))) {
      stop("Named ref_celltypes is missing cell IDs present in colnames(ref_counts)")
    }
    ct_aligned <- ct_raw[idx]
    ref_ct_alignment <- "named"
  } else {
    if (length(ct_raw) != ncol(ref_m)) {
      stop("Unnamed ref_celltypes length must equal ncol(ref_counts)")
    }
    ct_aligned <- ct_raw
    ref_ct_alignment <- "positional"
  }
  if (any(is.na(ct_aligned)) || any(!nzchar(ct_aligned))) {
    stop("ref_celltypes must not contain NA or empty strings")
  }
  ct_levels <- sort(unique(ct_aligned), method = "radix")
  if (length(ct_levels) < 2L) {
    stop("ref_celltypes must contain at least 2 distinct cell types")
  }
  ct_fac <- factor(ct_aligned, levels = ct_levels)
  names(ct_fac) <- colnames(ref_m)

  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(as.integer(seed))

  ref_obj <- spacexr::Reference(ref_m, ct_fac, Matrix::colSums(ref_m), min_UMI = as.integer(umi_min))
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
  ord_rows <- order(rownames(w), method = "radix")
  ord_cols <- order(colnames(w), method = "radix")
  w <- w[ord_rows, ord_cols, drop = FALSE]
  out <- data.frame(barcode = rownames(w), w, check.names = FALSE, row.names = NULL, stringsAsFactors = FALSE)

  attr(out, "params_used") <- list(
    doublet_mode = doublet_mode,
    umi_min = as.integer(umi_min),
    umi_min_sigma = as.integer(umi_min_sigma),
    fc_cutoff = as.numeric(fc_cutoff),
    fc_cutoff_reg = as.numeric(fc_cutoff_reg),
    gene_cutoff = as.numeric(gene_cutoff),
    gene_cutoff_reg = as.numeric(gene_cutoff_reg),
    cell_min_instance = as.integer(cell_min_instance),
    max_cores = as.integer(max_cores),
    coord_cols = as.character(coord_cols),
    spot_id_col = spot_id_col,
    seed = as.integer(seed),
    coord_alignment = coord_res$alignment,
    ref_celltype_alignment = ref_ct_alignment,
    st_sparse_input = isTRUE(st_chk$was_sparse),
    ref_sparse_input = isTRUE(ref_chk$was_sparse),
    n_spots_input = as.integer(ncol(st_m)),
    n_spots_returned = as.integer(nrow(out)),
    n_ref_cells = as.integer(ncol(ref_m)),
    n_cell_types = as.integer(length(ct_levels)),
    spacexr_version = as.character(utils::packageVersion("spacexr")),
    matrix_version = as.character(utils::packageVersion("Matrix")),
    estimator = sprintf("spacexr::RCTD (doublet_mode=%s)", doublet_mode)
  )
  out
}
