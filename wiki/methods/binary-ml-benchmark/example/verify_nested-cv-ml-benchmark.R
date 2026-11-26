#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "nested_cv_ml_benchmark.R"))

df <- utils::read.csv(file.path(args$example, "tcga_thca_pn_spp1_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
res <- run_nested_cv_ml_benchmark(df, k_folds = 5L, stab_iters = 200L, boot_B = 200L, seed = 42L)

stopifnot(res$frozen_eval$patient_overlap == 0L)
stopifnot(nrow(res$benchmark) == 9L)
stopifnot(all(is.finite(res$benchmark$auc_nested_oof)))
stopifnot(all(is.finite(res$benchmark$auc_test)))
stopifnot(all(res$test_preds$prob >= 0 & res$test_preds$prob <= 1))

# verify fixed-direction AUROC exact match against exported test_preds
re_auc <- as.numeric(pROC::auc(pROC::roc(res$test_preds$truth, res$test_preds$prob,
                                         levels = c(0, 1), direction = "<", quiet = TRUE)))
stopifnot(abs(re_auc - res$frozen_eval$test_auroc) < 1e-10)

utils::write.csv(res$benchmark, file.path(args$out, "ml_benchmark_summary.csv"), row.names = FALSE)
utils::write.csv(res$frozen_eval, file.path(args$out, "frozen_generalization_eval.csv"), row.names = FALSE)
utils::write.csv(res$test_preds, file.path(args$out, "frozen_test_preds.csv"), row.names = FALSE)

writeLines(sprintf(
  '{"scope":"Real de-identified TCGA-THCA pN0/pN1 slice (%d patients x %d SPP1+ TAM genes); verified zero-overlap patient split, fold-local scaler + vectorized Rao stability selection, 9-algorithm nested CV benchmark, fixed-direction pROC (levels=c(0,1), direction=<), frozen Youden threshold, and bootstrap 95%% CI.","checks":["patient_overlap=0, n_train=%d, n_test=%d","algos_evaluated=%d, all_auc_finite=true","best_model=%s, test_auroc=%.4f, fixed_dir_diff=%.2e"]}',
  nrow(df), ncol(df) - 2L,
  res$frozen_eval$n_train, res$frozen_eval$n_test,
  nrow(res$benchmark), res$frozen_eval$best_model, res$frozen_eval$test_auroc,
  abs(re_auc - res$frozen_eval$test_auroc)
), file.path(args$out, "checks.json"), useBytes = TRUE)
