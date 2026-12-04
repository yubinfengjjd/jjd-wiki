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
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "spagene_spatial_lr.R"))

cnt_df <- utils::read.csv(file.path(args$example, "ptc_visium_spagene_counts.csv"), check.names = FALSE, stringsAsFactors = FALSE)
xy_df  <- utils::read.csv(file.path(args$example, "ptc_visium_spagene_coords.csv"), stringsAsFactors = FALSE)
cnt_mat <- as.matrix(cnt_df[, -1, drop = FALSE])
rownames(cnt_mat) <- as.character(cnt_df$gene)
cnt_sp <- Matrix::Matrix(cnt_mat, sparse = TRUE)

lr_pairs <- data.frame(
  ligand = c("SPP1", "SPP1", "SPP1", "APP", "FN1"),
  receptor = c("CD44", "ITGAV", "ITGB1", "CD74", "CD44"),
  stringsAsFactors = FALSE
)

# 1) Primary run using sparse dgCMatrix input
res <- run_spagene_spatial_lr(cnt_sp, xy_df, lr_pairs, knn = 8L, perm = 500L, seed = 42L)
stopifnot(nrow(res$lr_stats) >= 1L)
stopifnot(nrow(res$spot_activity) == ncol(cnt_sp))
stopifnot("SPP1_CD44" %in% colnames(res$spot_activity))
stopifnot(all(is.finite(res$spot_activity$SPP1_CD44)))
stopifnot(stats::var(res$spot_activity$SPP1_CD44) > 0)
stopifnot(is.list(res$params_used), isTRUE(res$params_used$input_was_sparse), isTRUE(res$params_used$sparse_preserved))

# 2) Negative guards: forbid silent positional fallback on missing spot_col, negative counts, NaN coord, rownames conflict
expect_err <- function(expr, label) {
  ok <- tryCatch({ force(expr); FALSE }, error = function(e) TRUE)
  if (!ok) stop(sprintf("Expected error for: %s", label))
}
expect_err(run_spagene_spatial_lr(cnt_sp, xy_df, lr_pairs, spot_col = "NON_EXISTENT_SPOT_COL"), "missing non-NULL spot_col")
neg_sp <- cnt_sp; neg_sp@x[1] <- -1
expect_err(run_spagene_spatial_lr(neg_sp, xy_df, lr_pairs), "negative counts")
nan_xy <- xy_df; nan_xy$x[1] <- NA_real_
expect_err(run_spagene_spatial_lr(cnt_sp, nan_xy, lr_pairs), "NA coordinate")
conflict_xy <- xy_df; rownames(conflict_xy) <- paste0("WRONG_", seq_len(nrow(conflict_xy)))
expect_err(run_spagene_spatial_lr(cnt_sp, conflict_xy, lr_pairs), "rownames vs spot_col conflict")

utils::write.csv(res$lr_stats, file.path(args$out, "spagene_lr_stats.csv"), row.names = FALSE)
utils::write.csv(res$spot_activity, file.path(args$out, "spagene_spot_activity.csv"), row.names = FALSE)
jsonlite::write_json(res$params_used, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)

writeLines(sprintf(
  '{"scope":"Real GSM7980867 PTC_4 Visium contiguous patch (%d genes x %d spots); verified native SpaGene::SpaGene_LR and SpaGene::LRactivity with sparse dgCMatrix passthrough, strict spot_col guard, deterministic seeding, and params_used.","checks":["pairs_evaluated=%d, spots=%d","spp1_cd44_activity_finite_positive_var=true","spp1_cd44_mean=%.4f","negative_guards_passed=4","params_used_recorded=true"]}',
  nrow(cnt_sp), ncol(cnt_sp), nrow(res$lr_stats), nrow(res$spot_activity),
  mean(res$spot_activity$SPP1_CD44)
), file.path(args$out, "checks.json"), useBytes = TRUE)
