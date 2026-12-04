#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "nested_cv_ml_benchmark.R"))

df <- utils::read.csv(file.path(args$example, "tcga_thca_pn_spp1_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)

# 1) Real TCGA-THCA slice with explicit small-fixture boot_B=200L, rf_ntree=100L (prod defaults 1000L / 500L)
res <- run_nested_cv_ml_benchmark(
  df, k_folds = 5L, stab_iters = 200L, boot_B = 200L, seed = 42L,
  rf_ntree = 100L, xgb_nrounds = 40L, xgb_max_depth = 3L, xgb_eta = 0.1
)
pu <- res$params_used
stopifnot(
  res$frozen_eval$outer_patient_overlap == 0L,
  res$frozen_eval$inner_max_patient_overlap == 0L,
  identical(res$frozen_eval$bootstrap_unit, "patient"),
  nrow(res$benchmark) == 9L,
  all(is.finite(res$benchmark$auc_nested_oof)),
  all(is.finite(res$benchmark$auc_test)),
  all(res$test_preds$prob >= 0 & res$test_preds$prob <= 1),
  identical(pu$outer_patient_overlap, 0L),
  identical(pu$inner_max_patient_overlap, 0L),
  identical(pu$glmnet_inner_max_patient_overlap, 0L),
  identical(pu$bootstrap_unit, "patient"),
  identical(pu$boot_B, 200L),
  identical(pu$rf_ntree, 100L),
  nzchar(pu$glmnet_version),
  nzchar(pu$randomforest_version),
  nzchar(pu$xgboost_version),
  nzchar(pu$proc_version),
  nzchar(pu$estimator)
)

# Verify fixed-direction AUROC exact match against exported test_preds
re_auc <- as.numeric(pROC::auc(pROC::roc(res$test_preds$truth, res$test_preds$prob,
                                         levels = c(0, 1), direction = "<", quiet = TRUE)))
stopifnot(abs(re_auc - res$frozen_eval$test_auroc) < 1e-10)

# 2) Repeated-measures patient leakage regression (60 patients x 3 identical/noisy rows each under null label):
# Row-level CV leaks patient identity across folds (inflating OOF AUROC -> ~0.99);
# patient-grouped outer + inner + glmnet CV MUST achieve 0 overlap in every fold and realistic null OOF!
RNGkind("Mersenne-Twister", "Inversion", "Rejection")
set.seed(2026L)
n_pat <- 60L; n_rep <- 3L; n_feat <- 12L
pat_ids <- sprintf("PAT_%03d", seq_len(n_pat))
pat_lbl <- rep(c(0L, 1L), each = n_pat / 2L)
pat_base <- matrix(stats::rnorm(n_pat * n_feat, sd = 2.0), nrow = n_pat, ncol = n_feat)
colnames(pat_base) <- paste0("F", seq_len(n_feat))
rep_idx <- rep(seq_len(n_pat), each = n_rep)
rep_mat <- pat_base[rep_idx, , drop = FALSE] + matrix(stats::rnorm(n_pat * n_rep * n_feat, sd = 0.05), nrow = n_pat * n_rep, ncol = n_feat)
df_rep <- data.frame(patient_id = pat_ids[rep_idx], label = pat_lbl[rep_idx], rep_mat, stringsAsFactors = FALSE)

res_rep <- run_nested_cv_ml_benchmark(
  df_rep, k_folds = 4L, stab_iters = 40L,
  algos = c("Ridge", "RF", "XGBoost"),
  boot_B = 100L, seed = 7L, rf_ntree = 50L, xgb_nrounds = 15L
)
pu_rep <- res_rep$params_used
stopifnot(
  identical(pu_rep$outer_patient_overlap, 0L),
  identical(pu_rep$inner_max_patient_overlap, 0L),
  identical(pu_rep$glmnet_inner_max_patient_overlap, 0L),
  identical(pu_rep$bootstrap_unit, "patient"),
  pu_rep$n_patients_train + pu_rep$n_patients_test == n_pat,
  pu_rep$n_train == pu_rep$n_patients_train * n_rep,
  pu_rep$n_test == pu_rep$n_patients_test * n_rep,
  # Verify zero leakage: null patient-level signal must NOT inflate OOF AUROC to ~0.99
  max(res_rep$benchmark$auc_nested_oof, na.rm = TRUE) < 0.80
)
# Verify test bootstrap CI reproduces exact patient-cluster bootstrap (NOT row bootstrap)
te_p <- res_rep$test_preds$patient_id
te_y <- res_rep$test_preds$truth
te_prob <- res_rep$test_preds$prob
u_tp <- sort(unique(te_p), method = "radix")
p_map <- split(seq_along(te_y), te_p)[u_tp]
set.seed(7L)
b_chk <- vapply(seq_len(100L), function(b) {
  sp <- sample(u_tp, length(u_tp), replace = TRUE)
  ix <- unlist(p_map[sp], use.names = FALSE)
  if (length(unique(te_y[ix])) < 2L) return(NA_real_)
  as.numeric(pROC::auc(pROC::roc(te_y[ix], te_prob[ix], levels = c(0, 1), direction = "<", quiet = TRUE)))
}, numeric(1))
ci_chk <- stats::quantile(b_chk, c(0.025, 0.975), na.rm = TRUE)
stopifnot(
  abs(unname(ci_chk[1]) - res_rep$frozen_eval$test_auroc_lo) < 1e-12,
  abs(unname(ci_chk[2]) - res_rep$frozen_eval$test_auroc_hi) < 1e-12
)

# 3) Negative guards: non-binary label (2), NA label, conflicting label for same patient, bad train_frac
df_bad_lbl <- df; df_bad_lbl$label[1] <- 2L
expect_error(run_nested_cv_ml_benchmark(df_bad_lbl, boot_B = 20L, rf_ntree = 50L))
df_na_lbl <- df; df_na_lbl$label[1] <- NA
expect_error(run_nested_cv_ml_benchmark(df_na_lbl, boot_B = 20L, rf_ntree = 50L))
df_dup_pat <- rbind(df, transform(df[1, , drop = FALSE], label = 1L - df$label[1]))
expect_error(run_nested_cv_ml_benchmark(df_dup_pat, boot_B = 20L, rf_ntree = 50L))
expect_error(run_nested_cv_ml_benchmark(df, train_frac = 1.2, boot_B = 20L, rf_ntree = 50L))

utils::write.csv(res$benchmark, file.path(args$out, "ml_benchmark_summary.csv"), row.names = FALSE)
utils::write.csv(res$frozen_eval, file.path(args$out, "frozen_generalization_eval.csv"), row.names = FALSE)
utils::write.csv(res$test_preds, file.path(args$out, "frozen_test_preds.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}

writeLines(sprintf(
  '{"scope":"Real de-identified TCGA-THCA pN0/pN1 slice (%d patients x %d SPP1+ TAM genes) + 60-patient x 3-row repeated-measures leakage regression; verified end-to-end patient-grouped outer/inner/glmnet CV, patient-cluster bootstrap CI, strict {0,1} label guards, and complete params_used.","checks":["outer_overlap=0, inner_max_overlap=0, glmnet_inner_max_overlap=0","repeated_60pat_x3_null_oof_max=%.4f (no leakage)","patient_cluster_bootstrap_exact_match=true","best_model=%s, test_auroc=%.4f, fixed_dir_diff=%.2e","params_used_with_versions_complete=true"]}',
  nrow(df), ncol(df) - 2L,
  max(res_rep$benchmark$auc_nested_oof, na.rm = TRUE),
  res$frozen_eval$best_model, res$frozen_eval$test_auroc,
  abs(re_auc - res$frozen_eval$test_auroc)
), file.path(args$out, "checks.json"), useBytes = TRUE)
