#!/usr/bin/env Rscript
parse_args <- function(a) {
  o <- list(); i <- 1L
  while (i <= length(a)) {
    if (startsWith(a[i], "--") && i < length(a)) { o[[substring(a[i], 3L)]] <- a[i + 1L]; i <- i + 2L } else i <- i + 1L
  }
  o
}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "clusterprofiler_gseavis.R"))

rk_df <- utils::read.csv(file.path(args$example, "arthritis_pb_cnbp_ranked_genes.csv"), stringsAsFactors = FALSE)
t2g   <- utils::read.csv(file.path(args$example, "arthritis_hallmark_t2g.csv"), stringsAsFactors = FALSE)
ranks <- stats::setNames(as.numeric(rk_df$avg_log2FC), rk_df$gene)

out_png <- file.path(args$out, "gseavis_top_pathway.png")
# Explicitly pass min_gs_size=5L for small fixture (production default stays 10L)
res <- run_clusterprofiler_gseavis(ranks, t2g, min_gs_size = 5L, max_gs_size = 500L, pvalue_cutoff = 1.0, out_png = out_png, seed = 42L)
tbl <- res$table
stopifnot(
  nrow(tbl) >= 1L,
  all(is.finite(tbl$NES)),
  file.exists(out_png),
  res$params_used$min_gs_size == 5L,
  res$params_used$n_genes_ranked == length(ranks),
  nzchar(res$params_used$clusterprofiler_version),
  nzchar(res$params_used$gseavis_version),
  nzchar(res$params_used$estimator)
)

# Verify maxGSSize overflow receipt explicitly detects oversized term
t2g_ovf <- rbind(t2g, data.frame(term = "OVERSIZED_TERM", gene = names(ranks)[1:30], stringsAsFactors = FALSE))
res_ovf <- run_clusterprofiler_gseavis(ranks, t2g_ovf, min_gs_size = 5L, max_gs_size = 20L, pvalue_cutoff = 1.0, seed = 42L)
stopifnot(
  "OVERSIZED_TERM" %in% res_ovf$gs_size_audit$dropped_above_max_terms,
  res_ovf$params_used$n_terms_above_max >= 1L
)

# Pure table call (out_png=NULL, plot_term=NULL) with ultra-strict pvalue_cutoff returning 0 rows must succeed with empty table
res_empty <- run_clusterprofiler_gseavis(ranks, t2g, min_gs_size = 5L, max_gs_size = 500L, pvalue_cutoff = 1e-30, out_png = NULL, plot_term = NULL, seed = 42L)
stopifnot(
  is.data.frame(res_empty$table),
  nrow(res_empty$table) == 0L,
  is.null(res_empty$plot),
  identical(res_empty$params_used$n_terms_reported, 0L)
)

# Negative guards:
# 1) Explicit out_png or plot_term when GSEA returns 0 rows MUST error (no silent missing-PNG exit)
empty_png <- tempfile(fileext = ".png")
expect_error(run_clusterprofiler_gseavis(ranks, t2g, min_gs_size = 5L, max_gs_size = 500L, pvalue_cutoff = 1e-30, out_png = empty_png, seed = 42L))
stopifnot(!file.exists(empty_png))
expect_error(run_clusterprofiler_gseavis(ranks, t2g, min_gs_size = 5L, max_gs_size = 500L, pvalue_cutoff = 1e-30, plot_term = tbl$ID[1], seed = 42L))
# 2) Unnamed geneList, duplicate gene names, non-finite ranks, and absent plot_term MUST error
expect_error(run_clusterprofiler_gseavis(unname(ranks), t2g, min_gs_size = 5L))
dup_ranks <- c(ranks, ranks[1])
expect_error(run_clusterprofiler_gseavis(dup_ranks, t2g, min_gs_size = 5L))
na_ranks <- ranks; na_ranks[1] <- NA_real_
expect_error(run_clusterprofiler_gseavis(na_ranks, t2g, min_gs_size = 5L))
expect_error(run_clusterprofiler_gseavis(ranks, t2g, min_gs_size = 5L, plot_term = "NON_EXISTENT_PATHWAY", out_png = tempfile(fileext = ".png")))
expect_error(run_clusterprofiler_gseavis(ranks, t2g, min_gs_size = 5L, plot_term = "NON_EXISTENT_PATHWAY", out_png = NULL))

utils::write.csv(tbl, file.path(args$out, "clusterprofiler_gsea_results.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(res$params_used, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(
  sprintf(
    '{"scope":"Real PMC13169754 PB CNBP+ monocyte ranked DEG slice (%d genes) with Hallmark TERM2GENE (%d terms); verified native clusterProfiler::GSEA + GseaVis::gseaNb, pre-sort names uniqueness/non-empty guard, maxGSSize overflow receipt, 0-row pure-table pass vs explicit out_png/plot_term hard stop, absent plot_term rejection, and params_used receipt.","checks":["pathways_tested=%d","top_pathway=%s","nes_finite=true","gseavis_png_created=true","maxGSSize_overflow_receipt_verified=true","zero_row_table_pass_and_zero_row_plot_request_rejected=true","unnamed_dup_na_and_bad_plot_term_rejected=true","params_used_with_versions_complete=true"]}',
    length(ranks), length(unique(t2g$term)), nrow(tbl), tbl$ID[1]
  ),
  file.path(args$out, "checks.json"),
  useBytes = TRUE
)
