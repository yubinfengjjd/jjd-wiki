# Native ssGSEA bulk transcriptomic scoring (Bioconductor GSVA >= 1.50).
# Barbie 2009 empirical weighted rank-walk estimator; distinct from the GSVA kernel-density CDF estimator.

run_ssgsea_bulk_scoring <- function(expr_mat, gene_sets, alpha = 0.25, normalize = TRUE,
                                    min_size = 5L, max_size = Inf) {
  if (!requireNamespace("GSVA", quietly = TRUE)) stop("Missing required R package: GSVA")
  if (length(alpha) != 1L || !is.numeric(alpha) || !is.finite(alpha) || alpha < 0) stop("alpha must be one finite numeric value >= 0")
  if (!is.logical(normalize) || length(normalize) != 1L || is.na(normalize)) stop("normalize must be TRUE or FALSE")
  if (length(min_size) != 1L || !is.numeric(min_size) || !is.finite(min_size) || min_size < 1 || min_size != floor(min_size)) {
    stop("min_size must be an integer >= 1")
  }
  if (length(max_size) != 1L || !is.numeric(max_size) || is.na(max_size) || max_size < min_size) {
    stop("max_size must be numeric and >= min_size")
  }
  if (!is.list(gene_sets) || length(gene_sets) < 1L) stop("gene_sets must be a non-empty named list")

  expr_mat <- as.matrix(expr_mat)
  storage.mode(expr_mat) <- "double"
  gs_clean <- lapply(gene_sets, function(g) intersect(g, rownames(expr_mat)))
  gs_clean <- gs_clean[sapply(gs_clean, length) >= as.integer(min_size) & sapply(gs_clean, length) <= max_size]
  if (length(gs_clean) < 1L) stop("no gene set remains after min_size/max_size filtering")

  param <- GSVA::ssgseaParam(
    expr_mat, gs_clean, minSize = as.integer(min_size), maxSize = max_size,
    alpha = alpha, normalize = isTRUE(normalize)
  )
  scores <- GSVA::gsva(param, verbose = FALSE)
  out <- data.frame(sample = colnames(scores), t(scores), check.names = FALSE, stringsAsFactors = FALSE)
  attr(out, "params_used") <- list(
    alpha = alpha,
    normalize = normalize,
    min_size = as.integer(min_size),
    max_size = max_size,
    estimator = "ssGSEA (Barbie 2009)"
  )
  out
}
