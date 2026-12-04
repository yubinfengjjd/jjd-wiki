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

# Explicitly pass small-fixture boot_B=200L, rf_ntree=100L (production defaults stay 1000L / 500L)
res <- run_nested_cv_ml_benchmark(
  df, k_folds = 5L, stab_iters = 200L, boot_B = 200L, seed = 42L,
  rf_ntree = 100L, xgb_nrounds = 40L, xgb_max_depth = 3L, xgb_eta = 0.1
)
pu <- res$params_used
stopifnot(
  res$frozen_eval$patient_overlap == 0L,
  nrow(res$benchmark) == 9L,
  all(is.finite(res$benchmark$auc_nested_oof)),
  all(is.finite(res$benchmark$auc_test)),
  all(res$test_preds$prob >= 0 & res$test_preds$prob <= 1),
  identical(pu$patient_overlap, 0L),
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

# Negative guards: non-binary label (2), NA label, conflicting label for same patient, bad train_frac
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
  '{"scope":"Real de-identified TCGA-THCA pN0/pN1 slice (%d patients x %d SPP1+ TAM genes; explicit boot_B=200L/rf_ntree=100L override, prod defaults=1000L/500L); verified zero-overlap patient split, nested CV stability selection, 9-algorithm benchmark, strict {0,1} label & negative guards, and complete params_used.","checks":["patient_overlap=0, n_train=%d, n_test=%d","algos_evaluated=%d, all_auc_finite=true","best_model=%s, test_auroc=%.4f, fixed_dir_diff=%.2e","nonbinary_and_inconsistent_patient_labels_rejected=true","params_used_with_versions_complete=true"]}',
  nrow(df), ncol(df) - 2L,
  res$frozen_eval$n_train, res$frozen_eval$n_test,
  nrow(res$benchmark), res$frozen_eval$best_model, res$frozen_eval$test_auroc,
  abs(re_auc - res$frozen_eval$test_auroc)
), file.path(args$out, "checks.json"), useBytes = TRUE)
