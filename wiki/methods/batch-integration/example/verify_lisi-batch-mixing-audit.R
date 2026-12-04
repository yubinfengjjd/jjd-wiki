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
source(file.path(args$code, "lisi_batch_mixing_audit.R"))

set.seed(2026L)
n_cells <- 180L
batches <- rep(c("DS1", "DS2", "DS3"), each = 60L)
samples <- rep(paste0("S", 1:6), each = 30L)
celltypes <- rep(rep(c("Myeloid", "T_NK"), each = 15L), times = 6L)
meta_df <- data.frame(
  dataset = batches,
  sample_id = samples,
  celltype = celltypes,
  stringsAsFactors = FALSE
)
rownames(meta_df) <- paste0("C", seq_len(n_cells))

# Pre-integration embedding: strong batch shift + celltype separation
b_shift <- ifelse(batches == "DS1", -4, ifelse(batches == "DS2", 0, 4))
ct_shift <- ifelse(celltypes == "Myeloid", -3, 3)
pre_emb <- cbind(
  PC1 = b_shift + stats::rnorm(n_cells, 0, 0.5),
  PC2 = ct_shift + stats::rnorm(n_cells, 0, 0.5),
  PC3 = stats::rnorm(n_cells, 0, 0.5)
)
rownames(pre_emb) <- rownames(meta_df)

# Post-integration embedding: batches mixed while celltype preserved
post_emb <- cbind(
  H1 = stats::rnorm(n_cells, 0, 0.6),
  H2 = ct_shift + stats::rnorm(n_cells, 0, 0.5),
  H3 = stats::rnorm(n_cells, 0, 0.5)
)
rownames(post_emb) <- rownames(meta_df)

# Explicitly pass small-fixture perplexity & max_cells (production defaults stay 30 / 50000L)
res <- run_lisi_batch_mixing_audit(
  post_emb = post_emb,
  meta_df = meta_df,
  batch_col = "dataset",
  pre_emb = pre_emb,
  celltype_col = "celltype",
  sample_col = "sample_id",
  perplexity = 10,
  max_cells = 180L,
  seed = 42L
)

stopifnot(
  nrow(res$cell_lisi) == n_cells,
  all(is.finite(res$cell_lisi$iLISI_pre)),
  all(is.finite(res$cell_lisi$iLISI_post)),
  all(is.finite(res$cell_lisi$cLISI_post)),
  nrow(res$sample_summary) == 6L,
  res$summary$median_post[res$summary$metric == "iLISI"] > res$summary$median_pre[res$summary$metric == "iLISI"],
  res$summary$median_post[res$summary$metric == "cLISI"] < 1.3,
  identical(res$params_used$inference_unit, "independent_sample_level"),
  identical(res$params_used$perplexity_requested, 10),
  nzchar(res$params_used$lisi_version)
)

utils::write.csv(res$summary, file.path(args$out, "lisi_summary.csv"), row.names = FALSE)
utils::write.csv(res$sample_summary, file.path(args$out, "lisi_sample_summary.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(res$params_used, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}

ilisi_row <- res$summary[res$summary$metric == "iLISI", ]
clisi_row <- res$summary[res$summary$metric == "cLISI", ]
writeLines(sprintf(
  '{"scope":"Synthetic 3-batch x 6-sample x 2-celltype 180-cell pre/post embedding fixture (explicit perplexity=10, max_cells=180L); verified native lisi::compute_lisi batch mixing & independent sample-level summary.","checks":["n_cells=%d, n_samples=%d","iLISI_median: %.3f -> %.3f (delta=%.3f)","cLISI_median_post=%.3f","inference_unit=%s, lisi_version=%s"]}',
  n_cells, nrow(res$sample_summary),
  ilisi_row$median_pre, ilisi_row$median_post, ilisi_row$delta_median,
  clisi_row$median_post, res$params_used$inference_unit, res$params_used$lisi_version
), file.path(args$out, "checks.json"), useBytes = TRUE)
