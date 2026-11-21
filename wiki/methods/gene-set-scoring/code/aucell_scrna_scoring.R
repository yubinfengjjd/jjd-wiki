# Native AUCell rank-based single-cell gene set activity scoring (Bioconductor AUCell).
# Adapted from Li et al., JTM 2026 (PMC13508459, Step 01).

run_aucell_scrna_scoring <- function(expr_mat, gene_sets, auc_max_rank_frac = 0.20) {
  if (!requireNamespace("AUCell", quietly = TRUE)) stop("Missing required R package: AUCell")
  expr_mat <- as.matrix(expr_mat)
  gs_clean <- lapply(gene_sets, function(g) intersect(g, rownames(expr_mat)))
  gs_clean <- gs_clean[sapply(gs_clean, length) >= 2L]
  rankings <- AUCell::AUCell_buildRankings(expr_mat, plotStats = FALSE, verbose = FALSE)
  max_r <- max(15L, as.integer(ceiling(auc_max_rank_frac * nrow(expr_mat))))
  auc_obj <- AUCell::AUCell_calcAUC(gs_clean, rankings, aucMaxRank = max_r, verbose = FALSE)
  mat <- t(as.matrix(AUCell::getAUC(auc_obj)))
  data.frame(cell_id = rownames(mat), mat, check.names = FALSE, stringsAsFactors = FALSE)
}
