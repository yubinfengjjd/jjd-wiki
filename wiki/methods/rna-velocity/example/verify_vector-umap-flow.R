#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "vector_umap_flow.R"))

cnt <- utils::read.csv(file.path(args$example, "pdac_mal_counts_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
mat <- as.matrix(cnt[, -1, drop = FALSE]); rownames(mat) <- cnt$gene

# Explicitly pass small-fixture n_pcs=12L, grid_n=7L, min_grid_cells=1L (prod defaults stay 30L/30L/3L)
res <- run_vector_umap_flow(mat, n_pcs = 12L, grid_n = 7L, min_grid_cells = 1L, summit_quantile = 0.85)
pu <- res$params_used
stopifnot(
  nrow(res$grid_vectors) >= 5L,
  nrow(res$cell_scores) == ncol(mat),
  all(is.finite(res$grid_vectors$dx)),
  all(is.finite(res$grid_vectors$dy)),
  identical(pu$n_pcs_requested, 12L),
  identical(pu$n_pcs_effective, 12L),
  identical(pu$n_pcs_clamped, FALSE),
  identical(pu$grid_n, 7L),
  nzchar(pu$igraph_version),
  nzchar(pu$stringr_version),
  nzchar(pu$estimator)
)

# Shuffled named umap_coords MUST align identically to ordered umap_coords
u_ord <- cbind(U1 = res$cell_scores$emb_1, U2 = res$cell_scores$emb_2)
rownames(u_ord) <- colnames(mat)
res_u1 <- run_vector_umap_flow(mat, umap_coords = u_ord, n_pcs = 12L, grid_n = 7L, min_grid_cells = 1L)
res_u2 <- run_vector_umap_flow(mat, umap_coords = u_ord[rev(seq_len(nrow(u_ord))), , drop = FALSE], n_pcs = 12L, grid_n = 7L, min_grid_cells = 1L)
stopifnot(
  max(abs(res_u1$grid_vectors$dx - res_u2$grid_vectors$dx)) < 1e-12,
  max(abs(res_u1$cell_scores$emb_1 - res_u2$cell_scores$emb_1)) < 1e-12
)

# Negative guards: silent n_pcs truncation refusal, mismatched umap rownames, negative counts, bad summit_quantile
expect_error(run_vector_umap_flow(mat, n_pcs = ncol(mat) + 5L, grid_n = 7L, min_grid_cells = 1L))
u_bad <- u_ord; rownames(u_bad)[1] <- "WRONG_CELL"
expect_error(run_vector_umap_flow(mat, umap_coords = u_bad, n_pcs = 12L, grid_n = 7L, min_grid_cells = 1L))
mat_neg <- mat; mat_neg[1, 1] <- -1
expect_error(run_vector_umap_flow(mat_neg, n_pcs = 12L, grid_n = 7L, min_grid_cells = 1L))
expect_error(run_vector_umap_flow(mat, n_pcs = 12L, grid_n = 7L, min_grid_cells = 1L, summit_quantile = 1.5))

utils::write.csv(res$grid_vectors, file.path(args$out, "vector_grid_flow.csv"), row.names = FALSE)
utils::write.csv(res$cell_scores, file.path(args$out, "vector_cell_scores.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(sprintf(
  '{"scope":"Real GSE197177 PDAC malignant slice (%d genes x %d cells; explicit n_pcs=12L/grid_n=7L/min_grid_cells=1L, prod defaults=30L/30L/3L); verified headless VECTOR PCA-QP flow, shuffled umap_coords alignment parity, n_pcs overflow & negative guards, and complete params_used.","checks":["cells=%d, grid_nodes=%d, summit_nodes=%d","vectors_finite=true, shuffled_umap_parity=true","npcs_overflow_umap_mismatch_neg_rejected=true","params_used_with_versions_complete=true"]}',
  nrow(mat), ncol(mat), nrow(res$cell_scores), nrow(res$grid_vectors), sum(res$grid_vectors$is_summit)
), file.path(args$out, "checks.json"), useBytes = TRUE)
