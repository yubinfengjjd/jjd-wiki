#!/usr/bin/env Rscript
parse_args <- function(a) {
  o <- list(); i <- 1L
  while (i <= length(a)) {
    if (startsWith(a[i], "--") && i < length(a)) {
      o[[substring(a[i], 3L)]] <- a[i + 1L]; i <- i + 2L
    } else i <- i + 1L
  }
  o
}
expect_error <- function(expected, expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  if (!grepl(expected, conditionMessage(err), fixed = TRUE)) stop(err)
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "kernelshap_shapviz_export.R"))
suppressPackageStartupMessages(library(randomForest))

# UCI 151 Connectionist Bench sonar data (208 sonar returns x 60
# energy bands, CC BY 4.0). Rows were deterministically reindexed as sonar_001...
# in original file order when the public CSV fixture was prepared.
df <- utils::read.csv(file.path(args$example, "sonar_uci151_features.csv"), check.names = FALSE, stringsAsFactors = FALSE)
stopifnot(nrow(df) == 208L, ncol(df) == 62L, all(c("sample_id", "label") %in% colnames(df)))
feature_all <- paste0("band_", sprintf("%02d", 1:60))
ids <- df$sample_id
y <- ifelse(df$label == "M", 1L, 0L)

# Row-disjoint split. No donor or acquisition groups are available.
RNGkind("Mersenne-Twister", "Inversion", "Rejection")
set.seed(385L)
train_idx <- integer(0)
for (cls in c(0L, 1L)) {
  ix <- which(y == cls)
  ix <- ix[sample.int(length(ix))]
  train_idx <- c(train_idx, ix[seq_len(floor(length(ix) * 0.7))])
}
train_idx <- sort(train_idx, method = "radix")
test_idx <- setdiff(seq_len(nrow(df)), train_idx)
stopifnot(length(intersect(train_idx, test_idx)) == 0L)

x_train <- df[train_idx, feature_all, drop = FALSE]
x_test <- df[test_idx, feature_all, drop = FALSE]
y_train <- factor(ifelse(y[train_idx] == 1L, "M", "R"), levels = c("R", "M"))
set.seed(385L)
rf <- randomForest::randomForest(x = x_train, y = y_train, ntree = 200L, importance = TRUE)
rf_full <- rf
imp <- randomForest::importance(rf, type = 1)
top_features <- rownames(imp)[order(-as.numeric(imp[, 1L]), rownames(imp), method = "radix")][1:8]
# Refit the explanation model on exactly the selected feature space. kernelshap
# permutes every supplied column, so the model input and SHAP matrix must have
# the same width rather than silently padding unused columns.
set.seed(385L)
rf <- randomForest::randomForest(x = x_train[, top_features, drop = FALSE], y = y_train, ntree = 200L, importance = TRUE)

pred_pos <- function(object, newdata) {
  as.numeric(stats::predict(object, newdata = newdata, type = "prob")[, "M"])
}
x_bg <- x_train[, top_features, drop = FALSE]
x_explain <- x_test[1:10, top_features, drop = FALSE]
explain_ids <- ids[test_idx][1:10]
res <- run_kernelshap_shapviz_export(
  rf,
  x_background = x_bg,
  x_explain = x_explain,
  pred_fun = pred_pos,
  row_ids = explain_ids,
  exact = TRUE,
  seed = 385L,
  local_row = 3L,
  top_n = 8L
)
pu <- res$params_used
# Regression cases use held-out rows and all 60 measured features.
pair <- match(c("sonar_002", "sonar_026"), ids)
stopifnot(pair[1L] == test_idx[1L], all(pair %in% test_idx), all(df$band_60[pair] == 0.0044))
for (n in 1:2) {
  idx <- pair[seq_len(n)]
  xx <- df[idx, feature_all, drop = FALSE]
  z <- run_kernelshap_shapviz_export(rf_full, x_train, xx, pred_pos, row_ids = ids[idx],
                                     exact = FALSE, m = 60L, bg_n = 100L, seed = 385L)
  stopifnot(identical(z$shap_matrix$row_id, ids[idx]), identical(z$params_used$bg_n_requested, 100L),
            identical(z$params_used$bg_n_effective, 144L), identical(z$params_used$bg_n, 144L),
            abs(z$baseline - mean(pred_pos(rf_full, x_train))) < 1e-10,
            max(abs(z$baseline + rowSums(z$shap_matrix[, -1L]) - pred_pos(rf_full, xx))) < 1e-8,
            identical(z$shap_long$row_id, rep(ids[idx], each = 60L)),
            all(z$shap_long$feature_value[z$shap_long$feature == "band_60"] == 0.0044))
}
constant <- x_bg
constant[, 1L] <- 0
expect_error("x_background contains zero-variance", run_kernelshap_shapviz_export(rf, constant, x_explain, pred_pos))

stopifnot(
  nrow(res$shap_matrix) == 10L,
  ncol(res$shap_matrix) == 9L,
  nrow(res$summary) == 8L,
  nrow(res$waterfall) == 8L,
  nrow(res$force) == 8L,
  res$reconstruction_error < 1e-8,
  abs(sum(res$summary$percent_mean_abs) - 100) < 1e-8,
  identical(pu$seed, 385L),
  isTRUE(pu$exact),
  nzchar(pu$kernelshap_version),
  nzchar(pu$shapviz_version),
  nzchar(pu$estimator)
)

# Negative guards: feature-order mismatch, NA contamination, duplicate keys,
# out-of-range local row, and ambiguous multi-output prediction functions.
bad_order <- x_explain[, rev(seq_len(ncol(x_explain))), drop = FALSE]
expect_error("identical in names and order", run_kernelshap_shapviz_export(rf, x_bg, bad_order, pred_pos, exact = TRUE))
bad_na <- x_explain; bad_na[1, 1] <- NA_real_
expect_error("x_explain feature columns must be finite numeric", run_kernelshap_shapviz_export(rf, x_bg, bad_na, pred_pos, exact = TRUE))
dup_ids <- explain_ids; dup_ids[2] <- dup_ids[1]
expect_error("row_ids for x_explain must be unique", run_kernelshap_shapviz_export(rf, x_bg, x_explain, pred_pos, row_ids = dup_ids, exact = TRUE))
expect_error("local_row must be <= 10", run_kernelshap_shapviz_export(rf, x_bg, x_explain, pred_pos, local_row = 99L, exact = TRUE))
pred_multi <- function(object, newdata) {
  cbind(pos = pred_pos(object, newdata), neg = 1 - pred_pos(object, newdata))
}
expect_error("pred_fun must return a single output", run_kernelshap_shapviz_export(rf, x_bg, x_explain, pred_multi, exact = TRUE))

utils::write.csv(res$shap_matrix, file.path(args$out, "shap_matrix.csv"), row.names = FALSE)
utils::write.csv(res$summary, file.path(args$out, "shap_summary.csv"), row.names = FALSE)
utils::write.csv(res$waterfall, file.path(args$out, "shap_waterfall_row.csv"), row.names = FALSE)
utils::write.csv(res$force, file.path(args$out, "shap_force_row.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE, digits = 15)
}

class_counts <- paste(sprintf("%s=%d", c("R", "M"), table(y_train)[c("R", "M")]), collapse = "|")
checks_payload <- list(
  scope = "Real UCI 151 sonar public binary table (208 rows x 60 energy bands); row-disjoint stratified randomForest training, training-only top-8 feature selection, exact kernelshap/shapviz export for 10 held-out rows, additivity reconstruction, and negative key/NA/order/output guards.",
  checks = c(
    sprintf("train=%d,test=%d,overlap=0,train_class_counts=%s", length(train_idx), length(test_idx), class_counts),
    sprintf("features_exact=%d,explain_rows=%d,reconstruction_max_abs_error=%.3e", length(top_features), nrow(x_explain), res$reconstruction_error),
    sprintf("waterfall_rows=%d,force_rows=%d", nrow(res$waterfall), nrow(res$force)),
    "feature_order_na_duplicate_keys_oob_multioutput_rejected=true",
    "sonar_002_single_and_sonar_002_026_pair_band60_0.0044_keyed=true",
    "explicit_bg_X_requested=100,effective=144,additivity=true",
    "params_used_with_versions_complete=true"
  ),
  environment = list(r_version = R.version.string)
)
jsonlite::write_json(checks_payload, file.path(args$out, "checks.json"), auto_unbox = TRUE, pretty = TRUE, digits = 15)
