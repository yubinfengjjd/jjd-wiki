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
source(file.path(args$code, "nmf_spatial_niche.R"))

df <- utils::read.csv(file.path(args$example, "pdac_visium_rctd_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
pmat <- as.matrix(df[, setdiff(colnames(df), c("barcode", "x", "y")), drop = FALSE])
rownames(pmat) <- df$barcode

res <- run_nmf_spatial_niche(pmat, k = 6L, seed = 42L, L1 = c(0, 0), tol = 1e-4, maxit = 100L)
stopifnot(nrow(res$celltype_factors) == ncol(pmat), nrow(res$spot_factors) == nrow(pmat))
w_num <- as.matrix(res$celltype_factors[, -1, drop = FALSE])
stopifnot(all(is.finite(w_num)), all(w_num >= 0), all(w_num <= 1 + 1e-12))
stopifnot(is.list(res$params_used), res$params_used$k == 6L, res$params_used$estimator == "RcppML::nmf_spatial_niche")

# Negative guards: forbid silent negative clamping, NaN, and out-of-range k
expect_err <- function(expr, label) {
  ok <- tryCatch({ force(expr); FALSE }, error = function(e) TRUE)
  if (!ok) stop(sprintf("Expected error for: %s", label))
}
neg_mat <- pmat; neg_mat[1, 1] <- -0.05
expect_err(run_nmf_spatial_niche(neg_mat, k = 6L), "negative value")
nan_mat <- pmat; nan_mat[1, 1] <- NaN
expect_err(run_nmf_spatial_niche(nan_mat, k = 6L), "NaN value")
expect_err(run_nmf_spatial_niche(pmat, k = 1L), "k < 2")
expect_err(run_nmf_spatial_niche(pmat, k = ncol(pmat)), "k >= ncol")

utils::write.csv(res$celltype_factors, file.path(args$out, "nmf_celltype_factors.csv"), row.names = FALSE)
utils::write.csv(res$spot_factors, file.path(args$out, "nmf_spot_factors.csv"), row.names = FALSE)
jsonlite::write_json(res$params_used, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
writeLines(sprintf(
  '{"scope":"Real GSM8452857 PDAC Visium RCTD slice (%d spots x %d cell types); verified native RcppML::nmf k=6 spatial niche decomposition, strict non-negativity/k-range guards, and params_used.","checks":["cell_types=%d, factors=6","nonnegative_normalized=true","negative_guards_passed=4","params_used_recorded=true"]}',
  nrow(pmat), ncol(pmat), nrow(res$celltype_factors)
), file.path(args$out, "checks.json"), useBytes = TRUE)
