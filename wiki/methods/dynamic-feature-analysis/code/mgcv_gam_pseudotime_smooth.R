# Standalone native mgcv::gam(expr ~ s(pseudotime, bs = bs, k = k_basis), method = method)
# dynamic gene smoothing along a finite, single-lineage, root-oriented pseudotime trajectory.
# Adapted from Cai et al., npj Precision Oncology 2026 (2026-cai-brca-stromal, Fig 5I).
# Three-layer governance compliant: strict named pseudotime_vec alignment (refuses broken/missing keys),
# explicit missing_gene_policy ('error'|'drop'), parameterized bs/method/conf_level, and full params_used receipt.

run_mgcv_gam_pseudotime_smooth <- function(
    expr_mat,
    pseudotime_vec,
    genes,
    n_grid = 100L,
    k_basis = 6L,
    bs = "cs",
    method = "REML",
    conf_level = 0.95,
    missing_gene_policy = c("error", "drop")) {
  if (!requireNamespace("mgcv", quietly = TRUE)) stop("Missing required R package: mgcv")
  missing_gene_policy <- match.arg(missing_gene_policy)
  if (!is.numeric(n_grid) || length(n_grid) != 1L || !is.finite(n_grid) || n_grid < 2 || n_grid != floor(n_grid)) {
    stop("n_grid must be an integer >= 2")
  }
  if (!is.numeric(k_basis) || length(k_basis) != 1L || !is.finite(k_basis) || k_basis < 3 || k_basis != floor(k_basis)) {
    stop("k_basis must be an integer >= 3")
  }
  if (!is.character(bs) || length(bs) != 1L || is.na(bs) || !nzchar(trimws(bs))) {
    stop("bs must be a non-empty smooth basis name (e.g. 'cs', 'tp', 'cr')")
  }
  if (!is.character(method) || length(method) != 1L || is.na(method) || !nzchar(trimws(method))) {
    stop("method must be a non-empty GAM estimation method (e.g. 'REML', 'GCV.Cp')")
  }
  if (!is.numeric(conf_level) || length(conf_level) != 1L || !is.finite(conf_level) || conf_level <= 0 || conf_level >= 1) {
    stop("conf_level must be a finite numeric value in (0, 1)")
  }
  if (!is.character(genes) || length(genes) < 1L || anyNA(genes) || any(!nzchar(trimws(genes)))) {
    stop("genes must be a non-empty character vector of gene identifiers")
  }

  mat_full <- as.matrix(expr_mat)
  if (!is.numeric(mat_full) || nrow(mat_full) < 1L || ncol(mat_full) < 15L) {
    stop("expr_mat must be a numeric matrix with >= 1 gene and >= 15 cells")
  }
  storage.mode(mat_full) <- "double"
  rn <- rownames(mat_full)
  cn <- colnames(mat_full)
  if (is.null(rn) || anyNA(rn) || any(!nzchar(trimws(rn))) || anyDuplicated(rn) > 0L) {
    stop("expr_mat must have unique non-empty gene rownames")
  }
  if (is.null(cn) || anyNA(cn) || any(!nzchar(trimws(cn))) || anyDuplicated(cn) > 0L) {
    stop("expr_mat must have unique non-empty cell colnames")
  }
  if (!is.numeric(pseudotime_vec)) {
    stop("pseudotime_vec must be numeric")
  }

  # Strict named pseudotime_vec alignment when names are present; positional length check otherwise
  pt_names <- names(pseudotime_vec)
  if (!is.null(pt_names)) {
    if (anyNA(pt_names) || any(!nzchar(trimws(pt_names))) || anyDuplicated(pt_names) > 0L) {
      stop("Named pseudotime_vec contains missing, blank, or duplicate cell IDs")
    }
    miss_cells <- setdiff(cn, pt_names)
    if (length(miss_cells) > 0L) {
      stop(sprintf("Named pseudotime_vec is missing %d cell IDs present in expr_mat (first: %s)", length(miss_cells), miss_cells[1L]))
    }
    pt <- as.numeric(pseudotime_vec[cn])
    pt_alignment <- "named_cell_id"
  } else {
    if (length(pseudotime_vec) != ncol(mat_full)) {
      stop(sprintf("Unnamed pseudotime_vec length (%d) must equal ncol(expr_mat) (%d)", length(pseudotime_vec), ncol(mat_full)))
    }
    pt <- as.numeric(pseudotime_vec)
    pt_alignment <- "positional"
  }

  n_cells_total <- length(pt)
  keep <- is.finite(pt)
  n_cells_finite <- sum(keep)
  if (n_cells_finite < 15L) {
    stop(sprintf("Fewer than 15 cells have finite pseudotime (%d / %d)", n_cells_finite, n_cells_total))
  }
  pt <- pt[keep]
  if (length(unique(pt)) < as.integer(k_basis)) {
    stop(sprintf("Unique finite pseudotime values (%d) fewer than k_basis (%d)", length(unique(pt)), as.integer(k_basis)))
  }

  req_genes <- unique(as.character(genes))
  missing_genes <- setdiff(req_genes, rn)
  if (length(missing_genes) > 0L && identical(missing_gene_policy, "error")) {
    stop(sprintf("Requested gene(s) absent from expr_mat: %s", paste(missing_genes, collapse = ", ")))
  }
  fit_genes <- intersect(req_genes, rn)
  if (length(fit_genes) == 0L) {
    stop("No requested genes found in expr_mat")
  }

  mat <- mat_full[fit_genes, keep, drop = FALSE]
  if (any(!is.finite(mat))) {
    stop("Expression matrix contains non-finite values (NA/NaN/Inf) for requested genes")
  }

  z_crit <- stats::qnorm(0.5 + conf_level / 2)
  pt_grid <- seq(min(pt), max(pt), length.out = as.integer(n_grid))
  pred_rows <- list()
  fits <- list()
  for (g in fit_genes) {
    y <- as.numeric(mat[g, ])
    df_g <- data.frame(expr = y, pseudotime = pt)
    fit <- mgcv::gam(
      stats::as.formula(sprintf("expr ~ s(pseudotime, bs = '%s', k = %d)", bs, as.integer(k_basis))),
      data = df_g,
      method = method
    )
    pr <- stats::predict(fit, newdata = data.frame(pseudotime = pt_grid), se.fit = TRUE)
    s_tab <- summary(fit)$s.table
    pred_rows[[g]] <- data.frame(
      gene = g,
      pseudotime = pt_grid,
      fitted_expr = as.numeric(pr$fit),
      se_fit = as.numeric(pr$se.fit),
      ci_low = as.numeric(pr$fit - z_crit * pr$se.fit),
      ci_high = as.numeric(pr$fit + z_crit * pr$se.fit),
      gam_edf = unname(s_tab[1, "edf"]),
      gam_p = unname(s_tab[1, "p-value"]),
      stringsAsFactors = FALSE
    )
    fits[[g]] <- fit
  }

  curves_df <- do.call(rbind, pred_rows)
  rownames(curves_df) <- NULL

  params_used <- list(
    n_cells_total = as.integer(n_cells_total),
    n_cells_finite = as.integer(n_cells_finite),
    n_cells_nonfinite_dropped = as.integer(n_cells_total - n_cells_finite),
    pseudotime_alignment = pt_alignment,
    n_genes_requested = as.integer(length(req_genes)),
    n_genes_fitted = as.integer(length(fit_genes)),
    missing_genes = missing_genes,
    missing_gene_policy = missing_gene_policy,
    n_grid = as.integer(n_grid),
    k_basis = as.integer(k_basis),
    bs = bs,
    method = method,
    conf_level = as.numeric(conf_level),
    mgcv_version = as.character(utils::packageVersion("mgcv")),
    estimator = sprintf("mgcv::gam(s(pseudotime, bs='%s', k=%d), method='%s')", bs, as.integer(k_basis), method)
  )

  list(curves = curves_df, fits = fits, params_used = params_used)
}
