# Native fgsea multilevel preranked GSEA wrapper (Bioconductor fgsea + msigdbr).
# Adapted from Li et al., JTM 2026 (PMC13508459, Fig 2K/4F/6C).
# Three-layer governance compliant: production default min_size=15L, explicit seed/subcollection/eps,
# strict names(ranks_vec) uniqueness & finite-value validation (zero silent drop), and complete params_used.

run_fgsea_msigdb <- function(ranks_vec, species = "Homo sapiens", collection = "H",
                             subcollection = NULL, min_size = 15L, max_size = 500L,
                             eps = 0, seed = 42L) {
  if (!requireNamespace("fgsea", quietly = TRUE)) stop("Missing required R package: fgsea")
  if (!requireNamespace("msigdbr", quietly = TRUE)) stop("Missing required R package: msigdbr")
  if (!is.numeric(ranks_vec) || length(ranks_vec) < 2L) {
    stop("ranks_vec must be a named numeric vector of length >= 2")
  }
  gnames <- names(ranks_vec)
  if (is.null(gnames) || length(gnames) != length(ranks_vec) || anyNA(gnames) || any(!nzchar(trimws(gnames)))) {
    stop("ranks_vec must have non-NULL, non-NA, non-empty gene names")
  }
  if (anyDuplicated(gnames) > 0L) {
    dup_ex <- unique(gnames[duplicated(gnames)])
    stop(sprintf("ranks_vec contains %d duplicated gene name(s) (first: %s); deduplicate explicitly before fgsea", length(dup_ex), dup_ex[1]))
  }
  if (any(!is.finite(ranks_vec))) {
    stop("ranks_vec contains NA, NaN, or Inf values; filter non-finite ranks explicitly before fgsea")
  }
  if (!is.character(species) || length(species) != 1L || !nzchar(trimws(species))) stop("species must be a non-empty string")
  if (!is.character(collection) || length(collection) != 1L || !nzchar(trimws(collection))) stop("collection must be a non-empty string")
  if (!is.null(subcollection) && (!is.character(subcollection) || length(subcollection) != 1L || !nzchar(trimws(subcollection)))) {
    stop("subcollection must be NULL or a non-empty string")
  }
  if (!is.numeric(min_size) || length(min_size) != 1L || !is.finite(min_size) || min_size < 1 || min_size != floor(min_size)) {
    stop("min_size must be a positive integer")
  }
  if (!is.numeric(max_size) || length(max_size) != 1L || !is.finite(max_size) || max_size < min_size || max_size != floor(max_size)) {
    stop("max_size must be an integer >= min_size")
  }
  if (!is.numeric(eps) || length(eps) != 1L || !is.finite(eps) || eps < 0) stop("eps must be a non-negative finite number")
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed)) stop("seed must be a finite numeric value")

  ranks_sorted <- sort(ranks_vec, decreasing = TRUE)
  msig <- if (is.null(subcollection)) {
    msigdbr::msigdbr(species = species, collection = collection)
  } else {
    msigdbr::msigdbr(species = species, collection = collection, subcollection = subcollection)
  }
  if (!is.data.frame(msig) || nrow(msig) == 0L) {
    stop(sprintf("msigdbr returned 0 rows for species='%s', collection='%s', subcollection='%s'", species, collection, ifelse(is.null(subcollection), "NULL", subcollection)))
  }
  gs_list <- split(msig$gene_symbol, msig$gs_name)

  set.seed(as.integer(seed))
  res <- suppressWarnings(fgsea::fgseaMultilevel(
    pathways = gs_list,
    stats = ranks_sorted,
    minSize = as.integer(min_size),
    maxSize = as.integer(max_size),
    eps = as.numeric(eps)
  ))
  df <- as.data.frame(res)
  df$leadingEdge <- vapply(df$leadingEdge, function(x) paste(x, collapse = ";"), character(1))
  out <- df[order(df$pval), c("pathway", "pval", "padj", "ES", "NES", "size", "leadingEdge"), drop = FALSE]
  rownames(out) <- NULL

  attr(out, "params_used") <- list(
    species = species,
    collection = collection,
    subcollection = subcollection,
    min_size = as.integer(min_size),
    max_size = as.integer(max_size),
    eps = as.numeric(eps),
    seed = as.integer(seed),
    n_genes_ranked = length(ranks_sorted),
    n_sets_in_collection = length(gs_list),
    n_sets_tested = nrow(out),
    fgsea_version = as.character(utils::packageVersion("fgsea")),
    msigdbr_version = as.character(utils::packageVersion("msigdbr")),
    estimator = sprintf("fgsea::fgseaMultilevel + msigdbr (%s, %s)", species, collection)
  )
  out
}
