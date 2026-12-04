# One-vs-rest limma empirical Bayes differential contrast on pathway/metabolism score matrices.
# Decoupled from gene-set-scoring per QA curation boundary; aligns with pathway-diff-table contract.
# Adapted from Cai et al., npj Precision Oncology 2026 (Endo_Analysis_FullPipeline_Complete.R:274-280).
# Three-layer governance compliant: strict >=2-group & >=2-samples/group & finite/key-alignment guards,
# exposed trend/robust/p_adjust_method (never mislabels non-BH as fdr_bh_*), global_adj_P_Val, and params_used.

run_limma_one_vs_rest_pathway <- function(score_mat, cluster_vec,
                                          trend = FALSE, robust = FALSE,
                                          p_adjust_method = "BH") {
  if (!requireNamespace("limma", quietly = TRUE)) stop("Missing required R package: limma")
  if (!is.logical(trend) || length(trend) != 1L || is.na(trend)) stop("trend must be TRUE or FALSE")
  if (!is.logical(robust) || length(robust) != 1L || is.na(robust)) stop("robust must be TRUE or FALSE")
  if (!is.character(p_adjust_method) || length(p_adjust_method) != 1L || !(p_adjust_method %in% stats::p.adjust.methods)) {
    stop("Unsupported p_adjust_method: ", paste(p_adjust_method, collapse = ", "))
  }

  mat <- as.matrix(score_mat)
  if (!is.numeric(mat)) stop("score_mat must be a numeric matrix")
  storage.mode(mat) <- "double"
  if (nrow(mat) < 1L || ncol(mat) < 4L) stop("score_mat must have at least 1 pathway and 4 samples/cells")
  if (any(!is.finite(mat))) stop("score_mat contains NA, NaN, or Inf values")

  pw_ids <- rownames(mat)
  cell_ids <- colnames(mat)
  if (is.null(pw_ids) || anyNA(pw_ids) || any(!nzchar(trimws(pw_ids))) || anyDuplicated(pw_ids) > 0L) {
    stop("score_mat must have unique non-empty pathway row names")
  }
  if (is.null(cell_ids) || anyNA(cell_ids) || any(!nzchar(trimws(cell_ids))) || anyDuplicated(cell_ids) > 0L) {
    stop("score_mat must have unique non-empty column names")
  }

  # Strict alignment when cluster_vec is named (never silent positional fallback)
  cl_names <- names(cluster_vec)
  if (!is.null(cl_names)) {
    if (anyNA(cl_names) || any(!nzchar(trimws(cl_names))) || anyDuplicated(cl_names) > 0L) {
      stop("Named cluster_vec contains missing or duplicate cell/sample IDs")
    }
    miss_c <- setdiff(cell_ids, cl_names)
    if (length(miss_c) > 0L) {
      stop(sprintf("Named cluster_vec is missing %d IDs present in score_mat (first: %s)", length(miss_c), miss_c[1]))
    }
    cl <- as.character(cluster_vec[match(cell_ids, cl_names)])
    key_source <- "named_cluster_vec"
  } else {
    if (length(cluster_vec) != ncol(mat)) {
      stop(sprintf("length(cluster_vec) (%d) must equal ncol(score_mat) (%d)", length(cluster_vec), ncol(mat)))
    }
    cl <- as.character(cluster_vec)
    key_source <- "positional"
  }
  if (anyNA(cl) || any(!nzchar(trimws(cl)))) {
    stop("cluster_vec contains NA or empty group labels")
  }

  grp_tab <- table(cl)
  if (length(grp_tab) < 2L) stop(sprintf("At least 2 distinct groups are required (found %d)", length(grp_tab)))
  small_g <- names(grp_tab)[grp_tab < 2L]
  if (length(small_g) > 0L) {
    stop(sprintf("Every group requires >= 2 samples/cells for one-vs-rest limma; too small: %s", paste(small_g, collapse = ", ")))
  }

  groups <- sort(names(grp_tab))
  rows <- lapply(groups, function(g) {
    grp <- factor(ifelse(cl == g, "target", "rest"), levels = c("rest", "target"))
    design <- stats::model.matrix(~ grp)
    fit <- limma::eBayes(limma::lmFit(mat, design), trend = isTRUE(trend), robust = isTRUE(robust))
    tt <- limma::topTable(fit, coef = 2L, number = Inf, adjust.method = p_adjust_method, sort.by = "P")
    tt$pathway <- rownames(tt)
    tt$cluster <- g
    tt[, c("cluster", "pathway", "logFC", "AveExpr", "t", "P.Value", "adj.P.Val", "B")]
  })
  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  out$p_adjust_method <- p_adjust_method
  out$global_adj_P_Val <- stats::p.adjust(out$P.Value, method = p_adjust_method)
  is_bh <- p_adjust_method %in% c("BH", "fdr")
  if (is_bh) {
    out$global_fdr_bh <- out$global_adj_P_Val
  }

  attr(out, "params_used") <- list(
    trend = isTRUE(trend),
    robust = isTRUE(robust),
    p_adjust_method = p_adjust_method,
    bh_fdr_columns_emitted = is_bh,
    cluster_alignment = key_source,
    n_pathways = nrow(mat),
    n_samples = ncol(mat),
    n_groups = length(groups),
    group_sizes = as.list(as.integer(grp_tab[groups])),
    group_names = groups,
    limma_version = as.character(utils::packageVersion("limma")),
    stats_version = as.character(utils::packageVersion("stats")),
    estimator = sprintf("limma::lmFit + eBayes(trend=%s, robust=%s) one-vs-rest (%s)", trend, robust, p_adjust_method)
  )
  out
}
