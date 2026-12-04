# Over-representation analysis (ORA) via clusterProfiler::enrichKEGG (or offline enricher
# with explicit universe background and BH-FDR).
# Adapted from Cai et al., npj Precision Oncology 2026 (2026-cai-brca-stromal, SFig 2D/4D/5C).
# Output contract aligns with ora-enrichment-table.
# Three-layer governance compliant: explicit org_db resolution (hsa->org.Hs.eg.db, mmu->org.Mm.eg.db;
# refuses silent human fallback or organism/org_db mismatch), production defaults min_gs_size=10L/max_gs_size=500L,
# non-empty gene & universe checks with mapping_rate/n_unmapped receipt, and complete params_used.

run_clusterprofiler_kegg_ora <- function(gene_symbols, universe_symbols, organism = "hsa",
                                         org_db = NULL, p_adj_cutoff = 0.05,
                                         min_gs_size = 10L, max_gs_size = 500L,
                                         term2gene = NULL, term2name = NULL) {
  if (!requireNamespace("clusterProfiler", quietly = TRUE)) stop("Missing required R package: clusterProfiler")
  if (!is.character(organism) || length(organism) != 1L || is.na(organism) || !nzchar(trimws(organism))) {
    stop("organism must be a non-empty KEGG organism code (e.g. 'hsa', 'mmu')")
  }
  if (!is.numeric(p_adj_cutoff) || length(p_adj_cutoff) != 1L || !is.finite(p_adj_cutoff) || p_adj_cutoff <= 0 || p_adj_cutoff > 1) {
    stop("p_adj_cutoff must be in (0, 1]")
  }
  if (!is.numeric(min_gs_size) || length(min_gs_size) != 1L || !is.finite(min_gs_size) || min_gs_size < 1 || min_gs_size != floor(min_gs_size)) {
    stop("min_gs_size must be a positive integer")
  }
  if (!is.numeric(max_gs_size) || length(max_gs_size) != 1L || !is.finite(max_gs_size) || max_gs_size < min_gs_size || max_gs_size != floor(max_gs_size)) {
    stop("max_gs_size must be an integer >= min_gs_size")
  }

  # Validate gene_symbols and universe_symbols
  if (!is.character(gene_symbols) || length(gene_symbols) < 1L) stop("gene_symbols must be a non-empty character vector")
  if (!is.character(universe_symbols) || length(universe_symbols) < 2L) stop("universe_symbols must be a character vector of length >= 2")
  if (anyNA(gene_symbols) || any(!nzchar(trimws(gene_symbols)))) stop("gene_symbols contains NA or empty values")
  if (anyNA(universe_symbols) || any(!nzchar(trimws(universe_symbols)))) stop("universe_symbols contains NA or empty values")
  genes_u <- unique(trimws(gene_symbols))
  univ_u <- unique(trimws(universe_symbols))
  genes_in_univ <- intersect(genes_u, univ_u)
  if (length(genes_in_univ) < 1L) {
    stop("Zero overlap between gene_symbols and universe_symbols")
  }

  # Resolve and cross-check organism <-> org_db (refusing silent fallback to org.Hs.eg.db!)
  known_org_map <- c(hsa = "org.Hs.eg.db", mmu = "org.Mm.eg.db")
  org_db_name <- NULL
  if (!is.null(org_db)) {
    if (is.character(org_db)) {
      if (length(org_db) != 1L || is.na(org_db) || !nzchar(trimws(org_db))) stop("org_db must be NULL, a package name, or an OrgDb object")
      org_db_name <- trimws(org_db)
    } else if (inherits(org_db, "OrgDb")) {
      org_db_name <- paste0(class(org_db)[1], ":", AnnotationDbi::species(org_db))
    } else {
      stop("org_db must be NULL, a package name string (e.g. 'org.Hs.eg.db'), or an OrgDb object")
    }
    if (is.character(org_db) && (organism %in% names(known_org_map)) && !identical(org_db_name, unname(known_org_map[[organism]]))) {
      stop(sprintf(
        "Mismatched organism '%s' and org_db '%s' (expected '%s'); refusing cross-species ID mapping",
        organism, org_db_name, unname(known_org_map[[organism]])
      ))
    }
  } else if (is.null(term2gene)) {
    if (!(organism %in% names(known_org_map))) {
      stop(sprintf(
        "Unsupported organism '%s' with org_db=NULL (auto-resolved: %s); supply matching org_db explicitly rather than silently falling back to org.Hs.eg.db",
        organism, paste(names(known_org_map), collapse = ", ")
      ))
    }
    org_db_name <- unname(known_org_map[[organism]])
  } else if (organism %in% names(known_org_map)) {
    org_db_name <- unname(known_org_map[[organism]])
  }

  if (!is.null(term2gene)) {
    if (!is.data.frame(term2gene) || ncol(term2gene) < 2L || nrow(term2gene) == 0L) {
      stop("term2gene must be a non-empty 2-column data.frame")
    }
    t2g_genes <- unique(as.character(term2gene[[2]]))
    n_mapped <- length(intersect(genes_in_univ, t2g_genes))
    n_unmapped <- length(genes_u) - length(genes_in_univ)
    mapping_rate <- length(genes_in_univ) / length(genes_u)
    mode_used <- "offline_term2gene"
    res <- clusterProfiler::enricher(
      gene = genes_in_univ,
      universe = univ_u,
      TERM2GENE = term2gene,
      TERM2NAME = term2name,
      pAdjustMethod = "BH",
      pvalueCutoff = 1,
      qvalueCutoff = 1,
      minGSSize = as.integer(min_gs_size),
      maxGSSize = as.integer(max_gs_size)
    )
  } else {
    if (!requireNamespace("AnnotationDbi", quietly = TRUE)) stop("Missing required R package: AnnotationDbi")
    if (is.character(org_db) || is.null(org_db)) {
      if (!requireNamespace(org_db_name, quietly = TRUE)) stop("Missing required OrgDb package: ", org_db_name)
      db_obj <- getExportedValue(org_db_name, org_db_name)
    } else {
      db_obj <- org_db
    }
    g_map <- AnnotationDbi::mapIds(db_obj, keys = genes_in_univ, column = "ENTREZID", keytype = "SYMBOL", multiVals = "first")
    u_map <- AnnotationDbi::mapIds(db_obj, keys = univ_u, column = "ENTREZID", keytype = "SYMBOL", multiVals = "first")
    g_ent <- unique(stats::na.omit(as.character(g_map)))
    u_ent <- unique(stats::na.omit(as.character(u_map)))
    n_mapped <- length(g_ent)
    n_unmapped <- length(genes_u) - n_mapped
    mapping_rate <- n_mapped / length(genes_u)
    if (length(g_ent) < 1L || length(u_ent) < 2L) {
      stop(sprintf("Insufficient symbols mapped to ENTREZID via %s (genes=%d, universe=%d)", org_db_name, length(g_ent), length(u_ent)))
    }
    mode_used <- "online_enrichKEGG"
    res <- clusterProfiler::enrichKEGG(
      gene = g_ent,
      universe = u_ent,
      organism = organism,
      pAdjustMethod = "BH",
      pvalueCutoff = 1,
      qvalueCutoff = 1,
      minGSSize = as.integer(min_gs_size),
      maxGSSize = as.integer(max_gs_size)
    )
  }

  df <- if (is.null(res)) data.frame() else as.data.frame(res)
  if (nrow(df) > 0L) {
    df$significant <- df$p.adjust < p_adj_cutoff
  }

  params_used <- list(
    organism = organism,
    org_db_resolved = org_db_name,
    mode = mode_used,
    p_adj_cutoff = as.numeric(p_adj_cutoff),
    min_gs_size = as.integer(min_gs_size),
    max_gs_size = as.integer(max_gs_size),
    n_genes_input = length(genes_u),
    n_universe_input = length(univ_u),
    n_genes_in_universe = length(genes_in_univ),
    n_mapped = as.integer(n_mapped),
    n_unmapped = as.integer(n_unmapped),
    mapping_rate = round(as.numeric(mapping_rate), 6),
    n_terms_reported = nrow(df),
    clusterprofiler_version = as.character(utils::packageVersion("clusterProfiler")),
    estimator = sprintf("clusterProfiler::%s (hypergeometric ORA + BH-FDR, organism=%s)", ifelse(identical(mode_used, "offline_term2gene"), "enricher", "enrichKEGG"), organism)
  )

  list(enrich_result = res, table = df, params_used = params_used)
}
