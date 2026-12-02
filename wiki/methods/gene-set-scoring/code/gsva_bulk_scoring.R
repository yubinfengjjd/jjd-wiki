# Native GSVA bulk transcriptomic gene set variation scoring (Bioconductor GSVA >= 1.50).
# Adapted from Li et al., JTM 2026 (PMC13508459, Step 02).

run_gsva_bulk_scoring <- function(expr_mat, gene_sets, kcdf = "Gaussian", min_size = 5L, max_size = Inf,
                                  tau = 1, max_diff = TRUE, abs_ranking = FALSE) {
  if (!requireNamespace("GSVA", quietly = TRUE)) stop("Missing required R package: GSVA")
  allowed_kcdf <- c("auto", "Gaussian", "Poisson", "none")
  if (!is.character(kcdf) || length(kcdf) != 1L || !(kcdf %in% allowed_kcdf)) {
    stop(sprintf("kcdf must be one of: %s", paste(allowed_kcdf, collapse = ", ")))
  }
  if (length(min_size) != 1L || !is.numeric(min_size) || !is.finite(min_size) || min_size < 1 || min_size != floor(min_size)) {
    stop("min_size must be an integer >= 1")
  }
  if (length(max_size) != 1L || !is.numeric(max_size) || is.na(max_size) || max_size < min_size) {
    stop("max_size must be numeric and >= min_size")
  }
  if (length(tau) != 1L || !is.numeric(tau) || !is.finite(tau) || tau <= 0) stop("tau must be one finite numeric value > 0")
  if (!is.logical(max_diff) || length(max_diff) != 1L || is.na(max_diff)) stop("max_diff must be TRUE or FALSE")
  if (!is.logical(abs_ranking) || length(abs_ranking) != 1L || is.na(abs_ranking)) stop("abs_ranking must be TRUE or FALSE")
  if (!is.list(gene_sets) || length(gene_sets) < 1L) stop("gene_sets must be a non-empty named list")

  expr_mat <- as.matrix(expr_mat)
  storage.mode(expr_mat) <- "double"
  gs_clean <- lapply(gene_sets, function(g) intersect(g, rownames(expr_mat)))
  gs_clean <- gs_clean[sapply(gs_clean, length) >= as.integer(min_size) & sapply(gs_clean, length) <= max_size]
  if (length(gs_clean) < 1L) stop("no gene set remains after min_size/max_size filtering")

  param <- GSVA::gsvaParam(
    expr_mat, gs_clean, minSize = as.integer(min_size), maxSize = max_size,
    kcdf = kcdf, tau = tau, maxDiff = isTRUE(max_diff), absRanking = isTRUE(abs_ranking)
  )
  scores <- GSVA::gsva(param, verbose = FALSE)
  out <- data.frame(sample = colnames(scores), t(scores), check.names = FALSE, stringsAsFactors = FALSE)
  attr(out, "params_used") <- list(
    kcdf = kcdf,
    min_size = as.integer(min_size),
    max_size = max_size,
    tau = tau,
    max_diff = max_diff,
    abs_ranking = abs_ranking,
    estimator = "GSVA kernel-density CDF"
  )
  out
}
