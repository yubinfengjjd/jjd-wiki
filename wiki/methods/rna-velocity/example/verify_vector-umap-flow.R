#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "vector_umap_flow.R"))
cnt <- utils::read.csv(file.path(args$example, "pdac_mal_counts_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
mat <- as.matrix(cnt[, -1, drop = FALSE]); rownames(mat) <- cnt$gene
res <- run_vector_umap_flow(mat, n_pcs = 12L, grid_n = 7L, min_grid_cells = 1L, summit_quantile = 0.85)
stopifnot(nrow(res$grid_vectors) >= 5L, nrow(res$cell_scores) == ncol(mat), all(is.finite(res$grid_vectors$dx)), all(is.finite(res$grid_vectors$dy)))
utils::write.csv(res$grid_vectors, file.path(args$out, "vector_grid_flow.csv"), row.names = FALSE)
utils::write.csv(res$cell_scores, file.path(args$out, "vector_cell_scores.csv"), row.names = FALSE)
writeLines(sprintf('{"scope":"Real GSE197177 PDAC malignant slice (%d genes x %d cells); verified headless VECTOR PCA-QP + igraph grid directional velocity vector field.","checks":["cells=%d","grid_nodes=%d","summit_nodes=%d","vectors_finite=true"]}', nrow(mat), ncol(mat), nrow(res$cell_scores), nrow(res$grid_vectors), sum(res$grid_vectors$is_summit)), file.path(args$out, "checks.json"), useBytes = TRUE)
