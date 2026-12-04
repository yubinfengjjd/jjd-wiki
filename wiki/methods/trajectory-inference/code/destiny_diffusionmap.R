# Native destiny::DiffusionMap + Diffusion Pseudotime (DPT) trajectory manifold wrapper.
# Backfills Cai et al., npj Precis Oncol 2026 & Li et al., JTM 2026.
# Three-layer governance compliant: production defaults n_pcs=30L, n_eigs=10L (tests override explicitly),
# optional precomputed embedding & root_cell_idx, forbids silent DPT-failure -> DC1-rank fallback by default
# (allow_dc1_rank_fallback=FALSE), and complete params_used receipt.

run_destiny_diffusionmap <- function(
    counts_mat,
    n_pcs = 30L,
    n_eigs = 10L,
    seed = 42L,
    embedding = NULL,
    root_cell_idx = NULL,
    allow_dc1_rank_fallback = FALSE) {
  if (!requireNamespace("destiny", quietly = TRUE)) stop("Missing required R package: destiny")
  if (!is.numeric(n_pcs) || length(n_pcs) != 1L || !is.finite(n_pcs) || n_pcs < 2 || n_pcs != floor(n_pcs)) {
    stop("n_pcs must be an integer >= 2")
  }
  if (!is.numeric(n_eigs) || length(n_eigs) != 1L || !is.finite(n_eigs) || n_eigs < 2 || n_eigs != floor(n_eigs)) {
    stop("n_eigs must be an integer >= 2")
  }
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed)) {
    stop("seed must be a finite integer")
  }
  if (!is.logical(allow_dc1_rank_fallback) || length(allow_dc1_rank_fallback) != 1L || is.na(allow_dc1_rank_fallback)) {
    stop("allow_dc1_rank_fallback must be TRUE or FALSE")
  }

  old_opt <- getOption("Matrix.warnDeprecatedCoerce")
  on.exit(options(Matrix.warnDeprecatedCoerce = old_opt), add = TRUE)
  options(Matrix.warnDeprecatedCoerce = 0L)
  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(as.integer(seed))

  if (!is.null(embedding)) {
    emb <- as.matrix(embedding)
    if (!is.numeric(emb) || nrow(emb) < 5L || ncol(emb) < 2L) {
      stop("embedding must be a numeric matrix with >= 5 cells and >= 2 dimensions")
    }
    storage.mode(emb) <- "double"
    if (any(!is.finite(emb))) stop("embedding contains non-finite values (NA/NaN/Inf)")
    rn_e <- rownames(emb)
    if (is.null(rn_e) || anyNA(rn_e) || any(!nzchar(trimws(rn_e))) || anyDuplicated(rn_e) > 0L) {
      stop("embedding must have unique non-empty cell rownames")
    }
    n_genes_input <- NA_integer_
    n_genes_var <- NA_integer_
    n_pcs_used <- ncol(emb)
    emb_source <- "precomputed_embedding"
  } else {
    mat <- as.matrix(counts_mat)
    if (!is.numeric(mat) || nrow(mat) < 5L || ncol(mat) < 5L) {
      stop("counts_mat must be a numeric matrix with >= 5 genes and >= 5 cells")
    }
    storage.mode(mat) <- "double"
    if (any(!is.finite(mat))) stop("counts_mat contains non-finite values (NA/NaN/Inf)")
    if (any(mat < 0)) stop("counts_mat contains negative count values")
    rn <- rownames(mat); cn <- colnames(mat)
    if (is.null(rn) || anyNA(rn) || any(!nzchar(trimws(rn))) || anyDuplicated(rn) > 0L) {
      stop("counts_mat must have unique non-empty gene rownames")
    }
    if (is.null(cn) || anyNA(cn) || any(!nzchar(trimws(cn))) || anyDuplicated(cn) > 0L) {
      stop("counts_mat must have unique non-empty cell colnames")
    }
    n_genes_input <- nrow(mat)
    lib <- pmax(colSums(mat), 1)
    lognorm <- log1p(t(t(mat) / lib * 10000))
    v <- apply(lognorm, 1, stats::var)
    keep <- which(is.finite(v) & v > 1e-8)
    n_genes_var <- length(keep)
    max_pcs <- min(n_genes_var, ncol(lognorm) - 1L)
    if (as.integer(n_pcs) > max_pcs) {
      stop(sprintf("Requested n_pcs=%d exceeds maximum computable PCs (%d); refusing silent truncation", as.integer(n_pcs), max_pcs))
    }
    pca <- stats::prcomp(t(lognorm[keep, , drop = FALSE]), center = TRUE, scale. = TRUE)
    emb <- pca$x[, seq_len(as.integer(n_pcs)), drop = FALSE]
    n_pcs_used <- ncol(emb)
    emb_source <- "internal_pca"
  }

  if (as.integer(n_eigs) >= nrow(emb)) {
    stop(sprintf("n_eigs (%d) must be strictly less than n_cells (%d)", as.integer(n_eigs), nrow(emb)))
  }

  tip_idx <- NULL
  if (!is.null(root_cell_idx)) {
    if (is.character(root_cell_idx) && length(root_cell_idx) == 1L) {
      m <- match(root_cell_idx, rownames(emb))
      if (is.na(m)) stop("root_cell_idx cell ID not found in cells: ", root_cell_idx)
      tip_idx <- as.integer(m)
    } else if (is.numeric(root_cell_idx) && length(root_cell_idx) == 1L && is.finite(root_cell_idx) &&
               root_cell_idx >= 1 && root_cell_idx <= nrow(emb) && root_cell_idx == floor(root_cell_idx)) {
      tip_idx <- as.integer(root_cell_idx)
    } else {
      stop("root_cell_idx must be a valid 1-based cell index or cell ID present in input")
    }
  }

  dm <- suppressWarnings(destiny::DiffusionMap(emb, n_eigs = as.integer(n_eigs), verbose = FALSE))
  ev <- destiny::eigenvectors(dm)[, seq_len(min(3L, as.integer(n_eigs))), drop = FALSE]

  dpt_obj <- tryCatch(
    if (!is.null(tip_idx)) suppressWarnings(destiny::DPT(dm, tips = tip_idx)) else suppressWarnings(destiny::DPT(dm)),
    error = function(e) NULL
  )
  dpt_v <- if (!is.null(dpt_obj)) as.numeric(dpt_obj$dpt) else rep(NA_real_, nrow(emb))
  if (length(dpt_v) != nrow(emb) || all(!is.finite(dpt_v))) {
    if (!isTRUE(allow_dc1_rank_fallback)) {
      stop("destiny::DPT failed or returned all-NA pseudotime; refusing silent DC1-rank fallback (set allow_dc1_rank_fallback=TRUE to opt in)")
    }
    dpt_v <- rank(ev[, 1]) / nrow(ev)
    dpt_status <- "dc1_rank_fallback"
  } else {
    dpt_status <- "native_dpt"
  }

  out <- data.frame(
    cell_id = rownames(emb),
    DC1 = as.numeric(ev[, 1]),
    DC2 = as.numeric(ev[, 2]),
    DPT = dpt_v,
    stringsAsFactors = FALSE
  )
  attr(out, "params_used") <- list(
    embedding_source = emb_source,
    n_pcs_used = as.integer(n_pcs_used),
    n_eigs = as.integer(n_eigs),
    seed = as.integer(seed),
    root_cell_idx = tip_idx,
    allow_dc1_rank_fallback = isTRUE(allow_dc1_rank_fallback),
    dpt_status = dpt_status,
    n_cells = nrow(emb),
    n_genes_input = if (is.na(n_genes_input)) NULL else as.integer(n_genes_input),
    n_genes_variable = if (is.na(n_genes_var)) NULL else as.integer(n_genes_var),
    destiny_version = as.character(utils::packageVersion("destiny")),
    estimator = sprintf("destiny::DiffusionMap + DPT (dpt_status=%s)", dpt_status)
  )
  out
}
