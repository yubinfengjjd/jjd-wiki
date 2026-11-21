# Native limma empirical Bayes bulk differential expression wrapper (lmFit + eBayes + topTable).
# Adapted from Li et al., JTM 2026 (PMC13508459, Step 02).

run_limma_bulk_de <- function(expr_mat, col_data, group_col = "group", ref_level = "LMIC_Low", alt_level = "LMIC_High") {
  if (!requireNamespace("limma", quietly = TRUE)) stop("Missing required R package: limma")
  expr_mat <- as.matrix(expr_mat)
  storage.mode(expr_mat) <- "double"
  grp <- factor(as.character(col_data[[group_col]]), levels = c(ref_level, alt_level))
  design <- stats::model.matrix(~ grp)
  fit <- limma::eBayes(limma::lmFit(expr_mat, design))
  res <- limma::topTable(fit, coef = 2L, number = Inf, sort.by = "P")
  res$gene <- rownames(res)
  res[, c("gene", "logFC", "AveExpr", "t", "P.Value", "adj.P.Val", "B")]
}
