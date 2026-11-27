## Native Monocle 2 (DDRTree) pseudotime trajectory with objective root selection
## Source provenance: pmc13788201 (npj Precision Oncology 2026;10:452, Step 04c)
## Enforces objective rooting (preferred benign/root subtype fraction or highest median
## CytoTRACE2 potency score) and returns the native CellDataSet object for downstream
## native monocle::plot_cell_trajectory() rendering (Iron Law 5).

run_monocle2_ddrtree_trajectory <- function(
    counts_mat,
    meta_df,
    subtype_col = "subtype",
    potency_col = "CytoTRACE2_Score",
    prefer_root_subtype = NULL,
    ordering_genes = NULL,
    min_cells_per_gene = 5L,
    n_order_genes = 200L,
    seed = 42L) {
  suppressPackageStartupMessages({
    library(Matrix)
    library(Biobase)
    library(BiocGenerics)
    library(VGAM)
    library(DDRTree)
    library(igraph)
    library(monocle)
  })
  set.seed(as.integer(seed))

  cts <- methods::as(as.matrix(counts_mat), "dgCMatrix")
  md <- as.data.frame(meta_df, stringsAsFactors = FALSE)
  if ("cell_id" %in% colnames(md)) rownames(md) <- as.character(md$cell_id)
  shared <- intersect(colnames(cts), rownames(md))
  stopifnot(length(shared) >= 20L)
  cts <- cts[, shared, drop = FALSE]
  md <- md[shared, , drop = FALSE]
  stopifnot(subtype_col %in% colnames(md))

  has_potency <- !is.null(potency_col) && (potency_col %in% colnames(md)) && any(is.finite(as.numeric(md[[potency_col]])))
  if (is.null(prefer_root_subtype) && !has_potency) {
    stop("Objective rooting required: provide prefer_root_subtype or finite numeric potency_col (e.g., CytoTRACE2_Score).")
  }

  gdet <- Matrix::rowSums(cts > 0)
  keep_genes <- names(gdet)[gdet >= as.integer(min_cells_per_gene)]
  cts_use <- cts[keep_genes, , drop = FALSE]

  if (is.null(ordering_genes)) {
    gvar <- apply(log1p(as.matrix(cts_use)), 1, stats::var)
    order_genes <- names(sort(gvar, decreasing = TRUE))[seq_len(min(as.integer(n_order_genes), length(gvar)))]
  } else {
    order_genes <- intersect(as.character(ordering_genes), keep_genes)
  }
  stopifnot(length(order_genes) >= 30L)

  pd_df <- data.frame(
    cell_id = colnames(cts_use),
    subtype = as.character(md[[subtype_col]]),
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
  tryCatch({ cds <- BiocGenerics::estimateDispersions(cds) }, error = function(e) NULL)
  cds <- monocle::setOrderingFilter(cds, order_genes)

  set.seed(as.integer(seed))

  # Compatibility shim for igraph >= 2.2 where dfs(neimode=) became defunct (use mode=)
  if (utils::packageVersion("igraph") >= "2.2.0") {
    ns_m <- asNamespace("monocle")
    if (exists("extract_ddrtree_ordering", envir = ns_m, inherits = FALSE)) {
      fn <- get("extract_ddrtree_ordering", envir = ns_m)
      fn_txt <- paste(deparse(fn), collapse = "\n")
      if (grepl("neimode\\s*=", fn_txt)) {
        fn_fixed <- eval(parse(text = gsub("neimode\\s*=", "mode =", fn_txt)), envir = ns_m)
        environment(fn_fixed) <- ns_m
        utils::assignInNamespace("extract_ddrtree_ordering", fn_fixed, ns = "monocle")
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

  if (!is.null(prefer_root_subtype) && max(st_stats$frac_pref, na.rm = TRUE) > 0) {
    best_row <- st_stats[order(-st_stats$frac_pref, -st_stats$med_pot), ][1, ]
    root_rule <- paste0("highest_", prefer_root_subtype, "_fraction_then_potency")
  } else {
    best_row <- st_stats[order(-st_stats$med_pot), ][1, ]
    root_rule <- "highest_median_potency_score"
  }
  root_state <- best_row$State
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
  list(
    cds = cds,
    trajectory = traj_df,
    root_state = as.character(root_state),
    root_rule = root_rule,
    n_states = length(st_levels),
    n_cells = nrow(traj_df),
    n_order_genes = length(order_genes)
  )
}
