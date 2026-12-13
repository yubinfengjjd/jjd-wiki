#!/usr/bin/env Rscript
parse_args <- function(a) {
  o <- list()
  i <- 1L
  while (i <= length(a)) {
    if (startsWith(a[i], "--") && i < length(a)) {
      o[[substring(a[i], 3L)]] <- a[i + 1L]
      i <- i + 2L
    } else {
      i <- i + 1L
    }
  }
  o
}

expect_error <- function(expr, msg_hint = NULL) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  if (!is.null(msg_hint)) {
    stopifnot(grepl(msg_hint, conditionMessage(err), fixed = TRUE))
  }
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "gmm_lr_subset_benchmark.R"))

train_df <- utils::read.csv(
  file.path(args$example, "gse63142_asthma_lmbd_train.csv"),
  check.names = FALSE,
  stringsAsFactors = FALSE
)
ext_df <- utils::read.csv(
  file.path(args$example, "gse43696_asthma_lmbd_external.csv"),
  check.names = FALSE,
  stringsAsFactors = FALSE
)
feat_cols <- setdiff(colnames(train_df), c("sample_id", "label"))

# 1. Non-independent engineering replay on public GEO GSE63142 (n=60) + GSE43696 (n=40) 6-gene slices
# NOTE: Public GEO cohorts GSE63142 and GSE43696 have documented subject overlap (Lee et al., PMID 39700523);
# this 60/40 slice contains 15 suspected overlapping pairs (shared raw filenames, r=0.9522-0.9612 across 19,567 genes).
# This driver verifies computational mechanics & input-key disjointness ONLY, NOT donor independence or generalization.
res <- run_gmm_lr_subset_benchmark(
  train_df = train_df,
  id_col = "sample_id",
  label_col = "label",
  external_df = ext_df,
  n_folds = 5L,
  max_features = 12L,
  scale_in_fold = TRUE,
  gmm_space = "auc_1d",
  epv_threshold = 10,
  seed = 123L
)

pu <- res$params_used
stopifnot(
  nrow(res$model_table) == 63L,
  pu$n_models_evaluated == 63L,
  pu$n_models_converged == 63L,
  pu$gmm_G >= 1L,
  identical(pu$roc_direction, "<"),
  identical(pu$id_col, "sample_id"),
  identical(pu$label_col, "label"),
  identical(pu$candidate_features, sort(feat_cols, method = "radix")),
  identical(pu$input_id_disjoint_only, TRUE),
  identical(pu$donor_independence_verified, FALSE),
  abs(pu$epv_full - (20 / pu$selected_n_features)) < 1e-12,
  abs(pu$epv_in_fold_min - (16 / pu$selected_n_features)) < 1e-12,
  pu$epv_in_fold_min < pu$epv_full,
  nrow(res$eval_summary) == 3L,
  all(is.finite(res$eval_summary$auc)),
  all(is.na(res$eval_summary$auc_ci_low)),
  all(is.na(res$eval_summary$auc_ci_high)),
  nrow(res$secondary_predictions) == nrow(ext_df),
  all(is.finite(res$secondary_predictions$pred_prob)),
  nzchar(pu$mclust_version),
  nzchar(pu$proc_version),
  identical(pu$estimator, "Exhaustive_Subset_Logistic_CV_Mclust_GMM_Exploratory")
)

# 2. Key-shuffle & column-order invariance
train_shuf <- train_df[rev(seq_len(nrow(train_df))), c("label", rev(feat_cols), "sample_id"), drop = FALSE]
ext_shuf <- ext_df[rev(seq_len(nrow(ext_df))), c(rev(feat_cols), "sample_id", "label"), drop = FALSE]
res_shuf <- run_gmm_lr_subset_benchmark(
  train_df = train_shuf,
  id_col = "sample_id",
  label_col = "label",
  external_df = ext_shuf,
  n_folds = 5L,
  max_features = 12L,
  scale_in_fold = TRUE,
  gmm_space = "auc_1d",
  epv_threshold = 10,
  seed = 123L
)
stopifnot(
  identical(res$selected_model$features, res_shuf$selected_model$features),
  max(abs(res$model_table$oof_selection_auc - res_shuf$model_table$oof_selection_auc)) < 1e-12,
  max(abs(res$eval_summary$auc - res_shuf$eval_summary$auc)) < 1e-12,
  max(abs(res$secondary_predictions$pred_prob - res_shuf$secondary_predictions$pred_prob)) < 1e-12
)

# 3. External label-flip regression guard: flipping secondary labels MUST NOT alter model or predictions
ext_flip <- ext_df
ext_flip$label <- 1L - ext_flip$label
res_flip <- run_gmm_lr_subset_benchmark(
  train_df = train_df,
  id_col = "sample_id",
  label_col = "label",
  external_df = ext_flip,
  n_folds = 5L,
  max_features = 12L,
  scale_in_fold = TRUE,
  gmm_space = "auc_1d",
  epv_threshold = 10,
  seed = 123L
)
auc_sec_orig <- res$eval_summary$auc[res$eval_summary$cohort == "secondary_key_disjoint_replay"]
auc_sec_flip <- res_flip$eval_summary$auc[res_flip$eval_summary$cohort == "secondary_key_disjoint_replay"]
stopifnot(
  identical(res$selected_model$features, res_flip$selected_model$features),
  max(abs(res$model_table$oof_selection_auc - res_flip$model_table$oof_selection_auc)) < 1e-12,
  max(abs(res$secondary_predictions$pred_prob - res_flip$secondary_predictions$pred_prob)) < 1e-12,
  abs((auc_sec_orig + auc_sec_flip) - 1.0) < 1e-12
)

# 4. Negative counterexample guards (Item 362 B2 + M2 hardening)
# 4a. Outcome or ID passed inside feature_cols
expect_error(
  run_gmm_lr_subset_benchmark(train_df, feature_cols = c("label", feat_cols[1:3]), external_df = ext_df),
  "strictly disjoint from id_col and label_col"
)
expect_error(
  run_gmm_lr_subset_benchmark(train_df, feature_cols = c("sample_id", feat_cols[1:3]), external_df = ext_df),
  "strictly disjoint from id_col and label_col"
)
expect_error(
  run_gmm_lr_subset_benchmark(train_df, id_col = "label", label_col = "label"),
  "distinct column names"
)
# 4b. Duplicate column names in train_df or external_df (including opposite-sign duplicate feature)
ext_dup <- ext_df
ext_dup$dup_tmp <- -ext_dup[[feat_cols[1L]]]
colnames(ext_dup)[ncol(ext_dup)] <- feat_cols[1L]
expect_error(
  run_gmm_lr_subset_benchmark(train_df, external_df = ext_dup),
  "duplicate column names"
)
tr_dup <- train_df
tr_dup$dup_tmp <- tr_dup[[feat_cols[1L]]]
colnames(tr_dup)[ncol(tr_dup)] <- feat_cols[1L]
expect_error(
  run_gmm_lr_subset_benchmark(tr_dup),
  "duplicate column names"
)
# 4c. Empty column name
tr_empty_col <- train_df
colnames(tr_empty_col)[ncol(tr_empty_col)] <- ""
expect_error(run_gmm_lr_subset_benchmark(tr_empty_col), "empty, or whitespace-only column names")
# 4d. Whitespace ID bypass, exact ID overlap, and non-finite/non-1D numeric IDs (R2 hardening)
ext_ws <- ext_df; ext_ws$sample_id[1L] <- paste0(train_df$sample_id[1L], " ")
expect_error(run_gmm_lr_subset_benchmark(train_df, external_df = ext_ws), "leading or trailing whitespace")
ext_ov <- ext_df; ext_ov$sample_id[1L] <- train_df$sample_id[1L]
expect_error(run_gmm_lr_subset_benchmark(train_df, external_df = ext_ov), "Input ID overlap detected")
tr_nan_id <- train_df; tr_nan_id$sample_id <- as.numeric(seq_len(nrow(train_df))); tr_nan_id$sample_id[1L] <- NaN
expect_error(run_gmm_lr_subset_benchmark(tr_nan_id), "non-finite (Inf/-Inf) numeric IDs")
tr_inf_id <- train_df; tr_inf_id$sample_id <- as.numeric(seq_len(nrow(train_df))); tr_inf_id$sample_id[1L] <- Inf
expect_error(run_gmm_lr_subset_benchmark(tr_inf_id), "non-finite (Inf/-Inf) numeric IDs")
ext_ninf_id <- ext_df; ext_ninf_id$sample_id <- as.numeric(1000L + seq_len(nrow(ext_df))); ext_ninf_id$sample_id[1L] <- -Inf
expect_error(run_gmm_lr_subset_benchmark(train_df, external_df = ext_ninf_id), "non-finite (Inf/-Inf) numeric IDs")
tr_na_num_id <- train_df; tr_na_num_id$sample_id <- as.numeric(seq_len(nrow(train_df))); tr_na_num_id$sample_id[1L] <- NA_real_
expect_error(run_gmm_lr_subset_benchmark(tr_na_num_id), "non-finite (Inf/-Inf) numeric IDs")
tr_mat_id <- train_df; tr_mat_id$sample_id <- I(cbind(seq_len(nrow(train_df)), seq_len(nrow(train_df))))
expect_error(run_gmm_lr_subset_benchmark(tr_mat_id), "1D character or finite numeric vector")
# 4e. Strict integer/logical/binary/cap/zero-var/NA guards
expect_error(run_gmm_lr_subset_benchmark(train_df, n_folds = 5.7), "single finite integer")
expect_error(run_gmm_lr_subset_benchmark(train_df, scale_in_fold = 1), "logical TRUE/FALSE")
tr_bad_y <- train_df; tr_bad_y$label[1L] <- 0.5
expect_error(run_gmm_lr_subset_benchmark(tr_bad_y), "strictly exact 0/1")
expect_error(run_gmm_lr_subset_benchmark(train_df, max_features = 4L), "exceeds max_features")
tr_const <- train_df; tr_const[[feat_cols[1L]]] <- 1.0
expect_error(run_gmm_lr_subset_benchmark(tr_const), "Zero-variance")
tr_na <- train_df; tr_na[[feat_cols[1L]]][1L] <- NA_real_
expect_error(run_gmm_lr_subset_benchmark(tr_na), "finite numeric")

# 5. Write deterministic full-precision outputs (digits = NA avoids 4-digit threshold truncation)
utils::write.csv(res$model_table, file.path(args$out, "gmm_lr_model_table.csv"), row.names = FALSE)
utils::write.csv(res$eval_summary, file.path(args$out, "gmm_lr_eval_summary.csv"), row.names = FALSE)
utils::write.csv(res$secondary_predictions, file.path(args$out, "gmm_lr_secondary_predictions.csv"), row.names = FALSE)
pu_json_path <- file.path(args$out, "params_used.json")
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, pu_json_path, auto_unbox = TRUE, pretty = TRUE, digits = NA)
  pu_roundtrip <- jsonlite::fromJSON(pu_json_path)
  stopifnot(abs(as.numeric(pu_roundtrip$youden_threshold_oof) - pu$youden_threshold_oof) < 1e-12)
}

writeLines(sprintf(
  '{"scope":"Non-independent engineering replay on public GEO GSE63142 train slice (n=%d, %d LMBD genes, 63 subsets) + GSE43696 secondary slice (n=%d; public cohorts have documented subject overlap per Lee et al. PMID 39700523 and 15 suspected shared-filename pairs in this 60/40 slice, r=0.9522-0.9612); verifies computational flow, input-key disjointness ONLY (NOT donor independence or generalization), exploratory single-layer CV selection without misleading OOF/external CI, full vs in-fold EPV tracking, full-precision threshold JSON, external label-flip invariance, and strict disjoint/duplicate/whitespace/non-finite-numeric-ID/type guards.","checks":["train_n=%d, secondary_n=%d, models_converged=%d/%d","selected_features=%s, gmm_G=%d, epv_full=%.2f, epv_in_fold_min=%.2f","input_id_disjoint_only=true, donor_independence_verified=false, misleading_ci_omitted=true","external_label_flip_pred_invariant=true","key_and_col_shuffle_invariant=true","disjoint_dup_empty_ws_nonfinite_id_type_guards_rejected=true","threshold_full_precision_json=true","params_used_with_versions_complete=true"]}',
  nrow(train_df), length(feat_cols), nrow(ext_df),
  nrow(train_df), nrow(ext_df), pu$n_models_converged, pu$n_models_evaluated,
  pu$selected_features, pu$gmm_G, pu$epv_full, pu$epv_in_fold_min
), file.path(args$out, "checks.json"), useBytes = TRUE)
