# Native BayesPrism Bayesian bulk transcriptome deconvolution using a single-cell reference.
# Adapted from Li et al., JTM 2026 (PMC13508459, Fig 2F).

run_bayesprism_deconv <- function(bulk_log2_mat, sc_counts_mat, cell_types, chain_length = 120L, burn_in = 60L, n_cores = 1L) {
  if (!requireNamespace("BayesPrism", quietly = TRUE)) stop("Missing required R package: BayesPrism")
  bk <- t(pmax(2^as.matrix(bulk_log2_mat) - 1, 0))
  sc <- t(as.matrix(sc_counts_mat))
  common_g <- intersect(colnames(sc), colnames(bk))
  common_g <- common_g[colSums(sc[, common_g, drop = FALSE]) > 0 & colSums(bk[, common_g, drop = FALSE]) > 0]
  sc_use <- sc[, common_g, drop = FALSE]
  bk_use <- bk[, common_g, drop = FALSE]
  ct <- as.character(cell_types)
  prism <- suppressMessages(BayesPrism::new.prism(
    reference = sc_use, mixture = bk_use, input.type = "count.matrix",
    cell.type.labels = ct, cell.state.labels = ct, key = NULL,
    outlier.cut = 0.01, outlier.fraction = 0.1
  ))
  res <- suppressMessages(BayesPrism::run.prism(
    prism = prism, n.cores = as.integer(n_cores), update.gibbs = FALSE,
    gibbs.control = list(chain.length = as.integer(chain_length), burn.in = as.integer(burn_in), thinning = 2L)
  ))
  theta <- BayesPrism::get.fraction(bp = res, which.theta = "first", state.or.type = "type")
  data.frame(sample = rownames(theta), theta, check.names = FALSE, stringsAsFactors = FALSE)
}
