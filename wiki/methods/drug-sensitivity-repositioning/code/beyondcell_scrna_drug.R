# Native beyondcell single-cell pharmacogenomic drug sensitivity scoring (PSc collection).
# Adapted from Li et al., JTM 2026 (PMC13508459, Fig 7D-E).

run_beyondcell_drug <- function(counts_mat, expr_thres = 0.05, min_coverage = 0.10, max_sigs = 250L) {
  if (!requireNamespace("beyondcell", quietly = TRUE)) stop("Missing required R package: beyondcell")
  suppressPackageStartupMessages(library(beyondcell))
  counts_mat <- as.matrix(counts_mat)
  lib <- pmax(colSums(counts_mat), 1)
  lognorm <- log1p(t(t(counts_mat) / lib * 10000))
  gs_psc <- beyondcell::GetCollection(PSc, n.genes = as.integer(max_sigs), mode = c("up", "down"))
  bc <- suppressWarnings(beyondcell::bcScore(lognorm, gs_psc, expr.thres = expr_thres))
  bmat <- bc@normalized
  cov_rate <- rowMeans(!is.na(bmat))
  bfilt <- bmat[cov_rate >= min_coverage, , drop = FALSE]
  bfilt[is.na(bfilt)] <- 0
  data.frame(signature = rownames(bfilt), bfilt, check.names = FALSE, stringsAsFactors = FALSE)
}
