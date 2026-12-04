# Over-representation analysis (ORA) via clusterProfiler::enrichKEGG (or offline enricher
# with explicit universe background and BH-FDR).
# Adapted from Cai et al., npj Precision Oncology 2026 (2026-cai-brca-stromal, SFig 2D/4D/5C).
# Output contract aligns with ora-enrichment-table.
# Three-layer governance compliant: validates organism <-> OrgDb species consistency for BOTH package-name
# strings and loaded OrgDb objects (refusing cross-species mapping like rno + org.Hs.eg.db), production defaults
# min_gs_size=10L/max_gs_size=500L, accurate offline/online mapping_rate & n_unmapped receipt, and params_used.

run_clusterprofiler_kegg_ora <- function(gene_symbols, universe_symbols, organism = "hsa",
                                         org_db = NULL, p_adj_cutoff = 0.05,
                                         min_gs_size = 10L, max_gs_size = 500L,
                                         term2gene = NULL, term2name = NULL) {
  if (!requireNamespace("clusterProfiler", quietly = TRUE)) stop("Missing required R package: clusterProfiler")
  if (!is.character(organism) || length(organism) != 1L || is.na(organism) || !nzchar(trimws(organism))) {
    stop("organism must be a non-empty KEGG organism code (e.g. 'hsa', 'mmu')")
  }
  organism <- trimws(organism)
  if (!is.numeric(p_adj_cutoff) || length(p_adj_cutoff) != 1L || !is.finite(p_adj_cutoff) || p_adj_cutoff <= 0 || p_adj_cutoff > 1) {
    stop("p_adj_cutoff must be in (0, 1]")
  }
  if (!is.numeric(min_gs_size) || length(min_gs_size) != 1L || !is.finite(min_gs_size) || min_gs_size < 1 || min_gs_size != floor(min_gs_size)) {
    stop("min_gs_size must be a positive integer")
  }
  if (!is.numeric(max_gs_size) || length(max_gs_size) != 1L || !is.finite(max_gs_size) || max_gs_size < min_gs_size || max_gs_size != floor(max_gs_size)) {
    stop("max_gs_size must be an integer >= min_gs_size")
  }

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

  # Authoritative KEGG organism <-> OrgDb package <-> AnnotationDbi::species() verification tables
  known_org_pkg <- c(
    hsa = "org.Hs.eg.db",
    mmu = "org.Mm.eg.db",
    rno = "org.Rn.eg.db",
    dre = "org.Dr.eg.db",
    dme = "org.Dm.eg.db",
    cel = "org.Ce.eg.db",
    sce = "org.Sc.eg.db"
  )
  known_kegg_species <- c(
    hsa = "Homo sapiens",
    mmu = "Mus musculus",
    rno = "Rattus norvegicus",
    dre = "Danio rerio",
    dme = "Drosophila melanogaster",
    cel = "Caenorhabditis elegans",
    sce = "Saccharomyces cerevisiae"
  )
  pkg_to_species <- stats::setNames(unname(known_kegg_species), unname(known_org_pkg))

  org_db_name <- NULL
  org_db_species <- NULL
  if (!is.null(org_db)) {
    if (is.character(org_db)) {
      if (length(org_db) != 1L || is.na(org_db) || !nzchar(trimws(org_db))) {
        stop("org_db must be NULL, a package name string, or an OrgDb object")
      }
      org_db_name <- trimws(org_db)
      if (org_db_name %in% names(pkg_to_species)) {
        org_db_species <- unname(pkg_to_species[[org_db_name]])
      } else if (requireNamespace("AnnotationDbi", quietly = TRUE) && requireNamespace(org_db_name, quietly = TRUE)) {
        org_db_species <- AnnotationDbi::species(getExportedValue(org_db_name, org_db_name))
      }
    } else if (inherits(org_db, "OrgDb")) {
      if (!requireNamespace("AnnotationDbi", quietly = TRUE)) stop("Missing required R package: AnnotationDbi")
      org_db_species <- AnnotationDbi::species(org_db)
      org_db_name <- paste0("OrgDb:", org_db_species)
    } else {
      stop("org_db must be NULL, a package name string (e.g. 'org.Hs.eg.db'), or an OrgDb object")
    }

    # Hard species consistency check against organism (catches rno + org.Hs.eg.db for BOTH string & OrgDb object!)
    if (organism %in% names(known_kegg_species)) {
      expected_sp <- unname(known_kegg_species[[organism]])
      if (!is.null(org_db_species) && !identical(tolower(org_db_species), tolower(expected_sp))) {
        stop(sprintf(
          "Species mismatch: organism='%s' (%s) is incompatible with org_db '%s' (%s); refusing cross-species ID mapping",
          organism, expected_sp, org_db_name, org_db_species
        ))
      }
      if (is.character(org_db) && (organism %in% names(known_org_pkg)) && !identical(org_db_name, unname(known_org_pkg[[organism]]))) {
        stop(sprintf(
          "Mismatched organism '%s' and org_db '%s' (expected '%s'); refusing cross-species ID mapping",
          organism, org_db_name, unname(known_org_pkg[[organism]])
        ))
      }
    } else if (!is.null(org_db_species) && org_db_species %in% unname(known_kegg_species)) {
      matched_code <- names(known_kegg_species)[match(org_db_species, known_kegg_species)]
      stop(sprintf(
        "Species mismatch: org_db '%s' belongs to '%s' (%s), not organism='%s'",
        org_db_name, org_db_species, matched_code, organism
      ))
    }
  } else if (is.null(term2gene)) {
    auto_map <- c(hsa = "org.Hs.eg.db", mmu = "org.Mm.eg.db")
    if (!(organism %in% names(auto_map))) {
      stop(sprintf(
        "Unsupported organism '%s' with org_db=NULL (auto-resolved: %s); supply matching org_db explicitly rather than silently falling back to org.Hs.eg.db",
        organism, paste(names(auto_map), collapse = ", ")
      ))
    }
    org_db_name <- unname(auto_map[[organism]])
    org_db_species <- unname(known_kegg_species[[organism]])
  } else if (organism %in% names(known_org_pkg)) {
    org_db_name <- unname(known_org_pkg[[organism]])
    org_db_species <- unname(known_kegg_species[[organism]])
  }

  if (!is.null(term2gene)) {
    if (!is.data.frame(term2gene) || ncol(term2gene) < 2L || nrow(term2gene) == 0L) {
      stop("term2gene must be a non-empty 2-column data.frame")
    }
    t2g_genes <- unique(as.character(term2gene[[2]]))
    mapped_to_terms <- intersect(genes_in_univ, t2g_genes)
    n_mapped <- length(mapped_to_terms)
    n_unmapped <- length(genes_u) - n_mapped
    mapping_rate <- n_mapped / length(genes_u)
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
    actual_sp <- AnnotationDbi::species(db_obj)
    if (organism %in% names(known_kegg_species) && !identical(tolower(actual_sp), tolower(unname(known_kegg_species[[organism]])))) {
      stop(sprintf(
        "Loaded OrgDb species '%s' does not match organism='%s' (%s); refusing cross-species ID mapping",
        actual_sp, organism, unname(known_kegg_species[[organism]])
      ))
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
    org_db_species = org_db_species,
    mode = mode_used,
    p_adj_cutoff = as.numeric(p_adj_cutoff),
    min_gs_size = as.integer(min_gs_size),
    max_gs_size = as.integer(max_gs_size),
    n_genes_input = length(genes_u),
    n_universe_input = length(univ_u),
    n_genes_in_universe = length(genes_in_univ),
    n_genes_mapped_to_terms = if (identical(mode_used, "offline_term2gene")) as.integer(n_mapped) else NA_integer_,
    n_genes_unmapped_to_terms = if (identical(mode_used, "offline_term2gene")) as.integer(n_unmapped) else NA_integer_,
    n_mapped = as.integer(n_mapped),
    n_unmapped = as.integer(n_unmapped),
    mapping_rate = round(as.numeric(mapping_rate), 6),
    n_terms_reported = nrow(df),
    clusterprofiler_version = as.character(utils::packageVersion("clusterProfiler")),
    estimator = sprintf("clusterProfiler::%s (hypergeometric ORA + BH-FDR, organism=%s)", ifelse(identical(mode_used, "offline_term2gene"), "enricher", "enrichKEGG"), organism)
  )

  list(enrich_result = res, table = df, params_used = params_used)
}
