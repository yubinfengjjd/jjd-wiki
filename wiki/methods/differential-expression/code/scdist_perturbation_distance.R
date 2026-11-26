# scdist_perturbation_distance.R — Cross-condition cell-type transcriptional distance (scDist)
# Source paper: pmc13788201 (npj Precision Oncology 2026;10:452, Fig. 1G-H, Fig. 3E)

run_scdist_perturbation_distance <- function(expr_mat, meta_df,
                                             cell_col = "cell_id",
                                             cluster_col = "celltype",
                                             fixed_col = "condition",
                                             random_col = "donor_id",
                                             d = 10L,
                                             top_n_genes = 20L,
                                             seed = 42L) {
  stopifnot(is.matrix(expr_mat) || inherits(expr_mat, "Matrix"))
  stopifnot(is.data.frame(meta_df),
            all(c(cell_col, cluster_col, fixed_col) %in% colnames(meta_df)))

  common <- intersect(colnames(expr_mat), as.character(meta_df[[cell_col]]))
  stopifnot(length(common) >= 20L)
  expr_mat <- as.matrix(expr_mat[, common, drop = FALSE])
  meta_df <- meta_df[match(common, as.character(meta_df[[cell_col]])), , drop = FALSE]
  rownames(meta_df) <- common

  # filter zero-variance genes
  gv <- apply(expr_mat, 1, stats::var)
  expr_mat <- expr_mat[is.finite(gv) & gv > 0, , drop = FALSE]
  stopifnot(nrow(expr_mat) >= as.integer(d) + 2L)

  # detect single-donor collinearity per condition
  collinear <- FALSE
  if (!is.null(random_col) && random_col %in% colnames(meta_df)) {
    donors_per_cond <- tapply(meta_df[[random_col]], meta_df[[fixed_col]],
                              function(x) length(unique(x)))
    collinear <- any(donors_per_cond < 2L)
  }

  run_one <- function(re_vec) {
    set.seed(seed)
    scDist::scDist(
      normalized_counts = expr_mat,
      meta.data = meta_df,
      fixed.effects = fixed_col,
      random.effects = re_vec,
      clusters = cluster_col,
      d = as.integer(d)
    )
  }

  re_arg <- if (!is.null(random_col) && random_col %in% colnames(meta_df)) random_col else character(0)
  out_primary <- tryCatch(run_one(re_arg), error = function(e) NULL)
  used_mode <- if (!is.null(out_primary) && length(re_arg) > 0L) paste0("random=", random_col) else "random=none_fallback"
  if (is.null(out_primary)) {
    out_primary <- run_one(character(0))
  }

  res_df <- as.data.frame(out_primary$results)
  res_df$celltype <- rownames(res_df)
  res_df$padj_BH <- stats::p.adjust(res_df$p.val, method = "BH")
  res_df$model_mode <- used_mode
  res_df$donor_collinear_warning <- collinear
  rownames(res_df) <- NULL

  # extract top driving genes per cell type from beta.hat if available
  gene_rows <- list()
  if (!is.null(out_primary$vals)) {
    for (ct in names(out_primary$vals)) {
      bh <- out_primary$vals[[ct]]$beta.hat
      if (!is.null(bh) && length(bh) > 0L) {
        gnames <- rownames(expr_mat)
        if (!is.null(names(bh))) gnames <- names(bh)
        ord <- order(abs(bh), decreasing = TRUE)[seq_len(min(as.integer(top_n_genes), length(bh)))]
        gene_rows[[ct]] <- data.frame(
          celltype = ct,
          gene = gnames[ord],
          beta_hat = as.numeric(bh[ord]),
          abs_beta_hat = abs(as.numeric(bh[ord])),
          stringsAsFactors = FALSE
        )
      }
    }
  }
  top_genes_df <- if (length(gene_rows) > 0L) do.call(rbind, gene_rows) else
    data.frame(celltype = character(0), gene = character(0),
               beta_hat = numeric(0), abs_beta_hat = numeric(0))

  list(summary = res_df, top_genes = top_genes_df,
       donor_collinear_warning = collinear, model_mode = used_mode)
}
