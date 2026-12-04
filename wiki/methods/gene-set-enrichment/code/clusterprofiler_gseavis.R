# Standalone Native clusterProfiler::GSEA + GseaVis::gseaNb Running Enrichment Analysis
# Derived from Wang et al. (Journal of Translational Medicine, 2026, PMC13169754) Fig. 2F workflow.
# Three-layer governance compliant: pre-sort geneList names uniqueness/non-empty hard guard,
# explicit maxGSSize/minGSSize overflow receipt, production defaults, and complete params_used.

run_clusterprofiler_gseavis <- function(ranked_genes, term2gene, min_gs_size = 10L, max_gs_size = 500L,
                                        pvalue_cutoff = 1.0, p_adjust_method = "BH", eps = 0,
                                        plot_term = NULL, out_png = NULL, seed = 42L) {
  for (pkg in c("clusterProfiler", "GseaVis", "ggplot2")) {
    if (!requireNamespace(pkg, quietly = TRUE)) stop("Missing required R package: ", pkg)
  }
  if (!is.numeric(ranked_genes) || length(ranked_genes) < 2L) {
    stop("ranked_genes must be a named numeric vector with length >= 2")
  }
  gnames <- names(ranked_genes)
  if (is.null(gnames) || length(gnames) != length(ranked_genes) || anyNA(gnames) || any(!nzchar(trimws(gnames)))) {
    stop("ranked_genes must have non-NULL, non-NA, non-empty gene names BEFORE sorting")
  }
  if (anyDuplicated(gnames) > 0L) {
    dup_ex <- unique(gnames[duplicated(gnames)])
    stop(sprintf("ranked_genes contains %d duplicated gene name(s) (first: %s); deduplicate explicitly before GSEA",
                 length(dup_ex), dup_ex[1]))
  }
  if (any(!is.finite(ranked_genes))) {
    stop("ranked_genes contains NA/NaN/Inf values; filter non-finite ranks explicitly before GSEA")
  }
  if (!is.data.frame(term2gene) || !all(c("term", "gene") %in% colnames(term2gene))) {
    stop("term2gene must be a data.frame containing columns 'term' and 'gene'")
  }
  if (!is.numeric(min_gs_size) || length(min_gs_size) != 1L || !is.finite(min_gs_size) || min_gs_size < 1 || min_gs_size != floor(min_gs_size)) {
    stop("min_gs_size must be a positive integer")
  }
  if (!is.numeric(max_gs_size) || length(max_gs_size) != 1L || !is.finite(max_gs_size) || max_gs_size < min_gs_size || max_gs_size != floor(max_gs_size)) {
    stop("max_gs_size must be an integer >= min_gs_size")
  }
  if (!is.numeric(pvalue_cutoff) || length(pvalue_cutoff) != 1L || !is.finite(pvalue_cutoff) || pvalue_cutoff <= 0 || pvalue_cutoff > 1) {
    stop("pvalue_cutoff must be in (0, 1]")
  }
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed)) stop("seed must be a finite numeric value")

  suppressPackageStartupMessages({
    library(clusterProfiler)
    library(GseaVis)
    library(ggplot2)
  })
  set.seed(as.integer(seed))
  rk <- sort(ranked_genes, decreasing = TRUE)

  t2g_clean <- unique(data.frame(
    term = as.character(term2gene$term),
    gene = as.character(term2gene$gene),
    stringsAsFactors = FALSE
  ))
  t2g_clean <- t2g_clean[!is.na(t2g_clean$term) & nzchar(t2g_clean$term) & !is.na(t2g_clean$gene) & nzchar(t2g_clean$gene), , drop = FALSE]
  if (nrow(t2g_clean) == 0L) stop("term2gene has zero valid term-gene mappings")

  # Explicit minGSSize / maxGSSize overlap & overflow receipt
  term_list <- split(t2g_clean$gene, t2g_clean$term)
  term_overlap <- vapply(term_list, function(gs) length(intersect(gs, names(rk))), integer(1))
  below_min_terms <- names(term_overlap)[term_overlap < as.integer(min_gs_size)]
  above_max_terms <- names(term_overlap)[term_overlap > as.integer(max_gs_size)]
  retained_terms  <- names(term_overlap)[term_overlap >= as.integer(min_gs_size) & term_overlap <= as.integer(max_gs_size)]
  gs_size_audit <- list(
    n_terms_input = length(term_overlap),
    n_terms_retained = length(retained_terms),
    n_terms_below_min = length(below_min_terms),
    n_terms_above_max = length(above_max_terms),
    max_observed_term_size = if (length(term_overlap) > 0L) max(term_overlap) else 0L,
    dropped_below_min_terms = below_min_terms,
    dropped_above_max_terms = above_max_terms
  )
  if (length(retained_terms) < 1L) {
    stop(sprintf("No gene set falls within [min_gs_size=%d, max_gs_size=%d] (below_min=%d, above_max=%d)",
                 as.integer(min_gs_size), as.integer(max_gs_size), length(below_min_terms), length(above_max_terms)))
  }

  gsea_obj <- clusterProfiler::GSEA(
    geneList = rk,
    TERM2GENE = t2g_clean,
    minGSSize = as.integer(min_gs_size),
    maxGSSize = as.integer(max_gs_size),
    pvalueCutoff = pvalue_cutoff,
    pAdjustMethod = p_adjust_method,
    eps = eps,
    verbose = FALSE
  )
  res_df <- as.data.frame(gsea_obj)

  p_out <- NULL
  plotted_term <- NULL
  plot_requested <- !is.null(out_png) || !is.null(plot_term)
  if (plot_requested) {
    if (nrow(res_df) == 0L) {
      req_desc <- paste(
        c(
          if (!is.null(out_png)) "out_png",
          if (!is.null(plot_term)) sprintf("plot_term='%s'", plot_term)
        ),
        collapse = ", "
      )
      stop(sprintf(
        "Plot requested (%s) but GSEA returned 0 enriched pathways at pvalue_cutoff=%g; refusing silent empty plot exit",
        req_desc, pvalue_cutoff
      ))
    }
    if (!is.null(plot_term)) {
      if (!(plot_term %in% res_df$ID)) {
        stop(sprintf("Requested plot_term '%s' is absent from GSEA results (refusing silent fallback to top term)", plot_term))
      }
      term_use <- plot_term
    } else {
      term_use <- res_df$ID[1]
    }
    plotted_term <- term_use
    p_out <- GseaVis::gseaNb(
      object = gsea_obj,
      geneSetID = term_use,
      addPval = TRUE,
      pvalX = 0.72,
      pvalY = 0.78,
      curveCol = c("#5EA688", "#7B7BB5")
    )
    if (!is.null(out_png)) {
      ggplot2::ggsave(out_png, plot = p_out, width = 5.5, height = 4.2, dpi = 150, bg = "white")
    }
  }

  params_used <- list(
    min_gs_size = as.integer(min_gs_size),
    max_gs_size = as.integer(max_gs_size),
    pvalue_cutoff = as.numeric(pvalue_cutoff),
    p_adjust_method = p_adjust_method,
    eps = as.numeric(eps),
    seed = as.integer(seed),
    n_genes_ranked = length(rk),
    n_terms_input = gs_size_audit$n_terms_input,
    n_terms_retained = gs_size_audit$n_terms_retained,
    n_terms_below_min = gs_size_audit$n_terms_below_min,
    n_terms_above_max = gs_size_audit$n_terms_above_max,
    max_observed_term_size = gs_size_audit$max_observed_term_size,
    n_terms_reported = nrow(res_df),
    plotted_term = plotted_term,
    clusterprofiler_version = as.character(utils::packageVersion("clusterProfiler")),
    gseavis_version = as.character(utils::packageVersion("GseaVis")),
    estimator = "clusterProfiler::GSEA (fgsea multilevel) + GseaVis::gseaNb"
  )

  list(gsea_object = gsea_obj, table = res_df, plot = p_out, gs_size_audit = gs_size_audit, params_used = params_used)
}
