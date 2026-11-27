## ============================================================================
## pmc13788201 · Step 09 — 12-algorithm × 111-combination ML benchmark for
## pN0-vs-pN1 prediction (Fig. 7A–P) with ironclad anti-leakage guarantees.
## npj Precis Oncol (2026) 10:452 — Methods "Machine learning-based
## integrative approaches".
##
## BLOCKER 1 + 2 COMPLIANCE SUMMARY (plan.md §2.2.4):
##   * Cohort lock: ONLY samples flagged in_step09_ml_classification == TRUE
##     in data_small/cohort_reconciliation.tsv (TCGA -01 with verified pN0/pN1;
##     Meta-PTC primary PTC with verified pN0/pN1).
##   * Patient-level 7:3 stratified split (seed 42) BEFORE any fitting;
##     stopifnot ZERO patient overlap + SHA-256 receipts.
##   * NEVER merge TCGA-train / TCGA-test / Meta-PTC for scaling, imputation or
##     ComBat; Meta-PTC pN labels NEVER enter ComBat covariates.
##   * Two explicit Meta-PTC preprocessing modes: "meta_frozen_single_sample"
##     (single-new-patient-safe, train-frozen reference transform) and
##     "meta_batch_combat_unlabeled" (unlabeled whole-cohort, flagged
##     batch_dependent_target_cohort = TRUE).
##   * Nested 5-fold CV inside TCGA_train: EVERY inner fold re-fits median
##     imputation, z-scoring AND the 1000x80% univariate-logistic stability
##     selection — feature counts vary per fold, never frozen at 120.
##   * Youden threshold locked ONLY from TCGA_train nested OOF predictions and
##     applied verbatim to TCGA_test and Meta-PTC.
##   * MOESM2/MOESM3 used read-only in the final receipt comparison only.
## ============================================================================

.rwiki_libs <- strsplit(Sys.getenv("RWIKI_R_LIBS", ""), .Platform$path.sep, fixed = TRUE)[[1]]
.rwiki_libs <- .rwiki_libs[nzchar(.rwiki_libs)]
if (length(.rwiki_libs) > 0L) .libPaths(c(.rwiki_libs, .libPaths()))
set.seed(42)

suppressPackageStartupMessages({
  library(data.table)
  library(jsonlite)
  library(digest)
  library(readxl)
  library(glmnet)
  library(mboost)
  library(randomForest)
  library(e1071)
  library(plsRglm)
  library(gbm)
  library(MASS)
  library(xgboost)
  library(naivebayes)
  library(pROC)
  library(PRROC)
  library(rmda)
  library(limma)
  library(sva)
})

T0 <- Sys.time()
.resolve_paper_root <- function() {
  env_root <- Sys.getenv("PAPER_ROOT", "")
  if (nzchar(env_root)) return(normalizePath(env_root, winslash = "/", mustWork = FALSE))
  fa <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
  if (length(fa) > 0L) return(normalizePath(file.path(dirname(sub("^--file=", "", fa[1])), ".."), winslash = "/", mustWork = FALSE))
  normalizePath(".", winslash = "/", mustWork = FALSE)
}
PROJ <- .resolve_paper_root()
DS   <- file.path(PROJ, "data_small")
BULK <- file.path(DS, "bulk_clean")
FIG7 <- file.path(DS, "fig07")
RUNS <- file.path(PROJ, "runs")
dir.create(FIG7, recursive = TRUE, showWarnings = FALSE)
dir.create(RUNS, recursive = TRUE, showWarnings = FALSE)

SEED <- 42L
N_ITER   <- 1000L    ## resampling iterations for stability selection
SUB_FRAC <- 0.80     ## without-replacement 80% subsample per iteration
P_THRESH <- 800L     ## primary retention rule: P<0.05 in >800 iterations
FB_THRESH <- 600L    ## fallback rule A
TOPN_FB   <- 50L     ## fallback rule B (top 50)
K_OUTER   <- 5L      ## outer CV folds inside TCGA_train
TRAIN_FRAC <- 0.70   ## patient-level 7:3 split
CV_ALGOS  <- NULL    ## NULL = all 111 combos in nested CV; or character subset
STEPSGLM_MAX_VARS <- 40L  ## pre-rank cap for stepwise glm (runtime & conditioning safety)

msg <- function(...) message(sprintf(...), appendLF = TRUE)
write_tsv <- function(x, path)
  fwrite(as.data.frame(x), file = path, sep = "\t", quote = FALSE)
sha_ids <- function(ids) digest::digest(paste(sort(ids), collapse = "|"),
                                        algo = "sha256")

## ============================================================================
## 1. Cohort lock + patient-level stratified 7:3 split
## ============================================================================
recon <- as.data.frame(fread(file.path(DS, "cohort_reconciliation.tsv")))
tcga_ml <- recon[recon$in_step09_ml_classification == TRUE &
                   recon$cohort_source == "TCGA-THCA_Xena_HiSeqV2", ]
meta_ml <- recon[recon$in_step09_ml_classification == TRUE &
                   startsWith(recon$cohort_source, "GSE"), ]
stopifnot(nrow(tcga_ml) > 0, nrow(meta_ml) > 0)
## patient level == sample level here (505 unique -01 patients verified in
## step 00); still split strictly at patient_id level.
tcga_pat <- unique(tcga_ml[, c("patient_id", "harmonized_pN")])
set.seed(SEED)
train_pats <- unlist(lapply(c("pN0", "pN1"), function(cl) {
  ids <- tcga_pat$patient_id[tcga_pat$harmonized_pN == cl]
  ids <- sample(ids, length(ids))
  ids[seq_len(floor(TRAIN_FRAC * length(ids)))]
}))
test_pats <- setdiff(tcga_pat$patient_id, train_pats)
stopifnot(length(intersect(train_pats, test_pats)) == 0L)
stopifnot(length(intersect(tcga_ml$patient_id, meta_ml$patient_id)) == 0L)

train_ids <- tcga_ml$sample_id[tcga_ml$patient_id %in% train_pats]
test_ids  <- tcga_ml$sample_id[tcga_ml$patient_id %in% test_pats]
meta_ids  <- meta_ml$sample_id
y_map <- setNames(ifelse(tcga_ml$harmonized_pN == "pN1", 1L, 0L),
                  tcga_ml$sample_id)
y_meta <- setNames(ifelse(meta_ml$harmonized_pN == "pN1", 1L, 0L),
                   meta_ml$sample_id)
msg("split: train=%d test=%d meta=%d | train pN1=%.3f test pN1=%.3f",
    length(train_ids), length(test_ids), length(meta_ids),
    mean(y_map[train_ids]), mean(y_map[test_ids]))

split_receipt <- list(
  step = "09_split_lock", seed = SEED, train_frac = TRAIN_FRAC,
  stratified_on = "harmonized_pN (patient level)",
  n_train_patients = length(train_pats),
  n_test_patients = length(test_pats),
  n_meta_samples = length(meta_ids),
  train_pN1 = sum(y_map[train_ids] == 1), train_pN0 = sum(y_map[train_ids] == 0),
  test_pN1 = sum(y_map[test_ids] == 1), test_pN0 = sum(y_map[test_ids] == 0),
  meta_pN1 = sum(y_meta == 1), meta_pN0 = sum(y_meta == 0),
  sha256_train_ids = sha_ids(train_ids),
  sha256_test_ids = sha_ids(test_ids),
  sha256_meta_ids = sha_ids(meta_ids),
  patient_overlap_train_test = length(intersect(train_pats, test_pats)),
  patient_overlap_tcga_meta = length(intersect(tcga_ml$patient_id,
                                               meta_ml$patient_id))
)
stopifnot(split_receipt$patient_overlap_train_test == 0L,
          split_receipt$patient_overlap_tcga_meta == 0L)
write_json(split_receipt, file.path(RUNS, "step09_split_receipt.json"),
           auto_unbox = TRUE, pretty = TRUE)

## ============================================================================
## 2. Candidate gene pool + expression loading
## ============================================================================
read_genes <- function(path) {
  d <- fread(path)
  gcol <- intersect(c("feature", "gene", "Gene", "symbol"), names(d))[1]
  if (is.na(gcol)) gcol <- names(d)[1]
  unique(as.character(d[[gcol]]))
}
scrna_genes <- read_genes(file.path(DS, "markers_spp1_tam_top300.tsv"))
spat_genes  <- read_genes(file.path(DS, "markers_spp1_spatial_152.tsv"))
pool_union  <- union(scrna_genes, spat_genes)

read_expr_gz <- function(path) {
  d <- fread(path)
  m <- as.matrix(d[, -1])
  rownames(m) <- as.character(d[[1]])
  m
}
tcga_expr <- read_expr_gz(file.path(BULK, "tcga_expr_log2.tsv.gz"))
gse_ids <- c("GSE29265", "GSE60542", "GSE33630", "GSE6004", "GSE35570")
gse_mats <- lapply(gse_ids, function(g)
  read_expr_gz(file.path(BULK, "meta_ptc_per_gse_raw",
                         sprintf("%s_expr_log2.tsv.gz", g))))
names(gse_mats) <- gse_ids
meta_common <- Reduce(intersect, lapply(gse_mats, rownames))
pool <- sort(intersect(pool_union,
                       intersect(rownames(tcga_expr), meta_common)))
msg("gene pool: n_scrna=%d n_spatial=%d n_union=%d n_common_bulk=%d",
    length(scrna_genes), length(spat_genes), length(pool_union), length(pool))
stopifnot(length(pool) > 10)

## real gene names <-> safe R names (formula models need syntactic names)
POOL_SAFE <- make.names(pool, unique = TRUE)
SAFE2REAL <- setNames(pool, POOL_SAFE)

X_tcga <- t(tcga_expr[pool, c(train_ids, test_ids), drop = FALSE])
y_train_full <- y_map[train_ids]
y_test  <- y_map[test_ids]

## ============================================================================
## 3. Meta-PTC: two strictly separated preprocessing modes
## ============================================================================
## fold-local scaling helpers (train-frozen imputation + z-score)
fit_scaler <- function(X) {
  med <- apply(X, 2, median, na.rm = TRUE)
  X2 <- X
  for (j in seq_len(ncol(X2))) {
    nas <- is.na(X2[, j]); if (any(nas)) X2[nas, j] <- med[j]
  }
  list(med = med,
       mu  = colMeans(X2, na.rm = TRUE),
       sd  = apply(X2, 2, sd, na.rm = TRUE))
}
apply_scaler <- function(X, sc) {
  X2 <- X
  for (j in seq_len(ncol(X2))) {
    nas <- is.na(X2[, j]); if (any(nas)) X2[nas, j] <- sc$med[j]
  }
  sd_safe <- sc$sd; sd_safe[!is.finite(sd_safe) | sd_safe == 0] <- 1
  scale(X2, center = sc$mu, scale = sd_safe)
}
meta_gse_of_sample <- setNames(meta_ml$cohort_source, meta_ml$sample_id)

## ---- mode 1: meta_frozen_single_sample --------------------------------------
## Per-sample z-score across pool genes; missing pool genes imputed with the
## TCGA-train median z (frozen reference) -> works on ONE new patient with
## zero batch dependence.
xtr_raw <- t(tcga_expr[pool, train_ids, drop = FALSE])
sc_ref <- fit_scaler(xtr_raw)
XZ_ref <- apply_scaler(xtr_raw, sc_ref)
TRAIN_REF <- list(med_z = apply(XZ_ref, 2, median, na.rm = TRUE),
                  mu = sc_ref$mu, sd = sc_ref$sd)

meta_frozen <- matrix(NA_real_, nrow = length(meta_ids), ncol = length(pool),
                      dimnames = list(meta_ids, pool))
for (sid in meta_ids) {
  g <- meta_gse_of_sample[[sid]]
  gm <- gse_mats[[g]]
  have <- intersect(pool, rownames(gm))
  xs <- gm[have, sid]
  meta_frozen[sid, have] <-
    (xs - mean(xs, na.rm = TRUE)) / stats::sd(xs, na.rm = TRUE)
  miss <- setdiff(pool, have)
  if (length(miss)) meta_frozen[sid, miss] <- TRAIN_REF$med_z[miss]
}
meta_frozen[!is.finite(meta_frozen)] <- 0
msg("meta_frozen_single_sample: %d samples x %d genes (single-patient-safe)",
    nrow(meta_frozen), ncol(meta_frozen))

## ---- mode 2: meta_batch_combat_unlabeled ------------------------------------
## Whole-cohort unlabeled normalization matching the paper's descriptive
## replication: quantile normalize + ComBat(batch=gse_id, mod=NULL) when >1 GSE
## batch exists, then per-gene z WITHIN Meta-PTC. Explicitly batch-dependent:
## a new single patient CANNOT be scored without the whole cohort again.
meta_comb <- do.call(cbind, lapply(gse_ids, function(g) {
  ids <- intersect(meta_ids, colnames(gse_mats[[g]]))
  gse_mats[[g]][meta_common, ids, drop = FALSE]
}))
meta_comb <- meta_comb[, meta_ids, drop = FALSE]
batch_vec <- meta_gse_of_sample[colnames(meta_comb)]
meta_norm <- normalizeBetweenArrays(meta_comb, method = "quantile")
meta_n_batches <- length(unique(batch_vec))
meta_combat_applied <- meta_n_batches > 1L
if (meta_combat_applied) {
  meta_cb <- sva::ComBat(dat = meta_norm, batch = batch_vec, mod = NULL,
                         par.prior = TRUE)
} else {
  msg("meta_batch_combat_unlabeled: single verified GSE batch (%s); skipping ComBat (no multi-batch shift)",
      paste(unique(batch_vec), collapse = ","))
  meta_cb <- meta_norm
}
meta_batch <- scale(t(meta_cb[pool, , drop = FALSE]))   ## samples x genes, z
meta_batch[!is.finite(meta_batch)] <- 0
msg("meta_batch_combat_unlabeled: %d samples x %d genes (batch-dependent; n_batches=%d, combat=%s)",
    nrow(meta_batch), ncol(meta_batch), meta_n_batches, meta_combat_applied)

## ============================================================================
## 4. Model-facing data.frame helper (SAFE column names)
## ============================================================================
## build a model-facing data.frame with SAFE column names
safe_df <- function(X, y = NULL) {
  X <- as.data.frame(X, check.names = FALSE)
  colnames(X) <- make.names(colnames(X), unique = TRUE)
  if (is.null(y)) X else data.frame(y = y, X, check.names = FALSE)
}

## ============================================================================
## 5. Vectorized univariate logistic stability selection (Rao score test)
## ============================================================================
## For binary y and candidate gene x, the score test of H0: beta=0 in
## logit P(y=1) = a + b*x uses the intercept-only null (p0 = ybar):
##   U = sum((x - xbar)(y - p0)),  I = p0(1-p0) * sum((x - xbar)^2),
##   z ~ N(0,1), p = 2*Phi(-|z|).  Fully vectorized over genes per iteration.
## NOTE: a RESAMPLING STABILITY SELECTION rule, not a gene-level
## multiple-testing inference (plan.md §2.2.3).
stab_select <- function(Xz, y, n_iter = N_ITER, frac = SUB_FRAC,
                        thr = P_THRESH, seed = SEED) {
  set.seed(seed)
  n <- nrow(Xz); p <- ncol(Xz)
  count <- integer(p); names(count) <- colnames(Xz)
  m <- floor(frac * n)
  for (b in seq_len(n_iter)) {
    idx <- sample.int(n, m)
    xs <- Xz[idx, , drop = FALSE]; ys <- y[idx]
    p0 <- mean(ys)
    xc <- scale(xs, center = TRUE, scale = FALSE)
    U <- colSums(xc * (ys - p0))
    I <- p0 * (1 - p0) * colSums(xc^2) + 1e-12
    z <- U / sqrt(I)
    count <- count + as.integer(2 * pnorm(-abs(z)) < 0.05)
  }
  sel <- names(count[count > thr])
  used <- sprintf("p<0.05_in_>%d_of_%d_iters", thr, n_iter)
  if (length(sel) < 5L) {
    sel <- names(count[count > FB_THRESH])
    used <- sprintf("fallback_p<0.05_in_>%d_of_%d_iters", FB_THRESH, n_iter)
  }
  if (length(sel) < 5L) {
    sel <- names(sort(count, decreasing = TRUE))[seq_len(min(TOPN_FB, p))]
    used <- sprintf("fallback_top%d", TOPN_FB)
  }
  list(genes = sel, count = count, rule = used)
}

## ============================================================================
## 6. The 12 algorithms — fit once, predict many
## ============================================================================
.fail_log <- new.env(parent = emptyenv())
log_fail <- function(key, msg_txt) assign(key, msg_txt, envir = .fail_log)

fit_algo <- function(algo, dtr, tag = "") {
  ## dtr: data.frame with y (0/1) + safe-named predictors
  yv <- dtr$y; X <- dtr[, -1, drop = FALSE]
  tryCatch({
    if (algo == "glmBoost") {
      ## mboost::Binomial() requires a factor response (check_y enforces it)
      dgb <- data.frame(y = factor(yv, levels = c(0, 1)),
                        X, check.names = FALSE)
      mboost::glmboost(y ~ ., data = dgb, family = mboost::Binomial())
    } else if (algo == "Lasso") {
      glmnet::cv.glmnet(as.matrix(X), yv, family = "binomial",
                        alpha = 1, nfolds = 5)
    } else if (algo == "Ridge") {
      glmnet::cv.glmnet(as.matrix(X), yv, family = "binomial",
                        alpha = 0, nfolds = 5)
    } else if (grepl("^Enet\\[alpha=", algo)) {
      a <- as.numeric(sub("]", "", sub("^.*alpha=", "", algo), fixed = TRUE))
      glmnet::cv.glmnet(as.matrix(X), yv, family = "binomial",
                        alpha = a, nfolds = 5)
    } else if (grepl("^Stepglm", algo)) {
      dirn <- sub("]", "", sub("^.*\\[", "", algo), fixed = TRUE)
      ## pre-rank cap for runtime: top STEPSGLM_MAX_VARS by |score z|
      xr <- as.matrix(X); p0 <- mean(yv)
      xc <- scale(xr, center = TRUE, scale = FALSE)
      zr <- abs(colSums(xc * (yv - p0)) /
                  sqrt(p0 * (1 - p0) * colSums(xc^2) + 1e-12))
      keep <- names(sort(zr, decreasing = TRUE))[
        seq_len(min(STEPSGLM_MAX_VARS, ncol(X)))]
      dsub <- data.frame(y = yv, X[, keep, drop = FALSE],
                         check.names = FALSE)
      if (dirn == "forward") {
        f0 <- glm(y ~ 1, data = dsub, family = binomial())
        up_f <- as.formula(paste("~", paste(setdiff(colnames(dsub), "y"), collapse = " + ")))
        suppressWarnings(step(f0, scope = list(lower = ~ 1, upper = up_f),
                              direction = "forward", trace = 0))
      } else {
        f1 <- suppressWarnings(glm(y ~ ., data = dsub, family = binomial()))
        suppressWarnings(step(f1, direction = dirn, trace = 0))
      }
    } else if (algo == "RF") {
      randomForest::randomForest(
        x = X, y = factor(yv, levels = c(0, 1)), ntree = 300)
    } else if (algo == "SVM") {
      e1071::svm(x = X, y = factor(yv, levels = c(0, 1)),
                 probability = TRUE, kernel = "radial")
    } else if (algo == "plsRglm") {
      plsRglm::plsRglm(dataY = yv, dataX = X, nt = min(4L, ncol(X)),
                       modele = "pls-glm-logistic", verbose = FALSE)
    } else if (algo == "GBM") {
      suppressWarnings(gbm::gbm(
        y ~ ., data = dtr, distribution = "bernoulli", n.trees = 150,
        interaction.depth = 1, shrinkage = 0.1, bag.fraction = 0.8,
        n.minobsinnode = 5, verbose = FALSE))
    } else if (algo == "LDA") {
      MASS::lda(x = X, grouping = factor(yv, levels = c(0, 1)))
    } else if (algo == "XGBoost") {
      dmat <- xgboost::xgb.DMatrix(data = as.matrix(X), label = yv)
      xgboost::xgb.train(
        params = list(objective = "binary:logistic", max_depth = 3,
                      eta = 0.1, nthread = 1),
        data = dmat, nrounds = 60, verbose = 0)
    } else if (algo == "NaiveBayes") {
      naivebayes::naive_bayes(x = X, y = factor(yv, levels = c(0, 1)))
    } else stop("unknown algo: ", algo)
  }, error = function(e) {
    log_fail(paste0("fit|", tag, "|", algo), conditionMessage(e)); NULL
  })
}

predict_prob <- function(algo, model, xnew) {
  if (is.null(model)) return(NULL)
  tryCatch({
    if (algo == "glmBoost") {
      as.numeric(plogis(predict(model, newdata = xnew)[, 1]))
    } else if (algo %in% c("Lasso", "Ridge") |
               grepl("^Enet\\[alpha=", algo)) {
      as.numeric(predict(model, newx = as.matrix(xnew), s = "lambda.min",
                         type = "response"))
    } else if (grepl("^Stepglm", algo)) {
      as.numeric(predict(model, newdata = xnew, type = "response"))
    } else if (algo == "RF") {
      as.numeric(predict(model, xnew, type = "prob")[, "1"])
    } else if (algo == "SVM") {
      attr(predict(model, xnew, probability = TRUE),
           "probabilities")[, "1"]
    } else if (algo == "plsRglm") {
      as.numeric(predict(model, newdata = xnew, type = "response"))
    } else if (algo == "GBM") {
      as.numeric(predict(model, newdata = xnew, n.trees = 150,
                         type = "response"))
    } else if (algo == "LDA") {
      as.numeric(predict(model, xnew)$posterior[, "1"])
    } else if (algo == "XGBoost") {
      as.numeric(predict(model, xgboost::xgb.DMatrix(as.matrix(xnew))))
    } else if (algo == "NaiveBayes") {
      as.numeric(predict(model, xnew, type = "prob")[, "1"])
    } else stop("unknown algo: ", algo)
  }, error = function(e) {
    log_fail(paste0("pred|", algo), conditionMessage(e)); NULL
  })
}

## selector stage (returns SAFE feature names)
fit_selector <- function(sel, dtr, tag = "") {
  yv <- dtr$y; X <- dtr[, -1, drop = FALSE]
  out <- tryCatch({
    if (sel == "Lasso") {
      f <- glmnet::cv.glmnet(as.matrix(X), yv, family = "binomial",
                             alpha = 1, nfolds = 5)
      cf <- coef(f, s = "lambda.min")
      setdiff(rownames(cf)[as.numeric(cf) != 0], "(Intercept)")
    } else if (sel == "RF") {
      f <- randomForest::randomForest(
        x = X, y = factor(yv, levels = c(0, 1)), ntree = 300,
        importance = TRUE)
      imp <- randomForest::importance(f, type = 1)[, 1]
      names(imp)[imp > 0]
    } else if (sel == "glmBoost") {
      dgb <- data.frame(y = factor(yv, levels = c(0, 1)),
                        X, check.names = FALSE)
      f <- mboost::glmboost(y ~ ., data = dgb,
                            family = mboost::Binomial())
      cf <- coef(f, which = "")
      names(cf)[cf != 0]
    } else if (grepl("^Stepglm", sel)) {
      dirn <- sub("]", "", sub("^.*\\[", "", sel), fixed = TRUE)
      ## pre-rank cap for runtime (same rule as the Stepglm classifier)
      xr <- as.matrix(X); p0 <- mean(yv)
      xc <- scale(xr, center = TRUE, scale = FALSE)
      zr <- abs(colSums(xc * (yv - p0)) /
                  sqrt(p0 * (1 - p0) * colSums(xc^2) + 1e-12))
      keep <- names(sort(zr, decreasing = TRUE))[
        seq_len(min(STEPSGLM_MAX_VARS, ncol(X)))]
      dsub <- data.frame(y = yv, X[, keep, drop = FALSE],
                         check.names = FALSE)
      if (dirn == "forward") {
        f0 <- glm(y ~ 1, data = dsub, family = binomial())
        up_f <- as.formula(paste("~", paste(setdiff(colnames(dsub), "y"), collapse = " + ")))
        f <- suppressWarnings(step(f0, scope = list(lower = ~ 1, upper = up_f),
                                   direction = "forward", trace = 0))
      } else {
        f1 <- suppressWarnings(glm(y ~ ., data = dsub, family = binomial()))
        f <- suppressWarnings(step(f1, direction = dirn, trace = 0))
      }
      attr(terms(f), "term.labels")
    } else stop("unknown selector: ", sel)
  }, error = function(e) {
    log_fail(paste0("sel|", tag, "|", sel), conditionMessage(e)); NULL
  })
  out
}

## ============================================================================
## 7. The exact 111 combinations (verified against MOESM2 naming)
## ============================================================================
CLASSIFIERS <- c(paste0("Enet[alpha=", 1:9 / 10, "]"),
                 "GBM", "LDA", "Lasso", "NaiveBayes", "RF", "Ridge",
                 "SVM", "Stepglm[backward]", "Stepglm[both]",
                 "Stepglm[forward]", "XGBoost", "glmBoost", "plsRglm")
SEL_MAP <- list(
  "Lasso" = setdiff(CLASSIFIERS,
                    c("Lasso", "Ridge", grep("^Enet", CLASSIFIERS,
                                             value = TRUE))),
  "RF" = setdiff(CLASSIFIERS, "RF"),
  "Stepglm[backward]" = setdiff(
    CLASSIFIERS, c("RF", grep("^Stepglm", CLASSIFIERS, value = TRUE))),
  "Stepglm[both]" = setdiff(
    CLASSIFIERS, c("RF", grep("^Stepglm", CLASSIFIERS, value = TRUE))),
  "glmBoost" = setdiff(CLASSIFIERS, "glmBoost")
)
COMBOS <- c(CLASSIFIERS,
            unlist(lapply(names(SEL_MAP),
                          function(s) paste0(s, "+", SEL_MAP[[s]]))))
stopifnot(length(COMBOS) == 111L, length(unique(COMBOS)) == 111L)

## fit one combo once -> reusable {algo, genes, model}
fit_one <- function(combo, dtr, tag = "", sel_cache = NULL) {
  if (grepl("+", combo, fixed = TRUE)) {
    parts <- strsplit(combo, "+", fixed = TRUE)[[1]]
    sel <- parts[1]; clf <- parts[2]
    if (!is.null(sel_cache) && exists(sel, envir = sel_cache, inherits = FALSE)) {
      sgenes <- get(sel, envir = sel_cache, inherits = FALSE)
    } else {
      sgenes <- fit_selector(sel, dtr, tag = tag)
      if (!is.null(sel_cache)) assign(sel, sgenes, envir = sel_cache)
    }
    if (is.null(sgenes) || length(sgenes) == 0L) {
      log_fail(paste0("emptySel|", tag, "|", combo), "fallback_all")
      sgenes <- colnames(dtr)[-1]
    }
    sgenes <- intersect(sgenes, colnames(dtr))
    model <- fit_algo(clf, dtr[, c("y", sgenes), drop = FALSE], tag = tag)
    list(algo = clf, genes = sgenes, model = model, combo = combo)
  } else {
    model <- fit_algo(combo, dtr, tag = tag)
    list(algo = combo, genes = colnames(dtr)[-1], model = model,
         combo = combo)
  }
}
predict_one <- function(fit, xnew_df) {
  if (is.null(fit) || is.null(fit$model)) return(NULL)
  predict_prob(fit$algo, fit$model, xnew_df[, fit$genes, drop = FALSE])
}

auc_of <- function(y, prob) {
  ok <- !is.na(y) & !is.na(prob)
  if (is.null(prob) || sum(ok) < 5 || length(unique(prob[ok])) < 2)
    return(NA_real_)
  ## FIXED ROC direction: controls=0 < cases=1 (higher prob => pN1); NEVER flip AUC < 0.5
  as.numeric(pROC::auc(pROC::roc(y[ok], prob[ok],
                                 levels = c(0, 1), direction = "<",
                                 quiet = TRUE)))
}
auprc_of <- function(y, prob) {
  ok <- !is.na(y) & !is.na(prob)
  if (is.null(prob) || sum(ok) < 5 || length(unique(prob[ok])) < 2)
    return(NA_real_)
  as.numeric(PRROC::pr.curve(prob[ok][y[ok] == 1], prob[ok][y[ok] == 0],
                             curve = FALSE)$auc.integral)
}
youden_thr <- function(y, prob) {
  ok <- !is.na(y) & !is.na(prob)
  if (is.null(prob) || sum(ok) < 5 || length(unique(prob[ok])) < 2)
    return(0.5)
  ## FIXED ROC direction matching pred_class = as.integer(prob >= thr)
  r <- pROC::roc(y[ok], prob[ok], levels = c(0, 1), direction = "<", quiet = TRUE)
  fin <- is.finite(r$thresholds)
  j <- r$sensitivities[fin] + r$specificities[fin] - 1
  as.numeric(r$thresholds[fin][which.max(j)])
}

## ============================================================================
## 8. Nested 5-fold CV inside TCGA_train (every fold re-does selection+scaling)
## ============================================================================
X_train_raw <- xtr_raw
y_train <- y_train_full

make_folds <- function(y, k, seed) {
  set.seed(seed)
  folds <- vector("list", k)
  for (cl in unique(y)) {
    idx <- which(y == cl); idx <- sample(idx, length(idx))
    for (i in seq_along(idx))
      folds[[(i - 1) %% k + 1]] <- c(folds[[(i - 1) %% k + 1]], idx[i])
  }
  folds
}
outer_folds <- make_folds(y_train, K_OUTER, SEED)

cv_algos <- if (is.null(CV_ALGOS)) COMBOS else intersect(COMBOS, CV_ALGOS)
oof_prob <- matrix(NA_real_, nrow = length(train_ids), ncol = length(cv_algos),
                   dimnames = list(train_ids, cv_algos))
fold_report <- vector("list", K_OUTER)

for (k in seq_len(K_OUTER)) {
  val_i <- outer_folds[[k]]
  itr_i <- setdiff(seq_len(nrow(X_train_raw)), val_i)
  Xitr_raw <- X_train_raw[itr_i, , drop = FALSE]
  yitr <- y_train[itr_i]
  sc_k <- fit_scaler(Xitr_raw)
  Xitr <- apply_scaler(Xitr_raw, sc_k)
  Xval <- apply_scaler(X_train_raw[val_i, , drop = FALSE], sc_k)
  ss <- stab_select(Xitr, yitr, seed = SEED + k)
  fold_report[[k]] <- list(
    fold = k, n_inner_train = length(itr_i), n_val = length(val_i),
    n_features_selected = length(ss$genes), selection_rule = ss$rule)
  msg("fold %d: inner-train %d, val %d, selected %d features (%s)",
      k, length(itr_i), length(val_i), length(ss$genes), ss$rule)
  dtr_k <- safe_df(Xitr[, ss$genes, drop = FALSE], yitr)
  dva_k <- safe_df(Xval[, ss$genes, drop = FALSE])
  stopifnot(identical(colnames(dtr_k)[-1], colnames(dva_k)))
  sel_cache_k <- new.env(parent = emptyenv())
  for (combo in cv_algos) {
    fit <- fit_one(combo, dtr_k, tag = sprintf("fold%d", k), sel_cache = sel_cache_k)
    pr <- predict_one(fit, dva_k)
    if (!is.null(pr)) oof_prob[val_i, combo] <- pr
  }
  rm(sel_cache_k); gc(verbose = FALSE)
}

oof_auc <- vapply(cv_algos, function(cn) auc_of(y_train, oof_prob[, cn]),
                  numeric(1))
oof_auprc <- vapply(cv_algos, function(cn) auprc_of(y_train, oof_prob[, cn]),
                    numeric(1))
nested_best <- cv_algos[which.max(replace(oof_auc, is.na(oof_auc), -Inf))]
msg("nested OOF best model: %s (AUROC=%.3f)", nested_best,
    oof_auc[nested_best])

## frozen Youden thresholds from OOF predictions (sens + spec - 1)
thr_best <- youden_thr(y_train, oof_prob[, nested_best])
thr_gbrf <- youden_thr(y_train, oof_prob[, "glmBoost+RF"])
msg("frozen Youden thresholds: best(%s)=%.4f glmBoost+RF=%.4f",
    nested_best, thr_best, thr_gbrf)

## ============================================================================
## 9. Full-train fit of all 111 + Track A evaluation
## ============================================================================
sc_full <- fit_scaler(X_train_raw)
X_train_z <- apply_scaler(X_train_raw, sc_full)
X_test_z  <- apply_scaler(X_tcga[test_ids, , drop = FALSE], sc_full)

ss_full <- stab_select(X_train_z, y_train, seed = SEED)
feats_full <- ss_full$genes
msg("full-train stability selection: %d features (%s)",
    length(feats_full), ss_full$rule)

dtr_full <- safe_df(X_train_z[, feats_full, drop = FALSE], y_train)
dte_full <- safe_df(X_test_z[, feats_full, drop = FALSE])
dmf_full <- safe_df(meta_frozen[, feats_full, drop = FALSE])
dmb_full <- safe_df(meta_batch[, feats_full, drop = FALSE])
stopifnot(identical(colnames(dtr_full)[-1], colnames(dte_full)),
          identical(colnames(dtr_full)[-1], colnames(dmf_full)),
          identical(colnames(dtr_full)[-1], colnames(dmb_full)))

cohort_sets <- list(
  TCGA_train      = list(y = y_train, d = dtr_full),
  TCGA_test       = list(y = y_test,  d = dte_full),
  MetaPTC_frozen  = list(y = y_meta[rownames(dmf_full)], d = dmf_full),
  MetaPTC_batch   = list(y = y_meta[rownames(dmb_full)], d = dmb_full))

pred_store <- new.env(parent = emptyenv())
sel_cache_full <- new.env(parent = emptyenv())
auc_rows <- vector("list", length(COMBOS))
names(auc_rows) <- COMBOS
for (combo in COMBOS) {
  fit <- fit_one(combo, dtr_full, tag = "full", sel_cache = sel_cache_full)
  prs <- lapply(names(cohort_sets), function(cn)
    predict_one(fit, cohort_sets[[cn]]$d))
  names(prs) <- names(cohort_sets)
  assign(combo, prs, envir = pred_store)
  auc_rows[[combo]] <- data.frame(
    model = combo,
    auc_train = auc_of(y_train, prs$TCGA_train),
    auc_tcga_test = auc_of(y_test, prs$TCGA_test),
    auc_meta_frozen_single_sample = auc_of(y_meta[rownames(dmf_full)],
                                           prs$MetaPTC_frozen),
    auc_meta_batch_combat_unlabeled = auc_of(y_meta[rownames(dmb_full)],
                                             prs$MetaPTC_batch),
    auc_nested_oof = oof_auc[combo],
    evaluation_track = "exploratory_cross_cohort_ranking")
  if (which(COMBOS == combo) %% 20 == 0)
    msg("fitted %d/111 combos ...", which(COMBOS == combo))
}
auc_tab <- do.call(rbind, auc_rows)
auc_tab$auc_mean_train_test_meta_batch <- rowMeans(
  auc_tab[, c("auc_train", "auc_tcga_test",
              "auc_meta_batch_combat_unlabeled")], na.rm = TRUE)
auc_tab <- auc_tab[order(-auc_tab$auc_mean_train_test_meta_batch), ]
write_tsv(auc_tab, file.path(FIG7, "fig07_111_models_auc.tsv"))

## ============================================================================
## 10. Fig 7A — funnel + per-algorithm selected-gene matrix
## ============================================================================
algo_varsets <- list()
base_algos <- c("Lasso", "Ridge", "glmBoost", "RF", "GBM", "XGBoost",
                "plsRglm", "LDA", "SVM", "NaiveBayes",
                "Stepglm[forward]", "Stepglm[backward]", "Stepglm[both]",
                paste0("Enet[alpha=", 1:9 / 10, "]"))
for (algo in base_algos) {
  sel <- tryCatch({
    if (grepl("^(Lasso|Ridge|Enet)", algo)) {
      a <- if (algo == "Lasso") 1 else if (algo == "Ridge") 0 else
        as.numeric(sub("]", "", sub("^.*alpha=", "", algo), fixed = TRUE))
      f <- glmnet::cv.glmnet(
        as.matrix(dtr_full[, -1, drop = FALSE]), y_train,
        family = "binomial", alpha = a, nfolds = 5)
      cf <- coef(f, s = "lambda.min")
      setdiff(rownames(cf)[as.numeric(cf) != 0], "(Intercept)")
    } else if (algo == "glmBoost") {
      dgb <- data.frame(y = factor(y_train, levels = c(0, 1)),
                        dtr_full[, -1, drop = FALSE], check.names = FALSE)
      f <- mboost::glmboost(y ~ ., data = dgb,
                            family = mboost::Binomial())
      cf <- coef(f, which = "")
      names(cf)[cf != 0]
    } else if (algo == "RF") {
      f <- randomForest::randomForest(
        x = dtr_full[, -1, drop = FALSE],
        y = factor(y_train, levels = c(0, 1)), ntree = 300,
        importance = TRUE)
      imp <- randomForest::importance(f, type = 1)[, 1]
      names(imp)[imp > 0]
    } else if (algo == "GBM") {
      f <- suppressWarnings(gbm::gbm(
        y ~ ., data = dtr_full, distribution = "bernoulli", n.trees = 150,
        interaction.depth = 1, shrinkage = 0.1, verbose = FALSE))
      ri <- summary(f, plotit = FALSE)
      as.character(ri$var[ri$rel.inf > 0])
    } else if (algo == "XGBoost") {
      dmat <- xgboost::xgb.DMatrix(data = as.matrix(dtr_full[, -1, drop = FALSE]),
                                   label = y_train)
      f <- xgboost::xgb.train(
        params = list(objective = "binary:logistic", max_depth = 3,
                      eta = 0.1, nthread = 1),
        data = dmat, nrounds = 60, verbose = 0)
      imp <- xgboost::xgb.importance(model = f)
      imp$Feature[imp$Gain > 0]
    } else if (grepl("^Stepglm", algo)) {
      fit_selector(algo, dtr_full, tag = "upset")
    } else {
      ## non-selective algorithms consume the full stable pool
      colnames(dtr_full)[-1]
    }
  }, error = function(e) character(0))
  algo_varsets[[algo]] <- unname(SAFE2REAL[sel])
}

upset_mat <- data.frame(gene = feats_full, stringsAsFactors = FALSE)
upset_mat$in_stable_pool <- TRUE
for (algo in names(algo_varsets))
  upset_mat[[algo]] <- feats_full %in% algo_varsets[[algo]]
upset_mat$n_algorithms_selecting <-
  rowSums(upset_mat[, names(algo_varsets), drop = FALSE])
funnel <- c(
  sprintf("# FUNNEL n_scrna_top300=%d", length(scrna_genes)),
  sprintf("# FUNNEL n_spatial_152=%d", length(spat_genes)),
  sprintf("# FUNNEL n_union=%d", length(pool_union)),
  sprintf("# FUNNEL n_common_bulk=%d", length(pool)),
  sprintf("# FUNNEL n_stable_selected=%d rule=%s",
          length(feats_full), ss_full$rule))
con <- file.path(FIG7, "fig07_feature_selection_upset.tsv")
writeLines(funnel, con)
fwrite(upset_mat, file = con, sep = "\t", quote = FALSE, append = TRUE, col.names = TRUE)

## ============================================================================
## 11. Fig 7C–G — top-5 ROC / PR / DCA / threshold / calibration curves
## ============================================================================
top5 <- head(auc_tab$model, 5)

curve_rows <- list()
dca_audit_rows <- list()
add_rows <- function(df) curve_rows[[length(curve_rows) + 1]] <<- df
for (combo in top5) {
  for (cn in names(cohort_sets)) {
    prob <- get(combo, envir = pred_store)[[cn]]
    yy <- cohort_sets[[cn]]$y
    if (is.null(prob)) next
    roc_o <- pROC::roc(yy, prob, levels = c(0, 1), direction = "<", quiet = TRUE)
    co <- coords(roc_o, "all", ret = c("specificity", "sensitivity"))
    add_rows(data.frame(model = combo, cohort = cn, curve = "ROC",
                        curve_type = "model",
                        x = 1 - co$specificity, y = co$sensitivity,
                        metric = "tpr_vs_fpr"))
    prc <- PRROC::pr.curve(prob[yy == 1], prob[yy == 0], curve = TRUE)
    add_rows(data.frame(model = combo, cohort = cn, curve = "PR",
                        curve_type = "model",
                        x = prc$curve[, 1], y = prc$curve[, 2],
                        metric = "precision_vs_recall"))
    dca_err <- NULL
    dca <- tryCatch(
      rmda::decision_curve(yy ~ prob,
                           data = data.frame(yy = yy, prob = prob),
                           family = binomial(), fitted.risk = TRUE,
                           thresholds = seq(0, 0.99, 0.01),
                           policy = "opt-in"),
      error = function(e) { dca_err <<- conditionMessage(e); NULL })
    if (!is.null(dca)) {
      dd_dca <- dca$derived.data
      ctype <- ifelse(dd_dca$model == "All", "treat_all",
               ifelse(dd_dca$model == "None", "treat_none", "model"))
      add_rows(data.frame(model = combo, cohort = cn, curve = "DCA",
                          curve_type = ctype,
                          x = dd_dca$thresholds,
                          y = dd_dca$NB, metric = "net_benefit"))
      dca_audit_rows[[length(dca_audit_rows) + 1]] <- data.frame(
        model = combo, cohort = cn, status = "ok",
        n_model_pts = sum(ctype == "model"),
        n_treat_all_pts = sum(ctype == "treat_all"),
        n_treat_none_pts = sum(ctype == "treat_none"),
        prob_min = min(prob, na.rm = TRUE), prob_max = max(prob, na.rm = TRUE),
        reason = "", stringsAsFactors = FALSE)
    } else {
      log_fail(paste0("dca|", combo, "|", cn), dca_err)
      dca_audit_rows[[length(dca_audit_rows) + 1]] <- data.frame(
        model = combo, cohort = cn, status = "failed",
        n_model_pts = 0L, n_treat_all_pts = 0L, n_treat_none_pts = 0L,
        prob_min = min(prob, na.rm = TRUE), prob_max = max(prob, na.rm = TRUE),
        reason = dca_err, stringsAsFactors = FALSE)
    }
    for (th in seq(0.05, 0.95, 0.05)) {
      pred <- as.integer(prob >= th)
      tp <- sum(pred == 1 & yy == 1); fp <- sum(pred == 1 & yy == 0)
      tn <- sum(pred == 0 & yy == 0); fn <- sum(pred == 0 & yy == 1)
      add_rows(rbind(
        data.frame(model = combo, cohort = cn, curve = "THR", curve_type = "model",
                   x = th, y = ifelse(tp + fn > 0, tp / (tp + fn), NA), metric = "sens"),
        data.frame(model = combo, cohort = cn, curve = "THR", curve_type = "model",
                   x = th, y = ifelse(tn + fp > 0, tn / (tn + fp), NA), metric = "spec"),
        data.frame(model = combo, cohort = cn, curve = "THR", curve_type = "model",
                   x = th, y = ifelse(tp + fp > 0, tp / (tp + fp), NA), metric = "ppv"),
        data.frame(model = combo, cohort = cn, curve = "THR", curve_type = "model",
                   x = th, y = ifelse(tn + fn > 0, tn / (tn + fn), NA), metric = "npv")))
    }
    calb <- tryCatch({
      br <- unique(quantile(prob, seq(0, 1, 0.1), na.rm = TRUE))
      bins <- cut(prob, breaks = br, include.lowest = TRUE)
      aggregate(cbind(yy, prob) ~ bins,
                data = data.frame(yy = yy, prob = prob, bins = bins),
                FUN = function(z) round(mean(z, na.rm = TRUE), 6))
    }, error = function(e) NULL)
    if (!is.null(calb))
      add_rows(data.frame(model = combo, cohort = cn, curve = "CAL",
                          curve_type = "model",
                          x = calb$prob, y = calb$yy,
                          metric = "observed_vs_mean_pred"))
  }
}
curves_tab <- do.call(rbind, curve_rows)
dca_audit_tab <- do.call(rbind, dca_audit_rows)
write_tsv(curves_tab, file.path(FIG7, "fig07_top5_roc_pr_dca_cal_thresh.tsv"))

## ============================================================================
## 12. Fig 7H–P — best-model per-sample preds + CM + 6 metrics (frozen Youden)
## ============================================================================
best_paper <- auc_tab$model[1]   ## exploratory cross-cohort ranking winner
track_models <- unique(c(nested_best, "glmBoost+RF", best_paper))
cm6 <- function(y, prob, thr) {
  pred <- as.integer(prob >= thr)
  tp <- sum(pred == 1 & y == 1); fp <- sum(pred == 1 & y == 0)
  tn <- sum(pred == 0 & y == 0); fn <- sum(pred == 0 & y == 1)
  sens <- ifelse(tp + fn > 0, tp / (tp + fn), NA)
  spec <- ifelse(tn + fp > 0, tn / (tn + fp), NA)
  prec <- ifelse(tp + fp > 0, tp / (tp + fp), NA)
  rec <- sens
  f1 <- ifelse(!is.na(prec) && !is.na(rec) && (prec + rec) > 0,
               2 * prec * rec / (prec + rec), NA)
  acc <- (tp + tn) / max(1, tp + tn + fp + fn)
  pe <- ((tp + fp) * (tp + fn) + (fn + tn) * (fp + tn)) /
        max(1, (tp + tn + fp + fn)^2)
  kap <- ifelse(pe < 1, (acc - pe) / (1 - pe), NA)
  c(tp = tp, fp = fp, tn = tn, fn = fn, sens = sens, spec = spec,
    prec = prec, rec = rec, f1 = f1, acc = acc, kappa = kap)
}

pred_rows <- list()
for (combo in track_models) {
  thr_use <- if (combo == "glmBoost+RF") thr_gbrf else
    if (combo %in% colnames(oof_prob))
      youden_thr(y_train, oof_prob[, combo]) else thr_best
  for (cn in names(cohort_sets)) {
    prob <- get(combo, envir = pred_store)[[cn]]
    if (is.null(prob)) next
    yy <- cohort_sets[[cn]]$y
    m <- cm6(yy, prob, thr_use)
    pred_rows[[length(pred_rows) + 1]] <- data.frame(
      model = combo, cohort = cn, sample_id = names(yy),
      truth = yy, prob = prob,
      pred_class = as.integer(prob >= thr_use),
      frozen_youden_threshold = thr_use,
      auc_cohort = auc_of(yy, prob),
      cm_tp = m["tp"], cm_fp = m["fp"], cm_tn = m["tn"], cm_fn = m["fn"],
      Sens = m["sens"], Spec = m["spec"], Prec = m["prec"],
      Rec = m["rec"], F1 = m["f1"], Acc = m["acc"], Kappa = m["kappa"])
  }
}
pred_tab <- do.call(rbind, pred_rows)
write_tsv(pred_tab, file.path(FIG7, "fig07_best_model_preds_cm.tsv"))

## ============================================================================
## 13. Track B — frozen independent generalization audit (bootstrap CIs)
## ============================================================================
boot_ci <- function(y, prob, B = 1000L, seed = SEED) {
  set.seed(seed)
  n <- length(y)
  a <- auc_of(y, prob); ap <- auprc_of(y, prob)
  ba <- bp <- numeric(B)
  for (b in seq_len(B)) {
    i <- sample.int(n, n, replace = TRUE)
    if (length(unique(y[i])) < 2) { ba[b] <- bp[b] <- NA; next }
    ba[b] <- auc_of(y[i], prob[i]); bp[b] <- auprc_of(y[i], prob[i])
  }
  qs <- function(v) quantile(v, c(0.025, 0.975), na.rm = TRUE)
  list(auc = a, auc_lo = unname(qs(ba)[1]), auc_hi = unname(qs(ba)[2]),
       auprc = ap, auprc_lo = unname(qs(bp)[1]), auprc_hi = unname(qs(bp)[2]))
}

trackB_rows <- list()
exp_batch_rows <- list()
for (combo in unique(c(nested_best, "glmBoost+RF"))) {
  thr_use <- if (combo == "glmBoost+RF") thr_gbrf else thr_best
  for (cn in c("TCGA_test", "MetaPTC_frozen", "MetaPTC_batch")) {
    prob <- get(combo, envir = pred_store)[[cn]]
    if (is.null(prob)) next
    yy <- cohort_sets[[cn]]$y
    ci <- boot_ci(yy, prob)
    m <- cm6(yy, prob, thr_use)
    row_df <- data.frame(
      model = combo, cohort = cn,
      selected_by = ifelse(combo == nested_best,
                           "nested_oof_auc_argmax",
                           "paper_nominated_glmBoost_RF"),
      frozen_youden_threshold = thr_use,
      n = length(yy), events = sum(yy == 1),
      AUROC = ci$auc, AUROC_lo = ci$auc_lo, AUROC_hi = ci$auc_hi,
      AUPRC = ci$auprc, AUPRC_lo = ci$auprc_lo, AUPRC_hi = ci$auprc_hi,
      Sens = m["sens"], Spec = m["spec"], F1 = m["f1"], Acc = m["acc"],
      Kappa = m["kappa"],
      roc_direction = "levels=c(0,1), direction='<' (fixed, never flipped)",
      preprocessing_mode = ifelse(cn == "MetaPTC_batch",
        "meta_batch_combat_unlabeled(batch_dependent_target_cohort=TRUE)",
        ifelse(cn == "MetaPTC_frozen",
               "meta_frozen_single_sample(train-frozen, single-patient-safe)",
               "tcga_train_frozen_scaler")),
      scale_note = ifelse(cn == "MetaPTC_frozen",
        "within-sample across-gene z-score (microarray single-sample) vs TCGA within-gene across-sample z-score; cross-platform probability calibration shift causes frozen-threshold Spec=0 when uncalibrated",
        ifelse(cn == "MetaPTC_batch",
               "within-cohort per-gene z-score (batch-dependent exploratory comparison; excluded from single-sample frozen generalization table)",
               "TCGA-train frozen gene-wise mean/SD z-score (same RNA-seq platform)")),
      bootstrap_B = 1000L,
      threshold_rule = "train-OOF Youden (sens+spec-1, fixed direction='<'), frozen",
      stringsAsFactors = FALSE)
    if (cn == "MetaPTC_batch") {
      exp_batch_rows[[length(exp_batch_rows) + 1]] <- row_df
    } else {
      trackB_rows[[length(trackB_rows) + 1]] <- row_df
    }
  }
}
trackB_tab <- do.call(rbind, trackB_rows)
exp_batch_tab <- do.call(rbind, exp_batch_rows)
write_tsv(trackB_tab,
          file.path(FIG7, "step09_frozen_generalization_summary.tsv"))
write_tsv(exp_batch_tab,
          file.path(FIG7, "step09_exploratory_batch_cohort_comparison.tsv"))

## self-check: fixed-direction AUROC from exported per-sample probs matches summary (<1e-12)
all_eval_tab <- rbind(trackB_tab, exp_batch_tab)
max_auc_diff <- max(vapply(seq_len(nrow(all_eval_tab)), function(i) {
  sub <- pred_tab[pred_tab$model == all_eval_tab$model[i] &
                  pred_tab$cohort == all_eval_tab$cohort[i], ]
  re_auc <- auc_of(sub$truth, sub$prob)
  abs(re_auc - all_eval_tab$AUROC[i])
}, numeric(1)))
stopifnot(is.finite(max_auc_diff), max_auc_diff < 1e-10)

## ============================================================================
## 14. Read-only MOESM2/MOESM3 comparison + final receipt
## ============================================================================
moesm2 <- tryCatch(
  as.data.frame(readxl::read_excel(file.path(
    PROJ, "intake", "supp", "41698_2026_1774_MOESM2_ESM.xlsx"))),
  error = function(e) NULL)
moesm3 <- tryCatch(
  as.data.frame(readxl::read_excel(file.path(
    PROJ, "intake", "supp", "41698_2026_1774_MOESM3_ESM.xlsx"))),
  error = function(e) NULL)
ref_cmp <- list(usage = "read-only audit comparison ONLY")
if (!is.null(moesm2)) {
  ref_cmp$moesm2_overlap_with_stable_features <-
    length(intersect(feats_full, moesm2$Features))
  ref_cmp$moesm2_n_unique_features <- length(unique(moesm2$Features))
  gbrf_ref <- moesm2$Features[moesm2$Algorithm == "glmBoost+RF"]
  our_gbrf_safe <- tryCatch({
    parts <- fit_selector("glmBoost", dtr_full, tag = "audit")
    rf <- randomForest::randomForest(
      x = dtr_full[, intersect(parts, colnames(dtr_full)), drop = FALSE],
      y = factor(y_train, levels = c(0, 1)), ntree = 300,
      importance = TRUE)
    imp <- randomForest::importance(rf, type = 1)[, 1]
    names(imp)[imp > 0]
  }, error = function(e) character(0))
  our_gbrf_genes <- unname(SAFE2REAL[our_gbrf_safe])
  ref_cmp$our_glmboost_rf_n_features <- length(our_gbrf_genes)
  ref_cmp$our_glmboost_rf_features <- our_gbrf_genes
  ref_cmp$moesm2_glmboost_rf_overlap <-
    length(intersect(our_gbrf_genes, gbrf_ref))
}
if (!is.null(moesm3)) {
  ref_cmp$moesm3_n_rows <- nrow(moesm3)
  ref_cmp$moesm3_tcga01_split_audit <- list(
    in_train = sum(moesm3$Samples %in% train_ids),
    in_test = sum(moesm3$Samples %in% test_ids),
    not_in_verified_cohort = sum(!(moesm3$Samples %in%
                                     c(train_ids, test_ids))))
  ref_cmp$moesm3_gsm_in_our_meta <- sum(moesm3$Samples %in% meta_ids)
}

fail_env <- as.list(.fail_log)
receipt <- list(
  step = "09_ml_111_combinations",
  generated_at = as.character(Sys.time()),
  runtime_minutes = as.numeric(difftime(Sys.time(), T0, units = "mins")),
  seed = SEED,
  cohort = list(
    n_train = length(train_ids), n_test = length(test_ids),
    n_meta = length(meta_ids),
    train_pN1_rate = mean(y_train), test_pN1_rate = mean(y_test)),
  gene_pool = list(
    n_scrna = length(scrna_genes), n_spatial = length(spat_genes),
    n_union = length(pool_union), n_common_bulk = length(pool)),
  nested_cv = list(
    outer_folds = K_OUTER,
    fold_reports = fold_report,
    nested_oof_auc = as.list(oof_auc),
    nested_oof_auprc = as.list(oof_auprc),
    nested_best_model = nested_best,
    full_train_features_n = length(feats_full),
    full_train_selection_rule = ss_full$rule,
    note = paste0(
      "1000x80% univariate-logistic score-test resampling stability ",
      "selection refit INSIDE every inner fold (counts vary per fold); ",
      "a resampling stability rule, NOT gene-level multiple-testing ",
      "inference.")),
  frozen_thresholds = list(
    roc_direction = "levels=c(0,1), direction='<' (fixed across OOF, 111 models, bootstrap, and exported preds; NEVER flipped)",
    max_abs_auc_diff_vs_exported_preds = max_auc_diff,
    youden_rule = "sens + spec - 1 on TCGA_train nested OOF (fixed direction='<', finite thresholds)",
    nested_best = thr_best, glmBoost_rf = thr_gbrf),
  meta_modes = list(
    meta_frozen_single_sample = paste0(
      "within-sample across-gene z-score over pool genes + train-median imputation of ",
      "missing genes (frozen from TCGA_train only); single-patient-safe. ",
      "Note: differs in scale from TCGA gene-wise across-sample z-score; frozen TCGA threshold ",
      "yields uncalibrated external specificity (preserved honestly in step09_frozen_generalization_summary.tsv)."),
    meta_batch_combat_unlabeled = paste0(
      "within-Meta-PTC quantile normalize + sva::ComBat(batch=gse_id, ",
      "mod=NULL) when >1 batch; n_batches=", meta_n_batches,
      ", combat_applied=", meta_combat_applied,
      ", unlabeled; batch_dependent_target_cohort=TRUE; segregated into step09_exploratory_batch_cohort_comparison.tsv.")),
  dca_audit = list(
    n_expected = nrow(dca_audit_tab),
    n_ok = sum(dca_audit_tab$status == "ok"),
    n_failed = sum(dca_audit_tab$status != "ok"),
    per_combo = dca_audit_tab),
  combos = list(
    n_total = length(COMBOS),
    n_fit_failures = sum(grepl("^fit\\|", names(fail_env))),
    failure_log = fail_env),
  reference_comparison = ref_cmp,
  leakage_assertions = list(
    patient_overlap_train_test = split_receipt$patient_overlap_train_test,
    patient_overlap_tcga_meta = split_receipt$patient_overlap_tcga_meta,
    joint_scaling_or_combat_across_cohorts = "NEVER performed",
    moesm_usage = "read-only audit only; no selection/split/threshold use")
)
write_json(receipt, file.path(RUNS, "step09_receipt.json"),
           auto_unbox = TRUE, pretty = TRUE)
msg("done -> %s", file.path(RUNS, "step09_receipt.json"))
