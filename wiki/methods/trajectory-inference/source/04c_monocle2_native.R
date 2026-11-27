#!/usr/bin/env Rscript
## ============================================================================
## pmc13788201 · Step 04c — Native Monocle 2 (DDRTree) pseudotime trajectories
## npj Precis Oncol (2026) 10:452 — Fig. 2J-K (Epithelial) & Fig. 3M-N (Macrophage)
##
## Reuses saved data_small/step04_epi_annotated.rds,
## data_small/step05_myeloid_annotated.rds, and
## data_small/fig03/fig03_macro_trajectory.tsv (CytoTRACE2 scores) to construct
## genuine native Monocle 2 CellDataSet trajectories via:
##   newCellDataSet -> estimateSizeFactors -> estimateDispersions ->
##   setOrderingFilter -> reduceDimension(reduction_method = "DDRTree") ->
##   orderCells (rooted by nTFCs / highest median CytoTRACE2_Score).
## ============================================================================

.rwiki_libs <- strsplit(Sys.getenv("RWIKI_R_LIBS", ""), .Platform$path.sep, fixed = TRUE)[[1]]
.rwiki_libs <- .rwiki_libs[nzchar(.rwiki_libs)]
if (length(.rwiki_libs) > 0L) .libPaths(c(.rwiki_libs, .libPaths()))
set.seed(42)

suppressPackageStartupMessages({
  library(Seurat)
  library(SeuratObject)
  library(Matrix)
  library(monocle)
  library(DDRTree)
  library(igraph)
  library(data.table)
  library(jsonlite)
})

T0 <- Sys.time()

.resolve_paper_root <- function() {
  env_root <- Sys.getenv("PAPER_ROOT", "")
  if (nzchar(env_root)) return(normalizePath(env_root, winslash = "/", mustWork = FALSE))
  fa <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
  if (length(fa) > 0L) return(normalizePath(file.path(dirname(sub("^--file=", "", fa[1])), ".."), winslash = "/", mustWork = FALSE))
  normalizePath(".", winslash = "/", mustWork = FALSE)
}

PROJ <- .resolve_paper_root()
DSM  <- file.path(PROJ, "data_small")
FIG2 <- file.path(DSM, "fig02")
FIG3 <- file.path(DSM, "fig03")
RUNS <- file.path(PROJ, "runs")
for (d in c(FIG2, FIG3, RUNS)) dir.create(d, recursive = TRUE, showWarnings = FALSE)

msg <- function(...) message(sprintf("[%s] %s", format(Sys.time(), "%H:%M:%S"), sprintf(...)))

run_monocle2_ddrtree <- function(seu, subtype_col, cluster_col, cyto_vec,
                                 prefer_root_subtype = NULL,
                                 extra_genes = character(0),
                                 n_order_genes = 1500L,
                                 label = "object") {
  seu <- suppressWarnings(tryCatch(SeuratObject::JoinLayers(seu), error = function(e) seu))
  cts <- LayerData(seu, assay = "RNA", layer = "counts")
  dmat <- LayerData(seu, assay = "RNA", layer = "data")

  ## Keep genes expressed in >= 10 cells to avoid numerical instability in DDRTree
  gene_det <- Matrix::rowSums(cts > 0)
  keep_genes <- names(gene_det)[gene_det >= 10L]
  cts_use <- cts[keep_genes, , drop = FALSE]

  ## Ordering genes: Seurat HVGs intersected with expressed genes
  hvgs <- VariableFeatures(seu)
  if (length(hvgs) < 200L) {
    seu <- FindVariableFeatures(seu, nfeatures = 2000, verbose = FALSE)
    hvgs <- VariableFeatures(seu)
  }
  order_genes <- intersect(hvgs, keep_genes)
  if (length(order_genes) > n_order_genes) order_genes <- order_genes[seq_len(n_order_genes)]
  stopifnot(length(order_genes) >= 100L)

  pd_df <- data.frame(
    cell_id = colnames(cts_use),
    subtype = as.character(seu@meta.data[[subtype_col]]),
    cluster = as.character(seu@meta.data[[cluster_col]]),
    tissue_group = as.character(seu@meta.data$tissue_group),
    ln_status = as.character(seu@meta.data$ln_status),
    patient_id = as.character(seu@meta.data$patient_id),
    sample_id = as.character(seu@meta.data$sample_id),
    CytoTRACE2_Score = as.numeric(cyto_vec[colnames(cts_use)]),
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

  msg("[%s] Building CellDataSet: %d genes x %d cells (%d ordering genes)",
      label, nrow(cts_use), ncol(cts_use), length(order_genes))
  cds <- monocle::newCellDataSet(
    cts_use,
    phenoData = pd,
    featureData = fd,
    lowerDetectionLimit = 0.5,
    expressionFamily = VGAM::negbinomial.size()
  )
  cds <- BiocGenerics::estimateSizeFactors(cds)
  disp_ok <- tryCatch({
    cds <- BiocGenerics::estimateDispersions(cds)
    TRUE
  }, error = function(e) {
    msg("[%s] estimateDispersions warning (%s); proceeding with explicit Seurat HVG ordering filter",
        label, conditionMessage(e))
    FALSE
  })
  cds <- monocle::setOrderingFilter(cds, order_genes)

  msg("[%s] Running reduceDimension(reduction_method = 'DDRTree')...", label)
  set.seed(42)
  cds <- monocle::reduceDimension(
    cds,
    max_components = 2,
    reduction_method = "DDRTree",
    norm_method = "log",
    pseudo_expr = 1,
    verbose = FALSE
  )
  msg("[%s] Running initial orderCells()...", label)
  cds <- monocle::orderCells(cds)

  ## Root selection: prefer state with highest fraction of prefer_root_subtype (e.g., nTFCs),
  ## otherwise highest median CytoTRACE2_Score
  st_vec <- as.character(Biobase::pData(cds)$State)
  st_levels <- sort(unique(st_vec))
  st_stats <- do.call(rbind, lapply(st_levels, function(s) {
    ix <- st_vec == s
    frac_pref <- if (!is.null(prefer_root_subtype)) {
      mean(Biobase::pData(cds)$subtype[ix] == prefer_root_subtype, na.rm = TRUE)
    } else {
      0
    }
    med_cyto <- stats::median(Biobase::pData(cds)$CytoTRACE2_Score[ix], na.rm = TRUE)
    data.frame(State = s, n_cells = sum(ix), frac_pref = frac_pref,
               med_cyto = med_cyto, stringsAsFactors = FALSE)
  }))

  if (!is.null(prefer_root_subtype) && max(st_stats$frac_pref, na.rm = TRUE) > 0) {
    best_row <- st_stats[order(-st_stats$frac_pref, -st_stats$med_cyto), ][1, ]
    root_rule <- paste0("highest_", prefer_root_subtype, "_fraction_then_CytoTRACE2")
  } else {
    best_row <- st_stats[order(-st_stats$med_cyto), ][1, ]
    root_rule <- "highest_median_CytoTRACE2"
  }
  root_state <- best_row$State
  msg("[%s] Re-rooting trajectory at State %s (%s; n=%d, frac_pref=%.3f, med_cyto=%.4f)",
      label, root_state, root_rule, best_row$n_cells, best_row$frac_pref, best_row$med_cyto)
  cds <- monocle::orderCells(cds, root_state = root_state)

  ## Verify plot_cell_trajectory works natively on the returned CellDataSet
  plt_test <- monocle::plot_cell_trajectory(cds, color_by = "Pseudotime")
  stopifnot(inherits(plt_test, "ggplot"))

  ## Extract DDRTree coordinates, MST backbone edges, and branch points
  S_mat <- t(monocle::reducedDimS(cds))
  K_mat <- t(monocle::reducedDimK(cds))
  colnames(S_mat) <- c("DDRTree_1", "DDRTree_2")
  colnames(K_mat) <- c("DDRTree_1", "DDRTree_2")

  mst <- monocle::minSpanningTree(cds)
  edf <- igraph::as_data_frame(mst, what = "edges")
  edf$x_from <- K_mat[edf$from, 1]
  edf$y_from <- K_mat[edf$from, 2]
  edf$x_to   <- K_mat[edf$to, 1]
  edf$y_to   <- K_mat[edf$to, 2]
  bpts <- cds@auxOrderingData[[cds@dim_reduce_type]]$branch_points
  bpts <- if (is.null(bpts)) character(0) else as.character(bpts)
  edf$from_is_branch <- edf$from %in% bpts
  edf$to_is_branch   <- edf$to %in% bpts

  pdat <- Biobase::pData(cds)
  coords_df <- data.frame(
    cell_id = rownames(pdat),
    subtype = as.character(pdat$subtype),
    cluster = as.character(pdat$cluster),
    tissue_group = as.character(pdat$tissue_group),
    ln_status = as.character(pdat$ln_status),
    patient_id = as.character(pdat$patient_id),
    sample_id = as.character(pdat$sample_id),
    DDRTree_1 = as.numeric(S_mat[rownames(pdat), 1]),
    DDRTree_2 = as.numeric(S_mat[rownames(pdat), 2]),
    State = as.character(pdat$State),
    Pseudotime = as.numeric(pdat$Pseudotime),
    CytoTRACE2_Score = as.numeric(pdat$CytoTRACE2_Score),
    root_state = as.character(root_state),
    stringsAsFactors = FALSE
  )
  for (g in intersect(extra_genes, rownames(dmat))) {
    coords_df[[g]] <- as.numeric(dmat[g, coords_df$cell_id])
  }

  rho_cyto <- suppressWarnings(stats::cor(coords_df$Pseudotime, coords_df$CytoTRACE2_Score,
                                          method = "spearman", use = "complete.obs"))
  msg("[%s] DONE: %d states, %d branch points, Pseudotime [%.3f, %.3f], Spearman(PT, CytoTRACE2)=%.3f",
      label, length(unique(coords_df$State)), length(bpts),
      min(coords_df$Pseudotime, na.rm = TRUE), max(coords_df$Pseudotime, na.rm = TRUE), rho_cyto)

  list(
    cds = cds,
    coords = coords_df,
    edges = edf,
    summary = list(
      n_cells = nrow(coords_df),
      n_genes_cds = nrow(cts_use),
      n_ordering_genes = length(order_genes),
      estimate_dispersions_ok = disp_ok,
      n_states = length(unique(coords_df$State)),
      state_counts = as.list(table(coords_df$State)),
      n_branch_points = length(bpts),
      branch_point_nodes = bpts,
      root_state = as.character(root_state),
      root_rule = root_rule,
      pseudotime_range = range(coords_df$Pseudotime, na.rm = TRUE),
      spearman_pt_vs_cytotrace2 = rho_cyto,
      plot_cell_trajectory_verified = TRUE
    )
  )
}

## ============================================================================
## 1. Epithelial trajectory (Fig. 2J-K)
## ============================================================================
msg("Loading step04_epi_annotated.rds...")
epi <- readRDS(file.path(DSM, "step04_epi_annotated.rds"))
epi_cyto <- setNames(as.numeric(epi$CytoTRACE2_Score), colnames(epi))
epi_res <- run_monocle2_ddrtree(
  seu = epi,
  subtype_col = "epi_subtype",
  cluster_col = "epi_cluster",
  cyto_vec = epi_cyto,
  prefer_root_subtype = "nTFCs",
  extra_genes = c("CD44", "CAV1", "EPCAM", "TM4SF1", "TFF3", "TPO"),
  n_order_genes = 1500L,
  label = "Epithelial_Fig2"
)
saveRDS(epi_res$cds, file.path(FIG2, "fig02_monocle2_epi_cds.rds"))
data.table::fwrite(epi_res$coords, file.path(FIG2, "fig02_monocle2_epi_coords.tsv"), sep = "\t", quote = FALSE)
data.table::fwrite(epi_res$edges, file.path(FIG2, "fig02_monocle2_epi_mst_edges.tsv"), sep = "\t", quote = FALSE)
epi_summary <- epi_res$summary
rm(epi, epi_res); gc(verbose = FALSE)

## ============================================================================
## 2. Macrophage trajectory (Fig. 3M-N: 4 macrophage subtypes)
## ============================================================================
msg("Loading step05_myeloid_annotated.rds + fig03_macro_trajectory.tsv...")
mye <- readRDS(file.path(DSM, "step05_myeloid_annotated.rds"))
MACRO_SUBTYPES <- c("SPP1+ TAM", "C1Q+ TAM", "APOC1+ TAM", "Cycling Mye")
mac <- subset(mye, cells = colnames(mye)[as.character(mye$mye_subtype) %in% MACRO_SUBTYPES])
rm(mye); gc(verbose = FALSE)

mtraj <- as.data.frame(data.table::fread(file.path(FIG3, "fig03_macro_trajectory.tsv")))
mac_cyto <- setNames(as.numeric(mtraj$cytotrace2), mtraj$cell_id)

mac_res <- run_monocle2_ddrtree(
  seu = mac,
  subtype_col = "mye_subtype",
  cluster_col = "mye_cluster",
  cyto_vec = mac_cyto,
  prefer_root_subtype = NULL,
  extra_genes = c("SPP1", "C1QC", "APOC1", "MKI67", "CD44", "VEGFA"),
  n_order_genes = 1500L,
  label = "Macrophage_Fig3"
)
saveRDS(mac_res$cds, file.path(FIG3, "fig03_monocle2_macro_cds.rds"))
data.table::fwrite(mac_res$coords, file.path(FIG3, "fig03_monocle2_macro_coords.tsv"), sep = "\t", quote = FALSE)
data.table::fwrite(mac_res$edges, file.path(FIG3, "fig03_monocle2_macro_mst_edges.tsv"), sep = "\t", quote = FALSE)
mac_summary <- mac_res$summary
rm(mac, mac_res); gc(verbose = FALSE)

## ============================================================================
## 3. Receipt
## ============================================================================
receipt <- list(
  step = "04c_monocle2_native",
  generated_at = as.character(Sys.time()),
  runtime_minutes = as.numeric(difftime(Sys.time(), T0, units = "mins")),
  seed = 42L,
  engine = paste0("monocle ", as.character(packageVersion("monocle")), " + DDRTree ", as.character(packageVersion("DDRTree"))),
  epithelial = epi_summary,
  macrophage = mac_summary,
  outputs = c(
    "data_small/fig02/fig02_monocle2_epi_cds.rds",
    "data_small/fig02/fig02_monocle2_epi_coords.tsv",
    "data_small/fig02/fig02_monocle2_epi_mst_edges.tsv",
    "data_small/fig03/fig03_monocle2_macro_cds.rds",
    "data_small/fig03/fig03_monocle2_macro_coords.tsv",
    "data_small/fig03/fig03_monocle2_macro_mst_edges.tsv"
  )
)
jsonlite::write_json(receipt, file.path(RUNS, "step04c_monocle2_receipt.json"),
                     auto_unbox = TRUE, pretty = TRUE)
msg("done -> runs/step04c_monocle2_receipt.json")
