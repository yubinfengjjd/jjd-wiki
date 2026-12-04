# nested_cv_ml_benchmark.R — Leak-free patient-level split, nested CV stability selection,
# multi-algorithm binary classification benchmark, fixed-direction ROC & frozen Youden threshold.
# Source paper: pmc13788201 (npj Precision Oncology 2026;10:452, Fig. 7A-P)
# Three-layer governance compliant:
# - Patient-level grouping enforced end-to-end across outer split, inner nested CV folds,
#   inner stability subsampling, inner cv.glmnet(foldid=...) tuning, and outer test
#   patient-cluster bootstrap CI (zero patient overlap across all splits).
# - Production defaults boot_B=1000L, rf_ntree=500L (tests override explicitly),
#   exposed xgb_nrounds/xgb_max_depth/xgb_eta, strict {0,1} binary label_col guard,
#   collision-proof internal columns (.__rwiki_y__), honest fallback counters, C-radix
#   ordering, and complete params_used receipt.

.make_patient_stratified_foldid <- function(pats, y, k_folds, seed) {
  pat_tbl <- unique(data.frame(pat = as.character(pats), lbl = as.integer(y), stringsAsFactors = FALSE))
  if (length(unique(pat_tbl$pat)) != nrow(pat_tbl)) {
    stop("Inconsistent binary labels detected for the same patient_id")
  }
  pat_tbl <- pat_tbl[order(pat_tbl$pat, method = "radix"), , drop = FALSE]
  n_c0 <- sum(pat_tbl$lbl == 0L)
  n_c1 <- sum(pat_tbl$lbl == 1L)
  k_use <- as.integer(k_folds)
  if (n_c0 < k_use || n_c1 < k_use) {
    stop(sprintf(
      "Insufficient patients per class for patient-grouped %d-fold CV (class0=%d, class1=%d)",
      k_use, n_c0, n_c1
    ))
  }
  set.seed(as.integer(seed))
  pat_fold <- integer(nrow(pat_tbl))
  names(pat_fold) <- pat_tbl$pat
  for (cl in c(0L, 1L)) {
    ids <- pat_tbl$pat[pat_tbl$lbl == cl]
    ids <- sample(ids, length(ids))
    pat_fold[ids] <- ((seq_along(ids) - 1L) %% k_use) + 1L
  }
  unname(as.integer(pat_fold[as.character(pats)]))
}

run_nested_cv_ml_benchmark <- function(data_df,
                                       patient_col = "patient_id",
                                       label_col = "label",
                                       train_frac = 0.70,
                                       k_folds = 5L,
                                       stab_iters = 200L,
                                       stab_frac = 0.80,
                                       stab_min_rate = 0.60,
                                       algos = c("Ridge", "Lasso", "Enet[alpha=0.5]",
                                                 "glmBoost", "RF", "LDA", "NaiveBayes",
                                                 "XGBoost", "glmBoost+RF"),
                                       boot_B = 1000L,
                                       seed = 42L,
                                       rf_ntree = 500L,
                                       xgb_nrounds = 40L,
                                       xgb_max_depth = 3L,
                                       xgb_eta = 0.1) {
  for (pkg in c("glmnet", "randomForest", "xgboost", "pROC", "MASS", "mboost", "naivebayes")) {
    if (!requireNamespace(pkg, quietly = TRUE)) stop("Missing required R package: ", pkg)
  }
  if (!is.data.frame(data_df) || nrow(data_df) < 10L) stop("data_df must be a non-empty data.frame with >= 10 rows")
  if (!all(c(patient_col, label_col) %in% colnames(data_df))) {
    stop("Missing required column(s): ", paste(setdiff(c(patient_col, label_col), colnames(data_df)), collapse = ", "))
  }
  if (!is.numeric(train_frac) || length(train_frac) != 1L || !is.finite(train_frac) || train_frac <= 0.1 || train_frac >= 0.9) {
    stop("train_frac must be a finite numeric value in (0.1, 0.9)")
  }
  for (nm in c("k_folds", "stab_iters", "boot_B", "rf_ntree", "xgb_nrounds", "xgb_max_depth")) {
    v <- get(nm)
    if (!is.numeric(v) || length(v) != 1L || !is.finite(v) || v < 1 || v != floor(v)) {
      stop(nm, " must be a positive integer")
    }
  }
  if (as.integer(k_folds) < 2L) stop("k_folds must be >= 2")
  if (!is.numeric(stab_frac) || length(stab_frac) != 1L || !is.finite(stab_frac) || stab_frac <= 0 || stab_frac >= 1) {
    stop("stab_frac must be in (0, 1)")
  }
  if (!is.numeric(stab_min_rate) || length(stab_min_rate) != 1L || !is.finite(stab_min_rate) || stab_min_rate <= 0 || stab_min_rate > 1) {
    stop("stab_min_rate must be in (0, 1]")
  }
  if (!is.numeric(xgb_eta) || length(xgb_eta) != 1L || !is.finite(xgb_eta) || xgb_eta <= 0 || xgb_eta > 1) {
    stop("xgb_eta must be in (0, 1]")
  }
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed)) stop("seed must be a finite integer")

  # Strict binary {0, 1} validation on label_col BEFORE integer coercion
  raw_y <- data_df[[label_col]]
  if (is.factor(raw_y) || is.character(raw_y)) {
    yc <- trimws(as.character(raw_y))
    if (anyNA(yc) || any(!(yc %in% c("0", "1")))) {
      stop(sprintf("label_col '%s' must be strictly binary {0, 1} with no NA", label_col))
    }
    y_all <- as.integer(yc)
  } else if (is.logical(raw_y)) {
    if (anyNA(raw_y)) stop(sprintf("label_col '%s' contains NA", label_col))
    y_all <- as.integer(raw_y)
  } else if (is.numeric(raw_y)) {
    if (any(!is.finite(raw_y)) || any(!(raw_y %in% c(0, 1)))) {
      stop(sprintf("label_col '%s' must be strictly binary {0, 1} with no NA/non-binary values", label_col))
    }
    y_all <- as.integer(raw_y)
  } else {
    stop(sprintf("label_col '%s' must be strictly binary {0, 1}", label_col))
  }
  if (length(unique(y_all)) < 2L) stop("label_col must contain both classes 0 and 1")

  pat_vec <- as.character(data_df[[patient_col]])
  if (anyNA(pat_vec) || any(!nzchar(trimws(pat_vec)))) {
    stop(sprintf("patient_col '%s' contains NA or blank values", patient_col))
  }

  feat_cols <- setdiff(colnames(data_df), c(patient_col, label_col))
  if (length(feat_cols) < 5L) stop("Need at least 5 feature columns")
  for (fc in feat_cols) {
    if (!is.numeric(data_df[[fc]])) stop("Feature column must be numeric: ", fc)
    if (any(is.infinite(data_df[[fc]]))) stop("Feature column contains +/-Inf: ", fc)
  }

  ## 1. Patient-level stratified outer split (strict zero patient overlap)
  pat_df <- unique(data.frame(pat = pat_vec, lbl = y_all, stringsAsFactors = FALSE))
  if (length(unique(pat_df$pat)) != nrow(pat_df)) {
    stop("Inconsistent binary labels detected for the same patient_id")
  }
  pat_df <- pat_df[order(pat_df$pat, method = "radix"), , drop = FALSE]

  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(as.integer(seed))
  train_pats <- unlist(lapply(c(0L, 1L), function(cl) {
    ids <- pat_df$pat[pat_df$lbl == cl]
    if (length(ids) < 2L) stop(sprintf("Class %d has fewer than 2 patients; cannot stratify split", cl))
    ids <- sample(ids, length(ids))
    n_tr <- max(1L, min(length(ids) - 1L, as.integer(floor(train_frac * length(ids)))))
    ids[seq_len(n_tr)]
  }))
  test_pats <- setdiff(pat_df$pat, train_pats)
  outer_patient_overlap <- length(intersect(train_pats, test_pats))
  stopifnot(outer_patient_overlap == 0L)

  tr_idx <- pat_vec %in% train_pats
  te_idx <- pat_vec %in% test_pats
  pat_tr <- pat_vec[tr_idx]
  pat_te <- pat_vec[te_idx]
  X_tr_raw <- as.matrix(data_df[tr_idx, feat_cols, drop = FALSE])
  y_tr <- y_all[tr_idx]
  X_te_raw <- as.matrix(data_df[te_idx, feat_cols, drop = FALSE])
  y_te <- y_all[te_idx]
  if (length(unique(y_tr)) < 2L || length(unique(y_te)) < 2L) {
    stop("Both train and test splits must contain both binary classes 0 and 1")
  }

  fit_scaler <- function(X) {
    med <- apply(X, 2, stats::median, na.rm = TRUE)
    X2 <- X
    for (j in seq_len(ncol(X2))) { nas <- is.na(X2[, j]); if (any(nas)) X2[nas, j] <- med[j] }
    list(med = med, mu = colMeans(X2), sd = apply(X2, 2, stats::sd))
  }
  apply_scaler <- function(X, sc) {
    X2 <- X
    for (j in seq_len(ncol(X2))) { nas <- is.na(X2[, j]); if (any(nas)) X2[nas, j] <- sc$med[j] }
    sd_s <- sc$sd; sd_s[!is.finite(sd_s) | sd_s == 0] <- 1
    scale(X2, center = sc$mu, scale = sd_s)
  }

  stability_fallback_folds <- 0L
  combo_fallback_events <- 0L
  glmnet_inner_max_overlap <- 0L

  ## Patient-clustered vectorized Rao score-test stability selection (strictly inside each training fold)
  stab_select <- function(Xz, y, pats, n_iter = stab_iters, frac = stab_frac, s = seed, count_fallback = TRUE) {
    set.seed(as.integer(s))
    u_pats <- sort(unique(as.character(pats)), method = "radix")
    pat_rows <- split(seq_along(y), as.character(pats))[u_pats]
    m_pats <- max(2L, as.integer(floor(frac * length(u_pats))))
    p <- ncol(Xz)
    cnt <- integer(p); names(cnt) <- colnames(Xz)
    for (b in seq_len(as.integer(n_iter))) {
      sel_p <- sample(u_pats, m_pats, replace = FALSE)
      ix <- unlist(pat_rows[sel_p], use.names = FALSE)
      ys <- y[ix]
      if (length(unique(ys)) < 2L) next
      xs <- Xz[ix, , drop = FALSE]
      p0 <- mean(ys)
      xc <- scale(xs, center = TRUE, scale = FALSE)
      U <- colSums(xc * (ys - p0))
      I <- p0 * (1 - p0) * colSums(xc^2) + 1e-12
      cnt <- cnt + as.integer(2 * stats::pnorm(-abs(U / sqrt(I))) < 0.05)
    }
    sel <- names(cnt[cnt >= floor(stab_min_rate * n_iter)])
    used_fb <- FALSE
    if (length(sel) < 5L) {
      used_fb <- TRUE
      if (isTRUE(count_fallback)) stability_fallback_folds <<- stability_fallback_folds + 1L
      ord_c <- order(-cnt, names(cnt), method = "radix")
      sel <- names(cnt)[ord_c][seq_len(min(10L, p))]
    }
    list(features = sel, fallback = used_fb)
  }

  ## Fixed ROC direction (controls=0 < cases=1; NEVER flip AUC < 0.5)
  auc_fixed <- function(y, prob) {
    ok <- !is.na(y) & !is.na(prob)
    if (is.null(prob) || sum(ok) < 5L || length(unique(prob[ok])) < 2L) return(NA_real_)
    as.numeric(pROC::auc(pROC::roc(y[ok], prob[ok], levels = c(0, 1), direction = "<", quiet = TRUE)))
  }
  youden_fixed <- function(y, prob) {
    ok <- !is.na(y) & !is.na(prob)
    if (is.null(prob) || sum(ok) < 5L || length(unique(prob[ok])) < 2L) return(0.5)
    r <- pROC::roc(y[ok], prob[ok], levels = c(0, 1), direction = "<", quiet = TRUE)
    fin <- is.finite(r$thresholds)
    as.numeric(r$thresholds[fin][which.max(r$sensitivities[fin] + r$specificities[fin] - 1)])
  }

  safe_df <- function(X, y = NULL) {
    d <- as.data.frame(X, check.names = FALSE)
    colnames(d) <- make.names(colnames(d), unique = TRUE)
    if (is.null(y)) d else data.frame(.__rwiki_y__ = y, d, check.names = FALSE)
  }

  make_glmnet_foldid <- function(pats, yv, fold_seed) {
    pt <- unique(data.frame(pat = as.character(pats), lbl = as.integer(yv), stringsAsFactors = FALSE))
    k_glm <- min(5L, sum(pt$lbl == 0L), sum(pt$lbl == 1L))
    if (k_glm < 3L) {
      stop(sprintf("Insufficient patients per class for patient-grouped cv.glmnet (min class patients=%d < 3)", k_glm))
    }
    fid <- .make_patient_stratified_foldid(pats, yv, k_glm, fold_seed)
    for (fk in seq_len(k_glm)) {
      ov <- length(intersect(pats[fid == fk], pats[fid != fk]))
      if (ov > glmnet_inner_max_overlap) glmnet_inner_max_overlap <<- ov
    }
    fid
  }

  fit_base <- function(algo, dtr, pats, tune_seed) {
    yv <- dtr[[".__rwiki_y__"]]
    X <- dtr[, setdiff(colnames(dtr), ".__rwiki_y__"), drop = FALSE]
    if (algo == "Ridge") {
      fid <- make_glmnet_foldid(pats, yv, tune_seed)
      glmnet::cv.glmnet(as.matrix(X), yv, family = "binomial", alpha = 0, foldid = fid)
    } else if (algo == "Lasso") {
      fid <- make_glmnet_foldid(pats, yv, tune_seed)
      glmnet::cv.glmnet(as.matrix(X), yv, family = "binomial", alpha = 1, foldid = fid)
    } else if (grepl("^Enet\\[alpha=", algo)) {
      a <- as.numeric(sub(".*alpha=([0-9.]+)\\]$", "\\1", algo))
      fid <- make_glmnet_foldid(pats, yv, tune_seed)
      glmnet::cv.glmnet(as.matrix(X), yv, family = "binomial", alpha = a, foldid = fid)
    } else if (algo == "glmBoost") {
      mboost::glmboost(.__rwiki_y__ ~ ., data = data.frame(.__rwiki_y__ = factor(yv, levels = c(0, 1)), X, check.names = FALSE),
                       family = mboost::Binomial())
    } else if (algo == "RF") {
      randomForest::randomForest(x = X, y = factor(yv, levels = c(0, 1)), ntree = as.integer(rf_ntree))
    } else if (algo == "LDA") {
      MASS::lda(x = X, grouping = factor(yv, levels = c(0, 1)))
    } else if (algo == "NaiveBayes") {
      naivebayes::naive_bayes(x = X, y = factor(yv, levels = c(0, 1)))
    } else if (algo == "XGBoost") {
      xgboost::xgb.train(
        params = list(objective = "binary:logistic", max_depth = as.integer(xgb_max_depth), eta = as.numeric(xgb_eta), nthread = 1L),
        data = xgboost::xgb.DMatrix(data = as.matrix(X), label = yv),
        nrounds = as.integer(xgb_nrounds),
        verbose = 0
      )
    } else stop("Unsupported algo: ", algo)
  }

  pred_base <- function(algo, model, xnew) {
    if (algo %in% c("Ridge", "Lasso") || grepl("^Enet\\[alpha=", algo)) {
      as.numeric(stats::predict(model, newx = as.matrix(xnew), s = "lambda.min", type = "response"))
    } else if (algo == "glmBoost") {
      as.numeric(stats::plogis(stats::predict(model, newdata = xnew)[, 1]))
    } else if (algo == "RF") {
      as.numeric(stats::predict(model, xnew, type = "prob")[, "1"])
    } else if (algo == "LDA") {
      as.numeric(stats::predict(model, xnew)$posterior[, "1"])
    } else if (algo == "NaiveBayes") {
      as.numeric(stats::predict(model, xnew, type = "prob")[, "1"])
    } else if (algo == "XGBoost") {
      as.numeric(stats::predict(model, xgboost::xgb.DMatrix(as.matrix(xnew))))
    } else stop("Unsupported algo: ", algo)
  }

  fit_combo <- function(combo, dtr, pats, tune_seed) {
    fnames <- setdiff(colnames(dtr), ".__rwiki_y__")
    if (grepl("\\+", combo)) {
      parts <- strsplit(combo, "\\+")[[1]]
      sel_m <- fit_base(parts[1], dtr, pats, tune_seed)
      cf <- stats::coef(sel_m, which = "")
      sg <- intersect(names(cf)[cf != 0], fnames)
      if (length(sg) < 2L) {
        combo_fallback_events <<- combo_fallback_events + 1L
        sg <- fnames
      }
      list(algo = parts[2], genes = sg, model = fit_base(parts[2], dtr[, c(".__rwiki_y__", sg), drop = FALSE], pats, tune_seed + 17L))
    } else {
      list(algo = combo, genes = fnames, model = fit_base(combo, dtr, pats, tune_seed))
    }
  }
  pred_combo <- function(fit, xnew) pred_base(fit$algo, fit$model, xnew[, fit$genes, drop = FALSE])

  ## 2. Patient-grouped nested k-fold CV strictly inside train
  k_folds <- as.integer(k_folds)
  inner_foldid <- .make_patient_stratified_foldid(pat_tr, y_tr, k_folds, as.integer(seed))
  inner_fold_overlaps <- integer(k_folds)

  oof <- matrix(NA_real_, nrow = length(y_tr), ncol = length(algos), dimnames = list(NULL, algos))
  fold_nfeat <- integer(k_folds)
  for (k in seq_len(k_folds)) {
    vi <- which(inner_foldid == k)
    ti <- which(inner_foldid != k)
    inner_fold_overlaps[k] <- length(intersect(pat_tr[ti], pat_tr[vi]))
    stopifnot(inner_fold_overlaps[k] == 0L)

    sc_k <- fit_scaler(X_tr_raw[ti, , drop = FALSE])
    Xti <- apply_scaler(X_tr_raw[ti, , drop = FALSE], sc_k)
    Xvi <- apply_scaler(X_tr_raw[vi, , drop = FALSE], sc_k)
    sg_res <- stab_select(Xti, y_tr[ti], pat_tr[ti], s = as.integer(seed) + k, count_fallback = TRUE)
    sg_k <- sg_res$features
    fold_nfeat[k] <- length(sg_k)
    dti <- safe_df(Xti[, sg_k, drop = FALSE], y_tr[ti])
    dvi <- safe_df(Xvi[, sg_k, drop = FALSE])
    for (a in algos) {
      t_seed <- as.integer(seed) + k * 100L + match(a, algos)
      set.seed(t_seed)
      oof[vi, a] <- pred_combo(fit_combo(a, dti, pat_tr[ti], t_seed), dvi)
    }
  }
  inner_max_patient_overlap <- as.integer(max(inner_fold_overlaps))
  stopifnot(inner_max_patient_overlap == 0L)

  oof_auc <- vapply(algos, function(a) auc_fixed(y_tr, oof[, a]), numeric(1))
  best_algo <- algos[which.max(replace(oof_auc, is.na(oof_auc), -Inf))]
  frozen_thr <- youden_fixed(y_tr, oof[, best_algo])

  ## 3. Refit on full train and evaluate on frozen test set with PATIENT-CLUSTER bootstrap CI
  sc_full <- fit_scaler(X_tr_raw)
  Xtr_z <- apply_scaler(X_tr_raw, sc_full)
  Xte_z <- apply_scaler(X_te_raw, sc_full)
  sg_full_res <- stab_select(Xtr_z, y_tr, pat_tr, s = as.integer(seed), count_fallback = FALSE)
  sg_full <- sg_full_res$features
  dtr_f <- safe_df(Xtr_z[, sg_full, drop = FALSE], y_tr)
  dte_f <- safe_df(Xte_z[, sg_full, drop = FALSE])

  bench_rows <- lapply(algos, function(a) {
    t_seed <- as.integer(seed) + 1000L + match(a, algos)
    set.seed(t_seed)
    f <- fit_combo(a, dtr_f, pat_tr, t_seed)
    p_tr <- pred_combo(f, dtr_f[, setdiff(colnames(dtr_f), ".__rwiki_y__"), drop = FALSE])
    p_te <- pred_combo(f, dte_f)
    data.frame(
      model = a,
      auc_nested_oof = oof_auc[a],
      auc_train = auc_fixed(y_tr, p_tr),
      auc_test = auc_fixed(y_te, p_te),
      stringsAsFactors = FALSE
    )
  })
  bench_df <- do.call(rbind, bench_rows)
  bench_df <- bench_df[order(-bench_df$auc_nested_oof, bench_df$model, method = "radix"), , drop = FALSE]
  rownames(bench_df) <- NULL

  best_seed <- as.integer(seed) + 1000L + match(best_algo, algos)
  set.seed(best_seed)
  best_fit <- fit_combo(best_algo, dtr_f, pat_tr, best_seed)
  p_te_best <- pred_combo(best_fit, dte_f)

  # Patient-cluster bootstrap: resample whole patients with replacement (never independent rows)
  te_pats_sorted <- sort(unique(pat_te), method = "radix")
  te_pat_rows <- split(seq_along(y_te), pat_te)[te_pats_sorted]
  set.seed(as.integer(seed))
  b_auc <- vapply(seq_len(as.integer(boot_B)), function(b) {
    sampled_pats <- sample(te_pats_sorted, length(te_pats_sorted), replace = TRUE)
    ix <- unlist(te_pat_rows[sampled_pats], use.names = FALSE)
    if (length(unique(y_te[ix])) < 2L) return(NA_real_)
    auc_fixed(y_te[ix], p_te_best[ix])
  }, numeric(1))
  ci <- stats::quantile(b_auc, c(0.025, 0.975), na.rm = TRUE)
  pred_cls <- as.integer(p_te_best >= frozen_thr)
  tp <- sum(pred_cls == 1L & y_te == 1L); fp <- sum(pred_cls == 1L & y_te == 0L)
  tn <- sum(pred_cls == 0L & y_te == 0L); fn <- sum(pred_cls == 0L & y_te == 1L)

  frozen_eval <- data.frame(
    best_model = best_algo,
    n_train = length(y_tr),
    n_test = length(y_te),
    n_patients_train = length(train_pats),
    n_patients_test = length(test_pats),
    patient_overlap = as.integer(outer_patient_overlap),
    outer_patient_overlap = as.integer(outer_patient_overlap),
    inner_max_patient_overlap = as.integer(inner_max_patient_overlap),
    bootstrap_unit = "patient",
    n_full_features = length(sg_full),
    frozen_youden_threshold = frozen_thr,
    roc_direction = "levels=c(0,1), direction='<' (fixed)",
    test_auroc = auc_fixed(y_te, p_te_best),
    test_auroc_lo = unname(ci[1]),
    test_auroc_hi = unname(ci[2]),
    test_sens = tp / max(1L, tp + fn),
    test_spec = tn / max(1L, tn + fp),
    test_acc = (tp + tn) / length(y_te),
    stringsAsFactors = FALSE
  )

  params_used <- list(
    patient_col = patient_col,
    label_col = label_col,
    train_frac = as.numeric(train_frac),
    k_folds = k_folds,
    stab_iters = as.integer(stab_iters),
    stab_frac = as.numeric(stab_frac),
    stab_min_rate = as.numeric(stab_min_rate),
    algos = as.character(algos),
    boot_B = as.integer(boot_B),
    bootstrap_unit = "patient",
    rf_ntree = as.integer(rf_ntree),
    xgb_nrounds = as.integer(xgb_nrounds),
    xgb_max_depth = as.integer(xgb_max_depth),
    xgb_eta = as.numeric(xgb_eta),
    seed = as.integer(seed),
    n_patients_total = nrow(pat_df),
    n_patients_train = length(train_pats),
    n_patients_test = length(test_pats),
    n_train = length(y_tr),
    n_test = length(y_te),
    n_features_input = length(feat_cols),
    patient_overlap = as.integer(outer_patient_overlap),
    outer_patient_overlap = as.integer(outer_patient_overlap),
    inner_max_patient_overlap = as.integer(inner_max_patient_overlap),
    glmnet_inner_max_patient_overlap = as.integer(glmnet_inner_max_overlap),
    stability_fallback_folds = as.integer(stability_fallback_folds),
    full_stability_fallback = isTRUE(sg_full_res$fallback),
    combo_fallback_events = as.integer(combo_fallback_events),
    best_model = best_algo,
    glmnet_version = as.character(utils::packageVersion("glmnet")),
    randomforest_version = as.character(utils::packageVersion("randomForest")),
    xgboost_version = as.character(utils::packageVersion("xgboost")),
    proc_version = as.character(utils::packageVersion("pROC")),
    estimator = "patient_grouped_nested_cv_stability_selection_binary_ml_benchmark"
  )

  list(
    benchmark = bench_df,
    frozen_eval = frozen_eval,
    fold_n_features = fold_nfeat,
    inner_fold_ids = inner_foldid,
    test_preds = data.frame(
      patient_id = pat_te,
      truth = y_te,
      prob = p_te_best,
      pred_class = pred_cls,
      stringsAsFactors = FALSE
    ),
    params_used = params_used
  )
}
