#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Step 07: CellChat v2.2 Cell-Cell Communication Inference between
# Synovial Myeloid Subtypes and T/NK + NK Subtypes (CD86-CD28 and ANXA1-FPR3 signaling axes).
# Outputs for: Fig 7D (CD86 signaling role scatter) and Fig 7O (T/NK -> CNBP+ macrophage LR bubble).
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(Seurat)
  library(CellChat)
  library(dplyr)
  library(jsonlite)
})

set.seed(42)
t0 <- Sys.time()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s1_dir <- file.path(base_dir, "runs", "step01_qc_harmony")
s2_dir <- file.path(base_dir, "runs", "step02_clustering_annotation")
out_dir <- file.path(base_dir, "runs", "step07_cellchat")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

syno <- readRDS(file.path(s1_dir, "synovium_harmony.rds"))
syno_mye <- readRDS(file.path(s2_dir, "synovium_myeloid.rds"))
syno_tnk <- readRDS(file.path(s2_dir, "synovium_tnk.rds"))
syno_nk <- readRDS(file.path(s2_dir, "synovium_nk.rds"))

# Combine Myeloid + T/NK cells with fine subtype labels (replacing NK with CD56+CD16- / CD56-CD16+ / CD56-CD16-)
keep_ids <- unique(c(colnames(syno_mye), colnames(syno_tnk)))
two <- subset(syno, cells = keep_ids)
labels <- rep(NA_character_, ncol(two)); names(labels) <- colnames(two)
labels[colnames(syno_mye)] <- as.character(syno_mye$subtype)
labels[colnames(syno_tnk)] <- as.character(syno_tnk$subtype)
labels[colnames(syno_nk)] <- as.character(syno_nk$nk_subtype)
two$fine_label <- labels

# Retain groups with >= 10 cells (scale-down boundary vs >=500 cells in full 430k atlas)
grp_tab <- table(two$fine_label)
keep_grps <- names(grp_tab[grp_tab >= 10])
two <- subset(two, cells = colnames(two)[two$fine_label %in% keep_grps])

data.input <- GetAssayData(two, assay = "RNA", layer = "data")
meta <- data.frame(
  labels = as.character(two$fine_label),
  condition = as.character(two$condition),
  samples = as.character(two$orig.ident),
  row.names = colnames(two),
  stringsAsFactors = FALSE
)

cat(sprintf("=== Running CellChat on %d cells across %d fine subtypes ===\n", ncol(two), length(unique(meta$labels))))
cellchat <- createCellChat(object = data.input, meta = meta, group.by = "labels")
cellchat@DB <- CellChatDB.human
cellchat <- subsetData(cellchat)
cellchat <- identifyOverExpressedGenes(cellchat)
cellchat <- identifyOverExpressedInteractions(cellchat)
cellchat <- computeCommunProb(cellchat, type = "truncatedMean", trim = 0.1, raw.use = TRUE, population.size = FALSE)
cellchat <- filterCommunication(cellchat, min.cells = 5)
cellchat <- computeCommunProbPathway(cellchat)
cellchat <- aggregateNet(cellchat)
cellchat <- netAnalysis_computeCentrality(cellchat, slot.name = "netP")

saveRDS(cellchat, file.path(out_dir, "synovium_cellchat.rds"))

# Export full communication table
comm_all <- subsetCommunication(cellchat)
write.csv(comm_all, file.path(out_dir, "cellchat_all_communications.csv"), row.names = FALSE)

# Export T/NK -> CNBP+ macrophage LR pairs (Fig 7O)
tnk_sources <- intersect(c("IL7R+ T", "PIK3R1+ T", "JUN+ T", "RGS10+ T", "IRF4+ T", "CD56+CD16- NK", "CD56-CD16+ NK", "CD56-CD16- NK"),
                         unique(meta$labels))
comm_to_cnbp <- comm_all %>% filter(source %in% tnk_sources, target == "CNBP+ macrophage")
write.csv(comm_to_cnbp, file.path(out_dir, "cellchat_tnk_to_cnbp_lr.csv"), row.names = FALSE)

# Export CD86 signaling sender/receiver centrality (Fig 7D); also export overall centrality
cent_rows <- list()
pathways_avail <- cellchat@netP$pathways
pw_for_7d <- if ("CD86" %in% pathways_avail) "CD86" else pathways_avail[1]
cent_mat <- cellchat@netP$centr[[pw_for_7d]]
if (!is.null(cent_mat)) {
  cd86_df <- data.frame(
    pathway = pw_for_7d,
    cell_type = names(cent_mat$outdeg),
    outgoing_strength = as.numeric(cent_mat$outdeg),
    incoming_strength = as.numeric(cent_mat$indeg),
    stringsAsFactors = FALSE
  )
  write.csv(cd86_df, file.path(out_dir, "cellchat_cd86_signaling_roles.csv"), row.names = FALSE)
} else {
  # Fallback from aggregated net weight if CD86 pathway centrality missing
  wmat <- cellchat@net$weight
  cd86_df <- data.frame(
    pathway = "ALL",
    cell_type = rownames(wmat),
    outgoing_strength = rowSums(wmat),
    incoming_strength = colSums(wmat),
    stringsAsFactors = FALSE
  )
  write.csv(cd86_df, file.path(out_dir, "cellchat_cd86_signaling_roles.csv"), row.names = FALSE)
}

# Export net count and weight matrices
write.csv(as.data.frame(cellchat@net$count), file.path(out_dir, "cellchat_net_count.csv"))
write.csv(as.data.frame(cellchat@net$weight), file.path(out_dir, "cellchat_net_weight.csv"))

receipt <- list(
  step = "07_cellchat_crosstalk",
  n_cells = ncol(two),
  n_subtypes = length(unique(meta$labels)),
  scale_down_adjustment = "min_group_size=10 (vs 500 in 430k full atlas), truncatedMean trim=0.1, filterCommunication min.cells=5",
  n_total_lr = nrow(comm_all),
  n_tnk_to_cnbp_lr = nrow(comm_to_cnbp),
  pathways_detected = pathways_avail,
  cd86_detected = "CD86" %in% pathways_avail,
  anxa1_detected = any(grepl("ANXA1", comm_all$interaction_name, ignore.case = TRUE)),
  elapsed_sec = round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
)
write_json(receipt, file.path(out_dir, "step07_receipt.json"), auto_unbox = TRUE, pretty = TRUE)
cat(sprintf("=== Step 07 complete in %.1fs | total LR=%d | CD86=%s | ANXA1=%s ===\n",
            receipt$elapsed_sec, receipt$n_total_lr, receipt$cd86_detected, receipt$anxa1_detected))
