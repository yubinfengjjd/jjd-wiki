## Native Monocle 2 (DDRTree) pseudotime trajectory with objective root selection
## Source provenance: pmc13788201 (npj Precision Oncology 2026;10:452, Step 04c)
## Three-layer governance compliant: production defaults min_cells_per_gene=10L, n_order_genes=1000L
## (tests override explicitly), preserves sparse dgCMatrix input, refuses absent prefer_root_subtype
## (no silent fallback), symmetric dual-entry cell_id alignment, and records dispersion_estimated_ok & igraph_shim_applied.

run_monocle2_ddrtree_trajectory <- function(
    counts_mat,
    meta_df,
    subtype_col = "subtype",
    potency_col = "CytoTRACE2_Score",
    prefer_root_subtype = NULL,
    ordering_genes = NULL,
    min_cells_per_gene = 10L,
    n_order_genes = 1000L,
    seed = 42L,
    cell_id_col = NULL) {
  for (pkg in c("Matrix", "Biobase", "BiocGenerics", "VGAM", "DDRTree", "igraph", "monocle")) {
    if (!requireNamespace(pkg, quietly = TRUE)) stop("Missing required R package: ", pkg)
  }
  if (!is.data.frame(meta_df) || nrow(meta_df) == 0L) stop("meta_df must be a non-empty data.frame")
  if (!is.numeric(min_cells_per_gene) || length(min_cells_per_gene) != 1L || !is.finite(min_cells_per_gene) ||
      min_cells_per_gene < 1 || min_cells_per_gene != floor(min_cells_per_gene)) {
    stop("min_cells_per_gene must be a positive integer")
  }
  if (!is.numeric(n_order_genes) || length(n_order_genes) != 1L || !is.finite(n_order_genes) ||
      n_order_genes < 30 || n_order_genes != floor(n_order_genes)) {
    stop("n_order_genes must be an integer >= 30")
  }
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed)) {
    stop("seed must be a finite integer")
  }

  suppressPackageStartupMessages({
    library(Matrix)
    library(Biobase)
    library(BiocGenerics)
    library(VGAM)
    library(DDRTree)
    library(igraph)
    library(monocle)
  })
  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(as.integer(seed))

  # Preserve sparse dgCMatrix without unnecessary dense coercion
  input_was_sparse <- inherits(counts_mat, "sparseMatrix")
  if (input_was_sparse) {
    cts <- Matrix::drop0(methods::as(methods::as(methods::as(counts_mat, "dMatrix"), "generalMatrix"), "CsparseMatrix"))
    if (any(!is.finite(cts@x))) stop("counts_mat contains non-finite values (NA/NaN/Inf)")
    if (any(cts@x < 0)) stop("counts_mat contains negative count values")
  } else {
    m_num <- as.matrix(counts_mat)
    if (!is.numeric(m_num)) stop("counts_mat must be numeric")
    storage.mode(m_num) <- "double"
    if (any(!is.finite(m_num))) stop("counts_mat contains non-finite values (NA/NaN/Inf)")
    if (any(m_num < 0)) stop("counts_mat contains negative count values")
    cts <- Matrix::drop0(Matrix::Matrix(m_num, sparse = TRUE))
  }

  cell_ids <- colnames(cts)
  gene_ids <- rownames(cts)
  if (is.null(cell_ids) || anyNA(cell_ids) || any(!nzchar(trimws(cell_ids))) || anyDuplicated(cell_ids) > 0L) {
    stop("counts_mat must have unique non-empty cell column names")
  }
  if (is.null(gene_ids) || anyNA(gene_ids) || any(!nzchar(trimws(gene_ids))) || anyDuplicated(gene_ids) > 0L) {
    stop("counts_mat must have unique non-empty gene row names")
  }

  md <- as.data.frame(meta_df, stringsAsFactors = FALSE)
  has_explicit_rn <- is.character(attr(md, "row.names"))
  if (!is.null(cell_id_col)) {
    if (!(cell_id_col %in% colnames(md))) stop("Declared cell_id_col absent from meta_df: ", cell_id_col)
    meta_ids <- as.character(md[[cell_id_col]])
    key_source <- paste0("column:", cell_id_col)
  } else if ("cell_id" %in% colnames(md)) {
    meta_ids <- as.character(md[["cell_id"]])
    key_source <- "column:cell_id"
  } else if (has_explicit_rn) {
    meta_ids <- rownames(md)
    key_source <- "rownames"
  } else {
    stop("meta_df must provide cell_id_col, a 'cell_id' column, or explicit cell rownames")
  }

  if (anyNA(meta_ids) || any(!nzchar(trimws(meta_ids))) || anyDuplicated(meta_ids) > 0L) {
    stop("meta_df contains missing or duplicate cell IDs (", key_source, ")")
  }
  if (has_explicit_rn && !identical(key_source, "rownames")) {
    if (!identical(rownames(md), meta_ids)) {
      stop(sprintf("meta_df explicit rownames disagree with %s; refusing ambiguous alignment", key_source))
    }
  }
  miss_c <- setdiff(cell_ids, meta_ids)
  if (length(miss_c) > 0L) {
    stop(sprintf("meta_df is missing %d cell IDs present in counts_mat (%s; first: %s)", length(miss_c), key_source, miss_c[1L]))
  }
  md <- md[match(cell_ids, meta_ids), , drop = FALSE]
  rownames(md) <- cell_ids

  if (ncol(cts) < 20L) stop("Need at least 20 cells for Monocle 2 DDRTree")
  if (!(subtype_col %in% colnames(md))) stop("subtype_col absent from meta_df: ", subtype_col)
  sub_vals <- as.character(md[[subtype_col]])
  if (anyNA(sub_vals) || any(!nzchar(trimws(sub_vals)))) {
    stop(sprintf("Column '%s' contains NA or blank subtype labels", subtype_col))
  }

  # Strictly reject absent prefer_root_subtype (never silently fall back!)
  if (!is.null(prefer_root_subtype)) {
    if (!is.character(prefer_root_subtype) || length(prefer_root_subtype) != 1L || is.na(prefer_root_subtype) || !nzchar(trimws(prefer_root_subtype))) {
      stop("prefer_root_subtype must be NULL or a single non-empty character string")
    }
    if (!(prefer_root_subtype %in% unique(sub_vals))) {
      stop(sprintf(
        "Requested prefer_root_subtype '%s' is absent from metadata column '%s'; refusing silent fallback",
        prefer_root_subtype, subtype_col
      ))
    }
  }

  has_potency <- !is.null(potency_col) && (potency_col %in% colnames(md)) && any(is.finite(as.numeric(md[[potency_col]])))
  if (is.null(prefer_root_subtype) && !has_potency) {
    stop("Objective rooting required: provide prefer_root_subtype or finite numeric potency_col (e.g., CytoTRACE2_Score).")
  }

  n_genes_input <- nrow(cts)
  gdet <- Matrix::rowSums(cts > 0)
  keep_genes <- names(gdet)[gdet >= as.integer(min_cells_per_gene)]
  cts_use <- cts[keep_genes, , drop = FALSE]
  if (nrow(cts_use) < 30L) {
    stop(sprintf("Too few genes (%d < 30) passed min_cells_per_gene=%d", nrow(cts_use), as.integer(min_cells_per_gene)))
  }

  if (is.null(ordering_genes)) {
    # Sparse variance on log1p(cts_use) without dense conversion
    lmat <- cts_use
    lmat@x <- log1p(lmat@x)
    nc <- ncol(lmat)
    mu <- Matrix::rowMeans(lmat)
    lmat2 <- lmat
    lmat2@x <- lmat2@x^2
    gvar <- (Matrix::rowSums(lmat2) - nc * mu^2) / max(1, nc - 1)
    names(gvar) <- rownames(lmat)
    ord_idx <- order(-gvar, names(gvar))
    order_genes <- names(gvar)[ord_idx][seq_len(min(as.integer(n_order_genes), length(gvar)))]
  } else {
    order_genes <- intersect(as.character(ordering_genes), keep_genes)
  }
  if (length(order_genes) < 30L) {
    stop(sprintf("Fewer than 30 ordering genes available (%d)", length(order_genes)))
  }

  pd_df <- data.frame(
    cell_id = colnames(cts_use),
    subtype = sub_vals,
    potency_score = if (has_potency) as.numeric(md[[potency_col]]) else NA_real_,
    row.names = colnames(cts_use),
    stringsAsFactors = FALSE
  )
  fd_df <- data.frame(
    gene_short_name = rownames(cts_use),
    row.names = rownames(cts_use),
    stringsAsFactors = FALSE
  )
  pd <- methods::new("AnnotatedDataFrame", data = pd_df)
  fd <- methods::new("AnnotatedDataFrame", data = fd_df)

  cds <- monocle::newCellDataSet(
    cts_use,
    phenoData = pd,
    featureData = fd,
    lowerDetectionLimit = 0.5,
    expressionFamily = VGAM::negbinomial.size()
  )
  cds <- BiocGenerics::estimateSizeFactors(cds)
  dispersion_estimated_ok <- TRUE
  cds_disp <- tryCatch(BiocGenerics::estimateDispersions(cds), error = function(e) {
    dispersion_estimated_ok <<- FALSE
    NULL
  })
  if (!is.null(cds_disp)) cds <- cds_disp
  cds <- monocle::setOrderingFilter(cds, order_genes)

  set.seed(as.integer(seed))

  # Compatibility shim for igraph >= 2.2 where dfs(neimode=) became defunct (use mode=)
  igraph_shim_applied <- FALSE
  if (utils::packageVersion("igraph") >= "2.2.0") {
    ns_m <- asNamespace("monocle")
    if (exists("extract_ddrtree_ordering", envir = ns_m, inherits = FALSE)) {
      fn <- get("extract_ddrtree_ordering", envir = ns_m)
      fn_txt <- paste(deparse(fn), collapse = "\n")
      if (grepl("neimode\\s*=", fn_txt)) {
        fn_fixed <- eval(parse(text = gsub("neimode\\s*=", "mode =", fn_txt)), envir = ns_m)
        environment(fn_fixed) <- ns_m
        utils::assignInNamespace("extract_ddrtree_ordering", fn_fixed, ns = "monocle")
        igraph_shim_applied <- TRUE
      } else {
        igraph_shim_applied <- TRUE
      }
    }
  }

  cds <- monocle::reduceDimension(
    cds,
    max_components = 2L,
    reduction_method = "DDRTree",
    norm_method = "log",
    pseudo_expr = 1,
    verbose = FALSE
  )
  cds <- monocle::orderCells(cds)

  st_vec <- as.character(Biobase::pData(cds)$State)
  st_levels <- sort(unique(st_vec))
  st_stats <- do.call(rbind, lapply(st_levels, function(s) {
    ix <- st_vec == s
    frac_pref <- if (!is.null(prefer_root_subtype)) mean(Biobase::pData(cds)$subtype[ix] == prefer_root_subtype, na.rm = TRUE) else 0
    med_pot <- if (has_potency) stats::median(Biobase::pData(cds)$potency_score[ix], na.rm = TRUE) else 0
    data.frame(State = s, n_cells = sum(ix), frac_pref = frac_pref, med_pot = med_pot, stringsAsFactors = FALSE)
  }))

  if (!is.null(prefer_root_subtype)) {
    best_row <- st_stats[order(-st_stats$frac_pref, -st_stats$med_pot, st_stats$State), ][1L, ]
    root_rule <- paste0("highest_", prefer_root_subtype, "_fraction_then_potency")
  } else {
    best_row <- st_stats[order(-st_stats$med_pot, st_stats$State), ][1L, ]
    root_rule <- "highest_median_potency_score"
  }
  root_state <- as.character(best_row$State)
  cds <- monocle::orderCells(cds, root_state = root_state)

  # Native plot smoke verification (Iron Law 5 compatibility)
  plt_ok <- inherits(monocle::plot_cell_trajectory(cds, color_by = "Pseudotime"), "ggplot")
  stopifnot(plt_ok)

  S_mat <- t(monocle::reducedDimS(cds))
  traj_df <- data.frame(
    cell_id = rownames(Biobase::pData(cds)),
    subtype = as.character(Biobase::pData(cds)$subtype),
    State = as.character(Biobase::pData(cds)$State),
    Pseudotime = as.numeric(Biobase::pData(cds)$Pseudotime),
    DDRTree_1 = as.numeric(S_mat[, 1]),
    DDRTree_2 = as.numeric(S_mat[, 2]),
    stringsAsFactors = FALSE
  )

  params_used <- list(
    subtype_col = subtype_col,
    potency_col = potency_col,
    prefer_root_subtype = prefer_root_subtype,
    min_cells_per_gene = as.integer(min_cells_per_gene),
    n_order_genes_requested = as.integer(n_order_genes),
    n_order_genes_used = as.integer(length(order_genes)),
    seed = as.integer(seed),
    cell_id_alignment = key_source,
    input_was_sparse = input_was_sparse,
    sparse_preserved = inherits(cts_use, "dgCMatrix"),
    n_cells = nrow(traj_df),
    n_genes_input = as.integer(n_genes_input),
    n_genes_kept = nrow(cts_use),
    n_states = as.integer(length(st_levels)),
    root_state = root_state,
    root_rule = root_rule,
    dispersion_estimated_ok = isTRUE(dispersion_estimated_ok),
    igraph_shim_applied = isTRUE(igraph_shim_applied),
    monocle_version = as.character(utils::packageVersion("monocle")),
    ddrtree_version = as.character(utils::packageVersion("DDRTree")),
    igraph_version = as.character(utils::packageVersion("igraph")),
    matrix_version = as.character(utils::packageVersion("Matrix")),
    estimator = sprintf("monocle2::DDRTree + orderCells (root_rule=%s)", root_rule)
  )

  list(
    cds = cds,
    trajectory = traj_df,
    root_state = root_state,
    root_rule = root_rule,
    n_states = length(st_levels),
    n_cells = nrow(traj_df),
    n_order_genes = length(order_genes),
    params_used = params_used
  )
}
