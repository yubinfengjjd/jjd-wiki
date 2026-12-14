# kernelshap + shapviz single-output SHAP export wrapper.
#
# Scope: compute SHAP values for an already fitted model and an explicitly
# supplied numeric feature matrix, then return plot-ready matrix, long,
# summary, waterfall, and force tables. This function does not train models,
# choose validation splits, or interpret output scales for the caller.

.ks_validate_scalar_string <- function(x, name) {
  if (!is.character(x) || length(x) != 1L || is.na(x) || !nzchar(trimws(x)) || x != trimws(x)) {
    stop(sprintf("%s must be a single non-NA, non-empty, whitespace-trimmed character value.", name))
  }
  x
}

.ks_validate_int <- function(x, name, min_val = NULL, max_val = NULL) {
  if (!is.numeric(x) || is.logical(x) || length(x) != 1L || !is.finite(x) || x != floor(x)) {
    stop(sprintf("%s must be a single finite integer value.", name))
  }
  x <- as.integer(x)
  if (!is.null(min_val) && x < min_val) stop(sprintf("%s must be >= %d.", name, as.integer(min_val)))
  if (!is.null(max_val) && x > max_val) stop(sprintf("%s must be <= %d.", name, as.integer(max_val)))
  x
}

.ks_validate_number <- function(x, name, min_val = NULL, max_val = NULL) {
  if (!is.numeric(x) || is.logical(x) || length(x) != 1L || !is.finite(x)) {
    stop(sprintf("%s must be a single finite numeric value.", name))
  }
  if (!is.null(min_val) && x < min_val) stop(sprintf("%s must be >= %s.", name, format(min_val)))
  if (!is.null(max_val) && x > max_val) stop(sprintf("%s must be <= %s.", name, format(max_val)))
  as.numeric(x)
}

.ks_validate_bool <- function(x, name) {
  if (!is.logical(x) || length(x) != 1L || is.na(x)) {
    stop(sprintf("%s must be a single non-NA logical value.", name))
  }
  x
}

.ks_validate_colnames <- function(x, name) {
  cn <- colnames(x)
  if (is.null(cn) || length(cn) == 0L || any(is.na(cn)) || any(!nzchar(trimws(cn))) ||
      any(cn != trimws(cn)) || anyDuplicated(cn) > 0L) {
    stop(sprintf("%s must have unique, non-NA, non-empty, whitespace-trimmed column names.", name))
  }
  cn
}

.ks_validate_numeric_df <- function(x, name, reference = TRUE) {
  if (!is.data.frame(x) || nrow(x) < 1L || ncol(x) < 1L) {
    stop(sprintf("%s must be a data.frame with at least one row and one feature column.", name))
  }
  cn <- .ks_validate_colnames(x, name)
  mat <- as.matrix(x[, cn, drop = FALSE])
  if (!is.numeric(mat) || is.logical(mat) || any(!is.finite(mat))) {
    stop(sprintf("%s feature columns must be finite numeric values; NA, NaN, Inf, logical, and non-numeric values are rejected.", name))
  }
  if (!reference) return(mat)
  if (nrow(mat) < 2L) stop(sprintf("%s requires at least two reference rows.", name))
  zero_var <- apply(mat, 2L, stats::sd) == 0
  if (any(zero_var)) {
    stop(sprintf("%s contains zero-variance feature(s): %s", name, paste(cn[zero_var], collapse = ", ")))
  }
  mat
}

.ks_validate_row_ids <- function(x, row_ids, name) {
  if (is.null(row_ids)) {
    rn <- rownames(x)
    if (!is.null(rn) && length(rn) == nrow(x) && all(!is.na(rn)) && all(nzchar(trimws(rn))) &&
        all(rn == trimws(rn)) && anyDuplicated(rn) == 0L) {
      return(as.character(rn))
    }
    return(sprintf("x%0*d", nchar(as.character(nrow(x))), seq_len(nrow(x))))
  }
  if (!is.character(row_ids) && !is.numeric(row_ids)) stop("row_ids must be character or finite numeric IDs.")
  ids <- as.character(row_ids)
  if (length(ids) != nrow(x) || any(is.na(ids)) || any(!nzchar(trimws(ids))) || any(ids != trimws(ids)) || anyDuplicated(ids) > 0L) {
    stop(sprintf("row_ids for %s must be unique, non-NA, non-empty, whitespace-trimmed, and length-matched.", name))
  }
  ids
}

.ks_pkg_version <- function(pkg) {
  if (!requireNamespace(pkg, quietly = TRUE)) return(NA_character_)
  as.character(utils::packageVersion(pkg))
}

run_kernelshap_shapviz_export <- function(
  model,
  x_background,
  x_explain,
  pred_fun,
  row_ids = NULL,
  feature_names = NULL,
  exact = NULL,
  hybrid_degree = NULL,
  m = NULL,
  tol = 0.005,
  max_iter = 100L,
  bg_n = 200L,
  seed = 123L,
  local_row = 1L,
  top_n = NULL
) {
  required_pkgs <- c("kernelshap", "shapviz")
  missing_pkgs <- required_pkgs[!vapply(required_pkgs, requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing_pkgs) > 0L) {
    stop(sprintf("Required package(s) unavailable: %s", paste(missing_pkgs, collapse = ", ")))
  }
  if (is.null(model)) stop("model must be an already fitted non-NULL model object.")
  if (!is.function(pred_fun)) stop("pred_fun must be a function with signature (object, newdata) returning one finite numeric output column.")

  bg_mat <- .ks_validate_numeric_df(x_background, "x_background")
  ex_mat <- .ks_validate_numeric_df(x_explain, "x_explain", reference = FALSE)
  bg_cn <- colnames(bg_mat)
  ex_cn <- colnames(ex_mat)
  if (!identical(bg_cn, ex_cn)) {
    stop("x_background and x_explain feature columns must be identical in names and order; reorder explicitly before calling.")
  }
  if (is.null(feature_names)) {
    feature_names <- ex_cn
  }
  if (!is.character(feature_names) || length(feature_names) != ncol(ex_mat) || any(is.na(feature_names)) ||
      any(!nzchar(trimws(feature_names))) || any(feature_names != trimws(feature_names)) || anyDuplicated(feature_names) > 0L) {
    stop("feature_names must be unique, non-empty, whitespace-trimmed, and length-matched to the feature matrix.")
  }
  if (!identical(feature_names, ex_cn)) {
    stop("feature_names must match x_explain column names exactly for this single-output export branch.")
  }
  row_ids <- .ks_validate_row_ids(x_explain, row_ids, "x_explain")

  tol <- .ks_validate_number(tol, "tol", min_val = 0)
  max_iter <- .ks_validate_int(max_iter, "max_iter", min_val = 1L)
  bg_n <- .ks_validate_int(bg_n, "bg_n", min_val = 2L)
  seed <- .ks_validate_int(seed, "seed")
  local_row <- .ks_validate_int(local_row, "local_row", min_val = 1L, max_val = nrow(x_explain))
  if (!is.null(exact)) exact <- .ks_validate_bool(exact, "exact")
  if (!is.null(hybrid_degree)) hybrid_degree <- .ks_validate_int(hybrid_degree, "hybrid_degree", min_val = 0L)
  if (!is.null(m)) m <- .ks_validate_int(m, "m", min_val = 1L)
  if (!is.null(top_n)) top_n <- .ks_validate_int(top_n, "top_n", min_val = 1L, max_val = ncol(ex_mat))

  ks_args <- list(
    object = model,
    X = x_explain,
    bg_X = x_background,
    pred_fun = pred_fun,
    feature_names = feature_names,
    bg_n = bg_n,
    tol = tol,
    max_iter = max_iter,
    parallel = FALSE,
    verbose = FALSE,
    seed = seed
  )
  if (!is.null(exact)) ks_args$exact <- exact
  if (!is.null(hybrid_degree)) ks_args$hybrid_degree <- hybrid_degree
  if (!is.null(m)) ks_args$m <- m

  ks <- do.call(kernelshap::kernelshap, ks_args)
  if (is.list(ks$S) && !is.data.frame(ks$S)) stop("pred_fun must return a single output.")
  S <- as.matrix(ks$S)
  if (nrow(S) != nrow(x_explain) || ncol(S) != ncol(ex_mat) || any(!is.finite(S))) {
    stop("kernelshap returned a non-finite or dimension-mismatched SHAP matrix.")
  }
  colnames(S) <- feature_names

  pred <- ks$predictions
  if (is.null(dim(pred))) pred <- matrix(as.numeric(pred), ncol = 1L)
  pred <- as.matrix(pred)
  if (ncol(pred) != 1L || nrow(pred) != nrow(x_explain) || any(!is.finite(pred))) {
    stop("This branch supports exactly one finite numeric prediction output per explained row; multi-output/class-matrix predictions must be reduced by pred_fun first.")
  }
  pred <- as.numeric(pred[, 1L])
  baseline <- as.numeric(ks$baseline)[1L]
  if (!is.finite(baseline)) stop("kernelshap returned a non-finite baseline.")
  reconstruction_error <- max(abs((baseline + rowSums(S)) - pred))
  if (!is.finite(reconstruction_error) || reconstruction_error > 1e-6) {
    stop(sprintf("SHAP additivity reconstruction failed: max_abs_error=%.8g (> 1e-6).", reconstruction_error))
  }

  shapviz_obj <- shapviz::shapviz(ks)

  shap_matrix <- data.frame(row_id = row_ids, S, check.names = FALSE, stringsAsFactors = FALSE)
  shap_long <- do.call(rbind, lapply(seq_len(nrow(S)), function(i) {
    data.frame(
      row_id = row_ids[i],
      row_index = i,
      feature = feature_names,
      feature_value = as.numeric(ex_mat[i, ]),
      shap_value = as.numeric(S[i, ]),
      stringsAsFactors = FALSE
    )
  }))

  mean_abs <- colMeans(abs(S))
  mean_signed <- colMeans(S)
  pct <- mean_abs / sum(mean_abs) * 100
  ord <- order(-mean_abs, feature_names, method = "radix")
  if (!is.null(top_n)) ord <- ord[seq_len(top_n)]
  summary_df <- data.frame(
    feature = feature_names[ord],
    mean_abs_shap = as.numeric(mean_abs[ord]),
    mean_signed_shap = as.numeric(mean_signed[ord]),
    percent_mean_abs = as.numeric(pct[ord]),
    stringsAsFactors = FALSE
  )

  local_vals <- as.numeric(S[local_row, ])
  local_features <- as.numeric(ex_mat[local_row, ])
  wf_ord <- order(-abs(local_vals), feature_names, method = "radix")
  waterfall_df <- data.frame(
    row_id = row_ids[local_row],
    waterfall_rank = seq_along(wf_ord),
    feature = feature_names[wf_ord],
    feature_value = local_features[wf_ord],
    shap_value = local_vals[wf_ord],
    direction = ifelse(local_vals[wf_ord] >= 0, "positive", "negative"),
    baseline = baseline,
    cumulative_effect = baseline + cumsum(local_vals[wf_ord]),
    prediction = pred[local_row],
    stringsAsFactors = FALSE
  )

  pos <- which(local_vals > 0)
  neg <- which(local_vals < 0)
  zero <- which(local_vals == 0)
  pos <- pos[order(-local_vals[pos], feature_names[pos], method = "radix")]
  neg <- neg[order(local_vals[neg], feature_names[neg], method = "radix")]
  zero <- zero[order(feature_names[zero], method = "radix")]
  force_ord <- c(pos, neg, zero)
  force_df <- data.frame(
    row_id = row_ids[local_row],
    force_rank = seq_along(force_ord),
    feature = feature_names[force_ord],
    feature_value = local_features[force_ord],
    shap_value = local_vals[force_ord],
    side = ifelse(local_vals[force_ord] > 0, "positive", ifelse(local_vals[force_ord] < 0, "negative", "zero")),
    baseline = baseline,
    prediction = pred[local_row],
    stringsAsFactors = FALSE
  )

  params_used <- list(
    estimator = paste0("kernelshap_shapviz_single_output_", if (isTRUE(ks$exact)) "exact" else "sampling_hybrid"),
    estimator_scope = "single numeric model output; caller controls model training, split leakage, and output scale",
    kernelshap_version = .ks_pkg_version("kernelshap"),
    shapviz_version = .ks_pkg_version("shapviz"),
    r_version = R.version.string,
    seed = seed,
    n_background = nrow(x_background),
    n_explain = nrow(x_explain),
    n_features = ncol(ex_mat),
    bg_n = nrow(ks$bg_X),
    bg_n_requested = bg_n,
    bg_n_effective = nrow(ks$bg_X),
    background_source = "explicit bg_X",
    n_background_input = nrow(x_background),
    n_background_effective = nrow(ks$bg_X),
    exact = isTRUE(ks$exact),
    hybrid_degree = if (is.null(hybrid_degree)) "package_default" else hybrid_degree,
    m = if (is.null(m)) "package_default" else m,
    m_exact = if (is.null(ks$m_exact)) NA_integer_ else as.integer(ks$m_exact),
    prop_exact = if (is.null(ks$prop_exact)) NA_real_ else as.numeric(ks$prop_exact),
    tol = tol,
    max_iter = max_iter,
    local_row = local_row,
    top_n = if (is.null(top_n)) ncol(ex_mat) else top_n,
    reconstruction_max_abs_error = reconstruction_error,
    output_additivity_checked = TRUE,
    duplicate_row_ids_rejected = TRUE,
    finite_numeric_guard = TRUE
  )

  list(
    kernelshap_object = ks,
    shapviz_object = shapviz_obj,
    shap_matrix = shap_matrix,
    shap_long = shap_long,
    summary = summary_df,
    waterfall = waterfall_df,
    force = force_df,
    baseline = baseline,
    predictions = pred,
    reconstruction_error = reconstruction_error,
    params_used = params_used
  )
}
