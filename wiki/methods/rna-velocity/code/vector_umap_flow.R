# Headless VECTOR directional cellular velocity vector field on 2D embedding (UMAP/PCA).
# Adapted from Feng Zhang's VECTOR (v0.0.4, jumphone/Vector) and Li et al., JTM 2026 (PMC13508459, Fig 4B).
# Estimates spliced-free developmental velocity vectors via PCA quantile polarization (QP),
# grid adjacency graph (igraph), automated root summit detection, and distance-weighted flow arrows.

.vector_norm01 <- function(x) {
  rng <- max(x) - min(x)
  if (!is.finite(rng) || rng <= 0) return(rep(0, length(x)))
  (x - min(x)) / rng
}

run_vector_umap_flow <- function(expr_mat, umap_coords = NULL, n_pcs = 15L, grid_n = 12L, min_grid_cells = 1L, summit_quantile = 0.85, decay_p = 0.9, arrow_scale = 1.2) {
  if (!requireNamespace("igraph", quietly = TRUE)) stop("Missing required R package: igraph")
  if (!requireNamespace("stringr", quietly = TRUE)) stop("Missing required R package: stringr")
  expr_mat <- as.matrix(expr_mat)
  lib <- pmax(colSums(expr_mat), 1)
  lognorm <- log1p(t(t(expr_mat) / lib * 10000))
  v <- apply(lognorm, 1, stats::var)
  keep <- which(is.finite(v) & v > 0)
  if (length(keep) < 5L) stop("Insufficient variable genes for VECTOR PCA")
  k <- min(as.integer(n_pcs), length(keep) - 1L, ncol(lognorm) - 1L)
  pca <- stats::prcomp(t(lognorm[keep, , drop = FALSE]), center = TRUE, scale. = TRUE, rank. = k)$x
  if (is.null(umap_coords)) {
    vec <- pca[, 1:2, drop = FALSE]
  } else {
    vec <- as.matrix(umap_coords[, 1:2, drop = FALSE])
  }
  rownames(vec) <- colnames(expr_mat)

  # 1. VECTOR quantile polarization (QP) score in PCA space (vector.calValue)
  pca_rc <- apply(apply(pca, 2, rank), 2, .vector_norm01)
  qp_value <- rowMeans(abs(pca_rc - 0.5))

  # 2. Build 2D embedding grid (vector.buildGrid)
  x <- vec[, 1]; y <- vec[, 2]
  delta <- 1e-6
  step_x <- (max(x) - min(x) + delta) / as.integer(grid_n)
  step_y <- (max(y) - min(y) + delta) / as.integer(grid_n)
  idx_list <- list(); ctr_list <- list()
  for (ix in seq_len(as.integer(grid_n)) - 1L) {
    x0 <- min(x) + ix * step_x
    for (iy in seq_len(as.integer(grid_n)) - 1L) {
      y0 <- min(y) + iy * step_y
      in_idx <- which(x >= x0 & x <= x0 + step_x & y >= y0 & y <= y0 + step_y)
      if (length(in_idx) >= as.integer(min_grid_cells)) {
        idx_list[[length(idx_list) + 1L]] <- in_idx
        ctr_list[[length(ctr_list) + 1L]] <- c(x0 + step_x / 2, y0 + step_y / 2)
      }
    }
  }
  cnum <- length(ctr_list)
  if (cnum < 3L) stop("Grid too coarse: fewer than 3 occupied grid nodes")
  ctr_mat <- do.call(rbind, ctr_list)

  # 3. Build 8-neighbor grid adjacency network & largest connected component (vector.buildNet)
  edge_tags <- character(0)
  for (i in seq_len(cnum)) {
    nb <- which(abs(ctr_mat[, 1] - ctr_mat[i, 1]) <= step_x * 1.05 &
                abs(ctr_mat[, 2] - ctr_mat[i, 2]) <= step_y * 1.05)
    for (j in nb) {
      if (i < j) edge_tags <- c(edge_tags, paste0("P", i, "|P", j))
    }
  }
  edge_tags <- unique(edge_tags)
  all_names <- paste0("P", seq_len(cnum))
  if (length(edge_tags) > 0L) {
    sp <- strsplit(edge_tags, "\\|")
    el <- as.vector(rbind(vapply(sp, `[`, "", 1L), vapply(sp, `[`, "", 2L)))
    g <- igraph::make_graph(el, directed = FALSE)
    missing_v <- setdiff(all_names, igraph::as_ids(igraph::V(g)))
    if (length(missing_v) > 0L) g <- igraph::add_vertices(g, length(missing_v), name = missing_v)
  } else {
    g <- igraph::make_empty_graph(n = cnum, directed = FALSE)
    igraph::V(g)$name <- all_names
  }
  dist_mat <- igraph::distances(g, v = igraph::V(g), to = igraph::V(g), mode = "all")
  d_ord <- order(as.numeric(stringr::str_replace(colnames(dist_mat), "P", "")))
  dist_mat <- dist_mat[d_ord, d_ord, drop = FALSE]
  cpt <- igraph::components(g)
  max_c <- which.max(cpt$csize)[1L]
  used_names <- names(which(cpt$membership == max_c))
  used <- sort(as.numeric(stringr::str_replace(used_names, "P", "")))
  used_names <- paste0("P", used)

  # 4. Grid QP aggregation & automatic root summit selection (vector.gridValue + vector.autoCenter)
  ctr_val <- vapply(idx_list, function(ii) mean(qp_value[ii]), numeric(1))
  used_val <- ctr_val[used]
  q_thr <- stats::quantile(used_val, probs = summit_quantile, names = FALSE)
  high_idx <- used[used_val >= q_thr]
  high_names <- paste0("P", high_idx)
  sub_g <- igraph::induced_subgraph(g, high_names)
  sub_cpt <- igraph::components(sub_g)
  best_score <- -Inf; summit <- high_idx[1L]
  for (ci in seq_len(sub_cpt$no)) {
    nm <- names(which(sub_cpt$membership == ci))
    ii <- as.numeric(stringr::str_replace(nm, "P", ""))
    d_vec <- if (length(ii) == 1L) dist_mat[used, ii] else rowMeans(dist_mat[used, ii, drop = FALSE])
    d_cor <- suppressWarnings(stats::cor(d_vec, used_val, method = "spearman"))
    if (!is.finite(d_cor)) d_cor <- 0
    cand <- 10^min(length(ii), 6) - d_cor
    if (cand > best_score) { best_score <- cand; summit <- ii }
  }

  # Pseudotime distance from root summit
  ps_grid <- vapply(used, function(u) min(dist_mat[u, summit]), numeric(1))
  score_grid <- max(ps_grid) - ps_grid

  # 5. Compute VECTOR directional flow arrows across grid nodes (vector.drawArrow)
  used_ctr <- ctr_mat[used, , drop = FALSE]
  used_dist <- dist_mat[used, used, drop = FALSE]
  one <- min(stats::dist(used_ctr)) * arrow_scale
  div <- 1 / decay_p
  ax <- numeric(length(used)); ay <- numeric(length(used))
  for (i in seq_along(used)) {
    vlist <- cbind(used_ctr[, 1] - used_ctr[i, 1], used_ctr[, 2] - used_ctr[i, 2])
    lens <- sqrt(rowSums(vlist^2))
    vnorm <- vlist
    nz <- lens > 0
    vnorm[nz, ] <- vlist[nz, , drop = FALSE] / lens[nz] * one
    w1 <- div^-(rank(used_dist[i, ]) - 1)
    w2 <- score_grid[i] - score_grid
    w <- w1 * w2
    sw <- sum(abs(w))
    if (sw > 0) w <- w / sw
    fv <- as.numeric(t(vnorm) %*% w)
    ax[i] <- fv[1]; ay[i] <- fv[2]
  }

  cell_ps <- rep(NA_real_, nrow(vec))
  cell_score <- rep(NA_real_, nrow(vec))
  for (i in seq_along(used)) {
    cell_ps[idx_list[[used[i]]]] <- ps_grid[i]
    cell_score[idx_list[[used[i]]]] <- score_grid[i]
  }
  grid_df <- data.frame(
    node_id = used_names,
    x = used_ctr[, 1],
    y = used_ctr[, 2],
    dx = ax,
    dy = ay,
    qp_value = used_val,
    vector_score = score_grid,
    vector_pseudotime = ps_grid,
    is_summit = used %in% summit,
    stringsAsFactors = FALSE
  )
  cell_df <- data.frame(
    cell_id = colnames(expr_mat),
    emb_1 = vec[, 1],
    emb_2 = vec[, 2],
    qp_value = qp_value,
    vector_score = cell_score,
    vector_pseudotime = cell_ps,
    stringsAsFactors = FALSE
  )
  list(grid_vectors = grid_df, cell_scores = cell_df)
}
