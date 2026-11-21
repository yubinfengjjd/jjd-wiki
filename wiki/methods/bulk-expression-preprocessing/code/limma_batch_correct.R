# Native limma::removeBatchEffect bulk expression batch correction wrapper.
# Adapted from Li et al., JTM 2026 (PMC13508459, Bulk Preprocessing).

run_limma_batch_correct <- function(expr_mat, col_data, batch_col = "batch", group_col = NULL) {
  if (!requireNamespace("limma", quietly = TRUE)) stop("Missing required R package: limma")
  expr_mat <- as.matrix(expr_mat)
  storage.mode(expr_mat) <- "double"
  batch <- as.factor(col_data[[batch_col]])
  if (!is.null(group_col) && group_col %in% colnames(col_data)) {
    design <- stats::model.matrix(~ as.factor(col_data[[group_col]]))
    corrected <- limma::removeBatchEffect(expr_mat, batch = batch, design = design)
  } else {
    corrected <- limma::removeBatchEffect(expr_mat, batch = batch)
  }
  corrected
}
