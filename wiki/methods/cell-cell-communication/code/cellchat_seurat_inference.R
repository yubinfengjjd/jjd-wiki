# Native CellChat v2 end-to-end ligand-receptor communication probability inference from counts + labels.
# Upgrades Cai et al., 2026 & Li et al., JTM 2026 (Fig 5A/S5A-D).

run_cellchat_inference <- function(counts_mat, col_data, group_col = "cell_type", nboot = 20L, min_cells = 5L, seed = 42L) {
  if (!requireNamespace("CellChat", quietly = TRUE)) stop("Missing required R package: CellChat")
  if (!requireNamespace("Matrix", quietly = TRUE)) stop("Missing required R package: Matrix")
  options(Matrix.warnDeprecatedCoerce = 0L)
  counts_mat <- as.matrix(counts_mat)
  lib <- pmax(colSums(counts_mat), 1)
  norm_mat <- Matrix::Matrix(log1p(t(t(counts_mat) / lib * 10000)), sparse = TRUE)
  meta <- data.frame(group = as.character(col_data[[group_col]]), row.names = colnames(norm_mat), stringsAsFactors = FALSE)
  cc <- suppressMessages(CellChat::createCellChat(object = norm_mat, meta = meta, group.by = "group"))
  cc@DB <- CellChat::subsetDB(CellChat::CellChatDB.human, search = c("Secreted Signaling", "ECM-Receptor", "Cell-Cell Contact"))
  cc <- CellChat::subsetData(cc)
  cc <- suppressMessages(CellChat::identifyOverExpressedGenes(cc, thresh.pc = 0.05, thresh.fc = 0.05, thresh.p = 0.2))
  cc <- suppressMessages(CellChat::identifyOverExpressedInteractions(cc))
  cc <- suppressMessages(CellChat::computeCommunProb(cc, type = "triMean", raw.use = TRUE, nboot = as.integer(nboot), seed.use = as.integer(seed)))
  cc <- suppressMessages(CellChat::filterCommunication(cc, min.cells = as.integer(min_cells)))
  cc <- suppressMessages(CellChat::computeCommunProbPathway(cc))
  cc <- suppressMessages(CellChat::aggregateNet(cc))
  df_net <- CellChat::subsetCommunication(cc)
  list(edges = df_net, count_matrix = as.data.frame(cc@net$count), weight_matrix = as.data.frame(cc@net$weight))
}
