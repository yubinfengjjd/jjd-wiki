# Native CellChat v2 end-to-end ligand-receptor communication probability inference from counts + labels.
# Backward-compatible upgrade (Cai et al., 2026 & Li et al., JTM 2026 & Wang et al., JTM 2026):
#   - Supports species = c("human", "mouse") (CellChatDB.human vs CellChatDB.mouse)
#   - db_categories = "all" uses full CellChatDB (incl. Non-protein Signaling)
#   - return_object = TRUE persists native reloadable CellChat S4 object (with @netP) in result$object
#   - Optional out_rds_path saves S4 object and verifies readRDS reload + SHA-256 receipt
#   - Computes input object SHA-256 digest and pre/post-filter cell & L-R counts in params_used

.compute_sha256_obj <- function(x) {
  if (requireNamespace("digest", quietly = TRUE)) {
    return(as.character(digest::digest(x, algo = "sha256")))
  }
  if (requireNamespace("openssl", quietly = TRUE)) {
    return(as.character(openssl::sha256(serialize(x, NULL))))
  }
  NA_character_
}

.compute_sha256_file <- function(path) {
  if (requireNamespace("digest", quietly = TRUE)) {
    return(as.character(digest::digest(file = path, algo = "sha256")))
  }
  if (requireNamespace("openssl", quietly = TRUE)) {
    con <- file(path, open = "rb")
    on.exit(close(con), add = TRUE)
    return(as.character(openssl::sha256(con)))
  }
  NA_character_
}

run_cellchat_inference <- function(counts_mat, col_data, group_col = "cell_type",
                                   nboot = 100L, min_cells = 10L, seed = 42L,
                                   db_categories = "all", return_object = TRUE,
                                   min_group_cells = 0L, thresh_pc = 0, thresh_fc = 0,
                                   thresh_p = 0.05, comm_type = "triMean",
                                   species = c("human", "mouse"),
                                   out_rds_path = NULL) {
  if (!requireNamespace("CellChat", quietly = TRUE)) stop("Missing required R package: CellChat")
  if (!requireNamespace("Matrix", quietly = TRUE)) stop("Missing required R package: Matrix")
  species <- match.arg(species)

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
  if (inherits(counts_mat, "sparseMatrix")) {
    cnt_sp <- if (inherits(counts_mat, "dgCMatrix")) {
      counts_mat
    } else {
      methods::as(methods::as(methods::as(counts_mat, "dMatrix"), "generalMatrix"), "CsparseMatrix")
    }
    if (any(!is.finite(cnt_sp@x))) {
      stop("counts_mat contains non-finite values (NA/NaN/Inf); CellChat requires finite non-negative counts")
    }
    if (any(cnt_sp@x < 0)) {
      stop("counts_mat contains negative values; CellChat requires non-negative counts/expression")
    }
    lib <- pmax(Matrix::colSums(cnt_sp), 1)
    norm_mat <- cnt_sp %*% Matrix::Diagonal(x = 10000 / lib)
    norm_mat@x <- log1p(norm_mat@x)
    colnames(norm_mat) <- colnames(cnt_sp)
  } else {
    cnt_dense <- as.matrix(counts_mat)
    if (!is.numeric(cnt_dense)) stop("counts_mat must be numeric")
    storage.mode(cnt_dense) <- "double"
    if (any(!is.finite(cnt_dense))) {
      stop("counts_mat contains non-finite values (NA/NaN/Inf); CellChat requires finite non-negative counts")
    }
    if (any(cnt_dense < 0)) {
      stop("counts_mat contains negative values; CellChat requires non-negative counts/expression")
    }
    cnt_sp <- Matrix::Matrix(cnt_dense, sparse = TRUE)
    lib <- pmax(colSums(cnt_dense), 1)
    norm_mat <- Matrix::Matrix(log1p(t(t(cnt_dense) / lib * 10000)), sparse = TRUE)
  }
  n_genes_input <- nrow(norm_mat)
  n_cells_input <- ncol(norm_mat)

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

  group_values_all <- as.character(col_data[[group_col]])
  if (anyNA(group_values_all) || any(!nzchar(trimws(group_values_all)))) {
    stop("group_col contains NA or empty values")
  }
  input_sha256 <- .compute_sha256_obj(list(
    dim = dim(cnt_sp),
    rownames = rownames(cnt_sp),
    colnames = colnames(cnt_sp),
    i = cnt_sp@i,
    p = cnt_sp@p,
    x = cnt_sp@x,
    groups = group_values_all
  ))

  groups_input <- unique(group_values_all)
  groups_removed <- character(0)
  keep_cells <- rep(TRUE, length(group_values_all))
  if (min_group_cells > 0L) {
    group_counts <- table(group_values_all)
    keep_groups <- names(group_counts)[group_counts >= min_group_cells]
    groups_removed <- setdiff(names(group_counts), keep_groups)
    if (length(keep_groups) < 2L) stop("fewer than 2 groups remain after applying min_group_cells")
    keep_cells <- group_values_all %in% keep_groups
  }
  norm_mat <- norm_mat[, keep_cells, drop = FALSE]
  group_values <- group_values_all[keep_cells]
  n_cells_retained <- ncol(norm_mat)
  if (length(unique(group_values)) < 2L) stop("at least 2 cell groups are required")

  db_base <- if (identical(species, "human")) CellChat::CellChatDB.human else CellChat::CellChatDB.mouse
  meta <- data.frame(group = group_values, row.names = colnames(norm_mat), stringsAsFactors = FALSE)
  cc <- suppressMessages(CellChat::createCellChat(object = norm_mat, meta = meta, group.by = "group"))
  if (identical(db_categories, "all") || is.null(db_categories)) {
    cc@DB <- db_base
    db_categories_used <- "all"
  } else {
    if (!is.character(db_categories) || length(db_categories) < 1L || anyNA(db_categories) || any(!nzchar(db_categories))) {
      stop("db_categories must be 'all' or a non-empty character vector")
    }
    valid_categories <- unique(as.character(db_base$interaction$annotation))
    unknown_categories <- setdiff(db_categories, valid_categories)
    if (length(unknown_categories) > 0L) {
      stop(sprintf(
        "Unknown db_categories: %s (valid: %s)",
        paste(unknown_categories, collapse = ", "),
        paste(valid_categories, collapse = ", ")
      ))
    }
    cc@DB <- CellChat::subsetDB(db_base, search = db_categories)
    db_categories_used <- db_categories
  }
  n_db_lr_pairs <- nrow(cc@DB$interaction)

  cc <- CellChat::subsetData(cc)
  cc <- suppressMessages(CellChat::identifyOverExpressedGenes(cc, thresh.pc = thresh_pc, thresh.fc = thresh_fc, thresh.p = thresh_p))
  cc <- suppressMessages(CellChat::identifyOverExpressedInteractions(cc))
  n_overexpressed_lr <- if (!is.null(cc@LR$LRsig)) nrow(cc@LR$LRsig) else 0L
  cc <- suppressMessages(CellChat::computeCommunProb(cc, type = comm_type, raw.use = TRUE, nboot = nboot, seed.use = seed))
  n_edges_pre_filter <- nrow(CellChat::subsetCommunication(cc))
  cc <- suppressMessages(CellChat::filterCommunication(cc, min.cells = min_cells))
  cc <- suppressMessages(CellChat::computeCommunProbPathway(cc))
  cc <- suppressMessages(CellChat::aggregateNet(cc))
  df_net <- CellChat::subsetCommunication(cc)
  n_edges_post_filter <- nrow(df_net)

  rds_saved <- FALSE
  rds_reload_verified <- FALSE
  rds_sha256 <- NULL
  rds_filename <- NULL
  if (!is.null(out_rds_path) && nzchar(out_rds_path)) {
    dir.create(dirname(out_rds_path), recursive = TRUE, showWarnings = FALSE)
    saveRDS(cc, out_rds_path)
    chk <- readRDS(out_rds_path)
    if (!isS4(chk) || !inherits(chk, "CellChat") || is.null(chk@netP)) {
      stop("Saved CellChat RDS failed S4/@netP reload verification")
    }
    rds_saved <- TRUE
    rds_reload_verified <- TRUE
    rds_sha256 <- .compute_sha256_file(out_rds_path)
    rds_filename <- basename(out_rds_path)
  }

  params_used <- list(
    species = species,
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
    input_sha256 = input_sha256,
    n_genes_input = n_genes_input,
    n_cells_input = n_cells_input,
    n_cells_retained = n_cells_retained,
    n_groups_input = length(groups_input),
    groups_retained = unique(group_values),
    groups_removed = groups_removed,
    n_db_lr_pairs = n_db_lr_pairs,
    n_overexpressed_lr = n_overexpressed_lr,
    n_edges_pre_filter = n_edges_pre_filter,
    n_edges_post_filter = n_edges_post_filter,
    rds_saved = rds_saved,
    rds_reload_verified = rds_reload_verified,
    rds_filename = rds_filename,
    rds_sha256 = rds_sha256,
    cellchat_version = as.character(utils::packageVersion("CellChat")),
    matrix_version = as.character(utils::packageVersion("Matrix")),
    estimator = sprintf("CellChat::computeCommunProb (%s, CellChatDB.%s)", comm_type, species)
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
