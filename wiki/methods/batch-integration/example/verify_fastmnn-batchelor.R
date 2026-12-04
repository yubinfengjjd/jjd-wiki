#!/usr/bin/env Rscript
args <- commandArgs(trailingOnly = TRUE)
code_dir <- args[match("--code", args) + 1L]
output_dir <- args[match("--out", args) + 1L]
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
source(file.path(code_dir, "fastmnn_batchelor.R"))

expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

set.seed(42)
ng <- 100L; nc <- 80L
mat <- matrix(rnorm(ng * nc, mean = 2, sd = 0.5), nrow = ng, ncol = nc,
              dimnames = list(paste0("G", seq_len(ng)), paste0("SYN_C", seq_len(nc))))
batch <- rep(c("B1", "B2"), each = nc / 2L)
mat[, batch == "B2"] <- mat[, batch == "B2"] + 0.8

# Explicitly pass small-fixture n_dims=10L, k=10L (production defaults stay 30L / 20L)
res <- run_fastmnn_batchelor(mat, batch, n_dims = 10L, k = 10L, cos_norm = TRUE, seed = 42L)
stopifnot(
  nrow(res$corrected_embedding) == nc,
  ncol(res$corrected_embedding) == 11L,
  all(is.finite(as.matrix(res$corrected_embedding[, -1]))),
  identical(res$params_used$n_dims, 10L),
  identical(res$params_used$k, 10L),
  isTRUE(res$params_used$cos_norm),
  identical(res$params_used$n_batches, 2L),
  nzchar(res$params_used$batchelor_version),
  nzchar(res$params_used$estimator)
)

# Shuffled named batch_vec parity + subset_row verification
batch_named <- stats::setNames(batch, colnames(mat))
batch_shuf <- batch_named[rev(seq_along(batch_named))]
res_shuf <- run_fastmnn_batchelor(mat, batch_shuf, n_dims = 10L, k = 10L, cos_norm = TRUE, seed = 42L)
stopifnot(
  identical(res_shuf$params_used$batch_alignment, "named_batch_vec"),
  isTRUE(all.equal(res$corrected_embedding, res_shuf$corrected_embedding, tolerance = 1e-12))
)

res_sub <- run_fastmnn_batchelor(mat, batch_named, n_dims = 8L, k = 10L, cos_norm = FALSE, subset_row = paste0("G", 1:60), seed = 42L)
stopifnot(
  identical(res_sub$params_used$n_features_used, 60L),
  isFALSE(res_sub$params_used$cos_norm),
  ncol(res_sub$corrected_embedding) == 9L
)

# Negative guards: broken named batch key, single batch, NA batch, non-finite value, n_dims overflow, missing subset_row
bad_named <- batch_shuf; names(bad_named)[1] <- "MISSING_CELL"
expect_error(run_fastmnn_batchelor(mat, bad_named, n_dims = 10L, k = 10L))
expect_error(run_fastmnn_batchelor(mat, rep("ONLY_ONE", nc), n_dims = 10L, k = 10L))
bad_na <- batch; bad_na[1] <- NA_character_
expect_error(run_fastmnn_batchelor(mat, bad_na, n_dims = 10L, k = 10L))
mat_inf <- mat; mat_inf[1, 1] <- Inf
expect_error(run_fastmnn_batchelor(mat_inf, batch, n_dims = 10L, k = 10L))
expect_error(run_fastmnn_batchelor(mat, batch, n_dims = 999L, k = 10L))
expect_error(run_fastmnn_batchelor(mat, batch, n_dims = 10L, k = 10L, subset_row = c("G1", "NO_SUCH_GENE")))

utils::write.csv(res$corrected_embedding, file.path(output_dir, "fastmnn_embeddings.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(res$params_used, file.path(output_dir, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
cat("VERIFY_PASS fastmnn_batchelor dims=", ncol(res$corrected_embedding) - 1L, "\n")
writeLines(
  '{"scope":"Synthetic 2-batch fixture (100 genes x 80 cells, explicit n_dims=10L/k=10L; production defaults 30L/20L); verified batchelor::fastMNN cos_norm & subset_row, shuffled named batch_vec parity, broken-key/single-batch/NA/Inf/n_dims-overflow/missing-subset_row rejection, and complete params_used receipt.","checks":["cells=80, mnn_dims=10","shuffled_named_batch_exact_parity=true","cos_norm_and_subset_row_verified=true","negative_guards_all_rejected=true","params_used_with_versions_complete=true"]}',
  file.path(output_dir, "checks.json"),
  useBytes = TRUE
)
