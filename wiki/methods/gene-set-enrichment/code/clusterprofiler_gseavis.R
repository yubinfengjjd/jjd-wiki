# Standalone Native clusterProfiler::GSEA + GseaVis::gseaNb Running Enrichment Analysis
# Derived from Wang et al. (Journal of Translational Medicine, 2026, PMC13169754) Fig. 2F workflow.

run_clusterprofiler_gseavis <- function(ranked_genes, term2gene, min_gs_size = 5L, max_gs_size = 500L,
                                        pvalue_cutoff = 1.0, plot_term = NULL, out_png = NULL, seed = 42L) {
  suppressPackageStartupMessages({
    library(clusterProfiler)
    library(GseaVis)
    library(ggplot2)
  })
  set.seed(seed)
  rk <- sort(ranked_genes[is.finite(ranked_genes)], decreasing = TRUE)
  rk <- rk[!duplicated(names(rk))]

  gsea_obj <- clusterProfiler::GSEA(
    geneList = rk,
    TERM2GENE = term2gene[, c("term", "gene"), drop = FALSE],
    minGSSize = as.integer(min_gs_size),
    maxGSSize = as.integer(max_gs_size),
    pvalueCutoff = pvalue_cutoff,
    verbose = FALSE
  )
  res_df <- as.data.frame(gsea_obj)

  p_out <- NULL
  if (!is.null(out_png) && nrow(res_df) > 0L) {
    term_use <- if (!is.null(plot_term) && plot_term %in% res_df$ID) plot_term else res_df$ID[1]
    p_out <- GseaVis::gseaNb(
      object = gsea_obj,
      geneSetID = term_use,
      addPval = TRUE,
      pvalX = 0.72,
      pvalY = 0.78,
      curveCol = c("#5EA688", "#7B7BB5")
    )
    ggplot2::ggsave(out_png, plot = p_out, width = 5.5, height = 4.2, dpi = 150, bg = "white")
  }

  list(gsea_object = gsea_obj, table = res_df, plot = p_out)
}
