# One-vs-rest limma empirical Bayes differential contrast on pathway/metabolism score matrices.
# Decoupled from gene-set-scoring per QA curation boundary; aligns with pathway-diff-table contract.
# Adapted from Cai et al., npj Precision Oncology 2026 (Endo_Analysis_FullPipeline_Complete.R:274-280).

run_limma_one_vs_rest_pathway <- function(score_mat, cluster_vec) {
  if (!requireNamespace("limma", quietly = TRUE)) stop("Missing required R package: limma")
  mat <- as.matrix(score_mat)
  storage.mode(mat) <- "double"
  cl <- as.character(cluster_vec)
  stopifnot(ncol(mat) == length(cl))
  groups <- sort(unique(cl))
  rows <- lapply(groups, function(g) {
    grp <- factor(ifelse(cl == g, "target", "rest"), levels = c("rest", "target"))
    design <- stats::model.matrix(~ grp)
    fit <- limma::eBayes(limma::lmFit(mat, design))
    tt <- limma::topTable(fit, coef = 2L, number = Inf, sort.by = "P")
    tt$pathway <- rownames(tt)
    tt$cluster <- g
    tt[, c("cluster", "pathway", "logFC", "AveExpr", "t", "P.Value", "adj.P.Val", "B")]
  })
  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  out
}
