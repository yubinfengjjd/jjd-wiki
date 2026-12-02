# Native CellChat v2 end-to-end ligand-receptor communication probability inference from counts + labels.
# Backward-compatible upgrade (Cai et al., 2026 & Li et al., JTM 2026):
#   - Legacy callers can request the 3-category subset & list return explicitly
#   - db_categories = "all" uses full CellChatDB.human (3,233 pairs, incl. Non-protein Signaling)
#   - return_object = TRUE persists native reloadable CellChat S4 object (with @netP) in result$object

run_cellchat_inference <- function(counts_mat, col_data, group_col = "cell_type",
                                   nboot = 100L, min_cells = 10L, seed = 42L,
                                   db_categories = "all", return_object = TRUE,
                                   min_group_cells = 0L, thresh_pc = 0, thresh_fc = 0,
                                   thresh_p = 0.05, comm_type = "triMean") {
  if (!requireNamespace("CellChat", quietly = TRUE)) stop("Missing required R package: CellChat")
  if (!requireNamespace("Matrix", quietly = TRUE)) stop("Missing required R package: Matrix")

  validate_count <- function(x, name, minimum) {
    if (length(x) != 1L || !is.numeric(x) || !is.finite(x) || x < minimum || x != floor(x)) {
      stop(sprintf("%s must be one integer >= %s", name, minimum))
    }
    as.integer(x)
  }
  validate_numeric <- function(x, name, minimum = -Inf) {
    if (length(x) != 1L || !is.numeric(x) || !is.finite(x) || x < minimum) stop(sprintf("%s must be one finite numeric value", name))
    as.numeric(x)
  }

  nboot <- validate_count(nboot, "nboot", 1L)
  min_cells <- validate_count(min_cells, "min_cells", 0L)
  min_group_cells <- validate_count(min_group_cells, "min_group_cells", 0L)
  seed <- validate_count(seed, "seed", 0L)
  thresh_pc <- validate_numeric(thresh_pc, "thresh_pc", 0)
  thresh_fc <- validate_numeric(thresh_fc, "thresh_fc", 0)
  if (length(thresh_p) != 1L || !is.numeric(thresh_p) || !is.finite(thresh_p) || thresh_p <= 0 || thresh_p > 1) {
    stop("thresh_p must be in the interval (0, 1]")
  }
  allowed_comm <- c("triMean", "truncatedMean", "thresholdedMean", "median")
  if (!is.character(comm_type) || length(comm_type) != 1L || !(comm_type %in% allowed_comm)) {
    stop(sprintf("comm_type must be one of: %s", paste(allowed_comm, collapse = ", ")))
  }
  if (!is.logical(return_object) || length(return_object) != 1L || is.na(return_object)) stop("return_object must be TRUE or FALSE")
  if (!is.character(group_col) || length(group_col) != 1L || !nzchar(group_col) || !(group_col %in% colnames(col_data))) {
    stop("group_col must name one column in col_data")
  }

  options(Matrix.warnDeprecatedCoerce = 0L)
  if (inherits(counts_mat, "dgCMatrix")) {
    lib <- pmax(Matrix::colSums(counts_mat), 1)
    norm_mat <- counts_mat %*% Matrix::Diagonal(x = 10000 / lib)
    norm_mat@x <- log1p(norm_mat@x)
    colnames(norm_mat) <- colnames(counts_mat)
  } else {
    counts_mat <- as.matrix(counts_mat)
    lib <- pmax(colSums(counts_mat), 1)
    norm_mat <- Matrix::Matrix(log1p(t(t(counts_mat) / lib * 10000)), sparse = TRUE)
  }
  cell_ids <- colnames(norm_mat)
  if (is.null(cell_ids) || anyNA(cell_ids) || any(!nzchar(cell_ids)) || anyDuplicated(cell_ids)) {
    stop("counts_mat must have unique non-empty cell column names")
  }
  has_cell_id_col <- "cell_id" %in% colnames(col_data) && !identical(group_col, "cell_id")
  has_explicit_rownames <- is.character(attr(col_data, "row.names"))
  if (has_cell_id_col || has_explicit_rownames) {
    meta_ids <- if (has_cell_id_col) as.character(col_data[["cell_id"]]) else rownames(col_data)
    if (anyNA(meta_ids) || any(!nzchar(meta_ids)) || anyDuplicated(meta_ids)) {
      stop("col_data contains missing or duplicate cell IDs")
    }
    missing_ids <- setdiff(cell_ids, meta_ids)
    if (length(missing_ids) > 0L) {
      stop(sprintf("col_data is missing %d cell IDs present in counts_mat (first: %s)", length(missing_ids), missing_ids[1]))
    }
    col_data <- col_data[match(cell_ids, meta_ids), , drop = FALSE]
  } else if (nrow(col_data) != ncol(norm_mat)) {
    stop("col_data row count must equal the number of cells in counts_mat")
  }

  group_values <- as.character(col_data[[group_col]])
  groups_removed <- character(0)
  keep_cells <- rep(TRUE, length(group_values))
  if (min_group_cells > 0L) {
    group_counts <- table(group_values)
    keep_groups <- names(group_counts)[group_counts >= min_group_cells]
    groups_removed <- setdiff(names(group_counts), keep_groups)
    if (length(keep_groups) < 2L) stop("fewer than 2 groups remain after applying min_group_cells")
    keep_cells <- group_values %in% keep_groups
  }
  norm_mat <- norm_mat[, keep_cells, drop = FALSE]
  group_values <- group_values[keep_cells]
  if (length(unique(group_values)) < 2L) stop("at least 2 cell groups are required")

  meta <- data.frame(group = group_values, row.names = colnames(norm_mat), stringsAsFactors = FALSE)
  cc <- suppressMessages(CellChat::createCellChat(object = norm_mat, meta = meta, group.by = "group"))
  if (identical(db_categories, "all") || is.null(db_categories)) {
    cc@DB <- CellChat::CellChatDB.human
    db_categories_used <- "all"
  } else {
    if (!is.character(db_categories) || length(db_categories) < 1L || anyNA(db_categories) || any(!nzchar(db_categories))) {
      stop("db_categories must be 'all' or a non-empty character vector")
    }
    valid_categories <- unique(as.character(CellChat::CellChatDB.human$interaction$annotation))
    unknown_categories <- setdiff(db_categories, valid_categories)
    if (length(unknown_categories) > 0L) {
      stop(sprintf(
        "Unknown db_categories: %s (valid: %s)",
        paste(unknown_categories, collapse = ", "),
        paste(valid_categories, collapse = ", ")
      ))
    }
    cc@DB <- CellChat::subsetDB(CellChat::CellChatDB.human, search = db_categories)
    db_categories_used <- db_categories
  }
  cc <- CellChat::subsetData(cc)
  cc <- suppressMessages(CellChat::identifyOverExpressedGenes(cc, thresh.pc = thresh_pc, thresh.fc = thresh_fc, thresh.p = thresh_p))
  cc <- suppressMessages(CellChat::identifyOverExpressedInteractions(cc))
  cc <- suppressMessages(CellChat::computeCommunProb(cc, type = comm_type, raw.use = TRUE, nboot = nboot, seed.use = seed))
  cc <- suppressMessages(CellChat::filterCommunication(cc, min.cells = min_cells))
  cc <- suppressMessages(CellChat::computeCommunProbPathway(cc))
  cc <- suppressMessages(CellChat::aggregateNet(cc))
  df_net <- CellChat::subsetCommunication(cc)
  params_used <- list(
    group_col = group_col,
    nboot = nboot,
    min_cells = min_cells,
    seed = seed,
    db_categories = db_categories_used,
    return_object = return_object,
    min_group_cells = min_group_cells,
    thresh_pc = thresh_pc,
    thresh_fc = thresh_fc,
    thresh_p = thresh_p,
    comm_type = comm_type,
    groups_retained = unique(group_values),
    groups_removed = groups_removed
  )
  out <- list(
    edges = df_net,
    count_matrix = as.data.frame(cc@net$count),
    weight_matrix = as.data.frame(cc@net$weight),
    params_used = params_used
  )
  if (isTRUE(return_object)) out$object <- cc
  out
}
