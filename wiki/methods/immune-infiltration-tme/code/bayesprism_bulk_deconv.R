# Native BayesPrism Bayesian bulk transcriptome deconvolution using a single-cell reference.
# Bucket B Split (default): PURE Bayesian Gibbs deconvolution (anti-circular median-split
# Wilcoxon sensitivity testing is cleanly separated into bayesprism-anticircular-group-test).
# Three-layer governance compliant: production MCMC defaults chain_length=1000L, burn_in=500L,
# update_gibbs=TRUE (tests override explicitly), pre-coercion non-negative exact integer count guard
# (refuses silent float rounding in raw_counts mode), symmetric cell_types/cell_state_labels alignment
# against sc_counts_mat, optional exclude_genes anti-circular feature removal, and full params_used receipt.

run_bayesprism_deconv <- function(
    bulk_log2_mat,
    sc_counts_mat,
    cell_types,
    chain_length = 1000L,
    burn_in = 500L,
    n_cores = 1L,
    input_scale = c("log2", "raw_counts"),
    feature_genes = NULL,
    exclude_genes = NULL,
    update_gibbs = TRUE,
    cell_state_labels = NULL,
    seed = 42L) {
  if (!requireNamespace("BayesPrism", quietly = TRUE)) stop("Missing required R package: BayesPrism")
  input_scale <- match.arg(input_scale)
  if (!is.numeric(chain_length) || length(chain_length) != 1L || !is.finite(chain_length) ||
      chain_length < 10 || chain_length != floor(chain_length)) {
    stop("chain_length must be an integer >= 10")
  }
  if (!is.numeric(burn_in) || length(burn_in) != 1L || !is.finite(burn_in) ||
      burn_in < 1 || burn_in >= chain_length || burn_in != floor(burn_in)) {
    stop("burn_in must be a positive integer strictly less than chain_length")
  }
  if (!is.numeric(n_cores) || length(n_cores) != 1L || !is.finite(n_cores) || n_cores < 1 || n_cores != floor(n_cores)) {
    stop("n_cores must be a positive integer")
  }
  if (!is.logical(update_gibbs) || length(update_gibbs) != 1L || is.na(update_gibbs)) {
    stop("update_gibbs must be TRUE or FALSE")
  }
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed)) {
    stop("seed must be a finite integer")
  }

  bk_raw <- as.matrix(bulk_log2_mat)
  sc_raw <- as.matrix(sc_counts_mat)
  if (!is.numeric(bk_raw) || nrow(bk_raw) < 5L || ncol(bk_raw) < 2L) {
    stop("bulk_log2_mat must be a numeric matrix with >= 5 genes and >= 2 samples")
  }
  if (!is.numeric(sc_raw) || nrow(sc_raw) < 5L || ncol(sc_raw) < 4L) {
    stop("sc_counts_mat must be a numeric matrix with >= 5 genes and >= 4 cells")
  }
  storage.mode(bk_raw) <- "double"
  storage.mode(sc_raw) <- "double"

  if (any(!is.finite(bk_raw))) stop("bulk_log2_mat contains non-finite values (NA/NaN/Inf)")
  if (any(bk_raw < 0)) stop("bulk_log2_mat contains negative values")
  if (any(!is.finite(sc_raw))) stop("sc_counts_mat contains non-finite values (NA/NaN/Inf)")
  if (any(sc_raw < 0)) stop("sc_counts_mat contains negative count values")
  if (any(abs(sc_raw - round(sc_raw)) > 1e-8)) {
    stop("sc_counts_mat must contain exact non-negative integer raw counts (refusing silent float rounding)")
  }
  if (identical(input_scale, "raw_counts") && any(abs(bk_raw - round(bk_raw)) > 1e-8)) {
    stop("bulk_log2_mat with input_scale='raw_counts' must contain exact non-negative integer counts (refusing silent float rounding)")
  }

  bk_rn <- rownames(bk_raw); bk_cn <- colnames(bk_raw)
  sc_rn <- rownames(sc_raw); sc_cn <- colnames(sc_raw)
  if (is.null(bk_rn) || anyNA(bk_rn) || any(!nzchar(trimws(bk_rn))) || anyDuplicated(bk_rn) > 0L) {
    stop("bulk_log2_mat must have unique non-empty gene rownames")
  }
  if (is.null(bk_cn) || anyNA(bk_cn) || any(!nzchar(trimws(bk_cn))) || anyDuplicated(bk_cn) > 0L) {
    stop("bulk_log2_mat must have unique non-empty sample colnames")
  }
  if (is.null(sc_rn) || anyNA(sc_rn) || any(!nzchar(trimws(sc_rn))) || anyDuplicated(sc_rn) > 0L) {
    stop("sc_counts_mat must have unique non-empty gene rownames")
  }
  if (is.null(sc_cn) || anyNA(sc_cn) || any(!nzchar(trimws(sc_cn))) || anyDuplicated(sc_cn) > 0L) {
    stop("sc_counts_mat must have unique non-empty cell colnames")
  }

  # Strict cell_types alignment against sc_counts_mat colnames
  align_sc_labels <- function(vec, arg_name) {
    nm <- names(vec)
    if (!is.null(nm)) {
      if (anyNA(nm) || any(!nzchar(trimws(nm))) || anyDuplicated(nm) > 0L) {
        stop(arg_name, " has missing, blank, or duplicate cell ID names")
      }
      miss <- setdiff(sc_cn, nm)
      if (length(miss) > 0L) {
        stop(sprintf("%s is missing %d cell IDs present in sc_counts_mat (first: %s)", arg_name, length(miss), miss[1L]))
      }
      out_v <- as.character(vec[sc_cn])
      align_mode <- "named_cell_id"
    } else {
      if (length(vec) != ncol(sc_raw)) {
        stop(sprintf("Unnamed %s length (%d) must equal ncol(sc_counts_mat) (%d)", arg_name, length(vec), ncol(sc_raw)))
      }
      out_v <- as.character(vec)
      align_mode <- "positional"
    }
    if (anyNA(out_v) || any(!nzchar(trimws(out_v)))) {
      stop(arg_name, " contains NA or blank cell labels")
    }
    list(values = out_v, mode = align_mode)
  }

  ct_aligned <- align_sc_labels(cell_types, "cell_types")
  ct <- ct_aligned$values
  if (length(unique(ct)) < 2L) stop("cell_types must contain at least 2 distinct cell types")

  if (!is.null(cell_state_labels)) {
    cs_aligned <- align_sc_labels(cell_state_labels, "cell_state_labels")
    cs <- cs_aligned$values
  } else {
    cs <- ct
  }

  bk <- if (identical(input_scale, "log2")) t(pmax(2^bk_raw - 1, 0)) else t(bk_raw)
  sc <- t(sc_raw)

  common_g <- intersect(colnames(sc), colnames(bk))
  if (!is.null(feature_genes)) common_g <- intersect(common_g, as.character(feature_genes))
  n_excluded_genes <- 0L
  if (!is.null(exclude_genes) && length(exclude_genes) > 0L) {
    excl_set <- unique(as.character(exclude_genes))
    n_excluded_genes <- as.integer(sum(common_g %in% excl_set))
    common_g <- setdiff(common_g, excl_set)
  }
  common_g <- common_g[order(common_g, method = "radix")]
  common_g <- common_g[colSums(sc[, common_g, drop = FALSE]) > 0 & colSums(bk[, common_g, drop = FALSE]) > 0]
  if (length(common_g) < 5L) {
    stop(sprintf("Fewer than 5 shared expressed genes remained for BayesPrism (%d)", length(common_g)))
  }

  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(as.integer(seed))
  prism <- suppressMessages(BayesPrism::new.prism(
    reference = sc[, common_g, drop = FALSE],
    mixture = bk[, common_g, drop = FALSE],
    input.type = "count.matrix",
    cell.type.labels = ct,
    cell.state.labels = cs,
    key = NULL,
    outlier.cut = 0.01,
    outlier.fraction = 0.1
  ))
  res <- suppressMessages(BayesPrism::run.prism(
    prism = prism,
    n.cores = as.integer(n_cores),
    update.gibbs = isTRUE(update_gibbs),
    gibbs.control = list(
      chain.length = as.integer(chain_length),
      burn.in = as.integer(burn_in),
      thinning = 2L
    )
  ))
  which_theta <- if (isTRUE(update_gibbs)) "final" else "first"
  theta <- BayesPrism::get.fraction(bp = res, which.theta = which_theta, state.or.type = "type")
  theta_cols <- colnames(theta)[order(colnames(theta), method = "radix")]
  theta <- theta[bk_cn, theta_cols, drop = FALSE]

  out <- data.frame(sample = rownames(theta), theta, check.names = FALSE, row.names = NULL, stringsAsFactors = FALSE)
  attr(out, "params_used") <- list(
    input_scale = input_scale,
    chain_length = as.integer(chain_length),
    burn_in = as.integer(burn_in),
    n_cores = as.integer(n_cores),
    update_gibbs = isTRUE(update_gibbs),
    which_theta = which_theta,
    seed = as.integer(seed),
    cell_types_alignment = ct_aligned$mode,
    custom_cell_state_labels = !is.null(cell_state_labels),
    n_bulk_samples = ncol(bk_raw),
    n_sc_cells = ncol(sc_raw),
    n_cell_types = length(unique(ct)),
    n_common_genes = length(common_g),
    n_excluded_genes = n_excluded_genes,
    bayesprism_version = as.character(utils::packageVersion("BayesPrism")),
    stats_version = as.character(utils::packageVersion("stats")),
    estimator = "bayesprism_gibbs_bulk_deconvolution"
  )
  out
}
