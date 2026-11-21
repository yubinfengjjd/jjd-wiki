#!/usr/bin/env Rscript
# Step 04: Native CellChat v2.2.0.9001 Inter-cellular Communication Inference directly from
# the Step 02 Seurat object (Fig 5A-bottom, Fig S5A-B, S5D) + Paper #1 native CellChat upgrade!

r_libs_env <- Sys.getenv("RWIKI_R_LIBS", unset = "")
if (nzchar(r_libs_env)) {
  .libPaths(c(strsplit(r_libs_env, .Platform$path.sep, fixed = TRUE)[[1]], .libPaths()))
}

suppressPackageStartupMessages({
  library(Matrix)
  library(Seurat)
  library(CellChat)
  library(dplyr)
  library(jsonlite)
})

set.seed(42)
options(Matrix.warnDeprecatedCoerce = 0L, warn = 0)
root <- Sys.getenv("PAPER_ROOT", unset = ".")
step2_dir <- file.path(root, "runs", "step02_malignant_trajectory_bulk")
out_dir <- file.path(root, "runs", "step04_cellchat_crosstalk")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

cat("[step04] Loading Step 02 Seurat object for native CellChat...\n")
seu <- readRDS(file.path(step2_dir, "seurat_step02_subtyped.rds"))
data.input <- GetAssayData(seu, layer = "data")
meta <- data.frame(
  group = as.character(seu$cell_type_lmic),
  row.names = colnames(seu),
  stringsAsFactors = FALSE
)
# Map Fibroblasts -> CAFs in tumor context matching paper Fig 5A
meta$group[meta$group == "Fibroblasts"] <- "CAFs"
# Keep groups with >= 10 cells
grp_tab <- table(meta$group)
keep_grps <- names(grp_tab)[grp_tab >= 10]
keep_cells <- rownames(meta)[meta$group %in% keep_grps]
data.input <- data.input[, keep_cells]
meta <- meta[keep_cells, , drop = FALSE]
cat("  CellChat groups:", paste(names(table(meta$group)), table(meta$group), sep = "=", collapse = ", "), "\n")

cellchat <- createCellChat(object = data.input, meta = meta, group.by = "group")
cellchat@DB <- subsetDB(CellChatDB.human, search = c("Secreted Signaling", "ECM-Receptor", "Cell-Cell Contact"))
cellchat <- subsetData(cellchat)
cellchat <- identifyOverExpressedGenes(cellchat, thresh.pc = 0.05, thresh.fc = 0.05, thresh.p = 0.1)
cellchat <- identifyOverExpressedInteractions(cellchat)
cat("  Overexpressed L-R interactions:", nrow(cellchat@LR$LRsig), "\n")

cat("[step04] Running computeCommunProb (nboot=50 for memory-safe speed)...\n")
cellchat <- computeCommunProb(cellchat, type = "triMean", raw.use = TRUE, nboot = 50, seed.use = 42L)
cellchat <- filterCommunication(cellchat, min.cells = 5)
cellchat <- computeCommunProbPathway(cellchat)
cellchat <- aggregateNet(cellchat)

df_net <- subsetCommunication(cellchat)
write.csv(df_net, file.path(out_dir, "cellchat_lr_communications.csv"), row.names = FALSE)
write.csv(as.data.frame(cellchat@net$count), file.path(out_dir, "cellchat_count_matrix.csv"))
write.csv(as.data.frame(cellchat@net$weight), file.path(out_dir, "cellchat_weight_matrix.csv"))

# Pathway-level summary & SEMA3 check
sema_hits <- df_net %>% filter(grepl("SEMA3|NRP1", interaction_name, ignore.case = TRUE) | grepl("SEMA3", pathway_name, ignore.case = TRUE))
write.csv(sema_hits, file.path(out_dir, "cellchat_sema3_hits.csv"), row.names = FALSE)

cat(sprintf("[step04] CellChat DONE: %d significant L-R edges across %d pathways (SEMA3/NRP1 hits: %d)\n",
            nrow(df_net), length(unique(df_net$pathway_name)), nrow(sema_hits)))

receipt <- list(
  step = "step04_cellchat_crosstalk",
  packages = list(CellChat = as.character(packageVersion("CellChat"))),
  n_cells = ncol(data.input),
  n_groups = length(keep_grps),
  n_lr_edges = nrow(df_net),
  n_pathways = length(unique(df_net$pathway_name)),
  n_sema3_hits = nrow(sema_hits)
)
write_json(receipt, file.path(out_dir, "receipt.json"), auto_unbox = TRUE, pretty = TRUE)
rm(list = ls()); gc(verbose = FALSE)
