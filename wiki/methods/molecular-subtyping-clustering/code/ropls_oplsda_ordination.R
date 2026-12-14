# ropls OPLS-DA supervised ordination wrapper.
#
# Scope: fit one binary-class ropls::opls model on an already prepared numeric
# sample x feature matrix and export predictive/orthogonal scores, VIP values,
# loadings, and model diagnostics. This function does not impute, batch-correct,
# select discriminatory features, or estimate generalization performance.

.opls_validate_scalar_string <- function(x, name) {
  if (!is.character(x) || length(x) != 1L || is.na(x) || !nzchar(trimws(x)) || x != trimws(x)) {
    stop(sprintf("%s must be a single non-NA, non-empty, whitespace-trimmed character value.", name))
  }
  x
}

.opls_validate_int <- function(x, name, min_val = NULL, max_val = NULL) {
  if (!is.numeric(x) || is.logical(x) || length(x) != 1L || !is.finite(x) || x != floor(x)) {
    stop(sprintf("%s must be a single finite integer value.", name))
  }
  x <- as.integer(x)
  if (!is.null(min_val) && x < min_val) stop(sprintf("%s must be >= %d.", name, as.integer(min_val)))
  if (!is.null(max_val) && x > max_val) stop(sprintf("%s must be <= %d.", name, as.integer(max_val)))
  x
}

.opls_validate_bool <- function(x, name) {
  if (!is.logical(x) || length(x) != 1L || is.na(x)) {
    stop(sprintf("%s must be a single non-NA logical value.", name))
  }
  x
}

.opls_pkg_version <- function(pkg) {
  if (!requireNamespace(pkg, quietly = TRUE)) return(NA_character_)
  as.character(utils::packageVersion(pkg))
}

run_ropls_oplsda_ordination <- function(
  x_df,
  sample_id_col = "sample_id",
  group_col = "group",
  feature_cols = NULL,
  predI = 1L,
  orthoI = 1L,
  scaleC = c("none", "center", "pareto", "standard"),
  crossvalI = 7L,
  permI = 0L,
  seed = 123L
) {
  if (!requireNamespace("ropls", quietly = TRUE)) stop("Required package unavailable: ropls")
  suppressPackageStartupMessages(library(ropls))
  scaleC <- match.arg(scaleC)

  sample_id_col <- .opls_validate_scalar_string(sample_id_col, "sample_id_col")
  group_col <- .opls_validate_scalar_string(group_col, "group_col")
  predI <- .opls_validate_int(predI, "predI", min_val = 1L, max_val = 2L)
  orthoI <- .opls_validate_int(orthoI, "orthoI", min_val = 1L, max_val = 10L)
  crossvalI <- .opls_validate_int(crossvalI, "crossvalI", min_val = 2L)
  permI <- .opls_validate_int(permI, "permI", min_val = 0L)
  seed <- .opls_validate_int(seed, "seed")

  if (!is.data.frame(x_df) || nrow(x_df) < 8L || ncol(x_df) < 4L) {
    stop("x_df must be a data.frame with at least eight samples and at least four columns including IDs/group.")
  }
  cn <- colnames(x_df)
  if (is.null(cn) || any(is.na(cn)) || any(!nzchar(trimws(cn))) || any(cn != trimws(cn)) || anyDuplicated(cn) > 0L) {
    stop("x_df must have unique, non-empty, whitespace-trimmed column names.")
  }
  if (!(sample_id_col %in% cn) || !(group_col %in% cn)) stop("x_df must contain both sample_id_col and group_col.")
  if (identical(sample_id_col, group_col)) stop("sample_id_col and group_col must be distinct.")
  if (is.null(feature_cols)) feature_cols <- setdiff(cn, c(sample_id_col, group_col))
  if (!is.character(feature_cols) || length(feature_cols) < 2L || any(is.na(feature_cols)) || anyDuplicated(feature_cols) > 0L) {
    stop("feature_cols must contain at least two unique column names.")
  }
  missing_cols <- setdiff(feature_cols, cn)
  if (length(missing_cols) > 0L) stop(sprintf("x_df missing feature_cols: %s", paste(missing_cols, collapse = ", ")))
  if (any(feature_cols %in% c(sample_id_col, group_col))) stop("feature_cols must be disjoint from sample_id_col and group_col.")

  sample_ids <- as.character(x_df[[sample_id_col]])
  if (any(is.na(sample_ids)) || any(!nzchar(trimws(sample_ids))) || any(sample_ids != trimws(sample_ids)) || anyDuplicated(sample_ids) > 0L) {
    stop("sample_id_col must contain unique, non-NA, non-empty, whitespace-trimmed sample IDs.")
  }
  group_raw <- as.character(x_df[[group_col]])
  if (any(is.na(group_raw)) || any(!nzchar(trimws(group_raw))) || any(group_raw != trimws(group_raw))) {
    stop("group_col must contain non-NA, non-empty, whitespace-trimmed class labels.")
  }
  group_levels <- sort(unique(group_raw), method = "radix")
  if (length(group_levels) != 2L) {
    stop(sprintf("OPLS-DA branch requires exactly two classes; received %d.", length(group_levels)))
  }
  class_counts <- table(factor(group_raw, levels = group_levels))
  if (any(class_counts < crossvalI)) {
    stop(sprintf(
      "Each class must contain at least crossvalI=%d samples for the ropls cross-validation diagnostic; counts are %s.",
      crossvalI, paste(sprintf("%s=%d", names(class_counts), as.integer(class_counts)), collapse = ",")
    ))
  }
  y <- factor(group_raw, levels = group_levels)

  x <- as.matrix(x_df[, feature_cols, drop = FALSE])
  if (!is.numeric(x) || is.logical(x) || any(!is.finite(x))) {
    stop("feature_cols must contain finite numeric values; NA, NaN, Inf, logical, and non-numeric values are rejected.")
  }
  rownames(x) <- sample_ids
  zero_var <- apply(x, 2L, stats::sd) == 0
  if (any(zero_var)) {
    stop(sprintf("Zero-variance feature(s) rejected: %s", paste(feature_cols[zero_var], collapse = ", ")))
  }

  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(seed)
  fit <- ropls::opls(
    x = x,
    y = y,
    predI = predI,
    orthoI = orthoI,
    algoC = "default",
    crossvalI = crossvalI,
    log10L = FALSE,
    permI = permI,
    scaleC = scaleC,
    subset = NULL,
    plotSubC = NA,
    fig.pdfC = "none",
    info.txtC = "none"
  )

  score <- as.matrix(slot(fit, "scoreMN"))
  ortho_score <- if (orthoI > 0L) as.matrix(slot(fit, "orthoScoreMN")) else matrix(NA_real_, nrow = nrow(x), ncol = 0L)
  if (nrow(score) != nrow(x) || ncol(score) < predI || any(!is.finite(score))) {
    stop("ropls returned non-finite or dimension-mismatched predictive scores.")
  }
  if (orthoI > 0L && (nrow(ortho_score) != nrow(x) || ncol(ortho_score) < orthoI || any(!is.finite(ortho_score)))) {
    stop("ropls returned non-finite or dimension-mismatched orthogonal scores.")
  }

  scores <- data.frame(
    sample_id = sample_ids,
    group = group_raw,
    T1 = as.numeric(score[, 1L]),
    stringsAsFactors = FALSE
  )
  if (predI >= 2L) scores$T2 <- as.numeric(score[, 2L])
  if (orthoI >= 1L) scores$OrthoT1 <- as.numeric(ortho_score[, 1L])
  if (orthoI >= 2L) scores$OrthoT2 <- as.numeric(ortho_score[, 2L])

  vip <- as.numeric(slot(fit, "vipVn"))
  ortho_vip <- as.numeric(slot(fit, "orthoVipVn"))
  loading <- as.matrix(slot(fit, "loadingMN"))
  ortho_loading <- if (orthoI > 0L) as.matrix(slot(fit, "orthoLoadingMN")) else matrix(NA_real_, nrow = ncol(x), ncol = 0L)
  coef <- as.matrix(slot(fit, "coefficientMN"))
  if (length(vip) != ncol(x) || any(!is.finite(vip)) || nrow(loading) != ncol(x) || nrow(coef) != ncol(x)) {
    stop("ropls returned malformed VIP/loading/coefficient vectors.")
  }
  variable_metrics <- data.frame(
    feature = feature_cols,
    vip = vip,
    ortho_vip = if (length(ortho_vip) == ncol(x)) ortho_vip else NA_real_,
    loading_p1 = as.numeric(loading[, 1L]),
    ortho_loading_o1 = if (orthoI >= 1L) as.numeric(ortho_loading[, 1L]) else NA_real_,
    coefficient = as.numeric(coef[, 1L]),
    stringsAsFactors = FALSE
  )
  variable_metrics <- variable_metrics[order(-variable_metrics$vip, variable_metrics$feature, method = "radix"), , drop = FALSE]

  model_df <- as.data.frame(slot(fit, "modelDF"), stringsAsFactors = FALSE)
  model_df$component <- rownames(slot(fit, "modelDF"))
  model_df <- model_df[, c("component", setdiff(colnames(model_df), "component")), drop = FALSE]
  summary_df <- as.data.frame(slot(fit, "summaryDF"), stringsAsFactors = FALSE)
  summary_df$component <- rownames(slot(fit, "summaryDF"))
  summary_df <- summary_df[, c("component", setdiff(colnames(summary_df), "component")), drop = FALSE]

  params_used <- list(
    estimator = "ropls_oplsda_binary_supervised_ordination",
    estimator_scope = "single binary-class OPLS-DA ordination on caller-prepared matrix; no feature selection or independent generalization estimate",
    ropls_version = .opls_pkg_version("ropls"),
    r_version = R.version.string,
    seed = seed,
    n_samples = nrow(x),
    n_features = ncol(x),
    class_levels = paste(group_levels, collapse = "|"),
    class_counts = paste(sprintf("%s=%d", names(class_counts), as.integer(class_counts)), collapse = "|"),
    predI = predI,
    orthoI = orthoI,
    scaleC = scaleC,
    crossvalI = crossvalI,
    permI = permI,
    permutation_tests_disabled = permI == 0L,
    duplicate_sample_ids_rejected = TRUE,
    finite_numeric_guard = TRUE,
    zero_variance_features_rejected = TRUE
  )

  list(
    opls_object = fit,
    scores = scores,
    variable_metrics = variable_metrics,
    model_metrics = model_df,
    summary_metrics = summary_df,
    params_used = params_used
  )
}
