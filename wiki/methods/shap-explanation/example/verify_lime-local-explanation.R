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
source(file.path(args$code, "lime_local_explanation.R"))
suppressPackageStartupMessages(library(randomForest))

df <- utils::read.csv(file.path(args$example, "sonar_uci151_features.csv"), check.names = FALSE, stringsAsFactors = FALSE)
feature_all <- paste0("band_", sprintf("%02d", 1:60))
ids <- df$sample_id
y <- ifelse(df$label == "M", 1L, 0L)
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
x_explain <- df[test_idx[1:3], feature_all, drop = FALSE]
explain_ids <- ids[test_idx][1:3]
y_train <- factor(ifelse(y[train_idx] == 1L, "M", "R"), levels = c("R", "M"))
set.seed(385L)
rf <- randomForest::randomForest(x = x_train, y = y_train, ntree = 200L)

res <- run_lime_local_explanation(
  rf,
  x_train = x_train,
  x_explain = x_explain,
  positive_label = "M",
  row_ids = explain_ids,
  wrap_as_classifier = TRUE,
  model_class_labels = c("R", "M"),
  n_features = 6L,
  n_permutations = 1000L,
  seed = 385L
)
pu <- res$params_used
# Regression cases use held-out rows and all 60 measured features.
pair <- match(c("sonar_002", "sonar_026"), ids)
stopifnot(pair[1L] == test_idx[1L], all(pair %in% test_idx), all(df$band_60[pair] == 0.0044))
for (n in 1:2) {
  idx <- pair[seq_len(n)]
  xx <- df[idx, feature_all, drop = FALSE]
  z <- run_lime_local_explanation(rf, x_train, xx, "M", row_ids = ids[idx], wrap_as_classifier = TRUE,
                                  model_class_labels = c("R", "M"), n_features = 6L, seed = 385L)
  wt <- z$local_weights
  ij <- cbind(match(wt$row_id, ids[idx]), match(wt$feature, feature_all))
  prob <- stats::predict(rf, xx, type = "prob")[, "M"]
  stopifnot(identical(wt$row_id, rep(ids[idx], each = 6L)), all(is.finite(wt$feature_weight)),
            all(wt$feature_value == as.matrix(xx)[ij]), all(abs(wt$label_prob - prob[ij[, 1L]]) < 1e-10))
}
constant <- x_train
constant$band_60 <- 0
expect_error("x_train contains zero-variance", run_lime_local_explanation(rf, constant, x_explain, "M"))

stopifnot(
  nrow(res$local_weights) == 18L,
  nrow(res$sign_summary) == 3L,
  all(res$local_weights$label == "M"),
  all(is.finite(res$local_weights$feature_weight)),
  all(is.finite(res$local_weights$model_r2)),
  identical(pu$seed, 385L),
  identical(pu$n_explain, 3L),
  nzchar(pu$lime_version),
  nzchar(pu$estimator)
)

bad_na <- x_explain[1:2, , drop = FALSE]
bad_na[1, 1] <- NA_real_
stopifnot(nrow(bad_na) == 2L, sum(is.na(bad_na)) == 1L)
expect_error("x_explain feature columns must be finite numeric", run_lime_local_explanation(rf, x_train, bad_na, positive_label = "M", wrap_as_classifier = TRUE, model_class_labels = c("R", "M"), n_features = 3, n_permutations = 200))
dup_ids <- explain_ids; dup_ids[2] <- dup_ids[1]
expect_error("row_ids must be unique", run_lime_local_explanation(rf, x_train, x_explain, positive_label = "M", row_ids = dup_ids, wrap_as_classifier = TRUE, model_class_labels = c("R", "M"), n_features = 3, n_permutations = 200))
expect_error("positive_label must be present", run_lime_local_explanation(rf, x_train, x_explain, positive_label = "ABSENT", wrap_as_classifier = TRUE, model_class_labels = c("R", "M"), n_features = 3, n_permutations = 200))
bad_order <- x_explain[, rev(seq_len(ncol(x_explain))), drop = FALSE]
expect_error("identical in names and order", run_lime_local_explanation(rf, x_train, bad_order, positive_label = "M", wrap_as_classifier = TRUE, model_class_labels = c("R", "M"), n_features = 3, n_permutations = 200))
expect_error("n_permutations must be >= 100", run_lime_local_explanation(rf, x_train, x_explain, positive_label = "M", wrap_as_classifier = TRUE, model_class_labels = c("R", "M"), n_features = 3, n_permutations = 20))

utils::write.csv(res$local_weights, file.path(args$out, "lime_local_weights.csv"), row.names = FALSE)
utils::write.csv(res$sign_summary, file.path(args$out, "lime_sign_summary.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE, digits = 15)
}

checks_payload <- list(
  scope = "Real UCI 151 sonar public binary table (208 rows x 60 energy bands); row-disjoint stratified randomForest training and deterministic lime local linear weights for three held-out rows, with key/NA/order/label/permutation guards.",
  checks = c(
    sprintf("train=%d,test=%d,overlap=0", length(train_idx), length(test_idx)),
    sprintf("explain_rows=%d,local_weight_rows=%d,n_features=%d", nrow(x_explain), nrow(res$local_weights), pu$n_features_local),
    sprintf("model_r2_min=%.4f,label_prob_range=%.3f-%.3f", min(res$local_weights$model_r2), min(res$local_weights$label_prob), max(res$local_weights$label_prob)),
    "na_duplicate_keys_absent_label_order_low_permutation_rejected=true",
    "sonar_002_single_and_sonar_002_026_pair_band60_0.0044_keyed=true",
    "two_rows_one_NA_finite_numeric_guard=true",
    "params_used_with_versions_complete=true"
  ),
  environment = list(r_version = R.version.string)
)
jsonlite::write_json(checks_payload, file.path(args$out, "checks.json"), auto_unbox = TRUE, pretty = TRUE, digits = 15)
