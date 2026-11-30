# Native CellChat v2 end-to-end ligand-receptor communication probability inference from counts + labels.
# Backward-compatible upgrade (Cai et al., 2026 & Li et al., JTM 2026):
#   - Default preserves legacy 3-category subset & list return
#   - db_categories = "all" uses full CellChatDB.human (3,233 pairs, incl. Non-protein Signaling)
#   - return_object = TRUE persists native reloadable CellChat S4 object (with @netP) in result$object

run_cellchat_inference <- function(counts_mat, col_data, group_col = "cell_type",
                                   nboot = 20L, min_cells = 5L, seed = 42L,
                                   db_categories = c("Secreted Signaling", "ECM-Receptor", "Cell-Cell Contact"),
                                   return_object = FALSE) {
  if (!requireNamespace("CellChat", quietly = TRUE)) stop("Missing required R package: CellChat")
  if (!requireNamespace("Matrix", quietly = TRUE)) stop("Missing required R package: Matrix")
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
  meta <- data.frame(group = as.character(col_data[[group_col]]), row.names = colnames(norm_mat), stringsAsFactors = FALSE)
  cc <- suppressMessages(CellChat::createCellChat(object = norm_mat, meta = meta, group.by = "group"))
  if (identical(db_categories, "all") || is.null(db_categories)) {
    cc@DB <- CellChat::CellChatDB.human
  } else {
    cc@DB <- CellChat::subsetDB(CellChat::CellChatDB.human, search = db_categories)
  }
  cc <- CellChat::subsetData(cc)
  cc <- suppressMessages(CellChat::identifyOverExpressedGenes(cc, thresh.pc = 0.05, thresh.fc = 0.05, thresh.p = 0.2))
  cc <- suppressMessages(CellChat::identifyOverExpressedInteractions(cc))
  cc <- suppressMessages(CellChat::computeCommunProb(cc, type = "triMean", raw.use = TRUE, nboot = as.integer(nboot), seed.use = as.integer(seed)))
  cc <- suppressMessages(CellChat::filterCommunication(cc, min.cells = as.integer(min_cells)))
  cc <- suppressMessages(CellChat::computeCommunProbPathway(cc))
  cc <- suppressMessages(CellChat::aggregateNet(cc))
  df_net <- CellChat::subsetCommunication(cc)
  out <- list(edges = df_net, count_matrix = as.data.frame(cc@net$count), weight_matrix = as.data.frame(cc@net$weight))
  if (isTRUE(return_object)) out$object <- cc
  out
}
