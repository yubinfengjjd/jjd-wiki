# Native beyondcell single-cell pharmacogenomic drug sensitivity scoring (PSc / SSc / custom GMT).
# Adapted from Li et al., JTM 2026 (PMC13508459, Fig 7D-E).
# Three-layer governance compliant: forbids silent NA->0 imputation by default (impute_na=FALSE preserves NA),
# validates rownames/colnames & non-negative finite counts, supports PSc/SSc/custom_gmt, and attaches params_used.

run_beyondcell_drug <- function(
    counts_mat,
    expr_thres = 0.05,
    min_coverage = 0.10,
    max_sigs = 250L,
    impute_na = FALSE,
    collection = c("PSc", "SSc"),
    custom_gmt = NULL) {
  if (!requireNamespace("beyondcell", quietly = TRUE)) stop("Missing required R package: beyondcell")
  collection <- match.arg(collection)
  if (!is.numeric(expr_thres) || length(expr_thres) != 1L || !is.finite(expr_thres) || expr_thres < 0 || expr_thres > 1) {
    stop("expr_thres must be a finite numeric value in [0, 1]")
  }
  if (!is.numeric(min_coverage) || length(min_coverage) != 1L || !is.finite(min_coverage) || min_coverage < 0 || min_coverage > 1) {
    stop("min_coverage must be a finite numeric value in [0, 1]")
  }
  if (!is.numeric(max_sigs) || length(max_sigs) != 1L || !is.finite(max_sigs) || max_sigs < 1 || max_sigs != floor(max_sigs)) {
    stop("max_sigs must be a positive integer")
  }
  if (!is.logical(impute_na) || length(impute_na) != 1L || is.na(impute_na)) {
    stop("impute_na must be TRUE or FALSE")
  }

  suppressPackageStartupMessages(library(beyondcell))
  mat <- as.matrix(counts_mat)
  if (!is.numeric(mat) || nrow(mat) < 2L || ncol(mat) < 2L) {
    stop("counts_mat must be a numeric matrix with >= 2 genes and >= 2 cells")
  }
  storage.mode(mat) <- "double"
  if (any(!is.finite(mat))) stop("counts_mat contains non-finite values (NA/NaN/Inf)")
  if (any(mat < 0)) stop("counts_mat contains negative count values")

  rn <- rownames(mat)
  cn <- colnames(mat)
  if (is.null(rn) || anyNA(rn) || any(!nzchar(trimws(rn))) || anyDuplicated(rn) > 0L) {
    stop("counts_mat must have unique non-empty gene rownames")
  }
  if (is.null(cn) || anyNA(cn) || any(!nzchar(trimws(cn))) || anyDuplicated(cn) > 0L) {
    stop("counts_mat must have unique non-empty cell colnames")
  }

  lib <- pmax(colSums(mat), 1)
  lognorm <- log1p(t(t(mat) / lib * 10000))

  if (!is.null(custom_gmt)) {
    if (!is.character(custom_gmt) || length(custom_gmt) != 1L || !file.exists(custom_gmt)) {
      stop("custom_gmt must be an existing GMT file path")
    }
    gs <- beyondcell::GenerateGenesets(custom_gmt)
    collection_used <- "custom_gmt"
  } else {
    coll_obj <- get(collection, envir = asNamespace("beyondcell"))
    gs <- beyondcell::GetCollection(coll_obj, n.genes = as.integer(max_sigs), mode = c("up", "down"))
    collection_used <- collection
  }

  bc <- suppressWarnings(beyondcell::bcScore(lognorm, gs, expr.thres = expr_thres))
  bmat <- bc@normalized
  n_sigs_input <- nrow(bmat)
  cov_rate <- rowMeans(!is.na(bmat))
  bfilt <- bmat[cov_rate >= min_coverage, , drop = FALSE]
  if (nrow(bfilt) == 0L) {
    stop(sprintf("No drug signatures passed min_coverage=%.3f (input signatures=%d)", min_coverage, n_sigs_input))
  }

  n_na_entries <- as.integer(sum(is.na(bfilt)))
  n_na_imputed <- 0L
  if (isTRUE(impute_na) && n_na_entries > 0L) {
    bfilt[is.na(bfilt)] <- 0
    n_na_imputed <- n_na_entries
  }

  out <- data.frame(signature = rownames(bfilt), bfilt, check.names = FALSE, stringsAsFactors = FALSE)
  rownames(out) <- NULL
  attr(out, "params_used") <- list(
    collection = collection_used,
    custom_gmt_used = !is.null(custom_gmt),
    expr_thres = as.numeric(expr_thres),
    min_coverage = as.numeric(min_coverage),
    max_sigs = as.integer(max_sigs),
    impute_na = isTRUE(impute_na),
    n_genes_input = nrow(mat),
    n_cells = ncol(mat),
    n_sigs_input = as.integer(n_sigs_input),
    n_sigs_retained = nrow(bfilt),
    n_na_entries = n_na_entries,
    n_na_imputed = n_na_imputed,
    beyondcell_version = as.character(utils::packageVersion("beyondcell")),
    estimator = sprintf("beyondcell::bcScore (%s; impute_na=%s)", collection_used, tolower(as.character(impute_na)))
  )
  out
}
