#!/usr/bin/env Rscript
parse_args <- function(a) {
  o <- list(); i <- 1L
  while (i <= length(a)) {
    if (startsWith(a[i], "--") && i < length(a)) { o[[substring(a[i], 3L)]] <- a[i + 1L]; i <- i + 2L } else i <- i + 1L
  }
  o
}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "clusterprofiler_gseavis.R"))

rk_df <- utils::read.csv(file.path(args$example, "arthritis_pb_cnbp_ranked_genes.csv"), stringsAsFactors = FALSE)
t2g   <- utils::read.csv(file.path(args$example, "arthritis_hallmark_t2g.csv"), stringsAsFactors = FALSE)
ranks <- stats::setNames(as.numeric(rk_df$avg_log2FC), rk_df$gene)

out_png <- file.path(args$out, "gseavis_top_pathway.png")
res <- run_clusterprofiler_gseavis(ranks, t2g, min_gs_size = 5L, pvalue_cutoff = 1.0, out_png = out_png, seed = 42L)
tbl <- res$table
stopifnot(nrow(tbl) >= 1L, all(is.finite(tbl$NES)), file.exists(out_png))

utils::write.csv(tbl, file.path(args$out, "clusterprofiler_gsea_results.csv"), row.names = FALSE)
writeLines(
  sprintf(
    '{"scope":"Real PMC13169754 PB CNBP+ monocyte ranked DEG slice (%d genes) with Hallmark TERM2GENE (%d terms); verified native clusterProfiler::GSEA + GseaVis::gseaNb execution.","checks":["pathways_tested=%d","top_pathway=%s","nes_finite=true","gseavis_png_created=true"]}',
    length(ranks), length(unique(t2g$term)), nrow(tbl), tbl$ID[1]
  ),
  file.path(args$out, "checks.json"),
  useBytes = TRUE
)
