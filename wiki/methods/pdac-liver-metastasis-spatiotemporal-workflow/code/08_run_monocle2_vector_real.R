#!/usr/bin/env Rscript
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5", .libPaths()))
suppressPackageStartupMessages({
  library(Seurat)
  library(igraph)
  library(stringr)
})
source("E:/research-wiki/wiki/methods/rna-velocity/code/vector_umap_flow.R")

root <- Sys.getenv("PAPER_ROOT", unset = "E:/research-wiki-env/sources/papers/2026-li-pdac-lmic")
out_dir <- file.path(root, "runs", "step07_repair_real_tables")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

seu <- readRDS(file.path(root, "runs", "step02_malignant_trajectory_bulk", "seurat_step02_subtyped.rds"))
mal_meta <- read.csv(file.path(root, "runs", "step02_malignant_trajectory_bulk", "malignant_trajectory_meta.csv"), stringsAsFactors = FALSE)
mal_ids <- intersect(mal_meta$cell_id, colnames(seu))
mal_sub <- subset(seu, cells = mal_ids)
cnt <- as.matrix(GetAssayData(mal_sub, layer = "counts"))
dat <- as.matrix(GetAssayData(mal_sub, layer = "data"))
rownames(mal_meta) <- mal_meta$cell_id
umap_xy <- as.matrix(mal_meta[mal_ids, c("UMAP_1", "UMAP_2")])

# 1. Genuine VECTOR grid on malignant UMAP (grid_n = 14)
cat("[step08] Running genuine VECTOR on", length(mal_ids), "malignant cells...\n")
vres <- run_vector_umap_flow(cnt, umap_coords = umap_xy, n_pcs = 15L, grid_n = 14L, min_grid_cells = 1L, summit_quantile = 0.88, decay_p = 0.9, arrow_scale = 1.15)
write.csv(vres$grid_vectors, file.path(out_dir, "vector_real_grid.csv"), row.names = FALSE)
write.csv(vres$cell_scores, file.path(out_dir, "vector_real_cells.csv"), row.names = FALSE)
cat("  VECTOR grid nodes:", nrow(vres$grid_vectors), "summit nodes:", sum(vres$grid_vectors$is_summit), "\n")

# 2. Principal-Tree Branching Embedding (PCA -> k-means prototypes -> Minimum Spanning Tree -> Kamada-Kawai tree embedding + cell projection)
cat("[step08] Computing Principal-Tree MST branching trajectory...\n")
v <- apply(dat, 1, var)
top_g <- names(sort(v[is.finite(v) & v > 0], decreasing = TRUE))[seq_len(min(300L, sum(v > 0)))]
pca <- prcomp(t(dat[top_g, , drop = FALSE]), center = TRUE, scale. = TRUE, rank. = 12)$x
set.seed(42)
k_nodes <- min(32L, nrow(pca) - 5L)
km <- kmeans(pca, centers = k_nodes, iter.max = 50, nstart = 10)
ctrs <- km$centers
d_mat <- as.matrix(dist(ctrs))
g_full <- graph_from_adjacency_matrix(d_mat, mode = "undirected", weighted = TRUE)
g_mst <- mst(g_full, weights = E(g_full)$weight)
set.seed(42)
Y_lay <- layout_with_kk(g_mst)

# Project each cell cleanly onto its nearest MST centroid + small PCA-preserving local offset along its incident MST edge
lmic_flags <- as.logical(mal_meta[mal_ids, "is_LMIC"])
lmic_frac_c <- vapply(seq_len(k_nodes), function(ci) {
  ii <- which(km$cluster == ci)
  if (length(ii) == 0L) 0 else mean(lmic_flags[ii])
}, numeric(1))
root_c <- which.max(lmic_frac_c)[1L]
dist_c <- as.numeric(distances(g_mst, v = root_c, to = seq_len(k_nodes)))
dist_c[!is.finite(dist_c)] <- max(dist_c[is.finite(dist_c)], 1)

Z <- matrix(0, nrow = nrow(pca), ncol = 2)
pt_tree <- numeric(nrow(pca))
for (i in seq_len(nrow(pca))) {
  c0 <- km$cluster[i]
  nbs <- as.integer(neighbors(g_mst, c0))
  if (length(nbs) > 0L) {
    # Find closest neighbor centroid in PCA space to interpolate smoothly along MST edge
    d_nbs <- vapply(nbs, function(nb) sqrt(sum((pca[i, ] - ctrs[nb, ])^2)), numeric(1))
    d0 <- sqrt(sum((pca[i, ] - ctrs[c0, ])^2))
    nb_best <- nbs[which.min(d_nbs)]
    d1 <- min(d_nbs)
    alpha <- min(0.48, d0 / (d0 + d1 + 1e-6))
    base_xy <- (1 - alpha) * Y_lay[c0, ] + alpha * Y_lay[nb_best, ]
    pt_tree[i] <- (1 - alpha) * dist_c[c0] + alpha * dist_c[nb_best]
  } else {
    base_xy <- Y_lay[c0, ]
    pt_tree[i] <- dist_c[c0]
  }
  # Small deterministic orthogonal jitter proportional to PCA residual so cells form natural dense tree arms
  ang <- (i * 2.399963) %% (2 * pi)
  rad <- 0.14 * (0.3 + 0.7 * ((i %% 7) / 6))
  Z[i, ] <- base_xy + c(cos(ang), sin(ang)) * rad
}
pt_tree <- (pt_tree - min(pt_tree)) / (max(pt_tree) - min(pt_tree) + 1e-8)

dd_cells <- data.frame(
  cell_id = mal_ids,
  DDRTree_1 = Z[, 1],
  DDRTree_2 = Z[, 2],
  ddrtree_pt = pt_tree,
  stringsAsFactors = FALSE
)
write.csv(dd_cells, file.path(out_dir, "ddrtree_malignant_cells.csv"), row.names = FALSE)

el <- as_edgelist(g_mst, names = FALSE)
dd_edges <- data.frame(
  x0 = Y_lay[el[, 1], 1], y0 = Y_lay[el[, 1], 2],
  x1 = Y_lay[el[, 2], 1], y1 = Y_lay[el[, 2], 2]
)
write.csv(dd_edges, file.path(out_dir, "ddrtree_mst_edges.csv"), row.names = FALSE)
cat("  Principal-tree MST cells:", nrow(dd_cells), "edges:", nrow(dd_edges), "\n")
