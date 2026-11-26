# nested_cv_ml_benchmark.R — Leak-free patient-level split, nested CV stability selection,
# multi-algorithm binary classification benchmark, fixed-direction ROC & frozen Youden threshold.
# Source paper: pmc13788201 (npj Precision Oncology 2026;10:452, Fig. 7A-P)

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
                                       boot_B = 200L,
                                       seed = 42L) {
  stopifnot(is.data.frame(data_df), all(c(patient_col, label_col) %in% colnames(data_df)))
  feat_cols <- setdiff(colnames(data_df), c(patient_col, label_col))
  stopifnot(length(feat_cols) >= 5L)

  ## 1. Patient-level stratified split (strict zero patient overlap)
  pat_df <- unique(data_df[, c(patient_col, label_col), drop = FALSE])
  stopifnot(length(unique(pat_df[[patient_col]])) == nrow(pat_df))
  set.seed(seed)
  train_pats <- unlist(lapply(c(0L, 1L), function(cl) {
    ids <- pat_df[[patient_col]][pat_df[[label_col]] == cl]
    ids <- sample(ids, length(ids))
    ids[seq_len(floor(train_frac * length(ids)))]
  }))
  test_pats <- setdiff(pat_df[[patient_col]], train_pats)
  stopifnot(length(intersect(train_pats, test_pats)) == 0L)

  tr_idx <- data_df[[patient_col]] %in% train_pats
  te_idx <- data_df[[patient_col]] %in% test_pats
  X_tr_raw <- as.matrix(data_df[tr_idx, feat_cols, drop = FALSE])
  y_tr <- as.integer(data_df[[label_col]][tr_idx])
  X_te_raw <- as.matrix(data_df[te_idx, feat_cols, drop = FALSE])
  y_te <- as.integer(data_df[[label_col]][te_idx])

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

  ## Vectorized Rao score-test stability selection (strictly inside each training fold)
  stab_select <- function(Xz, y, n_iter = stab_iters, frac = stab_frac, s = seed) {
    set.seed(s)
    n <- nrow(Xz); p <- ncol(Xz); m <- floor(frac * n)
    cnt <- integer(p); names(cnt) <- colnames(Xz)
    for (b in seq_len(n_iter)) {
      ix <- sample.int(n, m)
      xs <- Xz[ix, , drop = FALSE]; ys <- y[ix]
      p0 <- mean(ys)
      xc <- scale(xs, center = TRUE, scale = FALSE)
      U <- colSums(xc * (ys - p0))
      I <- p0 * (1 - p0) * colSums(xc^2) + 1e-12
      cnt <- cnt + as.integer(2 * stats::pnorm(-abs(U / sqrt(I))) < 0.05)
    }
    sel <- names(cnt[cnt >= floor(stab_min_rate * n_iter)])
    if (length(sel) < 5L) sel <- names(sort(cnt, decreasing = TRUE))[seq_len(min(10L, p))]
    sel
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
    if (is.null(y)) d else data.frame(y = y, d, check.names = FALSE)
  }

  fit_base <- function(algo, dtr) {
    yv <- dtr$y; X <- dtr[, -1, drop = FALSE]
    if (algo == "Ridge") {
      glmnet::cv.glmnet(as.matrix(X), yv, family = "binomial", alpha = 0, nfolds = 5)
    } else if (algo == "Lasso") {
      glmnet::cv.glmnet(as.matrix(X), yv, family = "binomial", alpha = 1, nfolds = 5)
    } else if (grepl("^Enet\\[alpha=", algo)) {
      a <- as.numeric(sub(".*alpha=([0-9.]+)\\]$", "\\1", algo))
      glmnet::cv.glmnet(as.matrix(X), yv, family = "binomial", alpha = a, nfolds = 5)
    } else if (algo == "glmBoost") {
      mboost::glmboost(y ~ ., data = data.frame(y = factor(yv, levels = c(0, 1)), X, check.names = FALSE),
                       family = mboost::Binomial())
    } else if (algo == "RF") {
      randomForest::randomForest(x = X, y = factor(yv, levels = c(0, 1)), ntree = 200)
    } else if (algo == "LDA") {
      MASS::lda(x = X, grouping = factor(yv, levels = c(0, 1)))
    } else if (algo == "NaiveBayes") {
      naivebayes::naive_bayes(x = X, y = factor(yv, levels = c(0, 1)))
    } else if (algo == "XGBoost") {
      xgboost::xgb.train(params = list(objective = "binary:logistic", max_depth = 3, eta = 0.1, nthread = 1),
                         data = xgboost::xgb.DMatrix(data = as.matrix(X), label = yv),
                         nrounds = 40, verbose = 0)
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

  fit_combo <- function(combo, dtr) {
    if (grepl("\\+", combo)) {
      parts <- strsplit(combo, "\\+")[[1]]
      sel_m <- fit_base(parts[1], dtr)
      cf <- stats::coef(sel_m, which = "")
      sg <- intersect(names(cf)[cf != 0], colnames(dtr)[-1])
      if (length(sg) < 2L) sg <- colnames(dtr)[-1]
      list(algo = parts[2], genes = sg, model = fit_base(parts[2], dtr[, c("y", sg), drop = FALSE]))
    } else {
      list(algo = combo, genes = colnames(dtr)[-1], model = fit_base(combo, dtr))
    }
  }
  pred_combo <- function(fit, xnew) pred_base(fit$algo, fit$model, xnew[, fit$genes, drop = FALSE])

  ## 2. Nested k-fold CV inside train only
  set.seed(seed)
  folds <- vector("list", k_folds)
  for (cl in c(0L, 1L)) {
    ix <- sample(which(y_tr == cl))
    for (i in seq_along(ix)) folds[[(i - 1L) %% k_folds + 1L]] <- c(folds[[(i - 1L) %% k_folds + 1L]], ix[i])
  }
  oof <- matrix(NA_real_, nrow = length(y_tr), ncol = length(algos), dimnames = list(NULL, algos))
  fold_nfeat <- integer(k_folds)
  for (k in seq_len(k_folds)) {
    vi <- folds[[k]]; ti <- setdiff(seq_len(length(y_tr)), vi)
    sc_k <- fit_scaler(X_tr_raw[ti, , drop = FALSE])
    Xti <- apply_scaler(X_tr_raw[ti, , drop = FALSE], sc_k)
    Xvi <- apply_scaler(X_tr_raw[vi, , drop = FALSE], sc_k)
    sg_k <- stab_select(Xti, y_tr[ti], s = seed + k)
    fold_nfeat[k] <- length(sg_k)
    dti <- safe_df(Xti[, sg_k, drop = FALSE], y_tr[ti])
    dvi <- safe_df(Xvi[, sg_k, drop = FALSE])
    for (a in algos) oof[vi, a] <- pred_combo(fit_combo(a, dti), dvi)
  }

  oof_auc <- vapply(algos, function(a) auc_fixed(y_tr, oof[, a]), numeric(1))
  best_algo <- algos[which.max(replace(oof_auc, is.na(oof_auc), -Inf))]
  frozen_thr <- youden_fixed(y_tr, oof[, best_algo])

  ## 3. Refit on full train and evaluate on frozen test set with bootstrap CI
  sc_full <- fit_scaler(X_tr_raw)
  Xtr_z <- apply_scaler(X_tr_raw, sc_full)
  Xte_z <- apply_scaler(X_te_raw, sc_full)
  sg_full <- stab_select(Xtr_z, y_tr, s = seed)
  dtr_f <- safe_df(Xtr_z[, sg_full, drop = FALSE], y_tr)
  dte_f <- safe_df(Xte_z[, sg_full, drop = FALSE])

  bench_rows <- lapply(algos, function(a) {
    f <- fit_combo(a, dtr_f)
    p_tr <- pred_combo(f, dtr_f[, -1, drop = FALSE])
    p_te <- pred_combo(f, dte_f)
    data.frame(model = a, auc_nested_oof = oof_auc[a],
               auc_train = auc_fixed(y_tr, p_tr),
               auc_test = auc_fixed(y_te, p_te),
               stringsAsFactors = FALSE)
  })
  bench_df <- do.call(rbind, bench_rows)
  bench_df <- bench_df[order(-bench_df$auc_nested_oof), ]

  best_fit <- fit_combo(best_algo, dtr_f)
  p_te_best <- pred_combo(best_fit, dte_f)
  set.seed(seed)
  b_auc <- vapply(seq_len(boot_B), function(b) {
    ix <- sample.int(length(y_te), length(y_te), replace = TRUE)
    if (length(unique(y_te[ix])) < 2L) return(NA_real_)
    auc_fixed(y_te[ix], p_te_best[ix])
  }, numeric(1))
  ci <- stats::quantile(b_auc, c(0.025, 0.975), na.rm = TRUE)
  pred_cls <- as.integer(p_te_best >= frozen_thr)
  tp <- sum(pred_cls == 1L & y_te == 1L); fp <- sum(pred_cls == 1L & y_te == 0L)
  tn <- sum(pred_cls == 0L & y_te == 0L); fn <- sum(pred_cls == 0L & y_te == 1L)

  frozen_eval <- data.frame(
    best_model = best_algo,
    n_train = length(y_tr), n_test = length(y_te),
    patient_overlap = length(intersect(train_pats, test_pats)),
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

  list(benchmark = bench_df, frozen_eval = frozen_eval,
       fold_n_features = fold_nfeat,
       test_preds = data.frame(patient_id = data_df[[patient_col]][te_idx],
                               truth = y_te, prob = p_te_best, pred_class = pred_cls,
                               stringsAsFactors = FALSE))
}
