# Over-representation analysis (ORA) via clusterProfiler::enrichKEGG (or offline enricher
# with explicit universe background and BH-FDR).
# Adapted from Cai et al., npj Precision Oncology 2026 (2026-cai-brca-stromal, SFig 2D/4D/5C).
# Output contract aligns with ora-enrichment-table.

run_clusterprofiler_kegg_ora <- function(gene_symbols, universe_symbols, organism = "hsa",
                                         p_adj_cutoff = 0.05, term2gene = NULL, term2name = NULL) {
  if (!requireNamespace("clusterProfiler", quietly = TRUE)) stop("Missing required R package: clusterProfiler")
  if (!is.null(term2gene)) {
    # Deterministic offline ORA path (zero network dependency, identical hypergeometric + BH-FDR)
    res <- clusterProfiler::enricher(
      gene = unique(as.character(gene_symbols)),
      universe = unique(as.character(universe_symbols)),
      TERM2GENE = term2gene,
      TERM2NAME = term2name,
      pAdjustMethod = "BH",
      pvalueCutoff = 1,
      qvalueCutoff = 1,
      minGSSize = 2L
    )
  } else {
    if (!requireNamespace("org.Hs.eg.db", quietly = TRUE)) stop("Missing required R package: org.Hs.eg.db")
    if (!requireNamespace("AnnotationDbi", quietly = TRUE)) stop("Missing required R package: AnnotationDbi")
    g_ent <- unique(stats::na.omit(AnnotationDbi::mapIds(org.Hs.eg.db::org.Hs.eg.db, keys = unique(gene_symbols), column = "ENTREZID", keytype = "SYMBOL", multiVals = "first")))
    u_ent <- unique(stats::na.omit(AnnotationDbi::mapIds(org.Hs.eg.db::org.Hs.eg.db, keys = unique(universe_symbols), column = "ENTREZID", keytype = "SYMBOL", multiVals = "first")))
    res <- clusterProfiler::enrichKEGG(
      gene = g_ent, universe = u_ent, organism = organism,
      pAdjustMethod = "BH", pvalueCutoff = 1, qvalueCutoff = 1
    )
  }
  df <- if (is.null(res)) data.frame() else as.data.frame(res)
  if (nrow(df) > 0L) {
    df$significant <- df$p.adjust < p_adj_cutoff
  }
  list(enrich_result = res, table = df)
}
