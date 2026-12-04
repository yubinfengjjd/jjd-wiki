# Standalone Native DoubletFinder (Seurat v5-compatible) Per-Sample Doublet Detection
# Derived from Wang et al. (Journal of Translational Medicine, 2026, PMC13169754) preprocessing workflow.
# Three-layer governance compliant: production defaults in signature, explicit df_status/df_error_msg
# preventing silent Singlet or silent pK fallback, and complete params_used receipt with package versions.

run_doubletfinder_seurat <- function(counts_mat, meta_df, sample_col = "orig.ident",
                                     doublet_rate = 0.075, n_pcs = 30L, pN = 0.25, seed = 42L,
                                     n_hvg = 3000L, dims = NULL, resolution = 0.5,
                                     expected_rate = NULL, homotypic_adjust = TRUE,
                                     min_cells_per_sample = 20L, allow_pk_fallback = FALSE) {
  suppressPackageStartupMessages({
    library(Seurat)
    library(DoubletFinder)
    library(Matrix)
  })

  doublet_rate_supplied <- !missing(doublet_rate)
  n_pcs_supplied <- !missing(n_pcs)
  expected_rate_supplied <- !is.null(expected_rate)
  dims_supplied <- !is.null(dims)
  requested_doublet_rate <- if (doublet_rate_supplied) doublet_rate else NULL
  requested_expected_rate <- if (expected_rate_supplied) expected_rate else NULL
  requested_n_pcs <- if (n_pcs_supplied) n_pcs else NULL
  requested_dims <- if (dims_supplied) dims else NULL

  if (length(doublet_rate) != 1L || !is.numeric(doublet_rate) || !is.finite(doublet_rate)) {
    stop("doublet_rate must be one finite numeric value")
  }
  if (expected_rate_supplied) {
    if (length(expected_rate) != 1L || !is.numeric(expected_rate) || !is.finite(expected_rate)) {
      stop("expected_rate must be one finite numeric value")
    }
    if (doublet_rate_supplied && !isTRUE(all.equal(as.numeric(doublet_rate), as.numeric(expected_rate), tolerance = 1e-12))) {
      stop("conflicting values supplied for doublet_rate and expected_rate")
    }
    rate_use <- as.numeric(expected_rate)
  } else {
    rate_use <- as.numeric(doublet_rate)
  }

  if (length(n_pcs) != 1L || !is.numeric(n_pcs) || !is.finite(n_pcs) || n_pcs < 1 || n_pcs != floor(n_pcs)) {
    stop("n_pcs must be one positive integer")
  }
  if (dims_supplied) {
    if (!is.numeric(dims) || length(dims) < 1L || any(!is.finite(dims)) || any(dims < 1) || any(dims != floor(dims)) || anyDuplicated(dims)) {
      stop("dims must be a non-empty vector of distinct positive integers")
    }
    dims_use <- as.integer(dims)
    if (n_pcs_supplied && !identical(seq_len(as.integer(n_pcs)), dims_use)) {
      stop("conflicting values supplied for n_pcs and dims")
    }
  } else {
    dims_use <- seq_len(as.integer(n_pcs))
  }

  expected_rate <- rate_use
  dims <- dims_use

  if (length(expected_rate) != 1L || !is.numeric(expected_rate) || !is.finite(expected_rate) || expected_rate <= 0 || expected_rate >= 1) {
    stop("expected_rate must be in the open interval (0, 1)")
  }
  if (length(pN) != 1L || !is.numeric(pN) || !is.finite(pN) || pN <= 0 || pN >= 1) {
    stop("pN must be in the open interval (0, 1)")
  }
  if (length(n_hvg) != 1L || !is.numeric(n_hvg) || !is.finite(n_hvg) || n_hvg < 2 || n_hvg != floor(n_hvg)) {
    stop("n_hvg must be an integer >= 2")
  }
  if (length(resolution) != 1L || !is.numeric(resolution) || !is.finite(resolution) || resolution <= 0) {
    stop("resolution must be a finite numeric value > 0")
  }
  if (!is.logical(homotypic_adjust) || length(homotypic_adjust) != 1L || is.na(homotypic_adjust)) {
    stop("homotypic_adjust must be TRUE or FALSE")
  }
  if (length(min_cells_per_sample) != 1L || !is.numeric(min_cells_per_sample) || !is.finite(min_cells_per_sample) ||
      min_cells_per_sample < 2 || min_cells_per_sample != floor(min_cells_per_sample)) {
    stop("min_cells_per_sample must be an integer >= 2")
  }
  if (!is.logical(allow_pk_fallback) || length(allow_pk_fallback) != 1L || is.na(allow_pk_fallback)) {
    stop("allow_pk_fallback must be TRUE or FALSE")
  }
  if (length(seed) != 1L || !is.numeric(seed) || !is.finite(seed)) stop("seed must be one finite numeric value")
  if (!is.character(sample_col) || length(sample_col) != 1L || !nzchar(sample_col)) stop("sample_col must be one non-empty column name")
  if (!(sample_col %in% colnames(meta_df))) stop("sample_col is absent from meta_df")
  if (!("cell_id" %in% colnames(meta_df))) stop("meta_df must contain a cell_id column")

  dims <- as.integer(dims)
  n_hvg <- as.integer(n_hvg)
  min_cells_per_sample <- as.integer(min_cells_per_sample)
  seed <- as.integer(seed)
  set.seed(seed)

  counts_sparse <- if (inherits(counts_mat, "sparseMatrix")) counts_mat else Matrix::Matrix(as.matrix(counts_mat), sparse = TRUE)
  if (is.null(rownames(counts_sparse)) || is.null(colnames(counts_sparse))) stop("counts_mat must have gene row names and cell column names")
  if (anyDuplicated(colnames(counts_sparse))) stop("counts_mat has duplicated cell column names")
  if (anyNA(meta_df$cell_id) || any(!nzchar(as.character(meta_df$cell_id))) || anyDuplicated(as.character(meta_df$cell_id))) {
    stop("meta_df$cell_id must contain unique non-empty cell IDs")
  }
  rownames(meta_df) <- as.character(meta_df$cell_id)
  if (!all(colnames(counts_sparse) %in% rownames(meta_df))) stop("all count matrix columns must be present in meta_df cell_id")
  meta_df <- meta_df[colnames(counts_sparse), , drop = FALSE]
  if (anyNA(meta_df[[sample_col]]) || any(!nzchar(as.character(meta_df[[sample_col]])))) {
    stop("sample_col contains NA or empty values")
  }

  samples <- unique(as.character(meta_df[[sample_col]]))
  out_list <- list()
  sample_status_map <- stats::setNames(character(length(samples)), samples)

  for (sam in samples) {
    idx <- which(as.character(meta_df[[sample_col]]) == sam)
    if (length(idx) < min_cells_per_sample) {
      msg <- sprintf("skipped: n_cells=%d < min_cells_per_sample=%d", length(idx), min_cells_per_sample)
      sample_status_map[[sam]] <- "skipped_small_sample"
      out_list[[sam]] <- data.frame(
        cell_id = colnames(counts_sparse)[idx],
        sample = sam,
        pANN = NA_real_,
        doublet_class = NA_character_,
        pK_selected = NA_real_,
        df_status = "skipped_small_sample",
        df_error_msg = msg,
        stringsAsFactors = FALSE
      )
      next
    }
    sub_cnt <- counts_sparse[, idx, drop = FALSE]
    srt <- Seurat::CreateSeuratObject(counts = sub_cnt, project = sam, min.cells = 1, min.features = 1)
    max_pc_allowed <- min(ncol(srt) - 2L, nrow(srt) - 2L)
    if (max(dims) > max_pc_allowed) {
      stop(sprintf(
        "requested dims exceed this sample dimensionality limit (sample=%s, max(dims)=%d, limit=%d); refusing silent truncation",
        sam, max(dims), max_pc_allowed
      ))
    }
    srt <- Seurat::NormalizeData(srt, verbose = FALSE)
    n_hvg_effective <- min(n_hvg, nrow(srt))
    srt <- Seurat::FindVariableFeatures(srt, selection.method = "vst", nfeatures = n_hvg_effective, verbose = FALSE)
    if (max(dims) > n_hvg_effective) {
      stop(sprintf(
        "requested dims exceed the number of variable features (sample=%s, max(dims)=%d, n_hvg_effective=%d); increase n_hvg rather than truncating dims",
        sam, max(dims), n_hvg_effective
      ))
    }
    srt <- Seurat::ScaleData(srt, verbose = FALSE)
    srt <- Seurat::RunPCA(srt, npcs = max(dims), verbose = FALSE)
    srt <- Seurat::FindNeighbors(srt, dims = dims, verbose = FALSE)
    srt <- Seurat::FindClusters(srt, resolution = resolution, verbose = FALSE)

    sweep_res <- DoubletFinder::paramSweep(srt, PCs = dims, sct = FALSE)
    sweep_stats <- DoubletFinder::summarizeSweep(sweep_res, GT = FALSE)
    bcmvn <- DoubletFinder::find.pK(sweep_stats)
    best_pk <- as.numeric(as.character(bcmvn$pK[which.max(bcmvn$BCmetric)]))
    sam_status <- "scored"
    sam_err <- NA_character_
    if (length(best_pk) == 0L || !is.finite(best_pk)) {
      if (isTRUE(allow_pk_fallback)) {
        best_pk <- 0.09
        sam_status <- "pk_fallback"
        sam_err <- "find.pK returned non-finite pK; explicit fallback pK=0.09 used"
      } else {
        stop(sprintf("DoubletFinder::find.pK failed to select a finite pK for sample '%s' (refusing silent fallback)", sam))
      }
    }

    homotypic_prop <- if (isTRUE(homotypic_adjust)) DoubletFinder::modelHomotypic(srt$seurat_clusters) else 0
    n_exp <- max(1L, round(expected_rate * ncol(srt)))
    n_exp_use <- max(1L, round(n_exp * (1 - homotypic_prop)))

    srt <- DoubletFinder::doubletFinder(
      srt, PCs = dims, pN = pN, pK = best_pk,
      nExp = n_exp_use, reuse.pANN = NULL, sct = FALSE
    )
    pann_col <- grep("^pANN_", colnames(srt@meta.data), value = TRUE)[1]
    cls_col  <- grep("^DF\\.classifications_", colnames(srt@meta.data), value = TRUE)[1]
    if (is.na(pann_col) || is.na(cls_col)) {
      stop(sprintf("DoubletFinder output columns missing for sample '%s'", sam))
    }

    sample_status_map[[sam]] <- sam_status
    out_list[[sam]] <- data.frame(
      cell_id = colnames(srt),
      sample = sam,
      pANN = as.numeric(srt@meta.data[[pann_col]]),
      doublet_class = as.character(srt@meta.data[[cls_col]]),
      pK_selected = best_pk,
      df_status = sam_status,
      df_error_msg = sam_err,
      stringsAsFactors = FALSE
    )
  }

  out <- do.call(rbind, out_list)
  rownames(out) <- NULL
  effective_n_pcs <- as.integer(length(dims))
  attr(out, "params_used") <- list(
    n_hvg = n_hvg,
    dims = dims,
    n_pcs = effective_n_pcs,
    effective_dims = dims,
    effective_n_pcs = effective_n_pcs,
    effective_doublet_rate = expected_rate,
    expected_rate = expected_rate,
    doublet_rate = expected_rate,
    requested_dims = if (!is.null(requested_dims)) as.integer(requested_dims) else NULL,
    requested_n_pcs = if (!is.null(requested_n_pcs)) as.integer(requested_n_pcs) else NULL,
    requested_expected_rate = if (!is.null(requested_expected_rate)) as.numeric(requested_expected_rate) else NULL,
    requested_doublet_rate = if (!is.null(requested_doublet_rate)) as.numeric(requested_doublet_rate) else NULL,
    resolution = resolution,
    pN = pN,
    homotypic_adjust = homotypic_adjust,
    min_cells_per_sample = min_cells_per_sample,
    allow_pk_fallback = allow_pk_fallback,
    seed = seed,
    sample_col = sample_col,
    n_genes = nrow(counts_sparse),
    n_cells = ncol(counts_sparse),
    n_samples = length(samples),
    n_samples_scored = sum(sample_status_map == "scored"),
    n_samples_skipped = sum(sample_status_map == "skipped_small_sample"),
    n_samples_pk_fallback = sum(sample_status_map == "pk_fallback"),
    seurat_version = as.character(utils::packageVersion("Seurat")),
    doubletfinder_version = as.character(utils::packageVersion("DoubletFinder")),
    matrix_version = as.character(utils::packageVersion("Matrix")),
    estimator = "DoubletFinder::paramSweep + doubletFinder (per-sample Seurat v5)"
  )
  out
}
