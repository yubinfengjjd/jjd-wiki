# Native GSVA bulk transcriptomic gene set variation scoring (Bioconductor GSVA >= 1.50).
# Adapted from Li et al., JTM 2026 (PMC13508459, Step 02).
# Three-layer governance compliant: strict matrix/gene_sets validation, explicit dropped_gene_sets audit,
# and complete params_used receipt with GSVA packageVersion & input/retained counts.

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
  gs_names <- names(gene_sets)
  if (is.null(gs_names) || anyNA(gs_names) || any(!nzchar(trimws(gs_names))) || anyDuplicated(gs_names) > 0L) {
    stop("gene_sets must have unique non-empty pathway names")
  }

  expr_mat <- as.matrix(expr_mat)
  if (!is.numeric(expr_mat)) stop("expr_mat must be numeric")
  storage.mode(expr_mat) <- "double"
  if (nrow(expr_mat) < 2L || ncol(expr_mat) < 2L) stop("expr_mat must have at least 2 genes and 2 samples")
  if (any(!is.finite(expr_mat))) stop("expr_mat contains NA, NaN, or Inf values")
  if (is.null(rownames(expr_mat)) || anyNA(rownames(expr_mat)) || any(!nzchar(trimws(rownames(expr_mat)))) || anyDuplicated(rownames(expr_mat)) > 0L) {
    stop("expr_mat must have unique non-empty gene row names")
  }
  if (is.null(colnames(expr_mat)) || anyNA(colnames(expr_mat)) || any(!nzchar(trimws(colnames(expr_mat)))) || anyDuplicated(colnames(expr_mat)) > 0L) {
    stop("expr_mat must have unique non-empty sample column names")
  }

  gs_ov <- lapply(gene_sets, function(g) intersect(unique(as.character(g)), rownames(expr_mat)))
  ov_len <- vapply(gs_ov, length, integer(1))
  keep_gs <- (ov_len >= as.integer(min_size)) & (ov_len <= max_size)
  dropped_pre_gsva <- names(gs_ov)[!keep_gs]
  gs_clean <- gs_ov[keep_gs]
  if (length(gs_clean) < 1L) stop("no gene set remains after min_size/max_size filtering")

  param <- GSVA::gsvaParam(
    expr_mat, gs_clean, minSize = as.integer(min_size), maxSize = max_size,
    kcdf = kcdf, tau = tau, maxDiff = isTRUE(max_diff), absRanking = isTRUE(abs_ranking)
  )
  scores <- GSVA::gsva(param, verbose = FALSE)
  retained_names <- rownames(scores)
  dropped_by_gsva <- setdiff(names(gs_clean), retained_names)
  dropped_all <- setdiff(names(gene_sets), retained_names)

  out <- data.frame(sample = colnames(scores), t(scores), check.names = FALSE, stringsAsFactors = FALSE)
  attr(out, "params_used") <- list(
    kcdf = kcdf,
    min_size = as.integer(min_size),
    max_size = if (is.infinite(max_size)) "Inf" else as.numeric(max_size),
    tau = as.numeric(tau),
    max_diff = isTRUE(max_diff),
    abs_ranking = isTRUE(abs_ranking),
    n_genes = nrow(expr_mat),
    n_samples = ncol(expr_mat),
    n_sets_input = length(gene_sets),
    n_sets_pre_gsva = length(gs_clean),
    n_sets_retained = length(retained_names),
    dropped_pre_gsva = dropped_pre_gsva,
    dropped_by_gsva = dropped_by_gsva,
    dropped_gene_sets = dropped_all,
    gsva_version = as.character(utils::packageVersion("GSVA")),
    estimator = sprintf("GSVA::gsva kernel-density CDF (kcdf=%s, tau=%g)", kcdf, tau)
  )
  out
}
