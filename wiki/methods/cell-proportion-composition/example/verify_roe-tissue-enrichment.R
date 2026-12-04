#!/usr/bin/env Rscript
# Verification driver for cell-proportion-composition / roe-tissue-enrichment

parse_args <- function(argv) {
  out <- list()
  i <- 1L
  while (i <= length(argv)) {
    if (startsWith(argv[i], "--") && i < length(argv)) {
      out[[substring(argv[i], 3L)]] <- argv[i + 1L]
      i <- i + 2L
    } else {
      i <- i + 1L
    }
  }
  out
}

expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "roe_tissue_enrichment.R"))

counts_df <- utils::read.csv(file.path(args$example, "cai_fib_tissue_counts.csv"), stringsAsFactors = FALSE)
res <- run_roe_tissue_enrichment(
  meta_df = counts_df,
  cluster_col = "canonical_subcluster",
  group_col = "tissue",
  count_col = "n_cells"
)

stopifnot(
  nrow(res$roe_wide) >= 10L,
  nrow(res$roe_long) == nrow(res$roe_wide) * (ncol(res$roe_wide) - 1L),
  all(is.finite(res$roe_long$roe)),
  all(res$roe_long$roe >= 0),
  is.finite(res$chi_square$p_value) && res$chi_square$p_value >= 0 && res$chi_square$p_value <= 1,
  identical(res$chi_square$inference_scope, "descriptive_contingency_cell_level_only"),
  isTRUE(res$params_used$cartesian_grid_complete),
  identical(res$params_used$input_unit, "aggregated_counts"),
  nzchar(res$params_used$stats_version),
  nzchar(res$params_used$estimator)
)

# Cartesian true-zero completion test: remove ALL rows for one (cluster, group) pair and confirm true-zero row is restored
c0 <- counts_df$canonical_subcluster[1]
g0 <- counts_df$tissue[1]
df_drop1 <- counts_df[!(counts_df$canonical_subcluster == c0 & counts_df$tissue == g0), , drop = FALSE]
res_zero <- run_roe_tissue_enrichment(
  meta_df = df_drop1,
  cluster_col = "canonical_subcluster",
  group_col = "tissue",
  count_col = "n_cells",
  all_clusters = unique(counts_df$canonical_subcluster),
  all_groups = unique(counts_df$tissue)
)
stopifnot(
  nrow(res_zero$roe_long) == nrow(res$roe_long),
  res_zero$params_used$n_true_zero_pairs >= 1L,
  any(res_zero$roe_long$cluster == c0 & res_zero$roe_long$group == g0 & res_zero$roe_long$is_true_zero & res_zero$roe_long$observed == 0)
)

# Cell-level replay scope test
cell_meta <- data.frame(
  cluster = c(rep("C1", 10), rep("C2", 10)),
  group = c(rep("T1", 8), rep("T2", 2), rep("T1", 3), rep("T2", 7)),
  stringsAsFactors = FALSE
)
res_cell <- run_roe_tissue_enrichment(cell_meta, cluster_col = "cluster", group_col = "group")
stopifnot(
  identical(res_cell$params_used$input_unit, "cell_level"),
  identical(res_cell$params_used$inference_scope, "descriptive_contingency_cell_level_only")
)

# Negative guards: negative count & NA cluster must error
bad_neg <- counts_df; bad_neg$n_cells[1] <- -5
expect_error(run_roe_tissue_enrichment(bad_neg, cluster_col = "canonical_subcluster", group_col = "tissue", count_col = "n_cells"))
bad_na <- counts_df; bad_na$canonical_subcluster[1] <- NA_character_
expect_error(run_roe_tissue_enrichment(bad_na, cluster_col = "canonical_subcluster", group_col = "tissue", count_col = "n_cells"))

utils::write.csv(res$roe_wide, file.path(args$out, "roe_matrix.csv"), row.names = FALSE)
utils::write.csv(res$roe_long, file.path(args$out, "roe_long.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(res$params_used, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}

checks_json <- sprintf(
  '{\n  "scope": "Real Cai 2026 fibroblast tissue counts slice (14 subclusters x 3 tissues) plus Cartesian true-zero restoration, cell-level descriptive scope tagging, and negative input guards.",\n  "checks": [\n    "subclusters=%d, long_pairs=%d",\n    "chi2_statistic=%.4f, df=%d, p_value=%.4g",\n    "cartesian_true_zero_restored=true",\n    "cell_level_descriptive_scope_tagged=true",\n    "negative_and_na_inputs_rejected=true",\n    "params_used_with_version_complete=true"\n  ]\n}\n',
  nrow(res$roe_wide), nrow(res$roe_long),
  res$chi_square$statistic, as.integer(res$chi_square$df), res$chi_square$p_value
)
writeLines(checks_json, con = file.path(args$out, "checks.json"), useBytes = TRUE)
