# Native RcppML::nmf spatial niche decomposition on spot x cell-type proportion matrices.
# Adapted from Li et al., JTM 2026 (PMC13508459, Fig 3I/J).
# Tier-2 upgrade: exposed L1 / tol / maxit, strict non-negative & finite validation
# (forbids silent negative clamping), single-threaded determinism, and params_used.

run_nmf_spatial_niche <- function(prop_mat, k = 6L, seed = 42L,
                                  L1 = c(0, 0), tol = 1e-4, maxit = 100L) {
  if (!requireNamespace("RcppML", quietly = TRUE)) stop("Missing required R package: RcppML")

  if (!(is.matrix(prop_mat) || is.data.frame(prop_mat))) {
    stop("prop_mat must be a numeric matrix or data.frame")
  }
  if (is.data.frame(prop_mat)) {
    if (!all(vapply(prop_mat, is.numeric, logical(1L)))) {
      stop("All columns of prop_mat must be numeric")
    }
    pm <- as.matrix(prop_mat)
  } else {
    if (!is.numeric(prop_mat)) {
      stop("prop_mat must be numeric")
    }
    pm <- prop_mat
  }
  storage.mode(pm) <- "double"

  if (nrow(pm) < 3L || ncol(pm) < 3L) {
    stop("prop_mat must have at least 3 rows (spots) and 3 columns (cell types)")
  }
  rn <- rownames(pm)
  cn <- colnames(pm)
  if (is.null(rn) || any(is.na(rn)) || any(!nzchar(rn)) || anyDuplicated(rn) > 0L) {
    stop("prop_mat must have unique non-empty rownames (spot barcodes)")
  }
  if (is.null(cn) || any(is.na(cn)) || any(!nzchar(cn)) || anyDuplicated(cn) > 0L) {
    stop("prop_mat must have unique non-empty colnames (cell types)")
  }
  if (any(!is.finite(pm))) {
    stop("prop_mat must contain only finite values (no NA, NaN, or Inf)")
  }
  if (any(pm < 0)) {
    stop("prop_mat contains negative values; NMF requires strictly non-negative inputs (silent clamping is forbidden)")
  }
  if (sum(pm) <= 0) {
    stop("prop_mat must not be identically zero")
  }

  if (!is.numeric(k) || length(k) != 1L || !is.finite(k) || abs(k - round(k)) > 1e-8) {
    stop("k must be a finite integer")
  }
  k_int <- as.integer(round(k))
  min_dim <- min(nrow(pm), ncol(pm))
  if (k_int < 2L || k_int >= min_dim) {
    stop(sprintf("k must satisfy 2 <= k < min(nrow, ncol) (%d); got %d", min_dim, k_int))
  }
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed)) {
    stop("seed must be a finite integer")
  }
  if (!is.numeric(L1) || length(L1) != 2L || any(!is.finite(L1)) || any(L1 < 0) || any(L1 >= 1)) {
    stop("L1 must be a length-2 finite numeric vector with entries in [0, 1)")
  }
  if (!is.numeric(tol) || length(tol) != 1L || !is.finite(tol) || tol <= 0) {
    stop("tol must be a finite positive number")
  }
  if (!is.numeric(maxit) || length(maxit) != 1L || !is.finite(maxit) || maxit < 1 || abs(maxit - round(maxit)) > 1e-8) {
    stop("maxit must be a finite integer >= 1")
  }

  old_thr <- getOption("RcppML.threads")
  options(RcppML.threads = 1L)
  on.exit(options(RcppML.threads = old_thr), add = TRUE)

  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(as.integer(seed))

  fit <- RcppML::nmf(
    t(pm),
    k = k_int,
    tol = as.numeric(tol),
    maxit = as.integer(round(maxit)),
    L1 = as.numeric(L1),
    seed = as.integer(seed),
    verbose = FALSE
  )

  W <- fit$w
  rownames(W) <- colnames(pm)
  colnames(W) <- paste0("Factor_", seq_len(ncol(W)))
  W_norm <- apply(W, 2L, function(col) {
    mx <- max(col)
    if (is.finite(mx) && mx > 0) col / mx else rep(0, length(col))
  })
  rownames(W_norm) <- colnames(pm)
  colnames(W_norm) <- paste0("Factor_", seq_len(ncol(W_norm)))

  H <- t(fit$h)
  rownames(H) <- rownames(pm)
  colnames(H) <- paste0("Factor_", seq_len(ncol(H)))

  params_used <- list(
    k = k_int,
    seed = as.integer(seed),
    L1 = as.numeric(L1),
    tol = as.numeric(tol),
    maxit = as.integer(round(maxit)),
    n_spots = as.integer(nrow(pm)),
    n_cell_types = as.integer(ncol(pm)),
    rcppml_version = as.character(utils::packageVersion("RcppML")),
    estimator = "RcppML::nmf_spatial_niche"
  )

  list(
    celltype_factors = data.frame(cell_type = rownames(W_norm), W_norm, check.names = FALSE, row.names = NULL, stringsAsFactors = FALSE),
    spot_factors = data.frame(barcode = rownames(H), H, check.names = FALSE, row.names = NULL, stringsAsFactors = FALSE),
    params_used = params_used
  )
}
