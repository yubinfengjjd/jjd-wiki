# Mfuzz fuzzy c-means clustering for ordered dynamic feature matrices.
#
# Scope: standardise real-valued feature x ordered-time expression/profiles with
# Mfuzz::standardise and cluster them with Mfuzz::mfuzz. Inputs must already be
# comparable across columns; this function does not impute, batch-correct, or
# infer biological time from unordered sample labels.

.mfz_validate_scalar_string <- function(x, name) {
  if (!is.character(x) || length(x) != 1L || is.na(x) || !nzchar(trimws(x)) || x != trimws(x)) {
    stop(sprintf("%s must be a single non-NA, non-empty, whitespace-trimmed character value.", name))
  }
  x
}

.mfz_validate_int <- function(x, name, min_val = NULL, max_val = NULL) {
  if (!is.numeric(x) || is.logical(x) || length(x) != 1L || !is.finite(x) || x != floor(x)) {
    stop(sprintf("%s must be a single finite integer value.", name))
  }
  x <- as.integer(x)
  if (!is.null(min_val) && x < min_val) stop(sprintf("%s must be >= %d.", name, as.integer(min_val)))
  if (!is.null(max_val) && x > max_val) stop(sprintf("%s must be <= %d.", name, as.integer(max_val)))
  x
}

.mfz_validate_number <- function(x, name, min_val = NULL) {
  if (!is.numeric(x) || is.logical(x) || length(x) != 1L || !is.finite(x)) {
    stop(sprintf("%s must be a single finite numeric value.", name))
  }
  if (!is.null(min_val) && x < min_val) stop(sprintf("%s must be >= %s.", name, format(min_val)))
  as.numeric(x)
}

.mfz_validate_bool <- function(x, name) {
  if (!is.logical(x) || length(x) != 1L || is.na(x)) {
    stop(sprintf("%s must be a single non-NA logical value.", name))
  }
  x
}

.mfz_pkg_version <- function(pkg) {
  if (!requireNamespace(pkg, quietly = TRUE)) return(NA_character_)
  as.character(utils::packageVersion(pkg))
}

run_mfuzz_soft_clustering <- function(
  expr_df,
  feature_id_col = "feature_id",
  time_cols = NULL,
  timepoints = NULL,
  centers,
  m = NULL,
  estimate_m = FALSE,
  seed = 123L
) {
  required_pkgs <- c("Mfuzz", "Biobase")
  missing_pkgs <- required_pkgs[!vapply(required_pkgs, requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing_pkgs) > 0L) {
    stop(sprintf("Required package(s) unavailable: %s", paste(missing_pkgs, collapse = ", ")))
  }
  suppressPackageStartupMessages({
    library(Biobase)
    library(Mfuzz)
  })

  feature_id_col <- .mfz_validate_scalar_string(feature_id_col, "feature_id_col")
  estimate_m <- .mfz_validate_bool(estimate_m, "estimate_m")
  seed <- .mfz_validate_int(seed, "seed")
  if (!is.data.frame(expr_df) || nrow(expr_df) < 4L || ncol(expr_df) < 3L) {
    stop("expr_df must be a data.frame with at least four features and at least three columns including feature_id_col.")
  }
  cn <- colnames(expr_df)
  if (is.null(cn) || any(is.na(cn)) || any(!nzchar(trimws(cn))) || any(cn != trimws(cn)) || anyDuplicated(cn) > 0L) {
    stop("expr_df must have unique, non-empty, whitespace-trimmed column names.")
  }
  if (!(feature_id_col %in% cn)) stop("expr_df does not contain feature_id_col.")
  if (is.null(time_cols)) time_cols <- setdiff(cn, feature_id_col)
  if (!is.character(time_cols) || length(time_cols) < 2L || any(is.na(time_cols)) || anyDuplicated(time_cols) > 0L) {
    stop("time_cols must contain at least two unique column names in the intended order.")
  }
  missing_cols <- setdiff(time_cols, cn)
  if (length(missing_cols) > 0L) stop(sprintf("expr_df missing time_cols: %s", paste(missing_cols, collapse = ", ")))
  if (feature_id_col %in% time_cols) stop("feature_id_col must not be included in time_cols.")

  ids_raw <- expr_df[[feature_id_col]]
  if (!is.character(ids_raw) && !is.numeric(ids_raw)) stop("feature_id_col must be character or finite numeric IDs.")
  feature_ids <- as.character(ids_raw)
  if (any(is.na(feature_ids)) || any(!nzchar(trimws(feature_ids))) || any(feature_ids != trimws(feature_ids)) || anyDuplicated(feature_ids) > 0L) {
    stop("feature_id_col must contain unique, non-NA, non-empty, whitespace-trimmed feature IDs.")
  }

  mat <- as.matrix(expr_df[, time_cols, drop = FALSE])
  if (!is.numeric(mat) || is.logical(mat) || any(!is.finite(mat))) {
    stop("time_cols must contain finite numeric values; NA, NaN, Inf, logical, and non-numeric values are rejected.")
  }
  rownames(mat) <- feature_ids
  row_sd <- apply(mat, 1L, stats::sd)
  if (any(!is.finite(row_sd) | row_sd == 0)) {
    bad <- feature_ids[!is.finite(row_sd) | row_sd == 0]
    stop(sprintf("Zero-variance/non-finite dynamic profile(s) rejected: %s", paste(head(bad, 10L), collapse = ", ")))
  }

  if (is.null(timepoints)) {
    timepoints <- seq_len(ncol(mat))
  }
  if (!is.numeric(timepoints) || length(timepoints) != ncol(mat) || any(!is.finite(timepoints)) || anyDuplicated(timepoints) > 0L) {
    stop("timepoints must be finite, unique numeric values length-matched to time_cols.")
  }
  if (any(diff(timepoints) <= 0)) stop("timepoints must be strictly increasing in the supplied time_cols order.")

  centers <- .mfz_validate_int(centers, "centers", min_val = 2L, max_val = nrow(mat) - 1L)
  if (is.null(m)) {
    if (!estimate_m) stop("m must be supplied explicitly unless estimate_m=TRUE.")
    m_est <- Mfuzz::mestimate(new("ExpressionSet", exprs = mat))
    if (!is.finite(m_est) || m_est <= 1) stop("mestimate returned a non-finite or <=1 fuzzifier.")
    m <- as.numeric(m_est)
  } else {
    m <- .mfz_validate_number(m, "m", min_val = 1)
    if (m <= 1) stop("m must be > 1 for fuzzy c-means.")
  }

  eset <- new("ExpressionSet", exprs = mat)
  eset_std <- Mfuzz::standardise(eset)
  std_mat <- Biobase::exprs(eset_std)
  if (any(!is.finite(std_mat))) stop("Mfuzz::standardise returned non-finite values.")

  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(seed)
  cl <- Mfuzz::mfuzz(eset_std, centers = centers, m = m)
  if (is.null(cl$membership) || is.null(cl$centers) || is.null(cl$cluster)) {
    stop("Mfuzz::mfuzz returned a malformed object without membership, centers, or cluster assignments.")
  }
  membership <- as.matrix(cl$membership)
  centers_mat <- as.matrix(cl$centers)
  assigned <- as.integer(cl$cluster)
  if (nrow(membership) != nrow(mat) || ncol(membership) != centers || nrow(centers_mat) != centers ||
      ncol(centers_mat) != ncol(mat) || length(assigned) != nrow(mat)) {
    stop("Mfuzz::mfuzz output dimensions do not match the input matrix.")
  }
  if (any(!is.finite(membership)) || any(!is.finite(centers_mat)) || any(assigned < 1L) || any(assigned > centers)) {
    stop("Mfuzz::mfuzz returned non-finite or out-of-range cluster results.")
  }
  max_membership <- membership[cbind(seq_len(nrow(membership)), assigned)]
  membership_row_sum <- rowSums(membership)
  if (max(abs(membership_row_sum - 1)) > 1e-6) {
    stop(sprintf("Mfuzz membership rows do not sum to 1 (max_abs_error=%.8g).", max(abs(membership_row_sum - 1))))
  }

  standardized_expression <- data.frame(feature_id = feature_ids, std_mat, check.names = FALSE, stringsAsFactors = FALSE)
  colnames(standardized_expression)[-1L] <- time_cols
  membership_df <- data.frame(
    feature_id = feature_ids,
    cluster = assigned,
    max_membership = as.numeric(max_membership),
    membership,
    check.names = FALSE,
    stringsAsFactors = FALSE
  )
  colnames(membership_df)[-(1:3)] <- sprintf("membership_cluster_%0*d", nchar(as.character(centers)), seq_len(centers))

  cluster_centers <- do.call(rbind, lapply(seq_len(centers), function(cc) {
    data.frame(
      cluster = cc,
      timepoint_index = seq_len(ncol(mat)),
      timepoint = as.numeric(timepoints),
      time_col = time_cols,
      center_value = as.numeric(centers_mat[cc, ]),
      stringsAsFactors = FALSE
    )
  }))

  cluster_sizes <- as.data.frame(table(cluster = assigned), stringsAsFactors = FALSE)
  colnames(cluster_sizes)[colnames(cluster_sizes) == "Freq"] <- "n_features"
  cluster_sizes <- cluster_sizes[order(cluster_sizes$cluster, method = "radix"), , drop = FALSE]

  params_used <- list(
    estimator = "Mfuzz_standardised_fuzzy_cmeans_dynamic_profile_clustering",
    estimator_scope = "ordered finite numeric feature profiles; no imputation, batch correction, or biological time inference",
    mfuzz_version = .mfz_pkg_version("Mfuzz"),
    biobase_version = .mfz_pkg_version("Biobase"),
    e1071_version = .mfz_pkg_version("e1071"),
    r_version = R.version.string,
    seed = seed,
    n_features = nrow(mat),
    n_timepoints = ncol(mat),
    centers = centers,
    m = as.numeric(m),
    m_estimated = estimate_m,
    timepoint_min = min(timepoints),
    timepoint_max = max(timepoints),
    membership_row_sum_max_abs_error = max(abs(membership_row_sum - 1)),
    duplicate_feature_ids_rejected = TRUE,
    finite_numeric_guard = TRUE,
    zero_variance_rows_rejected = TRUE
  )

  list(
    mfuzz_object = cl,
    standardized_expression = standardized_expression,
    membership = membership_df,
    cluster_centers = cluster_centers,
    cluster_sizes = cluster_sizes,
    params_used = params_used
  )
}
