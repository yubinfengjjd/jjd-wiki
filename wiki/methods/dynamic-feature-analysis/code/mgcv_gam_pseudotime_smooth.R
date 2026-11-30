# Standalone native mgcv::gam(expr ~ s(pseudotime, bs = "cs")) dynamic gene smoothing
# along a finite, single-lineage, root-oriented pseudotime trajectory.
# Note: algorithmically homologous to SCP/GAM smoothing, exposed here as an independent
# zero-SCP native R entrypoint outputting prediction curves for downstream C12 plotting.
# Adapted from Cai et al., npj Precision Oncology 2026 (2026-cai-brca-stromal, Fig 5I).

run_mgcv_gam_pseudotime_smooth <- function(expr_mat, pseudotime_vec, genes, n_grid = 100L, k_basis = 6L) {
  if (!requireNamespace("mgcv", quietly = TRUE)) stop("Missing required R package: mgcv")
  pt <- as.numeric(pseudotime_vec)
  keep <- is.finite(pt)
  stopifnot(sum(keep) >= 15L)
  pt <- pt[keep]
  mat <- as.matrix(expr_mat[intersect(genes, rownames(expr_mat)), keep, drop = FALSE])
  pt_grid <- seq(min(pt), max(pt), length.out = as.integer(n_grid))
  pred_rows <- list(); fits <- list()
  for (g in rownames(mat)) {
    y <- as.numeric(mat[g, ])
    df_g <- data.frame(expr = y, pseudotime = pt)
    fit <- mgcv::gam(expr ~ s(pseudotime, bs = "cs", k = as.integer(k_basis)), data = df_g)
    pr <- stats::predict(fit, newdata = data.frame(pseudotime = pt_grid), se.fit = TRUE)
    s_tab <- summary(fit)$s.table
    pred_rows[[g]] <- data.frame(
      gene = g,
      pseudotime = pt_grid,
      fitted_expr = as.numeric(pr$fit),
      se_fit = as.numeric(pr$se.fit),
      ci_low = as.numeric(pr$fit - 1.96 * pr$se.fit),
      ci_high = as.numeric(pr$fit + 1.96 * pr$se.fit),
      gam_edf = unname(s_tab[1, "edf"]),
      gam_p = unname(s_tab[1, "p-value"]),
      stringsAsFactors = FALSE
    )
    fits[[g]] <- fit
  }
  list(curves = do.call(rbind, pred_rows), fits = fits)
}
