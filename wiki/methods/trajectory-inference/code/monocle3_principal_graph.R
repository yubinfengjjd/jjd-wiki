# Native Monocle 3 principal-graph trajectory inference with objective root selection
# and native cell_data_set S4 persistence.
# Adapted from Cai et al., npj Precision Oncology 2026 (2026-cai-brca-stromal, Fig 2H/4G/5G).
# Three-layer governance compliant: strict 3-way symmetric cell_id/rownames alignment across
# counts_mat, cell_meta, and umap_coords; forbids silent root fallback when root_value is missing
# or NULL (require explicit allow_arbitrary_first_vertex_root=TRUE opt-in); and complete params_used receipt.

run_monocle3_principal_graph <- function(
    counts_mat,
    cell_meta,
    umap_coords,
    root_col = "cell_type",
    root_value = NULL,
    use_partition = FALSE,
    seed = 42L,
    cell_id_col = NULL,
    allow_arbitrary_first_vertex_root = FALSE) {
  for (pkg in c("monocle3", "Matrix", "SingleCellExperiment", "igraph")) {
    if (!requireNamespace(pkg, quietly = TRUE)) stop("Missing required R package: ", pkg)
  }
  if (!is.data.frame(cell_meta) || nrow(cell_meta) == 0L) stop("cell_meta must be a non-empty data.frame")
  if (!is.logical(use_partition) || length(use_partition) != 1L || is.na(use_partition)) {
    stop("use_partition must be TRUE or FALSE")
  }
  if (!is.logical(allow_arbitrary_first_vertex_root) || length(allow_arbitrary_first_vertex_root) != 1L || is.na(allow_arbitrary_first_vertex_root)) {
    stop("allow_arbitrary_first_vertex_root must be TRUE or FALSE")
  }
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed)) {
    stop("seed must be a finite integer")
  }

  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(as.integer(seed))

  # Preserve sparse dgCMatrix without unnecessary dense conversion
  input_was_sparse <- inherits(counts_mat, "sparseMatrix")
  if (input_was_sparse) {
    cnt <- Matrix::drop0(methods::as(methods::as(methods::as(counts_mat, "dMatrix"), "generalMatrix"), "CsparseMatrix"))
    if (any(!is.finite(cnt@x))) stop("counts_mat contains non-finite values (NA/NaN/Inf)")
    if (any(cnt@x < 0)) stop("counts_mat contains negative count values")
  } else {
    m_num <- as.matrix(counts_mat)
    if (!is.numeric(m_num)) stop("counts_mat must be numeric")
    storage.mode(m_num) <- "double"
    if (any(!is.finite(m_num))) stop("counts_mat contains non-finite values (NA/NaN/Inf)")
    if (any(m_num < 0)) stop("counts_mat contains negative count values")
    cnt <- Matrix::drop0(Matrix::Matrix(m_num, sparse = TRUE))
  }

  cell_ids <- colnames(cnt)
  gene_ids <- rownames(cnt)
  if (is.null(cell_ids) || anyNA(cell_ids) || any(!nzchar(trimws(cell_ids))) || anyDuplicated(cell_ids) > 0L) {
    stop("counts_mat must have unique non-empty cell column names")
  }
  if (is.null(gene_ids) || anyNA(gene_ids) || any(!nzchar(trimws(gene_ids))) || anyDuplicated(gene_ids) > 0L) {
    stop("counts_mat must have unique non-empty gene row names")
  }

  # Align cell_meta strictly against counts_mat cell_ids
  cmeta <- as.data.frame(cell_meta, stringsAsFactors = FALSE)
  has_explicit_rn <- is.character(attr(cmeta, "row.names"))
  if (!is.null(cell_id_col)) {
    if (!(cell_id_col %in% colnames(cmeta))) stop("Declared cell_id_col absent from cell_meta: ", cell_id_col)
    m_ids <- as.character(cmeta[[cell_id_col]])
    meta_align <- paste0("column:", cell_id_col)
  } else if ("cell_id" %in% colnames(cmeta)) {
    m_ids <- as.character(cmeta[["cell_id"]])
    meta_align <- "column:cell_id"
  } else if (has_explicit_rn) {
    m_ids <- rownames(cmeta)
    meta_align <- "rownames"
  } else {
    stop("cell_meta must provide cell_id_col, a 'cell_id' column, or explicit cell rownames")
  }
  if (anyNA(m_ids) || any(!nzchar(trimws(m_ids))) || anyDuplicated(m_ids) > 0L) {
    stop("cell_meta contains missing, blank, or duplicate cell IDs (", meta_align, ")")
  }
  if (has_explicit_rn && !identical(meta_align, "rownames") && !identical(rownames(cmeta), m_ids)) {
    stop(sprintf("cell_meta explicit rownames disagree with %s; refusing ambiguous alignment", meta_align))
  }
  miss_m <- setdiff(cell_ids, m_ids)
  if (length(miss_m) > 0L) {
    stop(sprintf("cell_meta is missing %d cell IDs present in counts_mat (%s; first: %s)", length(miss_m), meta_align, miss_m[1L]))
  }
  cmeta <- cmeta[match(cell_ids, m_ids), , drop = FALSE]
  rownames(cmeta) <- cell_ids

  # Align umap_coords strictly against counts_mat cell_ids
  if (is.data.frame(umap_coords)) {
    udf <- umap_coords
    u_has_rn <- is.character(attr(udf, "row.names"))
    if (!is.null(cell_id_col) && (cell_id_col %in% colnames(udf))) {
      u_ids <- as.character(udf[[cell_id_col]])
      umap_align <- paste0("column:", cell_id_col)
      if (u_has_rn && !identical(rownames(udf), u_ids)) {
        stop(sprintf("umap_coords explicit rownames disagree with column '%s'", cell_id_col))
      }
      coord_cols <- setdiff(colnames(udf), cell_id_col)
    } else if ("cell_id" %in% colnames(udf)) {
      u_ids <- as.character(udf[["cell_id"]])
      umap_align <- "column:cell_id"
      if (u_has_rn && !identical(rownames(udf), u_ids)) {
        stop("umap_coords explicit rownames disagree with column 'cell_id'")
      }
      coord_cols <- setdiff(colnames(udf), "cell_id")
    } else if (u_has_rn) {
      u_ids <- rownames(udf)
      umap_align <- "rownames"
      coord_cols <- colnames(udf)
    } else {
      u_ids <- NULL
      umap_align <- "positional"
      coord_cols <- colnames(udf)
    }
    if (length(coord_cols) < 2L) stop("umap_coords must provide at least 2 numeric coordinate columns")
    umat <- as.matrix(udf[, coord_cols[1:2], drop = FALSE])
  } else {
    umat <- as.matrix(umap_coords)
    if (ncol(umat) < 2L) stop("umap_coords must have at least 2 columns")
    umat <- umat[, 1:2, drop = FALSE]
    u_ids <- rownames(umat)
    umap_align <- if (!is.null(u_ids)) "rownames" else "positional"
  }
  if (!is.numeric(umat)) stop("umap_coords must be numeric")
  storage.mode(umat) <- "double"
  if (any(!is.finite(umat))) stop("umap_coords contains non-finite values (NA/NaN/Inf)")
  if (!is.null(u_ids)) {
    if (anyNA(u_ids) || any(!nzchar(trimws(u_ids))) || anyDuplicated(u_ids) > 0L) {
      stop("umap_coords contains missing, blank, or duplicate cell IDs (", umap_align, ")")
    }
    miss_u <- setdiff(cell_ids, u_ids)
    if (length(miss_u) > 0L) {
      stop(sprintf("umap_coords is missing %d cell IDs present in counts_mat (%s; first: %s)", length(miss_u), umap_align, miss_u[1L]))
    }
    umat <- umat[match(cell_ids, u_ids), , drop = FALSE]
    rownames(umat) <- cell_ids
  } else {
    if (nrow(umat) != ncol(cnt)) {
      stop(sprintf("Unnamed umap_coords row count (%d) must equal ncol(counts_mat) (%d)", nrow(umat), ncol(cnt)))
    }
    rownames(umat) <- cell_ids
  }

  # Validate rooting policy BEFORE running graph learning
  n_root_cells <- 0L
  if (!is.null(root_value)) {
    if (!is.character(root_value) || length(root_value) != 1L || is.na(root_value) || !nzchar(trimws(root_value))) {
      stop("root_value must be NULL or a single non-empty character string")
    }
    if (!(root_col %in% colnames(cmeta))) {
      stop("Declared root_col absent from cell_meta: ", root_col)
    }
    root_cells <- rownames(cmeta)[as.character(cmeta[[root_col]]) == root_value]
    root_cells <- root_cells[!is.na(root_cells)]
    if (length(root_cells) == 0L) {
      stop(sprintf(
        "Requested root_value '%s' not found in cell_meta column '%s'; refusing silent fallback to arbitrary vertex",
        root_value, root_col
      ))
    }
    n_root_cells <- length(root_cells)
    root_rule <- "explicit_root_value"
  } else {
    if (!isTRUE(allow_arbitrary_first_vertex_root)) {
      stop("root_value is NULL; provide an explicit root_value or set allow_arbitrary_first_vertex_root=TRUE for unrooted smoke tests")
    }
    root_cells <- character(0)
    root_rule <- "arbitrary_first_vertex_opt_in"
  }

  gene_meta <- data.frame(gene_short_name = gene_ids, row.names = gene_ids, stringsAsFactors = FALSE)
  cds <- monocle3::new_cell_data_set(cnt, cell_metadata = cmeta, gene_metadata = gene_meta)
  SingleCellExperiment::reducedDims(cds)[["UMAP"]] <- umat
  cds <- suppressMessages(monocle3::cluster_cells(cds, reduction_method = "UMAP", random_seed = as.integer(seed)))
  cds <- suppressMessages(monocle3::learn_graph(cds, use_partition = isTRUE(use_partition)))

  g <- monocle3::principal_graph(cds)[["UMAP"]]
  if (identical(root_rule, "explicit_root_value")) {
    closest_v <- cds@principal_graph_aux[["UMAP"]]$pr_graph_cell_proj_closest_vertex
    closest_v <- as.matrix(closest_v[root_cells, , drop = FALSE])
    tab_v <- table(closest_v[, 1])
    ord_v <- names(tab_v)[order(-as.integer(tab_v), as.numeric(names(tab_v)))]
    root_node <- paste0("Y_", as.numeric(ord_v[1L]))
  } else {
    root_node <- igraph::V(g)$name[1L]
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

  params_used <- list(
    root_col = root_col,
    root_value = root_value,
    root_pr_node = root_node,
    root_rule = root_rule,
    use_partition = isTRUE(use_partition),
    seed = as.integer(seed),
    meta_alignment = meta_align,
    umap_alignment = umap_align,
    input_was_sparse = input_was_sparse,
    sparse_preserved = inherits(cnt, "dgCMatrix"),
    n_cells = ncol(cnt),
    n_genes = nrow(cnt),
    n_root_cells = as.integer(n_root_cells),
    monocle3_version = as.character(utils::packageVersion("monocle3")),
    igraph_version = as.character(utils::packageVersion("igraph")),
    matrix_version = as.character(utils::packageVersion("Matrix")),
    estimator = sprintf("monocle3::learn_graph + order_cells (root_rule=%s)", root_rule)
  )

  list(cds = cds, pseudotime_df = pt_df, root_pr_node = root_node, params_used = params_used)
}
