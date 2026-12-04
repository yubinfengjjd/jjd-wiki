# Native Harmony PCA-space batch integration wrapper (harmony::RunHarmony + stats::prcomp).
# Backfills Cai et al., npj Precis Oncol 2026 & Li et al., JTM 2026 without heavy Seurat overhead.
# Three-layer governance compliant: supports single or multi-variable (joint/sequential two-stage)
# batch correction, strict cell_id & column guards, production defaults (n_pcs=30L, max_iter=20L),
# and complete params_used receipt with package versions.

run_harmony_integration <- function(counts_mat, col_data, batch_col = "sample",
                                    n_pcs = 30L, max_iter = 20L, seed = 42L,
                                    scale_factor = 10000,
                                    stage_mode = c("joint", "sequential"),
                                    cell_id_col = NULL) {
  if (!requireNamespace("harmony", quietly = TRUE)) stop("Missing required R package: harmony")
  stage_mode <- match.arg(stage_mode)
  if (!is.character(batch_col) || length(batch_col) < 1L || anyNA(batch_col) || any(!nzchar(trimws(batch_col)))) {
    stop("batch_col must be a non-empty character vector of column name(s)")
  }
  if (!is.data.frame(col_data) || nrow(col_data) == 0L) stop("col_data must be a non-empty data.frame")
  missing_b <- setdiff(batch_col, colnames(col_data))
  if (length(missing_b) > 0L) {
    stop("Missing batch_col column(s) in col_data: ", paste(missing_b, collapse = ", "))
  }
  if (!is.numeric(n_pcs) || length(n_pcs) != 1L || !is.finite(n_pcs) || n_pcs < 2 || n_pcs != floor(n_pcs)) {
    stop("n_pcs must be an integer >= 2")
  }
  if (!is.numeric(max_iter) || length(max_iter) != 1L || !is.finite(max_iter) || max_iter < 1 || max_iter != floor(max_iter)) {
    stop("max_iter must be a positive integer")
  }
  if (!is.numeric(scale_factor) || length(scale_factor) != 1L || !is.finite(scale_factor) || scale_factor <= 0) {
    stop("scale_factor must be a positive finite numeric value")
  }
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed)) stop("seed must be a finite numeric value")

  counts_mat <- as.matrix(counts_mat)
  storage.mode(counts_mat) <- "double"
  cell_ids <- colnames(counts_mat)
  if (is.null(cell_ids) || anyNA(cell_ids) || any(!nzchar(cell_ids)) || anyDuplicated(cell_ids) > 0L) {
    stop("counts_mat must have unique non-empty cell column names")
  }

  # Strict cell_id / rownames alignment: NEVER fall back to positional matching when explicit keys exist
  col_data <- as.data.frame(col_data, stringsAsFactors = FALSE)
  has_explicit_rn <- is.character(attr(col_data, "row.names"))
  key_source <- "positional"
  if (!is.null(cell_id_col)) {
    if (!(cell_id_col %in% colnames(col_data))) stop("Declared cell_id_col absent from col_data: ", cell_id_col)
    meta_ids <- as.character(col_data[[cell_id_col]])
    key_source <- paste0("column:", cell_id_col)
  } else if ("cell_id" %in% colnames(col_data)) {
    meta_ids <- as.character(col_data[["cell_id"]])
    key_source <- "column:cell_id"
  } else if (has_explicit_rn) {
    meta_ids <- rownames(col_data)
    key_source <- "rownames"
  } else {
    meta_ids <- NULL
  }

  # Symmetric dual-entry guard: whenever an ID column is used alongside explicit character rownames,
  # rownames must ALSO be non-empty, unique, cover 100% of cell_ids, and match meta_ids identically.
  if (!is.null(meta_ids) && has_explicit_rn && !identical(key_source, "rownames")) {
    rn_ids <- rownames(col_data)
    if (anyNA(rn_ids) || any(!nzchar(trimws(rn_ids))) || anyDuplicated(rn_ids) > 0L) {
      stop("col_data contains missing or duplicate explicit rownames (", key_source, ")")
    }
    miss_rn <- setdiff(cell_ids, rn_ids)
    if (length(miss_rn) > 0L) {
      stop(sprintf("col_data explicit rownames are missing %d cell IDs present in counts_mat (%s; first: %s)", length(miss_rn), key_source, miss_rn[1]))
    }
    if (!identical(rn_ids, meta_ids)) {
      stop(sprintf("col_data explicit rownames disagree with %s; refusing ambiguous alignment", key_source))
    }
  }

  if (!is.null(meta_ids)) {
    if (anyNA(meta_ids) || any(!nzchar(trimws(meta_ids))) || anyDuplicated(meta_ids) > 0L) {
      stop("col_data contains missing or duplicate cell IDs (", key_source, ")")
    }
    miss_cells <- setdiff(cell_ids, meta_ids)
    if (length(miss_cells) > 0L) {
      stop(sprintf("col_data is missing %d cell IDs present in counts_mat (%s; first: %s)", length(miss_cells), key_source, miss_cells[1]))
    }
    col_data <- col_data[match(cell_ids, meta_ids), , drop = FALSE]
  } else if (nrow(col_data) != ncol(counts_mat)) {
    stop("nrow(col_data) must equal ncol(counts_mat)")
  }
  rownames(col_data) <- cell_ids

  n_batches_per_var <- list()
  for (bc in batch_col) {
    bv <- as.character(col_data[[bc]])
    if (anyNA(bv) || any(!nzchar(trimws(bv)))) {
      stop(sprintf("batch_col '%s' contains NA or empty values", bc))
    }
    nb <- length(unique(bv))
    if (nb < 2L) {
      stop(sprintf("batch_col '%s' has fewer than 2 distinct batch levels (%d)", bc, nb))
    }
    n_batches_per_var[[bc]] <- nb
  }

  set.seed(as.integer(seed))
  lib <- pmax(colSums(counts_mat), 1)
  lognorm <- log1p(t(t(counts_mat) / lib * as.numeric(scale_factor)))
  v <- apply(lognorm, 1, stats::var)
  keep <- which(is.finite(v) & v > 1e-8)
  max_pc_allowed <- min(length(keep), ncol(lognorm) - 1L)
  if (as.integer(n_pcs) > max_pc_allowed) {
    stop(sprintf(
      "Requested n_pcs (%d) exceeds available dimensionality (%d variable genes, %d cells -> limit %d); refusing silent truncation",
      as.integer(n_pcs), length(keep), ncol(lognorm), max_pc_allowed
    ))
  }
  pca <- stats::prcomp(t(lognorm[keep, , drop = FALSE]), center = TRUE, scale. = TRUE, rank. = as.integer(n_pcs))
  emb <- pca$x[, seq_len(as.integer(n_pcs)), drop = FALSE]
  rownames(emb) <- cell_ids

  if (identical(stage_mode, "sequential") && length(batch_col) > 1L) {
    harm <- emb
    for (bc in batch_col) {
      set.seed(as.integer(seed))
      harm <- harmony::RunHarmony(
        data_mat = harm,
        meta_data = col_data,
        vars_use = bc,
        max_iter = as.integer(max_iter),
        verbose = FALSE
      )
    }
  } else {
    harm <- harmony::RunHarmony(
      data_mat = emb,
      meta_data = col_data,
      vars_use = batch_col,
      max_iter = as.integer(max_iter),
      verbose = FALSE
    )
  }

  batch_label <- if (length(batch_col) == 1L) {
    as.character(col_data[[batch_col]])
  } else {
    apply(col_data[, batch_col, drop = FALSE], 1, paste, collapse = "|")
  }
  out <- data.frame(
    cell_id = rownames(harm),
    batch = unname(batch_label),
    harm,
    check.names = FALSE,
    stringsAsFactors = FALSE
  )

  params_used <- list(
    batch_col = batch_col,
    stage_mode = if (length(batch_col) > 1L) stage_mode else "single_var",
    n_pcs = as.integer(n_pcs),
    max_iter = as.integer(max_iter),
    scale_factor = as.numeric(scale_factor),
    seed = as.integer(seed),
    cell_id_alignment = key_source,
    n_genes_input = nrow(counts_mat),
    n_genes_variable = length(keep),
    n_cells = ncol(counts_mat),
    n_batches_per_var = n_batches_per_var,
    harmony_version = as.character(utils::packageVersion("harmony")),
    stats_version = as.character(utils::packageVersion("stats")),
    estimator = sprintf("harmony::RunHarmony (%s)", if (length(batch_col) > 1L) paste0(stage_mode, "_multi_var") else "single_var")
  )

  list(harmony_embeddings = out, raw_pca = emb, params_used = params_used)
}
