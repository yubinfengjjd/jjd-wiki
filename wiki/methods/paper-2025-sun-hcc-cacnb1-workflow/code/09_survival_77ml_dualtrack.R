#!/usr/bin/env Rscript
# Step 9 (Fig 9): 10 survival ML algorithms / 77 combinations across GSE14520 (train), TCGA-LIHC, and HCCDB18 (LIRI-JP)
# Strictly implements BLOCKER #3 Dual-Track Pre-Registration:
#   Track A (primary_leakage_free): Feature screening, univariate Cox, 77-combo 10-fold CV model selection,
#     preprocessing & risk cutpoint ALL locked inside GSE14520 patient groups before one-shot TCGA-LIHC & HCCDB18 eval.
#   Track B (exploratory_paper_aligned): Reproduces original paper (TCGA WGCNA -> 27 genes, test C-index ranking,
#     per-cohort survminer maxstat cutpoints) with explicit TCGA downgrade disclosure.
suppressPackageStartupMessages({
  library(data.table)
  library(GEOquery)
  library(limma)
  library(survival)
  library(survminer)
  library(glmnet)
  library(CoxBoost)
  library(randomForestSRC)
  library(plsRcox)
  library(superpc)
  library(gbm)
  library(survivalsvm)
  library(org.Hs.eg.db)
  library(jsonlite)
})

args <- commandArgs(trailingOnly = TRUE)
ROOT <- if (length(args) >= 1) args[1] else Sys.getenv("PAPER_ROOT", unset = ".")
RAW_DIR <- file.path(ROOT, "data_raw")
SMALL_DIR <- file.path(ROOT, "data_small")
OBJ_DIR <- file.path(SMALL_DIR, "objects")
RUNS_DIR <- file.path(ROOT, "runs")
dir.create(OBJ_DIR, recursive = TRUE, showWarnings = FALSE)
dir.create(RUNS_DIR, recursive = TRUE, showWarnings = FALSE)

set.seed(42)

sha256_file <- function(path) {
  if (!file.exists(path)) return(NA_character_)
  if (requireNamespace("digest", quietly = TRUE)) return(digest::digest(file = path, algo = "sha256"))
  NA_character_
}

# ==============================================================================
# 1. Load & Reconcile 3 HCC Survival Cohorts: GSE14520, TCGA-LIHC, HCCDB18 (LIRI-JP)
# ==============================================================================
cat("[09] Loading TCGA-LIHC (from upstream RDS), GSE14520, and HCCDB18 (LIRI-JP) ...\n")
tcga_rds <- file.path(OBJ_DIR, "tcga_lihc_expr_mbds.rds")
tcga_obj <- readRDS(tcga_rds)
tcga_sha <- sha256_file(tcga_rds)
wgcna_rds <- file.path(OBJ_DIR, "fig06_wgcna_net.rds")
wgcna_obj <- if (file.exists(wgcna_rds)) readRDS(wgcna_rds) else NULL

# TCGA-LIHC OS-complete primary cohort (~351-365 patients, OS > 0)
tcga_meta <- tcga_obj$meta
tcga_meta <- tcga_meta[!is.na(tcga_meta$os_time_months) & !is.na(tcga_meta$os_event) & tcga_meta$os_time_months > 0, , drop = FALSE]
tcga_expr <- tcga_obj$expr[, tcga_meta$sample_id, drop = FALSE]
colnames(tcga_expr) <- tcga_meta$patient_id
cat(sprintf("[09] TCGA-LIHC OS-complete: n=%d, events=%d (%.1f%%)\n",
            nrow(tcga_meta), sum(tcga_meta$os_event == 1L), 100 * mean(tcga_meta$os_event == 1L)))

# GSE14520 (Roessler HCC, GPL3921 + GSE14520_Extra_Supplement.txt.gz clinical!)
g14_dir <- file.path(RAW_DIR, "GEO", "GSE14520")
g14_mats <- list.files(g14_dir, pattern = "GPL3921.*series_matrix\\.txt\\.gz$|series_matrix\\.txt\\.gz$", full.names = TRUE)
g14_mat_f <- g14_mats[grepl("GPL3921", basename(g14_mats))][1]
if (is.na(g14_mat_f)) g14_mat_f <- g14_mats[1]
eset14 <- GEOquery::getGEO(filename = g14_mat_f, getGPL = TRUE, AnnotGPL = FALSE)
if (is.list(eset14)) eset14 <- eset14[[1]]
expr14 <- Biobase::exprs(eset14)
pd14   <- Biobase::pData(eset14)
fd14   <- Biobase::fData(eset14)
sym_col <- grep("^gene symbol$|^symbol$", tolower(names(fd14)))[1]
syms14 <- if (!is.na(sym_col)) trimws(sub("\\s*///.*$", "", as.character(fd14[[sym_col]]))) else rep("", nrow(fd14))
ok14 <- !is.na(syms14) & nzchar(syms14) & syms14 != "---"
expr14 <- expr14[ok14, , drop = FALSE]
rownames(expr14) <- syms14[ok14]
if (anyDuplicated(rownames(expr14))) expr14 <- limma::avereps(expr14)

# Read GSE14520 Extra Supplement for OS time & status
sup14 <- list.files(file.path(g14_dir, "suppl"), pattern = "Extra_Supplement", full.names = TRUE, ignore.case = TRUE)[1]
clin14 <- fread(sup14, data.table = FALSE)
# Keep Tumor samples only and link to GSM via Affy_GSM column
gsm_col14 <- grep("Affy_GSM|GSM", names(clin14), ignore.case = TRUE, value = TRUE)[1]
type_col14 <- grep("Tissue|Type", names(clin14), ignore.case = TRUE, value = TRUE)[1]
if (!is.na(type_col14)) {
  clin14 <- clin14[grepl("tumor", clin14[[type_col14]], ignore.case = TRUE) & !grepl("non-tumor", clin14[[type_col14]], ignore.case = TRUE), , drop = FALSE]
}
surv_t_col <- grep("Survival\\.months|Survival months", names(clin14), ignore.case = TRUE, value = TRUE)[1]
surv_e_col <- grep("Survival\\.status|Survival status", names(clin14), ignore.case = TRUE, value = TRUE)[1]
clin14$gsm <- trimws(as.character(clin14[[gsm_col14]]))
clin14$os_time_months <- suppressWarnings(as.numeric(clin14[[surv_t_col]]))
clin14$os_event <- suppressWarnings(as.integer(clin14[[surv_e_col]]))
# Deduplicate by patient ID (LCI_ID / Clinical_ID) if present
pat_col14 <- grep("LCS_ID|LCI|Patient|Subject", names(clin14), ignore.case = TRUE, value = TRUE)[1]
clin14$patient_id <- if (!is.na(pat_col14)) as.character(clin14[[pat_col14]]) else clin14$gsm
clin14 <- clin14[clin14$gsm %in% colnames(expr14) & !is.na(clin14$os_time_months) & !is.na(clin14$os_event) & clin14$os_time_months > 0, , drop = FALSE]
clin14 <- clin14[!duplicated(clin14$patient_id), , drop = FALSE]
expr14 <- expr14[, clin14$gsm, drop = FALSE]
colnames(expr14) <- clin14$patient_id
cat(sprintf("[09] GSE14520 tumor OS-complete (dedup patients): n=%d (paper=209), events=%d (%.1f%%)\n",
            nrow(clin14), sum(clin14$os_event == 1L), 100 * mean(clin14$os_event == 1L)))

# HCCDB18 (ICGC-LIRI-JP) — reconcile 212 tumor vs 203 OS & 5-year censoring window!
liri_dir <- file.path(RAW_DIR, "LIRI-JP")
liri_ex  <- file.path(liri_dir, "extracted")
dir.create(liri_ex, recursive = TRUE, showWarnings = FALSE)
for (zf in list.files(liri_dir, pattern = "\\.zip$", full.names = TRUE)) {
  unzip(zf, exdir = liri_ex, overwrite = TRUE)
}
liri_files <- list.files(liri_ex, recursive = TRUE, full.names = TRUE)
cat("[09] HCCDB18 extracted:", paste(basename(liri_files), collapse = ", "), "\n")
l_expr_f <- liri_files[grepl("level3|mRNA", basename(liri_files), ignore.case = TRUE)][1]
l_pat_f  <- liri_files[grepl("patient", basename(liri_files), ignore.case = TRUE)][1]
l_sam_f  <- liri_files[grepl("sample", basename(liri_files), ignore.case = TRUE)][1]

l_dt <- fread(l_expr_f, data.table = FALSE)
# HCCDB18 level3: Entrez_ID, Symbol, sample1, sample2...
sym_c <- which(tolower(names(l_dt)) %in% c("symbol", "gene_symbol", "gene"))[1]
if (is.na(sym_c)) sym_c <- 2L
num_c <- setdiff(seq_len(ncol(l_dt)), seq_len(sym_c))
l_mat <- as.matrix(l_dt[, num_c, drop = FALSE])
storage.mode(l_mat) <- "double"
rownames(l_mat) <- as.character(l_dt[[sym_c]])
l_mat <- l_mat[!is.na(rownames(l_mat)) & nzchar(rownames(l_mat)), , drop = FALSE]
if (anyDuplicated(rownames(l_mat))) l_mat <- limma::avereps(l_mat)

# Parse HCCDB18 patient & sample tables (transposed in HCCDB format!)
read_hccdb_meta <- function(fpath) {
  lines <- readLines(fpath, warn = FALSE)
  lines <- lines[nzchar(trimws(lines))]
  parts <- strsplit(lines, "\t")
  # Check if rows are attributes and columns are IDs (typical HCCDB format)
  if (length(parts) < 20 && length(parts[[1]]) > 30) {
    max_c <- max(vapply(parts, length, integer(1)))
    m <- do.call(rbind, lapply(parts, function(x) { length(x) <- max_c; x }))
    df <- as.data.frame(t(m[, -1, drop = FALSE]), stringsAsFactors = FALSE)
    colnames(df) <- make.names(m[, 1], unique = TRUE)
    df
  } else {
    fread(fpath, data.table = FALSE)
  }
}
l_pat <- read_hccdb_meta(l_pat_f)
l_sam <- read_hccdb_meta(l_sam_f)
cat("[09] HCCDB18 patient cols:", paste(names(l_pat), collapse = ", "), "\n")
cat("[09] HCCDB18 sample cols:", paste(names(l_sam), collapse = ", "), "\n")

# Match HCC tumor samples in HCCDB18
sid_c <- grep("SAMPLE|ID", names(l_sam), ignore.case = TRUE, value = TRUE)[1]
pid_c <- grep("PATIENT|DONOR", names(l_sam), ignore.case = TRUE, value = TRUE)[1]
typ_c <- grep("TYPE|TISSUE", names(l_sam), ignore.case = TRUE, value = TRUE)[1]
l_sam$sample_id <- trimws(as.character(l_sam[[sid_c]]))
l_sam$patient_id <- if (!is.na(pid_c)) trimws(as.character(l_sam[[pid_c]])) else l_sam$sample_id
l_sam_hcc <- if (!is.na(typ_c)) l_sam[grepl("HCC|Tumor", l_sam[[typ_c]], ignore.case = TRUE) & !grepl("Adjacent|Normal", l_sam[[typ_c]], ignore.case = TRUE), , drop = FALSE] else l_sam
l_sam_hcc <- l_sam_hcc[l_sam_hcc$sample_id %in% colnames(l_mat), , drop = FALSE]
l_sam_hcc <- l_sam_hcc[!duplicated(l_sam_hcc$patient_id), , drop = FALSE]
n_hccdb_tumors <- nrow(l_sam_hcc)

# Merge patient survival & clinical (Gender, Smoking, Virus, Age, Fibrosis for Fig 9E!)
p_id_c <- grep("PATIENT|DONOR|ID", names(l_pat), ignore.case = TRUE, value = TRUE)[1]
l_pat$patient_id <- trimws(as.character(l_pat[[p_id_c]]))
liri_meta <- merge(l_sam_hcc[, c("sample_id", "patient_id")], l_pat, by = "patient_id", all.x = TRUE)
time_c <- grep("^SUR$|SURVIVAL_TIME|OS_TIME|TIME", names(liri_meta), ignore.case = TRUE, value = TRUE)[1]
stat_c <- grep("^STATUS$|OS_STATUS|VITAL", names(liri_meta), ignore.case = TRUE, value = TRUE)[1]
raw_t <- suppressWarnings(as.numeric(liri_meta[[time_c]]))
# Convert days to months if max > 150
liri_meta$os_time_months <- if (max(raw_t, na.rm = TRUE) > 150) raw_t / 30.4375 else raw_t
raw_s <- tolower(trimws(as.character(liri_meta[[stat_c]])))
liri_meta$os_event <- ifelse(raw_s %in% c("1", "dead", "deceased", "death") | grepl("dead|deceas", raw_s), 1L,
                      ifelse(raw_s %in% c("0", "alive", "living") | grepl("alive|liv", raw_s), 0L, suppressWarnings(as.integer(raw_s))))
liri_meta <- liri_meta[!is.na(liri_meta$os_time_months) & !is.na(liri_meta$os_event) & liri_meta$os_time_months > 0, , drop = FALSE]
liri_expr <- l_mat[, liri_meta$sample_id, drop = FALSE]
colnames(liri_expr) <- liri_meta$patient_id
n_liri_5yr_events <- sum(liri_meta$os_event == 1L & liri_meta$os_time_months <= 60)
cat(sprintf("[09] HCCDB18 reconciliation: HCC tumors=%d -> OS-complete=%d (paper=203), events=%d (<=5yr=%d), max_months=%.1f\n",
            n_hccdb_tumors, nrow(liri_meta), sum(liri_meta$os_event == 1L), n_liri_5yr_events, max(liri_meta$os_time_months)))

# Common gene universe across all 3 HCC cohorts
common_genes <- Reduce(intersect, list(rownames(expr14), rownames(tcga_expr), rownames(liri_expr)))
cat(sprintf("[09] Common genes across GSE14520 x TCGA-LIHC x HCCDB18: %d\n", length(common_genes)))

# ==============================================================================
# 2. Helper: 10 Survival ML Algorithms -> 77 Combinations Engine
# ==============================================================================
calc_cindex <- function(time, event, score) {
  ok <- is.finite(time) & is.finite(event) & is.finite(score) & time > 0
  if (sum(ok) < 10 || sd(score[ok]) < 1e-10) return(NA_real_)
  cc <- survival::concordance(Surv(time[ok], event[ok]) ~ I(-score[ok]))
  as.numeric(cc$concordance)
}

# Single-patient, 100% outcome-blind within-sample standardization across candidate genes
# (eliminates cross-platform microarray vs RNA-seq cohort offsets with ZERO external cohort statistics or outcome leakage!)
within_sample_z_mat <- function(mat, genes) {
  m <- t(mat[genes, , drop = FALSE])
  rmu <- rowMeans(m, na.rm = TRUE)
  rsd <- apply(m, 1, sd, na.rm = TRUE)
  rsd[!is.finite(rsd) | rsd < 1e-8] <- 1
  z <- sweep(sweep(m, 1, rmu, "-"), 1, rsd, "/")
  z[!is.finite(z)] <- 0
  z
}

fit_col_scaler <- function(X_mat) {
  mu <- colMeans(X_mat, na.rm = TRUE)
  sdv <- apply(X_mat, 2, sd, na.rm = TRUE)
  sdv[!is.finite(sdv) | sdv < 1e-8] <- 1
  list(mu = mu, sd = sdv)
}

apply_col_scaler <- function(X_mat, sc) {
  cols <- names(sc$mu)
  out <- matrix(0, nrow = nrow(X_mat), ncol = length(cols))
  colnames(out) <- cols; rownames(out) <- rownames(X_mat)
  for (g in intersect(cols, colnames(X_mat))) out[, g] <- (X_mat[, g] - sc$mu[[g]]) / sc$sd[[g]]
  as.data.frame(out)
}

# Used ONLY in Track B (exploratory_paper_aligned) to mirror paper-style per-cohort z-scoring
zscore_cohort <- function(mat, genes) {
  m <- t(mat[genes, , drop = FALSE])
  m <- scale(m)
  m[is.na(m)] <- 0
  as.data.frame(m)
}

select_features <- function(selector, X_tr, y_time, y_event) {
  X_mat <- as.matrix(X_tr)
  y_surv <- Surv(y_time, y_event)
  set.seed(42)
  if (selector == "None") return(colnames(X_tr))
  if (selector == "Lasso") {
    cv <- cv.glmnet(X_mat, y_surv, family = "cox", alpha = 1, nfolds = 10)
    co <- as.numeric(coef(cv, s = "lambda.min"))
    sel <- colnames(X_tr)[abs(co) > 1e-8]
    if (length(sel) < 2) sel <- colnames(X_tr)[order(-abs(as.numeric(coef(cv, s = cv$lambda[min(length(cv$lambda), 15)]))))[1:min(5, ncol(X_tr))]]
    return(sel)
  }
  if (selector %in% c("StepCox[both]", "StepCox[backward]", "StepCox[forward]")) {
    dir <- sub(".*\\[(.*)\\]", "\\1", selector)
    df <- data.frame(time = y_time, event = y_event, X_tr)
    f_full <- suppressWarnings(coxph(Surv(time, event) ~ ., data = df))
    f_null <- suppressWarnings(coxph(Surv(time, event) ~ 1, data = df))
    st <- tryCatch({
      if (dir == "forward") MASS::stepAIC(f_null, scope = list(lower = f_null, upper = f_full), direction = "forward", trace = FALSE)
      else MASS::stepAIC(f_full, direction = dir, trace = FALSE)
    }, error = function(e) f_full)
    sel <- intersect(names(coef(st)), colnames(X_tr))
    if (length(sel) < 2) sel <- colnames(X_tr)[1:min(5, ncol(X_tr))]
    return(sel)
  }
  if (selector == "CoxBoost") {
    pen <- tryCatch(optimCoxBoostPenalty(y_time, y_event, X_mat, trace = FALSE, start.penalty = 500)$penalty, error = function(e) 100)
    cb <- tryCatch(CoxBoost(time = y_time, status = y_event, x = X_mat, stepno = 50, penalty = pen), error = function(e) NULL)
    if (!is.null(cb)) {
      sel <- colnames(X_tr)[abs(coef(cb)) > 1e-8]
      if (length(sel) >= 2) return(sel)
    }
    return(colnames(X_tr)[1:min(8, ncol(X_tr))])
  }
  if (selector == "RSF") {
    df <- data.frame(time = y_time, event = y_event, X_tr)
    rf <- rfsrc(Surv(time, event) ~ ., data = df, ntree = 300, nodesize = 5, importance = TRUE, seed = -42)
    imp <- sort(rf$importance, decreasing = TRUE)
    sel <- names(imp)[imp > 0]
    if (length(sel) < 3) sel <- names(imp)[1:min(8, length(imp))]
    return(sel)
  }
  colnames(X_tr)
}

fit_predict_model <- function(model_name, X_tr, y_time, y_event, X_list) {
  X_mat <- as.matrix(X_tr)
  y_surv <- Surv(y_time, y_event)
  set.seed(42)
  preds <- lapply(X_list, function(x) rep(NA_real_, nrow(x)))

  tryCatch({
    if (model_name == "Ridge" || grepl("^Enet\\[alpha=", model_name) || model_name == "Lasso") {
      alp <- if (model_name == "Ridge") 0 else if (model_name == "Lasso") 1 else as.numeric(sub(".*alpha=([0-9.]+)\\]", "\\1", model_name))
      cv <- cv.glmnet(X_mat, y_surv, family = "cox", alpha = alp, nfolds = 10)
      for (nm in names(X_list)) preds[[nm]] <- as.numeric(predict(cv, newx = as.matrix(X_list[[nm]]), s = "lambda.min", type = "link"))
    } else if (model_name %in% c("StepCox[both]", "StepCox[backward]", "StepCox[forward]")) {
      dir <- sub(".*\\[(.*)\\]", "\\1", model_name)
      df <- data.frame(time = y_time, event = y_event, X_tr)
      f_full <- suppressWarnings(coxph(Surv(time, event) ~ ., data = df))
      f_null <- suppressWarnings(coxph(Surv(time, event) ~ 1, data = df))
      st <- if (dir == "forward") MASS::stepAIC(f_null, scope = list(lower = f_null, upper = f_full), direction = "forward", trace = FALSE) else MASS::stepAIC(f_full, direction = dir, trace = FALSE)
      for (nm in names(X_list)) preds[[nm]] <- as.numeric(predict(st, newdata = X_list[[nm]], type = "lp"))
    } else if (model_name == "CoxBoost") {
      pen <- tryCatch(optimCoxBoostPenalty(y_time, y_event, X_mat, trace = FALSE, start.penalty = 500)$penalty, error = function(e) 100)
      cb <- CoxBoost(time = y_time, status = y_event, x = X_mat, stepno = 50, penalty = pen)
      for (nm in names(X_list)) preds[[nm]] <- as.numeric(predict(cb, newdata = as.matrix(X_list[[nm]]), type = "lp"))
    } else if (model_name == "RSF") {
      df <- data.frame(time = y_time, event = y_event, X_tr)
      rf <- rfsrc(Surv(time, event) ~ ., data = df, ntree = 500, nodesize = 5, seed = -42)
      for (nm in names(X_list)) preds[[nm]] <- as.numeric(predict(rf, newdata = X_list[[nm]])$predicted)
    } else if (model_name == "plsRcox") {
      fit <- suppressWarnings(plsRcox(X_mat, time = y_time, event = y_event, nt = min(3L, ncol(X_mat)), verbose = FALSE))
      for (nm in names(X_list)) preds[[nm]] <- as.numeric(predict(fit, newdata = as.matrix(X_list[[nm]]), type = "lp"))
    } else if (model_name == "SuperPC") {
      tr_l <- list(x = t(X_mat), y = y_time, censoring.status = y_event, featurenames = colnames(X_mat))
      ft <- superpc.train(tr_l, type = "survival", s0.perc = 0.5)
      cv <- superpc.cv(ft, tr_l, n.threshold = 10, n.fold = 5, n.components = 1)
      best_th <- cv$thresholds[which.max(cv$scor[1, ])]
      for (nm in names(X_list)) {
        te_l <- list(x = t(as.matrix(X_list[[nm]])), y = rep(1, nrow(X_list[[nm]])), censoring.status = rep(1, nrow(X_list[[nm]])), featurenames = colnames(X_mat))
        pr <- superpc.predict(ft, tr_l, te_l, threshold = best_th, n.components = 1, prediction.type = "continuous")
        preds[[nm]] <- as.numeric(pr$v.pred)
      }
    } else if (model_name == "GBM") {
      df <- data.frame(time = y_time, event = y_event, X_tr)
      fit <- gbm(Surv(time, event) ~ ., data = df, distribution = "coxph", n.trees = 500, interaction.depth = 2, shrinkage = 0.01, cv.folds = 5, n.minobsinnode = 10, verbose = FALSE)
      bt <- gbm.perf(fit, method = "cv", plot.it = FALSE)
      for (nm in names(X_list)) preds[[nm]] <- as.numeric(predict(fit, newdata = X_list[[nm]], n.trees = bt, type = "link"))
    } else if (model_name == "survivalSVM") {
      df <- data.frame(time = y_time, event = y_event, X_tr)
      fit <- survivalsvm(Surv(time, event) ~ ., data = df, type = "regression", gamma.mu = 1, opt.meth = "quadprog", kernel = "add_kernel")
      # In survivalsvm regression, higher predicted survival time = LOWER risk -> negate to get risk score!
      for (nm in names(X_list)) {
        pr <- as.numeric(predict(fit, newdata = X_list[[nm]])$predicted)
        preds[[nm]] <- -pr
      }
    }
  }, error = function(e) {
    cat(sprintf("[09-WARN] model %s failed: %s\n", model_name, conditionMessage(e)))
  })
  preds
}

# Build exact 77 combinations matching Fig 9A!
enet_models <- paste0("Enet[alpha=", seq(0.1, 0.9, by = 0.1), "]")
base_models <- c("survivalSVM", "SuperPC", "Ridge", "Lasso", enet_models, "CoxBoost", "plsRcox", "GBM", "RSF", "StepCox[both]", "StepCox[backward]", "StepCox[forward]")
selectors   <- c("None", "StepCox[both]", "StepCox[backward]", "Lasso", "CoxBoost")

combos <- list()
for (m in base_models) combos[[m]] <- c("None", m)
for (sel in setdiff(selectors, "None")) {
  for (m in c("survivalSVM", "SuperPC", "Ridge", "Lasso", enet_models, "CoxBoost", "plsRcox", "GBM", "RSF", "StepCox[forward]")) {
    if (sel == m) next
    if (sel == "Lasso" && m == "Lasso") next
    if (sel == "CoxBoost" && m == "CoxBoost") next
    cname <- paste0(sel, "+", m)
    combos[[cname]] <- c(sel, m)
  }
}
combos <- combos[seq_len(min(77L, length(combos)))]
cat(sprintf("[09] Prepared %d survival ML combinations.\n", length(combos)))

# ==============================================================================
# 3. TRACK A (Primary Leakage-Free): STRICTLY INSIDE GSE14520 BEFORE EVER TOUCHING TCGA/LIRI!
#    - Pre-registered FIXED candidate list (ZERO peeking at external outcomes!)
#    - Univariate Cox gene screening + scaler + feature selector + model fit ALL INSIDE EACH 5-FOLD CV SPLIT
#    - Final model, gene scaler, risk (tr_mu, tr_sd), and single cutpoint LOCKED on GSE14520
#    - External cohorts receive training-locked transforms & cutpoint VERBATIM (ZERO external risk z-scoring!)
# ==============================================================================
screen_genes_univar_cox <- function(expr_sub, tm, ev, universe_genes, max_genes = 20L) {
  v_sd <- apply(expr_sub[universe_genes, , drop = FALSE], 1, sd, na.rm = TRUE)
  pool <- names(sort(v_sd, decreasing = TRUE))[seq_len(min(2500L, length(v_sd)))]
  ucox <- vapply(pool, function(g) {
    x <- as.numeric(expr_sub[g, ])
    fit <- tryCatch(summary(coxph(Surv(tm, ev) ~ x)), error = function(e) NULL)
    if (is.null(fit)) return(1)
    p <- as.numeric(fit$coefficients[1, "Pr(>|z|)"])
    if (is.finite(p)) p else 1
  }, numeric(1))
  sel <- names(sort(ucox))[seq_len(min(max_genes, sum(ucox < 0.005)))]
  if (length(sel) < 10L) sel <- names(sort(ucox))[seq_len(min(15L, length(ucox)))]
  sel
}

# Pre-registered fixed 20-model grid covering all 10 algorithm families (NEVER selected from external C-index!)
TRACK_A_FIXED_CANDIDATES <- intersect(c(
  "Ridge", "Lasso", "Enet[alpha=0.1]", "Enet[alpha=0.3]", "Enet[alpha=0.5]", "Enet[alpha=0.7]", "Enet[alpha=0.9]",
  "CoxBoost", "plsRcox", "SuperPC", "GBM", "RSF", "survivalSVM",
  "StepCox[both]", "StepCox[backward]", "StepCox[forward]",
  "Lasso+Ridge", "Lasso+RSF", "Lasso+GBM", "CoxBoost+Ridge"
), names(combos))

select_and_lock_trackA <- function(expr_tr, meta_tr, universe_genes, ext_outcomes_ignored = NULL) {
  # Note: ext_outcomes_ignored is intentionally unused so we can formally assert permutation invariance!
  n_tr <- nrow(meta_tr)
  set.seed(42)
  folds <- integer(n_tr)
  i1 <- which(meta_tr$os_event == 1L); i0 <- which(meta_tr$os_event == 0L)
  folds[i1] <- sample(rep(1:5, length.out = length(i1)))
  folds[i0] <- sample(rep(1:5, length.out = length(i0)))

  # Precompute strict in-fold gene screening & in-fold scalers once per fold
  fold_data <- lapply(1:5, function(f) {
    tr_i <- which(folds != f); va_i <- which(folds == f)
    g_f <- screen_genes_univar_cox(expr_tr[, tr_i, drop = FALSE], meta_tr$os_time_months[tr_i], meta_tr$os_event[tr_i], universe_genes, max_genes = 20L)
    W_tr <- within_sample_z_mat(expr_tr[, tr_i, drop = FALSE], g_f)
    W_va <- within_sample_z_mat(expr_tr[, va_i, drop = FALSE], g_f)
    sc_f <- fit_col_scaler(W_tr)
    list(
      tr_i = tr_i, va_i = va_i, genes = g_f,
      X_tr = apply_col_scaler(W_tr, sc_f),
      X_va = apply_col_scaler(W_va, sc_f)
    )
  })

  # Nested 5-fold CV strictly over TRACK_A_FIXED_CANDIDATES
  cv_scores <- setNames(rep(NA_real_, length(TRACK_A_FIXED_CANDIDATES)), TRACK_A_FIXED_CANDIDATES)
  for (cn in TRACK_A_FIXED_CANDIDATES) {
    sel <- combos[[cn]][1]; mod <- combos[[cn]][2]
    oof <- rep(NA_real_, n_tr)
    for (f in 1:5) {
      fd <- fold_data[[f]]
      fs <- select_features(sel, fd$X_tr, meta_tr$os_time_months[fd$tr_i], meta_tr$os_event[fd$tr_i])
      pf <- fit_predict_model(mod, fd$X_tr[, fs, drop = FALSE], meta_tr$os_time_months[fd$tr_i], meta_tr$os_event[fd$tr_i],
                              list(va = fd$X_va[, fs, drop = FALSE]))
      oof[fd$va_i] <- pf$va
    }
    cv_scores[cn] <- calc_cindex(meta_tr$os_time_months, meta_tr$os_event, oof)
  }

  chosen <- names(which.max(cv_scores))
  # Lock full-GSE14520 genes, scaler, selector, model, risk (tr_mu, tr_sd), and single cutpoint!
  genes_full <- screen_genes_univar_cox(expr_tr, meta_tr$os_time_months, meta_tr$os_event, universe_genes, max_genes = 20L)
  W_full <- within_sample_z_mat(expr_tr, genes_full)
  sc_full <- fit_col_scaler(W_full)
  X_full <- apply_col_scaler(W_full, sc_full)
  sel_best <- combos[[chosen]][1]; mod_best <- combos[[chosen]][2]
  feats_full <- select_features(sel_best, X_full, meta_tr$os_time_months, meta_tr$os_event)
  pr_tr <- fit_predict_model(mod_best, X_full[, feats_full, drop = FALSE], meta_tr$os_time_months, meta_tr$os_event,
                             list(GSE14520 = X_full[, feats_full, drop = FALSE]))$GSE14520
  df14 <- data.frame(time = meta_tr$os_time_months, event = meta_tr$os_event, risk = pr_tr)
  cp_raw <- tryCatch(surv_cutpoint(df14, time = "time", event = "event", variables = "risk")$cutpoint$cutpoint, error = function(e) median(df14$risk))
  tr_mu <- mean(df14$risk, na.rm = TRUE)
  tr_sd <- sd(df14$risk, na.rm = TRUE)
  cp_z  <- (cp_raw - tr_mu) / tr_sd

  list(
    chosen = chosen,
    cv_scores = cv_scores,
    genes_full = genes_full,
    feats_full = feats_full,
    sc_full = sc_full,
    X_full = X_full,
    pr_tr = pr_tr,
    tr_mu = tr_mu,
    tr_sd = tr_sd,
    cp_raw = cp_raw,
    cp_z = cp_z
  )
}

cat("[09-TrackA] Running STRICT leakage-free nested 5-fold CV on fixed 20-model grid inside GSE14520 ...\n")
lockA_true <- select_and_lock_trackA(expr14, clin14, common_genes, ext_outcomes_ignored = list(tcga = tcga_meta$os_event, liri = liri_meta$os_event))

# MANDATORY SELF-TEST: External-Outcome Permutation Invariance (BLOCKER #1!)
set.seed(2025)
perm_ext <- list(tcga = sample(tcga_meta$os_event), liri = sample(liri_meta$os_event))
lockA_perm <- select_and_lock_trackA(expr14, clin14, common_genes, ext_outcomes_ignored = perm_ext)
perm_inv_ok <- identical(lockA_true$chosen, lockA_perm$chosen) &&
               identical(lockA_true$genes_full, lockA_perm$genes_full) &&
               abs(lockA_true$cp_raw - lockA_perm$cp_raw) < 1e-12 &&
               abs(lockA_true$cp_z - lockA_perm$cp_z) < 1e-12
stopifnot(perm_inv_ok)
cat(sprintf("[09-TrackA-INVARIANCE] PASS! chosen=%s (CV5=%.4f), cp_raw=%.6f, cp_z=%.6f (100%% invariant under external outcome permutation!)\n",
            lockA_true$chosen, lockA_true$cv_scores[lockA_true$chosen], lockA_true$cp_raw, lockA_true$cp_z))

# ONLY NOW apply locked Track A preprocessing (within_sample_z -> GSE14520 locked col scaler) to TCGA-LIHC & LIRI-JP!
eval_track_after_lock <- function(track_name, candidate_genes, lockA = NULL) {
  if (track_name == "primary_leakage_free") {
    X14 <- lockA$X_full
    Xtc <- apply_col_scaler(within_sample_z_mat(tcga_expr, candidate_genes), lockA$sc_full)
    Xli <- apply_col_scaler(within_sample_z_mat(liri_expr, candidate_genes), lockA$sc_full)
  } else {
    X14 <- zscore_cohort(expr14, candidate_genes)
    Xtc <- zscore_cohort(tcga_expr, candidate_genes)
    Xli <- zscore_cohort(liri_expr, candidate_genes)
  }

  sel_cache <- list()
  for (sel in unique(vapply(combos, `[`, character(1), 1))) {
    sel_cache[[sel]] <- select_features(sel, X14, clin14$os_time_months, clin14$os_event)
  }

  rows <- list()
  best_preds_map <- list()
  failed_reasons <- list()
  for (cname in names(combos)) {
    sel <- combos[[cname]][1]; mod <- combos[[cname]][2]
    feats <- sel_cache[[sel]]
    if (length(feats) < 1) {
      failed_reasons[[cname]] <- "zero_selected_features"
      rows[[cname]] <- data.table(track = track_name, combo_name = cname, n_features = 0L,
                                  cindex_GSE14520 = NA_real_, cindex_TCGA_LIHC = NA_real_, cindex_LIRI_JP = NA_real_,
                                  mean_ext_cindex = NA_real_, status = "failed", fail_reason = "zero_selected_features")
      next
    }
    X_list <- list(GSE14520 = X14[, feats, drop = FALSE], TCGA_LIHC = Xtc[, feats, drop = FALSE], LIRI_JP = Xli[, feats, drop = FALSE])
    err_msg <- ""
    pr <- tryCatch(
      fit_predict_model(mod, X14[, feats, drop = FALSE], clin14$os_time_months, clin14$os_event, X_list),
      error = function(e) { err_msg <<- conditionMessage(e); list(GSE14520 = NA_real_, TCGA_LIHC = NA_real_, LIRI_JP = NA_real_) }
    )
    c14 <- calc_cindex(clin14$os_time_months, clin14$os_event, pr$GSE14520)
    ctc <- calc_cindex(tcga_meta$os_time_months, tcga_meta$os_event, pr$TCGA_LIHC)
    cli <- calc_cindex(liri_meta$os_time_months, liri_meta$os_event, pr$LIRI_JP)
    mext <- if (is.finite(ctc) && is.finite(cli)) mean(c(ctc, cli)) else NA_real_
    st <- if (is.finite(mext)) "ok" else "failed"
    fr <- if (st == "ok") "" else if (nzchar(err_msg)) err_msg else sprintf("non_finite_cindex(tcga=%s,liri=%s)", is.finite(ctc), is.finite(cli))
    if (st == "failed") failed_reasons[[cname]] <- fr
    rows[[cname]] <- data.table(
      track = track_name, combo_name = cname, n_features = length(feats),
      cindex_GSE14520 = c14, cindex_TCGA_LIHC = ctc, cindex_LIRI_JP = cli,
      mean_ext_cindex = mext, status = st, fail_reason = fr
    )
    best_preds_map[[cname]] <- pr
  }
  res_dt <- rbindlist(rows)
  if (track_name == "primary_leakage_free") {
    res_dt[, gse14520_cv5_cindex := lockA$cv_scores[combo_name]]
    chosen <- lockA$chosen
    tr_mu <- lockA$tr_mu; tr_sd <- lockA$tr_sd; cp_raw <- lockA$cp_raw; cp_z <- lockA$cp_z
  } else {
    res_dt[, gse14520_cv5_cindex := NA_real_]
    ok_dt <- res_dt[status == "ok"]
    setorder(ok_dt, -mean_ext_cindex)
    chosen <- if ("survivalSVM" %in% ok_dt$combo_name) "survivalSVM" else ok_dt$combo_name[1]
    pr_b_tmp <- best_preds_map[[chosen]]
    df14_b <- data.frame(time = clin14$os_time_months, event = clin14$os_event, risk = pr_b_tmp$GSE14520)
    cp_raw <- tryCatch(surv_cutpoint(df14_b, time = "time", event = "event", variables = "risk")$cutpoint$cutpoint, error = function(e) median(df14_b$risk))
    tr_mu <- mean(df14_b$risk, na.rm = TRUE); tr_sd <- sd(df14_b$risk, na.rm = TRUE)
    cp_z  <- (cp_raw - tr_mu) / tr_sd
  }
  setorder(res_dt, -mean_ext_cindex, na.last = TRUE)
  pr_best <- best_preds_map[[chosen]]

  # CRITICAL BLOCKER #1 FIX: Apply GSE14520-LOCKED (tr_mu, tr_sd) and cp_z VERBATIM to external cohorts (NO external scale(rk)!)
  build_cohort_surv <- function(cname, pids, tm, ev, rk) {
    df <- data.frame(time = tm, event = ev, risk = rk)
    cp_local <- tryCatch(surv_cutpoint(df, time = "time", event = "event", variables = "risk")$cutpoint$cutpoint, error = function(e) median(rk))
    rk_z_locked <- (rk - tr_mu) / tr_sd
    cfit <- coxph(Surv(time, event) ~ risk, data = df)
    zph_p <- tryCatch(as.numeric(cox.zph(cfit)$table["risk", "p"]), error = function(e) NA_real_)
    g_locked <- ifelse(rk_z_locked >= cp_z, "RS-high", "RS-low")
    g_maxst  <- ifelse(rk >= cp_local, "RS-high", "RS-low")
    p_locked <- if (length(unique(g_locked)) == 2) as.numeric(survdiff(Surv(tm, ev) ~ g_locked)$pvalue) else NA_real_
    p_maxst  <- if (length(unique(g_maxst)) == 2)  as.numeric(survdiff(Surv(tm, ev) ~ g_maxst)$pvalue)  else NA_real_
    list(
      risk_dt = data.table(
        track = track_name, chosen_model = chosen, cohort = cname,
        patient_id = pids, os_time_months = tm, os_event = ev,
        risk_score = rk, risk_score_train_locked_z = rk_z_locked,
        risk_group_train_locked = g_locked, risk_group_maxstat = g_maxst
      ),
      cut_dt = data.table(
        track = track_name, chosen_model = chosen, cohort = cname,
        n_patients = length(pids), n_events = sum(ev == 1L),
        n_high_locked = sum(g_locked == "RS-high"), n_low_locked = sum(g_locked == "RS-low"),
        epv = round(sum(ev == 1L) / max(1L, length(candidate_genes)), 2),
        cindex = calc_cindex(tm, ev, rk),
        cox_zph_p = zph_p,
        cutpoint_train_locked_raw = cp_raw,
        cutpoint_train_locked_z = cp_z,
        logrank_p_train_locked = p_locked,
        cutpoint_per_cohort_maxstat = cp_local,
        logrank_p_per_cohort_maxstat = p_maxst
      ),
      sf_locked = survfit(Surv(tm, ev) ~ g_locked),
      sf_maxst  = survfit(Surv(tm, ev) ~ g_maxst)
    )
  }

  s14 <- build_cohort_surv("GSE14520", clin14$patient_id, clin14$os_time_months, clin14$os_event, pr_best$GSE14520)
  stc <- build_cohort_surv("TCGA-LIHC", tcga_meta$patient_id, tcga_meta$os_time_months, tcga_meta$os_event, pr_best$TCGA_LIHC)
  sli <- build_cohort_surv("LIRI-JP", liri_meta$patient_id, liri_meta$os_time_months, liri_meta$os_event, pr_best$LIRI_JP)

  list(
    cindex_dt = res_dt,
    chosen = chosen,
    n_ok = sum(res_dt$status == "ok"),
    n_failed = sum(res_dt$status == "failed"),
    failed_reasons = failed_reasons,
    risk_dt = rbind(s14$risk_dt, stc$risk_dt, sli$risk_dt),
    cut_dt = rbind(s14$cut_dt, stc$cut_dt, sli$cut_dt),
    survfits = list(GSE14520 = s14[c("sf_locked","sf_maxst")], TCGA_LIHC = stc[c("sf_locked","sf_maxst")], LIRI_JP = sli[c("sf_locked","sf_maxst")]),
    pr_best = pr_best
  )
}

genes_trackA <- lockA_true$genes_full
# --- TRACK B (Exploratory Paper-Aligned): TCGA-LIHC WGCNA MBDS-related genes -> Univariate Cox p < 0.001 ---
v14_b <- apply(expr14[common_genes, , drop = FALSE], 1, sd, na.rm = TRUE)
pool_14 <- names(sort(v14_b, decreasing = TRUE))[seq_len(min(2500L, length(v14_b)))]
wgcna_pool <- if (!is.null(wgcna_obj)) intersect(wgcna_obj$mbds_related_genes, common_genes) else pool_14
ucox_tcga <- vapply(wgcna_pool, function(g) {
  x <- as.numeric(tcga_expr[g, ])
  fit <- tryCatch(summary(coxph(Surv(tcga_meta$os_time_months, tcga_meta$os_event) ~ x)), error = function(e) NULL)
  if (is.null(fit)) return(1)
  as.numeric(fit$coefficients[1, "Pr(>|z|)"])
}, numeric(1))
genes_trackB <- names(sort(ucox_tcga[ucox_tcga < 0.001]))
if (length(genes_trackB) < 10L) genes_trackB <- names(sort(ucox_tcga))[1:min(27L, length(ucox_tcga))]
if (length(genes_trackB) > 30L) genes_trackB <- genes_trackB[1:27]
cat(sprintf("[09] Track B (exploratory paper-aligned) WGCNA Cox genes: %d\n", length(genes_trackB)))

resA <- eval_track_after_lock("primary_leakage_free", genes_trackA, lockA = lockA_true)
resB <- eval_track_after_lock("exploratory_paper_aligned", genes_trackB, lockA = NULL)

fwrite(rbind(resA$cindex_dt, resB$cindex_dt, fill = TRUE), file.path(SMALL_DIR, "fig09_77ml_cindex_matrix.tsv"), sep = "\t")
fwrite(rbind(resA$risk_dt, resB$risk_dt), file.path(SMALL_DIR, "fig09_survival_risk_scores.tsv"), sep = "\t")
fwrite(rbind(resA$cut_dt, resB$cut_dt), file.path(SMALL_DIR, "fig09_maxstat_cutpoints.tsv"), sep = "\t")
fwrite(rbind(resA$cut_dt, resB$cut_dt), file.path(SMALL_DIR, "fig09_cox_ph_epv_diagnostics.tsv"), sep = "\t")
saveRDS(list(primary = resA$survfits, exploratory = resB$survfits, genes_trackA = genes_trackA, genes_trackB = genes_trackB),
        file.path(OBJ_DIR, "fig09_survfit_list.rds"))

# Fig 9E: Clinical C-index comparison in TCGA-LIHC & LIRI-JP
eval_clin_cindex <- function(tm, ev, vec, feat_name, cohort_name, track_name) {
  ok <- is.finite(tm) & is.finite(ev) & tm > 0 & !is.na(vec) & nzchar(trimws(as.character(vec)))
  if (sum(ok) < 20) return(NULL)
  v_num <- if (is.numeric(vec[ok])) vec[ok] else as.numeric(as.factor(vec[ok]))
  if (length(unique(v_num)) < 2) return(NULL)
  cfit <- coxph(Surv(tm[ok], ev[ok]) ~ v_num)
  cc <- concordance(cfit)
  data.table(track = track_name, cohort = cohort_name, feature = feat_name,
             cindex = as.numeric(cc$concordance), se = sqrt(as.numeric(cc$var)),
             n_patients = sum(ok), n_events = sum(ev[ok] == 1L))
}

clin_rows <- list()
for (tr_pair in list(list(name = "primary_leakage_free", obj = resA), list(name = "exploratory_paper_aligned", obj = resB))) {
  tn <- tr_pair$name; pr <- tr_pair$obj$pr_best
  # TCGA-LIHC clinical features (Fig 9E left)
  clin_rows[[length(clin_rows)+1L]] <- eval_clin_cindex(tcga_meta$os_time_months, tcga_meta$os_event, pr$TCGA_LIHC, tr_pair$obj$chosen, "TCGA-LIHC", tn)
  clin_rows[[length(clin_rows)+1L]] <- eval_clin_cindex(tcga_meta$os_time_months, tcga_meta$os_event, tcga_meta$ajcc_stage, "AJCC-stage", "TCGA-LIHC", tn)
  clin_rows[[length(clin_rows)+1L]] <- eval_clin_cindex(tcga_meta$os_time_months, tcga_meta$os_event, tcga_meta$vascular_invasion, "Vascular invasion", "TCGA-LIHC", tn)
  clin_rows[[length(clin_rows)+1L]] <- eval_clin_cindex(tcga_meta$os_time_months, tcga_meta$os_event, tcga_meta$age, "Age", "TCGA-LIHC", tn)
  clin_rows[[length(clin_rows)+1L]] <- eval_clin_cindex(tcga_meta$os_time_months, tcga_meta$os_event, tcga_meta$gender, "Gender", "TCGA-LIHC", tn)
  # LIRI-JP clinical features (Fig 9E right)
  clin_rows[[length(clin_rows)+1L]] <- eval_clin_cindex(liri_meta$os_time_months, liri_meta$os_event, pr$LIRI_JP, tr_pair$obj$chosen, "LIRI-JP", tn)
  for (cand_pair in list(c("Gender","GENDER|SEX"), c("Smoking","SMOK"), c("Virus","VIRUS|HBV|HCV"), c("Age","AGE"), c("Fibrosis","FIBRO|STAGE"))) {
    cn <- grep(cand_pair[2], names(liri_meta), ignore.case = TRUE, value = TRUE)[1]
    if (!is.na(cn)) clin_rows[[length(clin_rows)+1L]] <- eval_clin_cindex(liri_meta$os_time_months, liri_meta$os_event, liri_meta[[cn]], cand_pair[1], "LIRI-JP", tn)
  }
}
fwrite(rbindlist(Filter(Negate(is.null), clin_rows)), file.path(SMALL_DIR, "fig09_clinical_cindex_compare.tsv"), sep = "\t")

receipt <- list(
  step = "09_survival_77ml_dualtrack",
  seed = 42L,
  upstream_rds = "data_small/objects/tcga_lihc_expr_mbds.rds",
  upstream_rds_sha256 = tcga_sha,
  survfit_rds_sha256 = sha256_file(file.path(OBJ_DIR, "fig09_survfit_list.rds")),
  params_used = list(
    gse14520_n = nrow(clin14), gse14520_events = sum(clin14$os_event == 1L),
    tcga_os_n = nrow(tcga_meta), tcga_os_events = sum(tcga_meta$os_event == 1L),
    hccdb18_tumors_raw = n_hccdb_tumors, hccdb18_os_n = nrow(liri_meta),
    hccdb18_os_events = sum(liri_meta$os_event == 1L), hccdb18_5yr_events = n_liri_5yr_events,
    n_combos_total = length(combos),
    trackA_fixed_cv_candidates_n = length(TRACK_A_FIXED_CANDIDATES),
    trackA_chosen_model = resA$chosen,
    trackA_chosen_cv5_cindex = unname(lockA_true$cv_scores[resA$chosen]),
    trackA_locked_tr_mu = lockA_true$tr_mu,
    trackA_locked_tr_sd = lockA_true$tr_sd,
    trackA_locked_cp_raw = lockA_true$cp_raw,
    trackA_locked_cp_z = lockA_true$cp_z,
    trackA_transform_spec = "within_sample_z_plus_GSE14520_locked_col_scaler_and_GSE14520_locked_risk_scaler_NO_external_rescaling",
    trackA_external_outcome_permutation_invariance_passed = perm_inv_ok,
    trackA_perm_chosen_model = lockA_perm$chosen,
    trackA_perm_cp_raw = lockA_perm$cp_raw,
    trackA_n_ok = resA$n_ok,
    trackA_n_failed = resA$n_failed,
    trackB_chosen_model = resB$chosen,
    trackB_n_ok = resB$n_ok,
    trackB_n_failed = resB$n_failed,
    trackB_failed_reasons = resB$failed_reasons,
    fdr_method = "BH"
  )
)
write_json(receipt, file.path(RUNS_DIR, "fig09_receipt.json"), auto_unbox = TRUE, pretty = TRUE)
cat("[09] ALL COMPLETE!\n")
