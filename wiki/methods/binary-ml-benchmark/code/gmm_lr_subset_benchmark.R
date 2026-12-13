# Exhaustive subset binomial logistic regression (2^p - 1 models) with in-fold
# stratified K-fold CV exploratory ranking, locked pROC direction (<), dual full
# and in-fold EPV tracking, native mclust GMM clustering (dynamic top-mean cluster),
# OOF-frozen Youden threshold, and optional key-disjoint secondary replay.
#
# Statistical scope & anti-overclaim boundary:
# - Single-layer CV over all 2^p - 1 subsets is for EXPLORATORY ranking/selection only;
#   it does NOT provide an unbiased generalization estimate or valid OOF bootstrap CI
#   (wrap subset selection, GMM clustering, and thresholding inside an outer CV loop
#   when unbiased generalization estimation is required).
# - Cross-table ID disjointness checks string key non-overlap ONLY
#   (input_id_disjoint_only = TRUE, donor_independence_verified = FALSE); it NEVER
#   certifies biological donor independence across cohorts.

.gmmlr_radix_order <- function(x) {
  order(as.character(x), method = "radix")
}

.gmmlr_validate_strict_int <- function(val, name, min_val = NULL, max_val = NULL) {
  if (!is.numeric(val) || is.logical(val) || length(val) != 1L || !is.finite(val) || val != floor(val)) {
    stop(sprintf("%s must be a single finite integer value.", name))
  }
  iv <- as.integer(val)
  if (!is.null(min_val) && iv < min_val) {
    stop(sprintf("%s must be >= %d (received %d).", name, as.integer(min_val), iv))
  }
  if (!is.null(max_val) && iv > max_val) {
    stop(sprintf("%s must be <= %d (received %d).", name, as.integer(max_val), iv))
  }
  iv
}

.gmmlr_validate_strict_bool <- function(val, name) {
  if (!is.logical(val) || length(val) != 1L || is.na(val)) {
    stop(sprintf("%s must be a single non-NA logical TRUE/FALSE value.", name))
  }
  val
}

.gmmlr_validate_col_scalar <- function(val, name) {
  if (!is.character(val) || length(val) != 1L || is.na(val) || !nzchar(trimws(val)) || val != trimws(val)) {
    stop(sprintf("%s must be a single non-NA, non-empty, whitespace-trimmed column name.", name))
  }
  val
}

.gmmlr_validate_df_colnames <- function(df, df_name) {
  cn <- colnames(df)
  if (is.null(cn) || !is.character(cn) || length(cn) == 0L) {
    stop(sprintf("%s must have non-empty column names.", df_name))
  }
  if (any(is.na(cn)) || any(!nzchar(trimws(cn)))) {
    stop(sprintf("%s contains NA, empty, or whitespace-only column names.", df_name))
  }
  if (any(cn != trimws(cn))) {
    stop(sprintf("%s contains column names with leading or trailing whitespace.", df_name))
  }
  if (anyDuplicated(cn) > 0L) {
    dups <- unique(cn[duplicated(cn)])
    stop(sprintf("%s contains duplicate column names: %s", df_name, paste(dups, collapse = ", ")))
  }
  cn
}

.gmmlr_validate_ids <- function(ids_raw, label) {
  if (!is.null(dim(ids_raw)) || is.list(ids_raw)) {
    stop(sprintf("%s must be a 1D character or finite numeric vector.", label))
  }
  if (is.factor(ids_raw)) ids_raw <- as.character(ids_raw)
  if (!is.character(ids_raw) && !is.numeric(ids_raw)) {
    stop(sprintf("%s must be character or finite numeric IDs.", label))
  }
  if (is.numeric(ids_raw)) {
    if (any(is.na(ids_raw)) || any(!is.finite(ids_raw))) {
      stop(sprintf("%s contains NA, NaN, or non-finite (Inf/-Inf) numeric IDs.", label))
    }
  }
  ids <- as.character(ids_raw)
  if (any(is.na(ids)) || any(!nzchar(trimws(ids)))) {
    stop(sprintf("%s contains NA, empty, or whitespace-only IDs.", label))
  }
  if (any(ids != trimws(ids))) {
    stop(sprintf("%s contains IDs with leading or trailing whitespace; normalize explicitly before calling.", label))
  }
  if (anyDuplicated(ids) > 0L) {
    stop(sprintf("%s must contain unique IDs (duplicates detected).", label))
  }
  ids
}

.gmmlr_validate_binary <- function(y, arg_name = "label") {
  if (!is.null(dim(y)) || is.list(y) || is.factor(y) || is.character(y) || is.logical(y) || !is.numeric(y)) {
    stop(sprintf("%s must be a 1D numeric/integer vector containing strictly exact 0 or 1.", arg_name))
  }
  if (any(is.na(y)) || any(!is.finite(y))) {
    stop(sprintf("%s contains NA, NaN, or Inf values.", arg_name))
  }
  bad <- y[!(y == 0 | y == 1)]
  if (length(bad) > 0L) {
    stop(sprintf("%s must contain strictly exact 0/1 values.", arg_name))
  }
  as.integer(y)
}

.gmmlr_stratified_folds <- function(y, n_folds, seed) {
  set.seed(seed)
  folds <- integer(length(y))
  for (cls in c(0L, 1L)) {
    idx <- which(y == cls)
    if (length(idx) < n_folds) {
      stop(sprintf("Class %d has only %d samples (< n_folds=%d).", cls, length(idx), n_folds))
    }
    perm <- idx[sample.int(length(idx))]
    folds[perm] <- rep(seq_len(n_folds), length.out = length(perm))
  }
  folds
}

.gmmlr_locked_auc <- function(y, prob) {
  if (length(unique(y)) < 2L || any(!is.finite(prob))) return(NA_real_)
  r <- suppressMessages(pROC::roc(
    response = y,
    predictor = as.numeric(prob),
    levels = c(0L, 1L),
    direction = "<",
    quiet = TRUE
  ))
  as.numeric(pROC::auc(r))
}

.gmmlr_youden_threshold <- function(y, prob) {
  r <- suppressMessages(pROC::roc(
    response = y,
    predictor = as.numeric(prob),
    levels = c(0L, 1L),
    direction = "<",
    quiet = TRUE
  ))
  coords_df <- pROC::coords(r, x = "all", ret = c("threshold", "sensitivity", "specificity"), transpose = FALSE)
  coords_df <- coords_df[is.finite(coords_df$threshold), , drop = FALSE]
  if (nrow(coords_df) == 0L) return(0.5)
  j_val <- coords_df$sensitivity + coords_df$specificity - 1
  best_idx <- which.max(j_val)
  as.numeric(coords_df$threshold[best_idx[1L]])
}

.gmmlr_fit_predict_glm <- function(x_tr, y_tr, x_va, scale_in_fold = TRUE) {
  if (scale_in_fold) {
    mu <- colMeans(x_tr)
    sdv <- apply(x_tr, 2L, stats::sd)
    sdv[!is.finite(sdv) | sdv == 0] <- 1.0
    x_tr_use <- sweep(sweep(x_tr, 2L, mu, "-"), 2L, sdv, "/")
    x_va_use <- sweep(sweep(x_va, 2L, mu, "-"), 2L, sdv, "/")
  } else {
    mu <- rep(0.0, ncol(x_tr))
    sdv <- rep(1.0, ncol(x_tr))
    x_tr_use <- x_tr
    x_va_use <- x_va
  }
  df_tr <- as.data.frame(x_tr_use, check.names = FALSE)
  # Dynamic collision-safe internal response column name
  resp_col <- ".gmmlr_y_bin_internal"
  while (resp_col %in% colnames(df_tr)) {
    resp_col <- paste0(resp_col, "_x")
  }
  df_tr[[resp_col]] <- y_tr
  df_va <- as.data.frame(x_va_use, check.names = FALSE)
  form <- stats::as.formula(paste(sprintf("`%s` ~ .", resp_col)))
  fit <- suppressWarnings(stats::glm(form, data = df_tr, family = stats::binomial()))
  prob <- suppressWarnings(as.numeric(stats::predict(fit, newdata = df_va, type = "response")))
  list(
    fit = fit,
    prob = prob,
    converged = isTRUE(fit$converged) && all(is.finite(prob)),
    center = mu,
    scale = sdv
  )
}

run_gmm_lr_subset_benchmark <- function(
  train_df,
  id_col = "sample_id",
  label_col = "label",
  feature_cols = NULL,
  external_df = NULL,
  n_folds = 5L,
  max_features = 12L,
  scale_in_fold = TRUE,
  gmm_space = c("auc_1d", "n_features_auc_2d"),
  epv_threshold = 10,
  seed = 123L
) {
  if (!requireNamespace("mclust", quietly = TRUE)) {
    stop("Package 'mclust' is required.")
  }
  if (!("package:mclust" %in% search())) {
    suppressPackageStartupMessages(library(mclust))
  }
  if (!requireNamespace("pROC", quietly = TRUE)) {
    stop("Package 'pROC' is required.")
  }
  gmm_space <- match.arg(gmm_space)

  # Strict parameter type validation (no silent truncation or coercion)
  id_col <- .gmmlr_validate_col_scalar(id_col, "id_col")
  label_col <- .gmmlr_validate_col_scalar(label_col, "label_col")
  if (identical(id_col, label_col)) {
    stop("id_col and label_col must be distinct column names.")
  }
  n_folds <- .gmmlr_validate_strict_int(n_folds, "n_folds", min_val = 2L)
  max_features <- .gmmlr_validate_strict_int(max_features, "max_features", min_val = 2L, max_val = 14L)
  scale_in_fold <- .gmmlr_validate_strict_bool(scale_in_fold, "scale_in_fold")
  seed <- .gmmlr_validate_strict_int(seed, "seed")
  if (!is.numeric(epv_threshold) || is.logical(epv_threshold) || length(epv_threshold) != 1L ||
      !is.finite(epv_threshold) || epv_threshold <= 0) {
    stop("epv_threshold must be a single finite positive number.")
  }

  if (!is.data.frame(train_df) || nrow(train_df) < 6L) {
    stop("train_df must be a data.frame with at least 6 rows.")
  }
  tr_cn <- .gmmlr_validate_df_colnames(train_df, "train_df")
  if (!(id_col %in% tr_cn) || !(label_col %in% tr_cn)) {
    stop("train_df must contain both id_col and label_col.")
  }

  tr_ids_raw <- .gmmlr_validate_ids(train_df[[id_col]], "train_df id_col")

  if (is.null(feature_cols)) {
    feature_cols <- setdiff(tr_cn, c(id_col, label_col))
  } else {
    if (!is.character(feature_cols) || length(feature_cols) == 0L ||
        any(is.na(feature_cols)) || any(!nzchar(trimws(feature_cols))) ||
        any(feature_cols != trimws(feature_cols))) {
      stop("feature_cols must be a character vector of non-NA, non-empty, whitespace-trimmed column names.")
    }
  }
  if (length(feature_cols) < 2L) {
    stop("At least 2 feature_cols are required for subset benchmarking.")
  }
  if (anyDuplicated(feature_cols) > 0L) {
    stop("feature_cols must not contain duplicate column names.")
  }
  if (any(feature_cols %in% c(id_col, label_col))) {
    forbidden <- intersect(feature_cols, c(id_col, label_col))
    stop(sprintf(
      "feature_cols must be strictly disjoint from id_col and label_col (rejected forbidden feature(s): %s).",
      paste(forbidden, collapse = ", ")
    ))
  }
  if (!all(feature_cols %in% tr_cn)) {
    missing_f <- setdiff(feature_cols, tr_cn)
    stop(sprintf("train_df is missing feature_cols: %s", paste(missing_f, collapse = ", ")))
  }
  if (length(feature_cols) > max_features) {
    stop(sprintf(
      "Number of candidate features (%d) exceeds max_features (%d) cap to avoid 2^p combinatorial explosion.",
      length(feature_cols), max_features
    ))
  }

  # Canonicalize row & feature order (radix = locale-independent, key/col-shuffle invariant)
  row_ord <- .gmmlr_radix_order(tr_ids_raw)
  feat_canon <- feature_cols[.gmmlr_radix_order(feature_cols)]
  tr_canon <- train_df[row_ord, , drop = FALSE]
  tr_ids <- tr_ids_raw[row_ord]
  y_tr <- .gmmlr_validate_binary(tr_canon[[label_col]], label_col)

  x_tr_mat <- as.matrix(tr_canon[, feat_canon, drop = FALSE])
  if (!is.numeric(x_tr_mat) || is.logical(x_tr_mat) || any(!is.finite(x_tr_mat))) {
    stop("train_df feature columns must be finite numeric values.")
  }
  feat_sds <- apply(x_tr_mat, 2L, stats::sd)
  if (any(!is.finite(feat_sds) | feat_sds == 0)) {
    bad_f <- feat_canon[!is.finite(feat_sds) | feat_sds == 0]
    stop(sprintf("Zero-variance features in train_df: %s", paste(bad_f, collapse = ", ")))
  }

  # Validate optional secondary replay cohort strictly BEFORE any modeling
  has_ext <- !is.null(external_df)
  n_ext_in <- 0L
  if (has_ext) {
    if (!is.data.frame(external_df) || nrow(external_df) < 4L) {
      stop("external_df must be a data.frame with at least 4 rows.")
    }
    ext_cn <- .gmmlr_validate_df_colnames(external_df, "external_df")
    if (!(id_col %in% ext_cn) || !(label_col %in% ext_cn)) {
      stop("external_df must contain both id_col and label_col.")
    }
    if (!all(feat_canon %in% ext_cn)) {
      missing_ef <- setdiff(feat_canon, ext_cn)
      stop(sprintf("external_df is missing candidate feature_cols: %s", paste(missing_ef, collapse = ", ")))
    }
    ext_ids_raw <- .gmmlr_validate_ids(external_df[[id_col]], "external_df id_col")
    overlap_ids <- intersect(tr_ids, ext_ids_raw)
    if (length(overlap_ids) > 0L) {
      stop(sprintf("Input ID overlap detected: %d overlapping IDs between train_df and external_df.", length(overlap_ids)))
    }
    ext_ord <- .gmmlr_radix_order(ext_ids_raw)
    ext_canon <- external_df[ext_ord, , drop = FALSE]
    ext_ids <- ext_ids_raw[ext_ord]
    y_ext <- .gmmlr_validate_binary(ext_canon[[label_col]], paste0("external_df$", label_col))
    # Strictly extract ONLY feat_canon (disjoint from id_col & label_col)
    x_ext_mat <- as.matrix(ext_canon[, feat_canon, drop = FALSE])
    if (!is.numeric(x_ext_mat) || is.logical(x_ext_mat) || any(!is.finite(x_ext_mat))) {
      stop("external_df feature columns must be finite numeric values.")
    }
    n_ext_in <- nrow(ext_canon)
  }

  # Stratified K-fold split on training set + exact full and min in-fold minority counts
  folds <- .gmmlr_stratified_folds(y_tr, n_folds = n_folds, seed = seed)
  min_class_full <- min(sum(y_tr == 0L), sum(y_tr == 1L))
  min_class_in_fold <- min(vapply(seq_len(n_folds), function(f) {
    yf <- y_tr[folds != f]
    min(sum(yf == 0L), sum(yf == 1L))
  }, integer(1L)))

  subsets <- unlist(
    lapply(seq_along(feat_canon), function(k) utils::combn(feat_canon, k, simplify = FALSE)),
    recursive = FALSE
  )
  n_models <- length(subsets)

  model_rows <- vector("list", n_models)
  oof_probs_list <- vector("list", n_models)

  for (m_idx in seq_len(n_models)) {
    sub_feats <- subsets[[m_idx]]
    k_f <- length(sub_feats)
    oof_p <- rep(NA_real_, length(y_tr))
    all_conv <- TRUE
    for (f in seq_len(n_folds)) {
      tr_mask <- folds != f
      va_mask <- folds == f
      fp <- .gmmlr_fit_predict_glm(
        x_tr = x_tr_mat[tr_mask, sub_feats, drop = FALSE],
        y_tr = y_tr[tr_mask],
        x_va = x_tr_mat[va_mask, sub_feats, drop = FALSE],
        scale_in_fold = scale_in_fold
      )
      oof_p[va_mask] <- fp$prob
      if (!fp$converged) all_conv <- FALSE
    }
    oof_auc <- if (all_conv) .gmmlr_locked_auc(y_tr, oof_p) else NA_real_
    epv_full <- min_class_full / k_f
    epv_in_fold <- min_class_in_fold / k_f
    oof_probs_list[[m_idx]] <- oof_p
    model_rows[[m_idx]] <- data.frame(
      model_id = m_idx,
      n_features = k_f,
      features = paste(sub_feats, collapse = "+"),
      oof_selection_auc = oof_auc,
      epv_full = epv_full,
      epv_in_fold_min = epv_in_fold,
      epv_full_below_threshold = epv_full < epv_threshold,
      epv_in_fold_below_threshold = epv_in_fold < epv_threshold,
      converged = all_conv && is.finite(oof_auc),
      gmm_cluster = NA_integer_,
      stringsAsFactors = FALSE
    )
  }

  model_table <- do.call(rbind, model_rows)
  conv_idx <- which(model_table$converged)
  if (length(conv_idx) < 3L) {
    stop("Fewer than 3 subset models converged; cannot fit mclust GMM.")
  }

  # Native mclust::Mclust clustering on converged model OOF selection AUCs
  set.seed(seed)
  if (identical(gmm_space, "auc_1d")) {
    gmm_input <- model_table$oof_selection_auc[conv_idx]
  } else {
    gmm_input <- as.matrix(model_table[conv_idx, c("n_features", "oof_selection_auc"), drop = FALSE])
  }
  gmm_bic <- suppressMessages(mclust::mclustBIC(gmm_input, verbose = FALSE))
  gmm_fit <- suppressMessages(mclust::Mclust(gmm_input, x = gmm_bic, verbose = FALSE))
  if (is.null(gmm_fit) || is.null(gmm_fit$classification)) {
    stop("mclust::Mclust failed to converge on model OOF AUC distribution.")
  }

  raw_cl <- as.integer(gmm_fit$classification)
  cl_means <- tapply(model_table$oof_selection_auc[conv_idx], raw_cl, mean)
  cl_ord <- order(as.numeric(cl_means), as.integer(names(cl_means)))
  cl_map <- stats::setNames(seq_along(cl_ord), names(cl_means)[cl_ord])
  canon_cl <- as.integer(cl_map[as.character(raw_cl)])
  model_table$gmm_cluster[conv_idx] <- canon_cl
  gmm_G <- length(cl_ord)
  top_cluster <- gmm_G

  # Select best exploratory model from top-mean GMM cluster (tie-break: smallest n_features, then radix features)
  cand_idx <- which(model_table$gmm_cluster == top_cluster)
  cand_sub <- model_table[cand_idx, , drop = FALSE]
  win_ord <- order(-cand_sub$oof_selection_auc, cand_sub$n_features, cand_sub$features, method = "radix")
  best_row <- cand_sub[win_ord[1L], , drop = FALSE]
  best_model_id <- best_row$model_id[1L]
  best_feats <- subsets[[best_model_id]]
  best_oof_prob <- oof_probs_list[[best_model_id]]
  youden_thr <- .gmmlr_youden_threshold(y_tr, best_oof_prob)

  # Refit winning model on full training set (scaling parameters frozen from train_df only)
  full_fit_res <- .gmmlr_fit_predict_glm(
    x_tr = x_tr_mat[, best_feats, drop = FALSE],
    y_tr = y_tr,
    x_va = x_tr_mat[, best_feats, drop = FALSE],
    scale_in_fold = scale_in_fold
  )
  train_apparent_auc <- .gmmlr_locked_auc(y_tr, full_fit_res$prob)
  oof_sel_auc <- .gmmlr_locked_auc(y_tr, best_oof_prob)

  # NOTE: No bootstrap CI is computed on single-layer OOF selection probabilities or
  # unverified secondary replay cohorts to prevent misleading generalization claims.
  eval_rows <- list(
    data.frame(
      cohort = "train_oof_selection",
      evaluation_role = "exploratory_single_layer_cv_selection_only",
      n_samples = length(y_tr),
      n_pos = sum(y_tr == 1L),
      n_neg = sum(y_tr == 0L),
      auc = oof_sel_auc,
      auc_ci_low = NA_real_,
      auc_ci_high = NA_real_,
      frozen_threshold = youden_thr,
      sensitivity = mean(best_oof_prob[y_tr == 1L] >= youden_thr),
      specificity = mean(best_oof_prob[y_tr == 0L] < youden_thr),
      stringsAsFactors = FALSE
    ),
    data.frame(
      cohort = "train_apparent",
      evaluation_role = "in_sample_refit_descriptive",
      n_samples = length(y_tr),
      n_pos = sum(y_tr == 1L),
      n_neg = sum(y_tr == 0L),
      auc = train_apparent_auc,
      auc_ci_low = NA_real_,
      auc_ci_high = NA_real_,
      frozen_threshold = youden_thr,
      sensitivity = mean(full_fit_res$prob[y_tr == 1L] >= youden_thr),
      specificity = mean(full_fit_res$prob[y_tr == 0L] < youden_thr),
      stringsAsFactors = FALSE
    )
  )

  external_preds <- NULL
  if (has_ext) {
    x_ext_sel <- x_ext_mat[, best_feats, drop = FALSE]
    if (scale_in_fold) {
      x_ext_use <- sweep(sweep(x_ext_sel, 2L, full_fit_res$center, "-"), 2L, full_fit_res$scale, "/")
    } else {
      x_ext_use <- x_ext_sel
    }
    ext_prob <- suppressWarnings(as.numeric(stats::predict(
      full_fit_res$fit,
      newdata = as.data.frame(x_ext_use, check.names = FALSE),
      type = "response"
    )))
    ext_auc <- .gmmlr_locked_auc(y_ext, ext_prob)
    eval_rows[[3L]] <- data.frame(
      cohort = "secondary_key_disjoint_replay",
      evaluation_role = "input_key_disjoint_replay_donor_independence_unverified",
      n_samples = length(y_ext),
      n_pos = sum(y_ext == 1L),
      n_neg = sum(y_ext == 0L),
      auc = ext_auc,
      auc_ci_low = NA_real_,
      auc_ci_high = NA_real_,
      frozen_threshold = youden_thr,
      sensitivity = mean(ext_prob[y_ext == 1L] >= youden_thr),
      specificity = mean(ext_prob[y_ext == 0L] < youden_thr),
      stringsAsFactors = FALSE
    )
    external_preds <- data.frame(
      sample_id = ext_ids,
      label = y_ext,
      pred_prob = ext_prob,
      pred_class = as.integer(ext_prob >= youden_thr),
      stringsAsFactors = FALSE
    )
  }

  eval_summary <- do.call(rbind, eval_rows)

  params_used <- list(
    version = "1.1.1",
    estimator = "Exhaustive_Subset_Logistic_CV_Mclust_GMM_Exploratory",
    id_col = id_col,
    label_col = label_col,
    candidate_features = feat_canon,
    n_train_input = nrow(train_df),
    n_train_effective = nrow(tr_canon),
    n_external_input = n_ext_in,
    n_external_effective = n_ext_in,
    n_features_input = length(feature_cols),
    n_features_effective = length(feat_canon),
    n_folds = n_folds,
    max_features = max_features,
    n_models_evaluated = n_models,
    n_models_converged = length(conv_idx),
    scale_in_fold = scale_in_fold,
    gmm_space = gmm_space,
    gmm_G = gmm_G,
    selected_cluster = top_cluster,
    selected_n_features = length(best_feats),
    selected_features = paste(best_feats, collapse = "+"),
    epv_full = best_row$epv_full[1L],
    epv_in_fold_min = best_row$epv_in_fold_min[1L],
    epv_full_below_threshold = isTRUE(best_row$epv_full_below_threshold[1L]),
    epv_in_fold_below_threshold = isTRUE(best_row$epv_in_fold_below_threshold[1L]),
    epv_threshold = epv_threshold,
    youden_threshold_oof = youden_thr,
    roc_direction = "<",
    oof_ci_omitted_reason = "Single-layer CV selection score; bootstrap CI omitted to avoid underestimating selection uncertainty.",
    input_id_disjoint_only = TRUE,
    donor_independence_verified = FALSE,
    seed = seed,
    mclust_version = as.character(utils::packageVersion("mclust")),
    proc_version = as.character(utils::packageVersion("pROC")),
    r_version = R.version.string
  )

  list(
    model_table = model_table,
    selected_model = best_row,
    eval_summary = eval_summary,
    secondary_predictions = external_preds,
    params_used = params_used
  )
}
