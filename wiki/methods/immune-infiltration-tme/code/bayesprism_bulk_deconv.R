# Native BayesPrism Bayesian bulk transcriptome deconvolution using a single-cell reference.
# Calibrated upgrade (Cai et al., 2026 & Li et al., JTM 2026):
#   1) run_bayesprism_deconv(..., input_scale = c("log2", "raw_counts")):
#      Explicit raw/reconstructed integer counts entry prevents double 2^x-1 exponentiation.
#   2) run_bayesprism_anticircular_groups(...):
#      When pre-specified target genes overlap deconvolution features, excludes them before
#      re-running BayesPrism and persists per-sample primary high/low group table + Wilcoxon/BH-FDR.

run_bayesprism_deconv <- function(bulk_log2_mat, sc_counts_mat, cell_types,
                                  chain_length = 120L, burn_in = 60L, n_cores = 1L,
                                  input_scale = c("log2", "raw_counts"), feature_genes = NULL) {
  if (!requireNamespace("BayesPrism", quietly = TRUE)) stop("Missing required R package: BayesPrism")
  input_scale <- match.arg(input_scale)
  bk_raw <- as.matrix(bulk_log2_mat)
  bk <- if (input_scale == "log2") t(pmax(2^bk_raw - 1, 0)) else t(pmax(round(bk_raw), 0))
  sc <- t(as.matrix(sc_counts_mat))
  common_g <- intersect(colnames(sc), colnames(bk))
  if (!is.null(feature_genes)) common_g <- intersect(common_g, feature_genes)
  common_g <- common_g[colSums(sc[, common_g, drop = FALSE]) > 0 & colSums(bk[, common_g, drop = FALSE]) > 0]
  ct <- as.character(cell_types)
  prism <- suppressMessages(BayesPrism::new.prism(
    reference = sc[, common_g, drop = FALSE], mixture = bk[, common_g, drop = FALSE],
    input.type = "count.matrix", cell.type.labels = ct, cell.state.labels = ct,
    key = NULL, outlier.cut = 0.01, outlier.fraction = 0.1
  ))
  res <- suppressMessages(BayesPrism::run.prism(
    prism = prism, n.cores = as.integer(n_cores), update.gibbs = FALSE,
    gibbs.control = list(chain.length = as.integer(chain_length), burn.in = as.integer(burn_in), thinning = 2L)
  ))
  theta <- BayesPrism::get.fraction(bp = res, which.theta = "first", state.or.type = "type")
  data.frame(sample = rownames(theta), theta, check.names = FALSE, stringsAsFactors = FALSE)
}

run_bayesprism_anticircular_groups <- function(bulk_raw_counts, sc_counts_mat, cell_types,
                                               anchor_type, target_genes, feature_genes = NULL,
                                               chain_length = 120L, burn_in = 60L, n_cores = 1L) {
  all_g <- if (is.null(feature_genes)) intersect(rownames(bulk_raw_counts), rownames(sc_counts_mat)) else feature_genes
  overlap <- intersect(target_genes, all_g)
  feats_no_overlap <- setdiff(all_g, overlap)
  th_df <- run_bayesprism_deconv(
    bulk_raw_counts, sc_counts_mat = sc_counts_mat, cell_types = cell_types,
    input_scale = "raw_counts", feature_genes = feats_no_overlap,
    chain_length = chain_length, burn_in = burn_in, n_cores = n_cores
  )
  anc <- as.numeric(th_df[[anchor_type]])
  med <- stats::median(anc, na.rm = TRUE)
  grp <- ifelse(anc > med, "high", "low")  # strict > median
  lib <- pmax(colSums(as.matrix(bulk_raw_counts)), 1)
  expr_cpm <- log2(t(t(as.matrix(bulk_raw_counts[target_genes, th_df$sample, drop = FALSE])) / lib[th_df$sample] * 1e6) + 1)

  sample_groups <- data.frame(
    sample = th_df$sample,
    anchor_score_no_overlap = anc,
    group_no_overlap = grp,
    median_threshold = med,
    stringsAsFactors = FALSE
  )
  stats_rows <- lapply(target_genes, function(g) {
    v <- as.numeric(expr_cpm[g, ])
    sample_groups[[paste0(g, "_log2cpm1")]] <<- v
    w <- suppressWarnings(stats::wilcox.test(v[grp == "high"], v[grp == "low"]))
    data.frame(gene = g, n_high = sum(grp == "high"), n_low = sum(grp == "low"),
               median_high = stats::median(v[grp == "high"]), median_low = stats::median(v[grp == "low"]),
               wilcox_p = w$p.value, n_excluded_overlap = length(overlap), stringsAsFactors = FALSE)
  })
  stats_df <- do.call(rbind, stats_rows)
  stats_df$p_adj_BH <- stats::p.adjust(stats_df$wilcox_p, method = "BH")
  list(sample_groups = sample_groups, stats = stats_df, excluded_overlap_genes = overlap)
}
