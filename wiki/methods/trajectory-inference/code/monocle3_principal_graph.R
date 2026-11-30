# Native Monocle 3 principal-graph trajectory inference with objective root selection
# and native cell_data_set S4 persistence.
# Adapted from Cai et al., npj Precision Oncology 2026 (2026-cai-brca-stromal, Fig 2H/4G/5G).

run_monocle3_principal_graph <- function(counts_mat, cell_meta, umap_coords,
                                         root_col = "cell_type", root_value = NULL,
                                         use_partition = FALSE, seed = 42L) {
  if (!requireNamespace("monocle3", quietly = TRUE)) stop("Missing required R package: monocle3")
  if (!requireNamespace("Matrix", quietly = TRUE)) stop("Missing required R package: Matrix")
  set.seed(as.integer(seed))
  cnt <- if (inherits(counts_mat, "dgCMatrix")) counts_mat else Matrix::Matrix(as.matrix(counts_mat), sparse = TRUE)
  gene_meta <- data.frame(gene_short_name = rownames(cnt), row.names = rownames(cnt), stringsAsFactors = FALSE)
  cmeta <- as.data.frame(cell_meta, stringsAsFactors = FALSE)
  rownames(cmeta) <- colnames(cnt)
  cds <- monocle3::new_cell_data_set(cnt, cell_metadata = cmeta, gene_metadata = gene_meta)
  SingleCellExperiment::reducedDims(cds)[["UMAP"]] <- as.matrix(umap_coords[colnames(cnt), 1:2, drop = FALSE])
  cds <- suppressMessages(monocle3::cluster_cells(cds, reduction_method = "UMAP", random_seed = as.integer(seed)))
  cds <- suppressMessages(monocle3::learn_graph(cds, use_partition = isTRUE(use_partition)))

  # Objective root selection: principal graph vertex closest to cells of root_value (or first vertex if NULL)
  g <- monocle3::principal_graph(cds)[["UMAP"]]
  if (!is.null(root_value) && root_col %in% colnames(cmeta) && any(cmeta[[root_col]] == root_value)) {
    root_cells <- rownames(cmeta)[cmeta[[root_col]] == root_value]
    closest_v <- cds@principal_graph_aux[["UMAP"]]$pr_graph_cell_proj_closest_vertex
    closest_v <- as.matrix(closest_v[root_cells, , drop = FALSE])
    root_node <- paste0("Y_", as.numeric(names(which.max(table(closest_v[, 1])))))
  } else {
    root_node <- igraph::V(g)$name[1]
  }
  cds <- suppressMessages(monocle3::order_cells(cds, root_pr_nodes = root_node))
  pt <- monocle3::pseudotime(cds)
  pt_df <- data.frame(
    cell_id = names(pt),
    pseudotime = as.numeric(pt),
    umap_1 = SingleCellExperiment::reducedDims(cds)[["UMAP"]][names(pt), 1],
    umap_2 = SingleCellExperiment::reducedDims(cds)[["UMAP"]][names(pt), 2],
    root_pr_node = root_node,
    stringsAsFactors = FALSE
  )
  list(cds = cds, pseudotime_df = pt_df, root_pr_node = root_node)
}
