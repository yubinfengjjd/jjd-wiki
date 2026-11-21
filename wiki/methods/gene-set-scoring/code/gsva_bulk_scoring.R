# Native GSVA bulk transcriptomic gene set variation scoring (Bioconductor GSVA >= 1.50).
# Adapted from Li et al., JTM 2026 (PMC13508459, Step 02).

run_gsva_bulk_scoring <- function(expr_mat, gene_sets) {
  if (!requireNamespace("GSVA", quietly = TRUE)) stop("Missing required R package: GSVA")
  expr_mat <- as.matrix(expr_mat)
  storage.mode(expr_mat) <- "double"
  gs_clean <- lapply(gene_sets, function(g) intersect(g, rownames(expr_mat)))
  gs_clean <- gs_clean[sapply(gs_clean, length) >= 3L]
  param <- GSVA::gsvaParam(expr_mat, gs_clean)
  scores <- GSVA::gsva(param, verbose = FALSE)
  data.frame(sample = colnames(scores), t(scores), check.names = FALSE, stringsAsFactors = FALSE)
}
