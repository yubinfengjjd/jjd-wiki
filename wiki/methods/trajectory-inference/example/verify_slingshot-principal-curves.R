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
source(file.path(args$code, "slingshot_principal_curves.R"))

set.seed(2026L)
n_per <- 50L
t1 <- stats::runif(n_per, 0, 1)
t2 <- stats::runif(n_per, 1, 2)
t3 <- stats::runif(n_per, 2, 3)

emb <- rbind(
  cbind(UMAP_1 = t1, UMAP_2 = 0.2 * t1 + stats::rnorm(n_per, 0, 0.08)),
  cbind(UMAP_1 = t2, UMAP_2 = 0.2 * t2 + stats::rnorm(n_per, 0, 0.08)),
  cbind(UMAP_1 = t3, UMAP_2 = 0.2 * t3 + stats::rnorm(n_per, 0, 0.08))
)
rownames(emb) <- paste0("CELL_", seq_len(nrow(emb)))
clusters <- rep(c("C0_Root", "C1_Mid", "C2_Term"), each = n_per)

rds_path <- file.path(args$out, "slingshot_sds.rds")

# Explicitly pass small-fixture approx_points = 50L (production default stays 150L)
res <- run_slingshot_principal_curves(
  embedding = emb,
  cluster_labels = clusters,
  start_clus = "C0_Root",
  embedding_name = "UMAP",
  root_rule = "explicit_start_clus_synthetic_monotone",
  approx_points = 50L,
  stretch = 2,
  omega = FALSE,
  return_object = TRUE,
  out_rds_path = rds_path
)

pt_col <- grep("^Lineage", colnames(res$pseudotime_df), value = TRUE)[1]
pt_vals <- res$pseudotime_df[[pt_col]]
m_root <- mean(pt_vals[clusters == "C0_Root"], na.rm = TRUE)
m_mid  <- mean(pt_vals[clusters == "C1_Mid"], na.rm = TRUE)
m_term <- mean(pt_vals[clusters == "C2_Term"], na.rm = TRUE)

stopifnot(
  inherits(res$sds, "PseudotimeOrdering"),
  isTRUE(res$params_used$rds_saved),
  file.exists(rds_path),
  inherits(readRDS(rds_path), "PseudotimeOrdering"),
  nrow(res$pseudotime_df) == nrow(emb),
  all(is.finite(pt_vals)),
  m_root < m_mid,
  m_mid < m_term,
  identical(res$params_used$approx_points, 50L),
  nzchar(res$params_used$slingshot_version)
)

utils::write.csv(res$pseudotime_df, file.path(args$out, "slingshot_pseudotime.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(res$params_used, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}

writeLines(sprintf(
  '{"scope":"Synthetic 150-cell 3-cluster continuous trajectory fixture (explicit approx_points=50L); verified native slingshot::slingshot MST + principal curves and PseudotimeOrdering .rds persistence.","checks":["n_cells=%d, n_lineages=%d, object_class=%s","root_mid_term_mean_pt=%.2f < %.2f < %.2f","rds_saved=true, slingshot_version=%s"]}',
  nrow(emb), res$params_used$n_lineages, res$params_used$object_class,
  m_root, m_mid, m_term, res$params_used$slingshot_version
), file.path(args$out, "checks.json"), useBytes = TRUE)
