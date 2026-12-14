# LIME local tabular explanation wrapper.
#
# Scope: build a lime data-frame explainer from an explicitly supplied training
# feature matrix and fitted classifier/regressor, then export local linear
# feature weights for caller-selected rows. This branch is numeric-tabular and
# single-label; it does not train the explained model or choose data splits.

.lime_validate_scalar_string <- function(x, name) {
  if (!is.character(x) || length(x) != 1L || is.na(x) || !nzchar(trimws(x)) || x != trimws(x)) {
    stop(sprintf("%s must be a single non-NA, non-empty, whitespace-trimmed character value.", name))
  }
  x
}

.lime_validate_int <- function(x, name, min_val = NULL, max_val = NULL) {
  if (!is.numeric(x) || is.logical(x) || length(x) != 1L || !is.finite(x) || x != floor(x)) {
    stop(sprintf("%s must be a single finite integer value.", name))
  }
  x <- as.integer(x)
  if (!is.null(min_val) && x < min_val) stop(sprintf("%s must be >= %d.", name, as.integer(min_val)))
  if (!is.null(max_val) && x > max_val) stop(sprintf("%s must be <= %d.", name, as.integer(max_val)))
  x
}

.lime_validate_number <- function(x, name, min_val = NULL) {
  if (!is.numeric(x) || is.logical(x) || length(x) != 1L || !is.finite(x)) {
    stop(sprintf("%s must be a single finite numeric value.", name))
  }
  if (!is.null(min_val) && x < min_val) stop(sprintf("%s must be >= %s.", name, format(min_val)))
  as.numeric(x)
}

.lime_validate_bool <- function(x, name) {
  if (!is.logical(x) || length(x) != 1L || is.na(x)) {
    stop(sprintf("%s must be a single non-NA logical value.", name))
  }
  x
}

.lime_validate_numeric_df <- function(x, name, reference = TRUE) {
  if (!is.data.frame(x) || nrow(x) < 1L || ncol(x) < 1L) {
    stop(sprintf("%s must be a data.frame with at least one row and one feature column.", name))
  }
  cn <- colnames(x)
  if (is.null(cn) || any(is.na(cn)) || any(!nzchar(trimws(cn))) || any(cn != trimws(cn)) || anyDuplicated(cn) > 0L) {
    stop(sprintf("%s must have unique, non-empty, whitespace-trimmed column names.", name))
  }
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

.lime_validate_row_ids <- function(x, row_ids) {
  if (is.null(row_ids)) {
    rn <- rownames(x)
    if (!is.null(rn) && length(rn) == nrow(x) && all(!is.na(rn)) && all(nzchar(trimws(rn))) &&
        all(rn == trimws(rn)) && anyDuplicated(rn) == 0L) {
      return(as.character(rn))
    }
    return(sprintf("x%0*d", nchar(as.character(nrow(x))), seq_len(nrow(x))))
  }
  ids <- as.character(row_ids)
  if (length(ids) != nrow(x) || any(is.na(ids)) || any(!nzchar(trimws(ids))) || any(ids != trimws(ids)) || anyDuplicated(ids) > 0L) {
    stop("row_ids must be unique, non-NA, non-empty, whitespace-trimmed, and length-matched to x_explain.")
  }
  ids
}

.lime_pkg_version <- function(pkg) {
  if (!requireNamespace(pkg, quietly = TRUE)) return(NA_character_)
  as.character(utils::packageVersion(pkg))
}

run_lime_local_explanation <- function(
  model,
  x_train,
  x_explain,
  positive_label,
  row_ids = NULL,
  wrap_as_classifier = FALSE,
  model_class_labels = NULL,
  bin_continuous = TRUE,
  n_bins = 4L,
  quantile_bins = TRUE,
  use_density = TRUE,
  n_features = 10L,
  n_permutations = 1000L,
  feature_select = "auto",
  dist_fun = "gower",
  kernel_width = NULL,
  gower_pow = 1,
  seed = 123L
) {
  if (!requireNamespace("lime", quietly = TRUE)) stop("Required package unavailable: lime")
  if (is.null(model)) stop("model must be an already fitted non-NULL model object.")

  train_mat <- .lime_validate_numeric_df(x_train, "x_train")
  ex_mat <- .lime_validate_numeric_df(x_explain, "x_explain", reference = FALSE)
  if (!identical(colnames(train_mat), colnames(ex_mat))) {
    stop("x_train and x_explain feature columns must be identical in names and order; reorder explicitly before calling.")
  }
  positive_label <- .lime_validate_scalar_string(positive_label, "positive_label")
  row_ids <- .lime_validate_row_ids(x_explain, row_ids)
  wrap_as_classifier <- .lime_validate_bool(wrap_as_classifier, "wrap_as_classifier")
  bin_continuous <- .lime_validate_bool(bin_continuous, "bin_continuous")
  quantile_bins <- .lime_validate_bool(quantile_bins, "quantile_bins")
  use_density <- .lime_validate_bool(use_density, "use_density")
  n_bins <- .lime_validate_int(n_bins, "n_bins", min_val = 2L)
  n_features <- .lime_validate_int(n_features, "n_features", min_val = 1L, max_val = ncol(train_mat))
  n_permutations <- .lime_validate_int(n_permutations, "n_permutations", min_val = 100L)
  seed <- .lime_validate_int(seed, "seed")
  feature_select <- .lime_validate_scalar_string(feature_select, "feature_select")
  dist_fun <- .lime_validate_scalar_string(dist_fun, "dist_fun")
  gower_pow <- .lime_validate_number(gower_pow, "gower_pow", min_val = 0)
  if (!is.null(kernel_width)) kernel_width <- .lime_validate_number(kernel_width, "kernel_width", min_val = 0)

  model_use <- model
  if (wrap_as_classifier) {
    if (!is.character(model_class_labels) || length(model_class_labels) < 2L || any(is.na(model_class_labels)) ||
        any(!nzchar(trimws(model_class_labels))) || anyDuplicated(model_class_labels) > 0L) {
      stop("model_class_labels must contain at least two unique non-empty labels when wrap_as_classifier=TRUE.")
    }
    if (!(positive_label %in% model_class_labels)) {
      stop("positive_label must be present in model_class_labels.")
    }
    model_use <- lime::as_classifier(model, labels = model_class_labels)
  }

  explainer <- lime::lime(
    x_train,
    model_use,
    bin_continuous = bin_continuous,
    n_bins = n_bins,
    quantile_bins = quantile_bins,
    use_density = use_density
  )

  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(seed)
  x_explain_lime <- x_explain
  rownames(x_explain_lime) <- as.character(seq_len(nrow(x_explain_lime)))
  explanation <- lime::explain(
    x_explain_lime,
    explainer,
    labels = positive_label,
    n_features = n_features,
    n_permutations = n_permutations,
    feature_select = feature_select,
    dist_fun = dist_fun,
    kernel_width = kernel_width,
    gower_pow = gower_pow
  )
  explanation <- as.data.frame(explanation, stringsAsFactors = FALSE)
  required_cols <- c("model_type", "case", "label", "label_prob", "model_r2", "model_intercept",
                     "model_prediction", "feature", "feature_value", "feature_weight", "feature_desc")
  missing_cols <- setdiff(required_cols, colnames(explanation))
  if (length(missing_cols) > 0L) {
    stop(sprintf("lime explanation missing required column(s): %s", paste(missing_cols, collapse = ", ")))
  }
  if (nrow(explanation) != nrow(x_explain) * n_features) {
    stop(sprintf(
      "lime explanation row count mismatch: expected %d rows (%d cases x %d features), received %d.",
      nrow(x_explain) * n_features, nrow(x_explain), n_features, nrow(explanation)
    ))
  }
  numeric_cols <- c("label_prob", "model_r2", "model_intercept", "model_prediction", "feature_value", "feature_weight")
  for (nm in numeric_cols) {
    if (any(!is.finite(as.numeric(explanation[[nm]])))) {
      stop(sprintf("lime explanation column %s contains non-finite values.", nm))
    }
  }

  case_index <- as.integer(explanation$case)
  if (any(is.na(case_index)) || any(case_index < 1L) || any(case_index > nrow(x_explain))) {
    stop("lime explanation case indices are missing or out of range.")
  }
  explanation$row_index <- case_index
  explanation$row_id <- row_ids[case_index]
  explanation <- explanation[order(explanation$row_index, method = "radix"), , drop = FALSE]
  explanation$feature_rank_in_case <- ave(seq_len(nrow(explanation)), explanation$row_index, FUN = function(z) seq_along(z))

  local_weights <- explanation[, c(
    "row_id", "row_index", "feature_rank_in_case", "model_type", "case", "label", "label_prob",
    "model_r2", "model_intercept", "model_prediction", "feature", "feature_value",
    "feature_weight", "feature_desc"
  )]

  sign_summary <- do.call(rbind, lapply(split(seq_len(nrow(local_weights)), local_weights$row_index), function(ix) {
    data.frame(
      row_id = local_weights$row_id[ix[1L]],
      row_index = local_weights$row_index[ix[1L]],
      label = local_weights$label[ix[1L]],
      n_features = length(ix),
      n_positive_weight = sum(local_weights$feature_weight[ix] > 0),
      n_negative_weight = sum(local_weights$feature_weight[ix] < 0),
      sum_positive_weight = sum(local_weights$feature_weight[ix][local_weights$feature_weight[ix] > 0]),
      sum_negative_weight = sum(local_weights$feature_weight[ix][local_weights$feature_weight[ix] < 0]),
      model_r2 = local_weights$model_r2[ix[1L]],
      label_prob = local_weights$label_prob[ix[1L]],
      stringsAsFactors = FALSE
    )
  }))
  sign_summary <- sign_summary[order(sign_summary$row_index, method = "radix"), , drop = FALSE]

  params_used <- list(
    estimator = "lime_numeric_tabular_local_linear_explanation",
    estimator_scope = "single positive label; local surrogate only, not exact Shapley attribution or global model evidence",
    lime_version = .lime_pkg_version("lime"),
    r_version = R.version.string,
    model_class = paste(class(model), collapse = "|"),
    wrapped_as_classifier = wrap_as_classifier,
    model_class_labels = if (is.null(model_class_labels)) "not_declared" else paste(model_class_labels, collapse = "|"),
    positive_label = positive_label,
    seed = seed,
    n_train = nrow(x_train),
    n_explain = nrow(x_explain),
    n_features_total = ncol(train_mat),
    n_features_local = n_features,
    n_permutations = n_permutations,
    bin_continuous = bin_continuous,
    n_bins = n_bins,
    quantile_bins = quantile_bins,
    use_density = use_density,
    feature_select = feature_select,
    dist_fun = dist_fun,
    kernel_width = if (is.null(kernel_width)) "lime_default" else kernel_width,
    gower_pow = gower_pow,
    duplicate_row_ids_rejected = TRUE,
    finite_numeric_guard = TRUE
  )

  list(
    explainer = explainer,
    explanation = explanation,
    local_weights = local_weights,
    sign_summary = sign_summary,
    params_used = params_used
  )
}
