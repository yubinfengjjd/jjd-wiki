#!/usr/bin/env Rscript
# Item #133 Stage 5 T2 Surgical Closure (B5):
# Strictly homogeneous CellChat v2 rerun using the EXACT Wave-2 synovium_harmony_full.rds,
# syn_mye_full.rds, and syn_tnk_full.rds matched to s11_tnk_lineage_verification.tsv.
# Zero hardcoded paths: uses WORK_ROOT env var or current working directory.

suppressPackageStartupMessages({
  library(Seurat)
  library(Matrix)
  library(data.table)
  library(jsonlite)
  library(CellChat)
  library(future)
})

options(future.globals.maxSize = 32 * 1024^3)
set.seed(42)

WORK_ROOT <- Sys.getenv("WORK_ROOT", unset = getwd())
FULL_DIR  <- file.path(WORK_ROOT, "atlas_full")
OUT_DIR   <- file.path(WORK_ROOT, "transfer_wave2")
dir.create(OUT_DIR, recursive = TRUE, showWarnings = FALSE)

sha256_file <- function(p) {
  if (requireNamespace("digest", quietly = TRUE)) {
    return(unname(digest::digest(file = p, algo = "sha256")))
  }
  if (requireNamespace("openssl", quietly = TRUE)) {
    con <- file(p, "rb"); on.exit(close(con), add = TRUE)
    return(as.character(openssl::sha256(con)))
  }
  stop("Neither digest nor openssl available for SHA-256 computation")
}

get_layer <- function(seu, layer = "data") {
  if (inherits(seu[["RNA"]], "Assay5")) LayerData(seu, assay = "RNA", layer = layer)
  else GetAssayData(seu, assay = "RNA", slot = layer)
}

p_all <- file.path(FULL_DIR, "synovium_harmony_full.rds")
p_mye <- file.path(FULL_DIR, "syn_mye_full.rds")
p_tnk <- file.path(FULL_DIR, "syn_tnk_full.rds")
p_lin <- file.path(OUT_DIR, "s11_tnk_lineage_verification.tsv")

message("[07c] Computing input SHA-256 digests...")
sha_all <- sha256_file(p_all)
sha_mye <- sha256_file(p_mye)
sha_tnk <- sha256_file(p_tnk)
sha_lin <- sha256_file(p_lin)

message("[07c] Loading Wave-2 objects...")
syn_all <- readRDS(p_all)
syn_mye <- readRDS(p_mye)
syn_tnk <- readRDS(p_tnk)
lin_df  <- fread(p_lin)

# Strict barcode reconciliation
bc_all <- colnames(syn_all)
bc_mye <- colnames(syn_mye)
bc_tnk <- colnames(syn_tnk)
n_mye_in_all <- sum(bc_mye %in% bc_all)
n_tnk_in_all <- sum(bc_tnk %in% bc_all)
n_mye_tnk_ov <- length(intersect(bc_mye, bc_tnk))
stopifnot(n_mye_in_all == length(bc_mye), n_tnk_in_all == length(bc_tnk), n_mye_tnk_ov == 0L)

# Reconcile SynTNK cluster counts 1:1 with s11_tnk_lineage_verification.tsv
tnk_cl <- as.character(syn_tnk$subcluster)
tab_tnk <- table(tnk_cl)
for (i in seq_len(nrow(lin_df))) {
  sc_name <- lin_df$subcluster[i]
  expected_n <- as.integer(lin_df$n_cells[i])
  actual_n <- as.integer(tab_tnk[sc_name])
  if (is.na(actual_n) || actual_n != expected_n) {
    stop(sprintf("Lineage verification mismatch for %s: expected=%d, actual=%d", sc_name, expected_n, actual_n))
  }
}
nk_top  <- lin_df$subcluster[lin_df$assigned_label == "CD56pos_CD16neg_NK"][1]
rgs_top <- lin_df$subcluster[lin_df$assigned_label == "RGS10_pos_T"][1]

# Identify CNBP+ Mac in Synovium Myeloid (same rule as 07_s10_s11_traj_cellchat.R)
syn_data <- get_layer(syn_mye, "data")
cl_vec   <- as.character(syn_mye$subcluster)
cnbp_m   <- tapply(as.numeric(syn_data["CNBP", ]), cl_vec, mean, na.rm = TRUE)
cnbp_top <- names(which.max(cnbp_m))

labels <- rep(NA_character_, length(bc_all))
names(labels) <- bc_all
labels[bc_mye] <- ifelse(cl_vec == cnbp_top, "CNBP_pos_Mac", cl_vec)
labels[bc_tnk] <- ifelse(tnk_cl == nk_top, "CD56pos_CD16neg_NK",
                  ifelse(tnk_cl == rgs_top, "RGS10_pos_T", tnk_cl))

keep_cells <- names(labels)[!is.na(labels)]
tab_pre <- table(labels[keep_cells])
valid_cl <- names(tab_pre)[tab_pre >= 500L]
tab_post <- tab_pre[valid_cl]

message("[07c] Pre-filter cluster counts:")
print(tab_pre)
message("[07c] Post-filter (>=500) cluster counts:")
print(tab_post)

two_cells <- keep_cells[labels[keep_cells] %in% valid_cl]
two <- syn_all[, two_cells]
data.input <- get_layer(two, "data")
meta_cc <- data.frame(
  samples = factor(as.character(two$orig.ident)),
  dataset = as.character(two$dataset),
  disease = as.character(two$disease),
  labels  = factor(labels[two_cells]),
  row.names = two_cells
)

cellchat <- CellChat::createCellChat(object = data.input, meta = meta_cc, group.by = "labels")
cellchat@DB <- CellChat::CellChatDB.human
cellchat <- CellChat::subsetData(cellchat)
future::plan("multisession", workers = 4)
cellchat <- CellChat::identifyOverExpressedGenes(cellchat)
cellchat <- CellChat::identifyOverExpressedInteractions(cellchat)
cellchat <- CellChat::computeCommunProb(cellchat, type = "triMean", nboot = 100, raw.use = TRUE)
cellchat <- CellChat::filterCommunication(cellchat, min.cells = 10)
cellchat <- CellChat::computeCommunProbPathway(cellchat)
cellchat <- CellChat::aggregateNet(cellchat)
cellchat <- CellChat::netAnalysis_computeCentrality(cellchat, slot.name = "netP")

rds_out <- file.path(OUT_DIR, "syn_cellchat_v2.rds")
saveRDS(cellchat, rds_out)
rm(cellchat); gc()

# Re-read from disk to verify readRDS + exact @netP & edge table counts
cc_disk <- readRDS(rds_out)
lr_df <- as.data.table(CellChat::subsetCommunication(cc_disk))
fwrite(lr_df, file.path(OUT_DIR, "s11_cellchat_lr_summary.tsv"), sep = "\t")

anxa1_fpr3  <- lr_df[ligand == "ANXA1" & receptor == "FPR3"]
annexin_all <- lr_df[pathway_name == "ANNEXIN"]
cd86_cd28   <- lr_df[ligand == "CD86" & receptor == "CD28"]
cd86_all    <- lr_df[pathway_name == "CD86"]

axes_receipt <- list(
  timestamp_utc = format(as.POSIXct(Sys.time(), tz = "UTC"), "%Y-%m-%dT%H:%M:%SZ"),
  root_cause_fixed = "Previous s11_cellchat_axes_receipt.json (15:06) was stale from pre-Wave-2 objects before big-ram reboot interrupted 07 at 22:12; rerun cleanly on Wave-2 synovium_harmony_full/syn_mye_full/syn_tnk_full matched 1:1 to s11_tnk_lineage_verification.tsv.",
  inputs_sha256 = list(
    synovium_harmony_full_rds = sha_all,
    syn_mye_full_rds = sha_mye,
    syn_tnk_full_rds = sha_tnk,
    s11_tnk_lineage_verification_tsv = sha_lin
  ),
  barcode_reconciliation = list(
    n_syn_all = length(bc_all),
    n_syn_mye = length(bc_mye),
    n_syn_tnk = length(bc_tnk),
    n_mye_in_all = n_mye_in_all,
    n_tnk_in_all = n_tnk_in_all,
    n_mye_tnk_overlap = n_mye_tnk_ov,
    lineage_table_1to1_match = TRUE
  ),
  target_clusters_mapped = list(
    cnbp_top_subcluster = cnbp_top,
    cd56_nk_subcluster = nk_top,
    rgs10_t_subcluster = rgs_top
  ),
  pre_filter_cluster_counts = as.list(setNames(as.integer(tab_pre), names(tab_pre))),
  post_filter_ge500_cluster_counts = as.list(setNames(as.integer(tab_post), names(tab_post))),
  n_cells_cellchat = length(two_cells),
  retained_cluster_names = valid_cl,
  cnbp_mac_retained = "CNBP_pos_Mac" %in% valid_cl,
  cd56_nk_retained = "CD56pos_CD16neg_NK" %in% valid_cl,
  rgs10_t_retained = "RGS10_pos_T" %in% valid_cl,
  readrds_verified = TRUE,
  syn_cellchat_v2_rds_sha256 = sha256_file(rds_out),
  syn_cellchat_v2_rds_bytes = as.numeric(file.info(rds_out)$size),
  n_pathways_netP = length(cc_disk@netP$pathways),
  pathways_netP = as.character(cc_disk@netP$pathways),
  n_sig_lr_pairs = nrow(lr_df),
  anxa1_fpr3_n_rows = nrow(anxa1_fpr3),
  anxa1_fpr3_rows = anxa1_fpr3,
  annexin_pathway_n_rows = nrow(annexin_all),
  cd86_cd28_n_rows = nrow(cd86_cd28),
  cd86_cd28_rows = cd86_cd28,
  cd86_pathway_n_rows = nrow(cd86_all)
)
writeLines(jsonlite::toJSON(axes_receipt, auto_unbox = TRUE, pretty = TRUE, digits = NA),
           file.path(OUT_DIR, "s11_cellchat_axes_receipt.json"))
message(sprintf("[07c CELLCHAT HOMOGENEOUS DONE] n_cells=%d | pathways=%d | sig_LR=%d | ANXA1-FPR3=%d (ANNEXIN=%d) | CD86-CD28=%d (CD86=%d)",
                length(two_cells), length(cc_disk@netP$pathways), nrow(lr_df),
                nrow(anxa1_fpr3), nrow(annexin_all), nrow(cd86_cd28), nrow(cd86_all)))
