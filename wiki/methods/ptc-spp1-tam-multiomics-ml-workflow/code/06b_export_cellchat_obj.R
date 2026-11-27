#!/usr/bin/env Rscript
## ============================================================================
## pmc13788201 · Step 06b — Export native CellChat S4 objects (Fig. 4A-D)
##
## Reuses frozen step04_epi_annotated.rds + step05_myeloid_annotated.rds with
## identical parameters/seed (42) as src/06_cellchat_crosstalk.R (WITHOUT
## modifying any frozen TSV), saves native CellChat objects for direct
## CellChat::netVisual_circle() / netVisual_bubble() consumption:
##   - data_small/fig04/fig04_cellchat_list.rds   (list: Tumor(LN-), Tumor(LN+))
##   - data_small/fig04/fig04_cellchat_merged.rds (mergeCellChat object)
##   - runs/step06b_cellchat_obj_receipt.json
## ============================================================================

.rwiki_libs <- strsplit(Sys.getenv("RWIKI_R_LIBS", ""), .Platform$path.sep, fixed = TRUE)[[1]]
.rwiki_libs <- .rwiki_libs[nzchar(.rwiki_libs)]
if (length(.rwiki_libs) > 0L) .libPaths(c(.rwiki_libs, .libPaths()))
set.seed(42)

suppressPackageStartupMessages({
  library(Seurat)
  library(Matrix)
  library(dplyr)
  library(data.table)
  library(jsonlite)
  library(CellChat)
})

T0 <- Sys.time()

.resolve_paper_root <- function() {
  env_root <- Sys.getenv("PAPER_ROOT", "")
  if (nzchar(env_root)) return(normalizePath(env_root, winslash = "/", mustWork = FALSE))
  fa <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
  if (length(fa) > 0L) return(normalizePath(file.path(dirname(sub("^--file=", "", fa[1])), ".."), winslash = "/", mustWork = FALSE))
  normalizePath(".", winslash = "/", mustWork = FALSE)
}

ROOT <- .resolve_paper_root()
DSM  <- file.path(ROOT, "data_small")
RUNS <- file.path(ROOT, "runs")
FIG  <- file.path(DSM, "fig04")
dir.create(FIG, showWarnings = FALSE, recursive = TRUE)
dir.create(RUNS, showWarnings = FALSE, recursive = TRUE)

MACRO_SUBTYPES <- c("SPP1+ TAM", "C1Q+ TAM", "APOC1+ TAM", "Cycling Mye")
LN_GROUPS <- c("Tumor(LN-)", "Tumor(LN+)")
MIN_CELLS <- 10L

msg <- function(...) message(sprintf("[%s] %s", format(Sys.time(), "%H:%M:%S"), sprintf(...)))

epi <- readRDS(file.path(DSM, "step04_epi_annotated.rds"))
mye <- readRDS(file.path(DSM, "step05_myeloid_annotated.rds"))
epi <- JoinLayers(epi); mye <- JoinLayers(mye)

epi_keep <- colnames(epi)[as.character(epi$epi_subtype) != "nTFCs"]
mac_keep <- colnames(mye)[as.character(mye$mye_subtype) %in% MACRO_SUBTYPES]

cts_m <- LayerData(mye, assay = "RNA", layer = "counts")
spp1_counts <- cts_m["SPP1", mac_keep, drop = TRUE]
tam_group <- ifelse(spp1_counts > 0, "SPP1+ TAM", "SPP1- TAM")
cell_group <- c(
  setNames(as.character(epi$epi_subtype)[match(epi_keep, colnames(epi))], epi_keep),
  setNames(tam_group, mac_keep)
)

comb <- merge(epi[, epi_keep], y = mye[, mac_keep])
comb <- JoinLayers(comb)
comb$cell_group <- cell_group[colnames(comb)]
comb$ln_group <- ifelse(as.character(comb$tissue_group) %in% LN_GROUPS,
                        as.character(comb$tissue_group), NA_character_)
rm(epi, mye, cts_m); gc(verbose = FALSE)

CellChatDB <- CellChatDB.human
run_cellchat <- function(grp) {
  cells <- colnames(comb)[!is.na(comb$ln_group) & comb$ln_group == grp]
  obj <- comb[, cells]
  data.input <- LayerData(obj, assay = "RNA", layer = "data")
  meta <- data.frame(labels = obj$cell_group, row.names = cells)
  cc <- CellChat::createCellChat(object = data.input, meta = meta, group.by = "labels")
  cc@DB <- CellChatDB
  cc <- CellChat::subsetData(cc)
  cc <- CellChat::identifyOverExpressedGenes(cc)
  cc <- CellChat::identifyOverExpressedInteractions(cc)
  cc <- CellChat::computeCommunProb(cc, type = "triMean", population.size = TRUE)
  cc <- CellChat::filterCommunication(cc, min.cells = MIN_CELLS)
  cc <- CellChat::computeCommunProbPathway(cc)
  cc <- CellChat::aggregateNet(cc)
  cc
}

cc_objs <- list()
for (grp in LN_GROUPS) {
  msg("Running CellChat for %s...", grp)
  cc_objs[[grp]] <- run_cellchat(grp)
}
rm(comb); gc(verbose = FALSE)

## Reconcile against frozen fig04_cellchat_*.tsv tables
ref_cnt <- as.data.frame(data.table::fread(file.path(FIG, "fig04_cellchat_net_counts.tsv")))
ref_wt  <- as.data.frame(data.table::fread(file.path(FIG, "fig04_cellchat_net_weights.tsv")))
ref_f   <- as.data.frame(data.table::fread(file.path(FIG, "fig04_cellchat_lr_tm4sf1_to_spp1.tsv")))
ref_r   <- as.data.frame(data.table::fread(file.path(FIG, "fig04_cellchat_lr_spp1_to_tm4sf1.tsv")))

new_cnt <- do.call(rbind, lapply(LN_GROUPS, function(grp) {
  cm <- cc_objs[[grp]]@net$count
  data.frame(sender = rep(rownames(cm), ncol(cm)),
             receiver = rep(colnames(cm), each = nrow(cm)),
             n_interactions = as.vector(cm), ln_group = grp, stringsAsFactors = FALSE)
}))
new_wt <- do.call(rbind, lapply(LN_GROUPS, function(grp) {
  wm <- cc_objs[[grp]]@net$weight
  data.frame(sender = rep(rownames(wm), ncol(wm)),
             receiver = rep(colnames(wm), each = nrow(wm)),
             weight = as.vector(wm), ln_group = grp, stringsAsFactors = FALSE)
}))
new_f <- do.call(rbind, lapply(LN_GROUPS, function(grp) {
  d <- CellChat::subsetCommunication(cc_objs[[grp]], sources.use = "TM4SF1+ Malig", targets.use = "SPP1+ TAM")
  d$ln_group <- grp; d
}))
new_r <- do.call(rbind, lapply(LN_GROUPS, function(grp) {
  d <- CellChat::subsetCommunication(cc_objs[[grp]], sources.use = "SPP1+ TAM", targets.use = "TM4SF1+ Malig")
  d$ln_group <- grp; d
}))

m_cnt <- merge(ref_cnt, new_cnt, by = c("ln_group", "sender", "receiver"), suffixes = c("_ref", "_new"))
m_wt  <- merge(ref_wt,  new_wt,  by = c("ln_group", "sender", "receiver"), suffixes = c("_ref", "_new"))
max_dcnt <- max(abs(m_cnt$n_interactions_ref - m_cnt$n_interactions_new))
max_dwt  <- max(abs(m_wt$weight_ref - m_wt$weight_new))

m_f <- merge(ref_f[, c("ln_group", "interaction_name", "prob", "pval")],
             new_f[, c("ln_group", "interaction_name", "prob", "pval")],
             by = c("ln_group", "interaction_name"), suffixes = c("_ref", "_new"))
m_r <- merge(ref_r[, c("ln_group", "interaction_name", "prob", "pval")],
             new_r[, c("ln_group", "interaction_name", "prob", "pval")],
             by = c("ln_group", "interaction_name"), suffixes = c("_ref", "_new"))
max_df <- max(abs(m_f$prob_ref - m_f$prob_new))
max_dr <- max(abs(m_r$prob_ref - m_r$prob_new))

msg("Reconciliation vs frozen TSVs: max|dCount|=%.3e, max|dWeight|=%.3e, TM4->SPP1 rows=%d/%d (max|dProb|=%.3e), SPP1->TM4 rows=%d/%d (max|dProb|=%.3e)",
    max_dcnt, max_dwt, nrow(new_f), nrow(ref_f), max_df, nrow(new_r), nrow(ref_r), max_dr)

cc_merged <- CellChat::mergeCellChat(cc_objs, add.names = LN_GROUPS)

out_list   <- file.path(FIG, "fig04_cellchat_list.rds")
out_merged <- file.path(FIG, "fig04_cellchat_merged.rds")
saveRDS(cc_objs, out_list)
saveRDS(cc_merged, out_merged)
msg("Saved %s (%.2f MB) and %s (%.2f MB)",
    basename(out_list), file.info(out_list)$size / 1e6,
    basename(out_merged), file.info(out_merged)$size / 1e6)

receipt <- list(
  step = "06b_export_cellchat_obj",
  generated_at = as.character(Sys.time()),
  runtime_minutes = as.numeric(difftime(Sys.time(), T0, units = "mins")),
  seed = 42L,
  engine = paste0("CellChat ", as.character(packageVersion("CellChat"))),
  groups = LN_GROUPS,
  reconciliation_vs_frozen_tsv = list(
    max_abs_diff_net_count = max_dcnt,
    max_abs_diff_net_weight = max_dwt,
    lr_tm4sf1_to_spp1_rows_new = nrow(new_f),
    lr_tm4sf1_to_spp1_rows_ref = nrow(ref_f),
    lr_tm4sf1_to_spp1_max_abs_diff_prob = max_df,
    lr_spp1_to_tm4sf1_rows_new = nrow(new_r),
    lr_spp1_to_tm4sf1_rows_ref = nrow(ref_r),
    lr_spp1_to_tm4sf1_max_abs_diff_prob = max_dr
  ),
  file_sizes_bytes = list(
    fig04_cellchat_list_rds = as.integer(file.info(out_list)$size),
    fig04_cellchat_merged_rds = as.integer(file.info(out_merged)$size)
  ),
  outputs = c(
    "data_small/fig04/fig04_cellchat_list.rds",
    "data_small/fig04/fig04_cellchat_merged.rds"
  )
)
jsonlite::write_json(receipt, file.path(RUNS, "step06b_cellchat_obj_receipt.json"),
                     auto_unbox = TRUE, pretty = TRUE)
msg("done -> runs/step06b_cellchat_obj_receipt.json")
