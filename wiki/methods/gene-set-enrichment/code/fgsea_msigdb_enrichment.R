# Native fgsea multilevel preranked GSEA wrapper (Bioconductor fgsea + msigdbr).
# Adapted from Li et al., JTM 2026 (PMC13508459, Fig 2K/4F/6C).

run_fgsea_msigdb <- function(ranks_vec, species = "Homo sapiens", collection = "H", min_size = 5L, max_size = 500L) {
  if (!requireNamespace("fgsea", quietly = TRUE)) stop("Missing required R package: fgsea")
  if (!requireNamespace("msigdbr", quietly = TRUE)) stop("Missing required R package: msigdbr")
  ranks_vec <- sort(ranks_vec[is.finite(ranks_vec)], decreasing = TRUE)
  msig <- msigdbr::msigdbr(species = species, collection = collection)
  gs_list <- split(msig$gene_symbol, msig$gs_name)
  res <- suppressWarnings(fgsea::fgseaMultilevel(pathways = gs_list, stats = ranks_vec, minSize = as.integer(min_size), maxSize = as.integer(max_size)))
  df <- as.data.frame(res)
  df$leadingEdge <- vapply(df$leadingEdge, function(x) paste(x, collapse = ";"), character(1))
  df[order(df$pval), c("pathway", "pval", "padj", "ES", "NES", "size", "leadingEdge"), drop = FALSE]
}
