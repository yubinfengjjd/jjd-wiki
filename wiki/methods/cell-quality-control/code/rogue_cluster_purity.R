# Native ROGUE single-cell transcriptomic cluster purity wrapper (R package ROGUE).
# Adapted from Li et al., JTM 2026 (PMC13508459, Fig 1K).

run_rogue_cluster_purity <- function(counts_mat, col_data, label_col = "malignancy_status", sample_col = "sample", platform = "UMI", span = 0.6) {
  if (!requireNamespace("ROGUE", quietly = TRUE)) stop("Missing required R package: ROGUE")
  suppressPackageStartupMessages({
    library(tibble)
    library(ROGUE)
  })
  counts_mat <- as.matrix(counts_mat)
  counts_mat <- counts_mat[rowSums(counts_mat > 0) >= 3L, , drop = FALSE]
  res_mat <- suppressWarnings(ROGUE::rogue(
    expr = counts_mat,
    labels = as.character(col_data[[label_col]]),
    samples = as.character(col_data[[sample_col]]),
    platform = platform,
    span = span
  ))
  df <- data.frame(
    sample = rep(rownames(res_mat), times = ncol(res_mat)),
    cluster = rep(colnames(res_mat), each = nrow(res_mat)),
    ROGUE = as.numeric(as.matrix(res_mat)),
    stringsAsFactors = FALSE
  )
  df[!is.na(df$ROGUE), , drop = FALSE]
}
