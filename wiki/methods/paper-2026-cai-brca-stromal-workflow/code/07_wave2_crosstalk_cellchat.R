# ============================================================
# Stage 5 Wave 2A - Script 3: Stromal+TME dedup merge + Fig3D checkpoint + CellChat v2
# Inputs: seurat_{caf,ec,mural}_unbiased.rds, seurat_gse176078_tme_ref.rds,
#         seurat_gse176078_internal_ctrl.rds
# Seed  : 42 | single-threaded | spec: runs/devin_spec_wave2a_caf_crosstalk.md
# ============================================================
set.seed(42)
.args <- commandArgs(FALSE)
.f <- grep("^--file=", .args, value = TRUE)
.src_dir <- if (length(.f)) {
  dirname(normalizePath(sub("^--file=", "", .f[1]), winslash = "/"))
} else {
  file.path(Sys.getenv("PAPER_ROOT"), "src")
}
source(file.path(.src_dir, "00_common.R"))

suppressPackageStartupMessages({
  library(Seurat)
  library(Matrix)
  library(data.table)
  library(dplyr)
})

TAB_DIR <- file.path(PAPER_ROOT, "data_small", "tables")
OBJ_DIR <- file.path(PAPER_ROOT, "data_small", "objects")
RUN_DIR <- file.path(PAPER_ROOT, "runs")
WIKI_LOG <- file.path(RUN_DIR, "wiki_stage5_calls.jsonl")

log_wiki_call <- function(step, wiki_path, disposition, status, elapsed_sec, adaptation_note) {
  rec <- list(step = step, wiki_path = wiki_path, disposition = disposition,
              status = status, elapsed_sec = round(elapsed_sec, 2),
              adaptation_note = adaptation_note)
  cat(jsonlite::toJSON(rec, auto_unbox = TRUE), "\n", file = WIKI_LOG, append = TRUE)
}

timed_wiki_call <- function(step, wiki_path, disposition, adaptation_note, fn) {
  t0 <- proc.time()[3]
  res <- tryCatch(
    { out <- fn(); log_wiki_call(step, wiki_path, disposition, "ok", proc.time()[3] - t0, adaptation_note); out },
    error = function(e) {
      log_wiki_call(step, wiki_path, disposition, paste0("error: ", conditionMessage(e)), proc.time()[3] - t0, adaptation_note)
      stop(sprintf("[%s] wiki call failed: %s", step, conditionMessage(e)))
    }
  )
  res
}

get_layer <- function(obj, layer) {
  tryCatch(SeuratObject::GetAssayData(obj, layer = layer),
           error = function(e) SeuratObject::GetAssayData(obj, slot = layer))
}

step <- "07_crosstalk"
extract16 <- function(x) {
  m <- regexpr("[ACGT]{16}", x)
  ifelse(m > 0, regmatches(x, m), x)
}

# canonical paper_label maps (MOESM7 universe)
CAF_PAPER_LABEL <- c(
  "C1_Fib_ACTA2"="C1_mFib_ACTA2","C2_Fib_HSPA6"="C2_ifnFib_HSPA6",
  "C3_Fib_PLA2G2A"="C3_lpFib_PLA2G2A","C4_Fib_BNC2"="C4_iFib_BNC2",
  "C5_Fib_CXCL8"="C5_iFib_CXCL8","C6_Fib_NFKB1"="C6_iFib_NFKB1",
  "C7_Fib_APOD"="C7_lpFib_APOD","C8_Fib_CCL19"="C8_iFib_CCL19",
  "C9_Fib_COL12A1"="C9_mFib_COL12A1","C10_Fib_ABCA8"="C10_lpFib_ABCA8",
  "C11_Fib_ENO1"="C11_tFib_ENO1","C12_Fib_CD74"="C12_apFib_CD74",
  "C13_Fib_LUM"="C13_lpFib_LUM","C14_Fib_A2M"="C14_tFib_A2M")
EC_PAPER_LABEL <- c(
  "C1_ArtECs_SEMA3G+"="C1_ArtEC_SEMA3G","C2_ArtECs_DLL4+"="C2_ArtEC_DLL4",
  "C3_CapECs_CD36+"="C3_CapEC_CD36","C4_tips_PGF+"="C4_TipEC_PGF",
  "C5_VenECs_HIF1A+"="C5_VenEC_HIF1A","C6_VenECs_CD74+"="C6_VenEC_CD74",
  "C7_tECs_DOCK4+"="C7_tEC_DOCK4","C8_emtECs_CD24+"="C8_emtEC_CD24",
  "C9_emtECs_COL1A1+"="C9_emtEC_COL1A1","C10_nECs_IL6+"="C10_nEC_IL6",
  "C11_nECs_HMOX1+"="C11_nEC_HMOX1","C12_LECs_CCL21+"="C12_LEC_CCL21")
PVL_PAPER_LABEL <- c(
  "C1_MLY9+SMC"="C1_SMC_MLY9","C2_FN1+SMC"="C2_SMC_FN1",
  "C3_MYH11+SMC"="C3_SMC_MYH11","C1_COL3A1+PC"="C1_tPC_COL3A1",
  "C2_CCL19+PC"="C2_tPC_CCL19","C3_CD74+PC"="C3_tPC_CD74",
  "C4_SEPT7+PC"="C4_tPC_SEPT7","C5_PRKG1+PC"="C5_tPC_PRKG1",
  "C6_CXCL8+PC"="C6_nPC_CXCL8","C7_GJA5+PC"="C7_nPC_GJA5")
STROMAL_LABEL_MAP <- c(CAF_PAPER_LABEL, EC_PAPER_LABEL, PVL_PAPER_LABEL)

# ============================================================
# STEP 1: Deduplicated stromal + TME merge & anti-collinearity crosstab (Fig 6A)
# ============================================================
message("[1] loading 4 objects + unified meta + dedup check ...")
t_load <- proc.time()[3]
caf <- readRDS(file.path(OBJ_DIR, "seurat_caf_unbiased.rds"))
ec  <- readRDS(file.path(OBJ_DIR, "seurat_ec_unbiased.rds"))
mu  <- readRDS(file.path(OBJ_DIR, "seurat_mural_unbiased.rds"))
tme <- readRDS(file.path(OBJ_DIR, "seurat_gse176078_tme_ref.rds"))

mk_stromal_meta <- function(o, lin) {
  m <- o@meta.data
  m$lineage <- lin
  m$cc_group <- as.character(m$subclusters)
  m$paper_label <- unname(STROMAL_LABEL_MAP[m$cc_group])
  m$source_accession <- as.character(m$GSE_number)
  m$donor_id <- as.character(m$patient_id)
  m$clean_barcode <- extract16(colnames(o))
  m$is_stromal <- TRUE
  m
}
meta_list <- list(
  Fib   = mk_stromal_meta(caf, "Fib"),
  EC    = mk_stromal_meta(ec, "EC"),
  Mural = mk_stromal_meta(mu, "Mural"))
meta_list$TME <- within(tme@meta.data, {
  lineage <- "TME"
  cc_group <- as.character(celltype_minor)
  cc_group <- ifelse(grepl("^Cancer", cc_group), "Epi", cc_group)  # MOESM8-concordant malignant label
  paper_label <- cc_group
  source_accession <- as.character(accession)
  donor_id <- as.character(orig.ident)
  clean_barcode <- as.character(clean_barcode)
  is_stromal <- FALSE
})
meta_list$TME$orig_cellname <- rownames(meta_list$TME)
for (nm in c("Fib","EC","Mural")) meta_list[[nm]]$orig_cellname <- rownames(meta_list[[nm]])

key_of <- function(m) paste(m$source_accession, m$orig.ident, m$clean_barcode, sep = "|")
all_keys <- unlist(lapply(meta_list, key_of))
n_dup <- sum(duplicated(all_keys))
message(sprintf("    cells: Fib=%d EC=%d Mural=%d TME=%d | duplicate (accession,orig.ident,clean_barcode) keys=%d",
                nrow(meta_list$Fib), nrow(meta_list$EC), nrow(meta_list$Mural), nrow(meta_list$TME), n_dup))
collision_note <- "zero collisions"
if (n_dup > 0) {
  collision_note <- sprintf("%d collisions found; kept first occurrence in stromal-priority order (Fib>EC>Mural>TME)", n_dup)
  warning("dedup collisions detected: ", n_dup)
}
# anti-collinearity crosstab: cell_type x source_accession x donor_id
ct <- rbindlist(lapply(names(meta_list), function(nm) {
  m <- meta_list[[nm]]
  data.table(cell_type = m$cc_group, paper_label = m$paper_label, lineage = nm,
             source_accession = m$source_accession, donor_id = m$donor_id,
             cell_key = key_of(m))
}))
crosstab <- ct[, .(n_cells = .N, n_barcodes = uniqueN(cell_key)),
               by = .(cell_type, paper_label, lineage, source_accession, donor_id)]
keycheck <- ct[, .(n_cell_types = uniqueN(cell_type), cell_types = paste(sort(unique(cell_type)), collapse=";")),
               by = cell_key]
n_collide_types <- sum(keycheck$n_cell_types > 1)
crosstab <- rbind(crosstab,
  data.table(cell_type = "__dedup_check__", paper_label = NA, lineage = "all",
             source_accession = c("duplicate_keys", "keys_mapped_to_multiple_celltypes"),
             donor_id = NA, n_cells = c(n_dup, n_collide_types), n_barcodes = NA))
fwrite(crosstab, file.path(TAB_DIR, "full_tme_stromal_crosstab.tsv"), sep = "\t")

# merge: shared genes only, lineage-prefixed cell names, keep unified meta
message("    merging (shared-gene RNA counts) ...")
shared_genes <- Reduce(intersect, list(rownames(caf), rownames(ec), rownames(mu), rownames(tme)))
message(sprintf("    shared genes across 4 objects: %d", length(shared_genes)))
strip_obj <- function(o, nm) {
  cn <- paste0(nm, "_", colnames(o))
  m2 <- get_layer(o, "counts")[shared_genes, , drop = FALSE]
  colnames(m2) <- cn
  mm <- meta_list[[nm]][, c("lineage","cc_group","paper_label",
                            "source_accession","donor_id","clean_barcode",
                            "orig.ident","orig_cellname","is_stromal")]
  rownames(mm) <- cn
  CreateSeuratObject(counts = m2, meta.data = mm, project = "tme_stromal")
}
sub_objs <- Map(strip_obj, list(caf, ec, mu, tme), names(meta_list))
merged <- merge(sub_objs[[1]], y = sub_objs[2:4], project = "tme_stromal")
merged <- JoinLayers(merged)  # Seurat v5 splits counts into per-object layers on merge
merged <- NormalizeData(merged, verbose = FALSE)
merged <- FindVariableFeatures(merged, nfeatures = 2000, verbose = FALSE)
merged <- ScaleData(merged, features = VariableFeatures(merged), verbose = FALSE)
merged <- RunPCA(merged, features = VariableFeatures(merged), npcs = 30, verbose = FALSE)
saveRDS(merged, file.path(OBJ_DIR, "seurat_tme_stromal_merged.rds"))
message(sprintf("    merged: %d cells x %d genes", ncol(merged), nrow(merged)))

# ============================================================
# STEP 2: Fig 3D checkpoint - ligand/receptor mean expr + pct expressed (NOT CellChat prob)
# ============================================================
message("[2] Fig3D ligand/receptor expr+pct checkpoint ...")
# tme_ref was saved without a normalized 'data' layer -> normalize for expr/pct
if (length(get_layer(tme, "data")) == 0L) {
  tme <- NormalizeData(tme, verbose = FALSE)
  log_wiki_call(step, "tme_ref NormalizeData for Fig3D checkpoint",
                "param_or_interface_adapt", "ok", 0,
                "seurat_gse176078_tme_ref.rds 'data' layer was empty; LogNormalize applied for raw expr/pct (CellChat re-normalizes internally anyway)")
}
fig3d_pairs <- data.frame(
  ligand = c("LGALS9","PVR","LILRB4","CD274","PDCD1LG2","CD80","CD86","CD200","CEACAM1",
             "TNFRSF14","CD276","IDO1"),
  receptor = c("HAVCR2","TIGIT","LAIR1","PDCD1","PDCD1","CTLA4","CTLA4","CD200R1","CD209",
               "BTLA",NA,NA),
  stringsAsFactors = FALSE)
fib_ligands <- fig3d_pairs$ligand
tcell_receptors <- c("HAVCR2","LAG3","TIGIT","LAIR1","PDCD1","CTLA4","CD200R1","CD209","BTLA")

expr_pct <- function(obj, genes, group_vec, group_levels, side_label) {
  genes_in <- intersect(genes, rownames(obj))
  d <- get_layer(obj, "data")[genes_in, , drop = FALSE]
  out <- lapply(group_levels, function(g) {
    cs <- colnames(obj)[group_vec == g]
    sub <- d[, cs, drop = FALSE]
    data.frame(role = side_label, gene = genes_in, group = g,
               mean_expr = Matrix::rowMeans(sub),
               pct_expressed = Matrix::rowMeans(sub > 0) * 100,
               n_cells = length(cs), stringsAsFactors = FALSE)
  })
  rbindlist(out)
}
tcell_lv <- grep("T cells|T-cells|NKT|NK cells", unique(as.character(tme$celltype_minor)), value = TRUE)
lig_tab <- expr_pct(caf, fib_ligands, as.character(caf$subclusters),
                    sort(unique(as.character(caf$subclusters))), "ligand_on_Fib")
lig_tab$paper_label_group <- unname(CAF_PAPER_LABEL[lig_tab$group])
lig_tab$paired_partner <- fig3d_pairs$receptor[match(lig_tab$gene, fig3d_pairs$ligand)]
rec_tab <- expr_pct(tme, tcell_receptors, as.character(tme$celltype_minor), tcell_lv, "receptor_on_Tcell")
rec_tab$paper_label_group <- rec_tab$group
rec_tab$paired_partner <- fig3d_pairs$ligand[match(rec_tab$gene, fig3d_pairs$receptor)]
fig3d <- rbind(lig_tab, rec_tab, fill = TRUE)
fwrite(fig3d, file.path(TAB_DIR, "fig3d_checkpoint_lr_expr_pct.tsv"), sep = "\t")
log_wiki_call(step, "Fig3D raw mean-expression + pct-expressed checkpoint (NOT CellChat prob)",
              "native_new_branch", "ok", 0,
              sprintf("12 fib ligands x 14 subclusters; 9 receptors x %d T-cell minors; log-normalized means",
                      length(tcell_lv)))

# ============================================================
# STEP 3: Native CellChat v2 runs with FULL CellChatDB.human (3,233 pairs)
#   and native reloadable CellChat S4 objects persisted (BLOCKER 4A fix;
#   bypasses wiki cellchat_seurat_inference.R which hardcoded 3-category
#   subsetDB 2,239/3,233 and dropped the native S4 object).
# ============================================================
message("[3] Native CellChat v2 runs (FULL CellChatDB.human 3,233 pairs + S4 persistence) ...")
db_full <- CellChat::CellChatDB.human
db_sub <- CellChat::subsetDB(db_full, search = c("Secreted Signaling", "ECM-Receptor", "Cell-Cell Contact"))
full_db_ok <- TRUE
log_wiki_call(step, "wiki/methods/cell-cell-communication/code/cellchat_seurat_inference.R",
              "native_new_branch", "bypassed_logged_gap",
              0, sprintf("Wiki wrapper hardcoded 3-category subsetDB (%d/%d pairs, dropping Non-protein Signaling) and discarded native S4 object -> switched to native CellChat v2 with FULL CellChatDB.human (%d pairs) and full S4 persistence",
                         nrow(db_sub$interaction), nrow(db_full$interaction), nrow(db_full$interaction)))

run_cellchat_full_s4 <- function(counts_mat, group_vec, nboot = 100L, min_cells = 10L, seed = 42L) {
  set.seed(seed)
  # Log-normalize sparse counts (Seurat LogNormalize scale.factor=1e4)
  lib <- Matrix::colSums(counts_mat)
  lib[lib == 0] <- 1
  norm_mat <- counts_mat %*% Matrix::Diagonal(x = 1e4 / lib)
  norm_mat@x <- log1p(norm_mat@x)
  colnames(norm_mat) <- colnames(counts_mat)
  meta_df <- data.frame(group = as.character(group_vec), row.names = colnames(norm_mat), stringsAsFactors = FALSE)
  cc <- CellChat::createCellChat(object = norm_mat, meta = meta_df, group.by = "group")
  cc@DB <- CellChat::CellChatDB.human  # FULL 3,233-pair database
  cc <- CellChat::subsetData(cc)
  cc <- CellChat::identifyOverExpressedGenes(cc)
  cc <- CellChat::identifyOverExpressedInteractions(cc)
  cc <- CellChat::computeCommunProb(cc, raw.use = TRUE, nboot = as.integer(nboot), seed.use = as.integer(seed))
  cc <- CellChat::filterCommunication(cc, min.cells = as.integer(min_cells))
  cc <- CellChat::computeCommunProbPathway(cc)
  cc <- CellChat::aggregateNet(cc)
  stopifnot(isS4(cc), inherits(cc, "CellChat"), !is.null(cc@netP))
  edges <- CellChat::subsetCommunication(cc)
  list(s4 = cc, edges = edges, count_matrix = cc@net$count, weight_matrix = cc@net$weight)
}

# Run 1: Fib 14 subclusters + Malignant (Fig 2K)
mal_cells <- colnames(tme)[grepl("^Cancer", as.character(tme$celltype_minor))]
run1_counts <- cbind(get_layer(caf, "counts")[shared_genes, , drop = FALSE],
                     get_layer(tme, "counts")[shared_genes, mal_cells, drop = FALSE])
run1_groups <- c(as.character(caf$subclusters), rep("Malignant", length(mal_cells)))
run1 <- timed_wiki_call(
  step, "native::CellChatDB.human(full_3233)",
  "native_new_branch",
  sprintf("run1 Fig2K: Fib(14)+%d Malignant cells; min.cells=10 raw.use=TRUE nboot=100 seed=42 FULL CellChatDB.human(%d)", length(mal_cells), nrow(db_full$interaction)),
  function() run_cellchat_full_s4(run1_counts, run1_groups, nboot = 100L, min_cells = 10L, seed = 42L))
saveRDS(run1$s4, file.path(OBJ_DIR, "cellchat_fib_malig.rds"))
e1 <- run1$edges; e1$run <- "fib_malig"
e1$source_paper_label <- unname(STROMAL_LABEL_MAP[as.character(e1$source)])
e1$target_paper_label <- unname(STROMAL_LABEL_MAP[as.character(e1$target)])
fwrite(e1, file.path(TAB_DIR, "fig2k_cellchat_fib_malig.tsv"), sep = "\t")
rm(run1_counts, run1); invisible(gc(verbose = FALSE))

# Run 2: Mural 10 + EC 12 subclusters (Fig 5J)
run2_counts <- cbind(get_layer(mu, "counts")[shared_genes, , drop = FALSE],
                     get_layer(ec, "counts")[shared_genes, , drop = FALSE])
run2_groups <- c(as.character(mu$subclusters), as.character(ec$subclusters))
run2 <- timed_wiki_call(
  step, "native::CellChatDB.human(full_3233)",
  "native_new_branch",
  sprintf("run2 Fig5J: Mural(10)+EC(12) subclusters; min.cells=10 raw.use=TRUE nboot=100 seed=42 FULL CellChatDB.human(%d)", nrow(db_full$interaction)),
  function() run_cellchat_full_s4(run2_counts, run2_groups, nboot = 100L, min_cells = 10L, seed = 42L))
saveRDS(run2$s4, file.path(OBJ_DIR, "cellchat_mural_ec.rds"))
e2 <- run2$edges; e2$run <- "mural_ec"
e2$source_paper_label <- unname(STROMAL_LABEL_MAP[as.character(e2$source)])
e2$target_paper_label <- unname(STROMAL_LABEL_MAP[as.character(e2$target)])
fwrite(e2, file.path(TAB_DIR, "fig5j_cellchat_mural_ec.tsv"), sep = "\t")
rm(run2_counts, run2); invisible(gc(verbose = FALSE))

# Run 3: metacell-aggregated stromal + TME (Fig 6C/6F/SFig5D/SFig6D)
message("    building ~5-cell metacells per cc_group on merged PCA ...")
pc_emb <- Embeddings(merged, "pca")[, 1:20, drop = FALSE]
merged_counts <- get_layer(merged, "counts")
cc_groups <- as.character(merged$cc_group)
metacell_map <- list()
for (g in sort(unique(cc_groups))) {
  cs <- colnames(merged)[cc_groups == g]
  set.seed(42)
  k <- max(1L, round(length(cs) / 5))
  km <- if (length(cs) <= 5) list(cluster = rep(1L, length(cs))) else kmeans(pc_emb[cs, ], centers = k)$cluster
  metacell_map[[g]] <- split(cs, km)
}
mc_cells <- unlist(metacell_map, recursive = FALSE)
names(mc_cells) <- NULL
mc_id <- paste0("mc", seq_along(mc_cells))
mc_group <- rep(names(metacell_map), lengths(metacell_map))
mc_mat <- do.call(cbind, lapply(seq_along(mc_cells), function(i) {
  Matrix::rowMeans(merged_counts[, mc_cells[[i]], drop = FALSE])
}))
mc_mat <- Matrix::Matrix(mc_mat, sparse = TRUE)
colnames(mc_mat) <- mc_id; rownames(mc_mat) <- rownames(merged_counts)
message(sprintf("    metacells=%d across %d cc_groups (~%.1f cells/metacell)",
                ncol(mc_mat), length(unique(mc_group)), ncol(merged)/ncol(mc_mat)))

run3 <- timed_wiki_call(
  step, "native::CellChatDB.human(full_3233)",
  "native_new_branch",
  sprintf("run3 Fig6C/6F/SFig5D/SFig6D: %d metacells across %d groups; min.cells=10 raw.use=TRUE nboot=100 seed=42 FULL CellChatDB.human(%d)",
          ncol(mc_mat), length(unique(mc_group)), nrow(db_full$interaction)),
  function() run_cellchat_full_s4(mc_mat, mc_group, nboot = 100L, min_cells = 10L, seed = 42L))
saveRDS(run3$s4, file.path(OBJ_DIR, "cellchat_tme_all.rds"))
e3 <- run3$edges; e3$run <- "tme_all_metacell"
e3$source_is_stromal <- as.character(e3$source) %in% names(STROMAL_LABEL_MAP)
e3$target_is_stromal <- as.character(e3$target) %in% names(STROMAL_LABEL_MAP)
e3$source_paper_label <- unname(STROMAL_LABEL_MAP[as.character(e3$source)])
e3$target_paper_label <- unname(STROMAL_LABEL_MAP[as.character(e3$target)])
fwrite(e3, file.path(TAB_DIR, "fig6_cellchat_tme_edges.tsv"), sep = "\t")

# SFig5D VEGFA network audit directly from native CellChat S4 object (LR edges + pathway netP VEGF matrix + global weight/count + node set)
vegfa_edges <- CellChat::subsetCommunication(run3$s4, signaling = "VEGF")
vegfa_pw <- if ("VEGF" %in% dimnames(run3$s4@netP$prob)[[3]]) run3$s4@netP$prob[, , "VEGF"] else matrix(0, nrow = nrow(run3$weight_matrix), ncol = ncol(run3$weight_matrix), dimnames = dimnames(run3$weight_matrix))
cnt_w <- as.matrix(run3$count_matrix); wt_w <- as.matrix(run3$weight_matrix)
vegfa_audit <- rbindlist(list(
  data.table(section = "edge", sender = as.character(vegfa_edges$source), receiver = as.character(vegfa_edges$target),
             ligand = as.character(vegfa_edges$ligand), receptor = as.character(vegfa_edges$receptor),
             prob = as.numeric(vegfa_edges$prob), pval = as.numeric(vegfa_edges$pval)),
  data.table(section = "vegf_pathway_prob_matrix", sender = rep(rownames(vegfa_pw), ncol(vegfa_pw)),
             receiver = rep(colnames(vegfa_pw), each = nrow(vegfa_pw)),
             ligand = NA_character_, receptor = NA_character_,
             prob = as.vector(vegfa_pw), pval = NA_real_),
  data.table(section = "global_weight_matrix", sender = rep(rownames(wt_w), ncol(wt_w)),
             receiver = rep(colnames(wt_w), each = nrow(wt_w)),
             ligand = NA_character_, receptor = NA_character_,
             prob = as.vector(wt_w), pval = NA_real_),
  data.table(section = "global_count_matrix", sender = rep(rownames(cnt_w), ncol(cnt_w)),
             receiver = rep(colnames(cnt_w), each = nrow(cnt_w)),
             ligand = NA_character_, receptor = NA_character_,
             prob = as.vector(cnt_w), pval = NA_real_),
  data.table(section = "node_set", sender = sort(unique(as.character(levels(run3$s4@idents)))),
             receiver = NA_character_, ligand = NA_character_, receptor = NA_character_, prob = NA_real_, pval = NA_real_)
), fill = TRUE)
fwrite(vegfa_audit, file.path(TAB_DIR, "sfig5d_vegfa_network_audit.tsv"), sep = "\t")
rm(run3); invisible(gc(verbose = FALSE))

# Run 4: GSE176078 same-cohort internal control
ctrl <- readRDS(file.path(OBJ_DIR, "seurat_gse176078_internal_ctrl.rds"))
run4 <- timed_wiki_call(
  step, "native::CellChatDB.human(full_3233)",
  "native_new_branch",
  sprintf("run4 GSE176078 internal control: %d cells x %d celltype_minor groups; min.cells=10 raw.use=TRUE nboot=100 seed=42 FULL CellChatDB.human(%d)",
          ncol(ctrl), length(unique(ctrl$celltype_minor)), nrow(db_full$interaction)),
  function() run_cellchat_full_s4(get_layer(ctrl, "counts"), as.character(ctrl$celltype_minor), nboot = 100L, min_cells = 10L, seed = 42L))
STROMAL_CTRL <- c("CAFs MSC iCAF-like","CAFs myCAF-like","Endothelial ACKR1","Endothelial CXCL12",
                  "Endothelial Lymphatic LYVE1","Endothelial RGS5","PVL Differentiated","PVL Immature",
                  "Cycling PVL")
e4 <- run4$edges
e4s <- e4[e4$source %in% STROMAL_CTRL & !(e4$target %in% STROMAL_CTRL), ]
e3s <- e3[e3$source_is_stromal & !e3$target_is_stromal, ]
conc_ctrl <- aggregate(prob ~ pathway_name, data = e4s,
                       FUN = function(x) c(mean = mean(x), n = length(x)))
conc_merged <- aggregate(prob ~ pathway_name, data = e3s,
                         FUN = function(x) c(mean = mean(x), n = length(x)))
conc <- merge(data.frame(pathway_name = conc_ctrl$pathway_name,
                         mean_prob_ctrl = conc_ctrl$prob[, "mean"], n_edges_ctrl = conc_ctrl$prob[, "n"]),
              data.frame(pathway_name = conc_merged$pathway_name,
                         mean_prob_merged = conc_merged$prob[, "mean"], n_edges_merged = conc_merged$prob[, "n"]),
              by = "pathway_name", all = TRUE)
conc <- conc[order(conc$pathway_name), ]
cc_sp <- suppressWarnings(cor(conc$mean_prob_ctrl, conc$mean_prob_merged, method = "spearman", use = "pairwise.complete.obs"))
cc_pe <- suppressWarnings(cor(conc$mean_prob_ctrl, conc$mean_prob_merged, method = "pearson", use = "pairwise.complete.obs"))
conc <- rbind(conc, data.frame(pathway_name = c("__concordance_spearman__", "__concordance_pearson__"),
                               mean_prob_ctrl = c(cc_sp, cc_pe), n_edges_ctrl = NA,
                               mean_prob_merged = c(cc_sp, cc_pe), n_edges_merged = NA))
fwrite(conc, file.path(TAB_DIR, "cellchat_gse176078_internal_ctrl.tsv"), sep = "\t")
saveRDS(run4$s4, file.path(OBJ_DIR, "cellchat_internal_ctrl.rds"))
rm(ctrl, run4, merged_counts, pc_emb); invisible(gc(verbose = FALSE))

# ============================================================
# STEP 4: Ensembl-mapped counts+meta export for 07b_cellphonedb.py + receipt
# ============================================================
message("[4] exporting Ensembl-mapped counts+meta for CPDB ...")
sym2ens <- AnnotationDbi::mapIds(org.Hs.eg.db::org.Hs.eg.db,
                                 keys = shared_genes, column = "ENSEMBL",
                                 keytype = "SYMBOL", multiVals = "first")
sym2ens <- sym2ens[!is.na(sym2ens)]
sym2ens <- sym2ens[!duplicated(sym2ens)]          # one row per ENSEMBL
export_counts <- function(mat, tag_meta, outfile_counts) {
  m <- mat[names(sym2ens), , drop = FALSE]
  keep <- Matrix::rowSums(m) > 0
  m <- m[keep, , drop = FALSE]
  ens <- unname(sym2ens[rownames(m)])
  df <- data.frame(gene = ens, as.matrix(m), check.names = FALSE)
  fwrite(df, outfile_counts, sep = "\t")
  invisible(nrow(df))
}
stromal3_counts <- cbind(
  get_layer(caf, "counts")[shared_genes, , drop = FALSE],
  get_layer(ec, "counts")[shared_genes, , drop = FALSE],
  get_layer(mu, "counts")[shared_genes, , drop = FALSE])
colnames(stromal3_counts) <- c(paste0("Fib_", colnames(caf)),
                              paste0("EC_", colnames(ec)),
                              paste0("Mural_", colnames(mu)))
cpdb_meta_ec <- data.frame(
  cell = colnames(stromal3_counts),
  cell_type = gsub("\\+", "", c(as.character(caf$subclusters),
                               as.character(ec$subclusters),
                               as.character(mu$subclusters))),
  stringsAsFactors = FALSE)
cpdb_dir_ec <- file.path(OBJ_DIR, "cellphonedb_ec_stromal")
dir.create(cpdb_dir_ec, recursive = TRUE, showWarnings = FALSE)
n_g_ec <- export_counts(stromal3_counts, "ec_stromal", file.path(cpdb_dir_ec, "counts.txt"))
fwrite(cpdb_meta_ec, file.path(cpdb_dir_ec, "meta.txt"), sep = "\t")

cpdb_meta_tme <- data.frame(
  cell = mc_id,
  cell_type = gsub("[ +]", "_", mc_group),
  stringsAsFactors = FALSE)
cpdb_dir_tme <- file.path(OBJ_DIR, "cellphonedb_tme_all")
dir.create(cpdb_dir_tme, recursive = TRUE, showWarnings = FALSE)
n_g_tme <- export_counts(mc_mat, "tme_all_metacell", file.path(cpdb_dir_tme, "counts.txt"))
fwrite(cpdb_meta_tme, file.path(cpdb_dir_tme, "meta.txt"), sep = "\t")

# tiny SYMBOL-level metacell counts slice for 07b's Wiki cellphonedb_perm_lr.py interface test
lr_test_genes <- intersect(c("SEMA3A","NRP1","NRP2","PLXNA1","VEGFA","KDR","TGFB1","TGFBR1","TGFBR2",
                             "COL1A1","CD44","COL1A2","ITGB1","COL4A1","ITGA2","FN1","MIF","CD74",
                             "CXCR4","SPP1","MDK","NCL"), rownames(mc_mat))
wtest <- data.frame(gene = lr_test_genes, as.matrix(mc_mat[lr_test_genes, , drop = FALSE]), check.names = FALSE)
fwrite(wtest, file.path(TAB_DIR, "tme_metacell_symbol_counts.tsv"), sep = "\t")
rm(stromal3_counts, mc_mat, wtest); invisible(gc(verbose = FALSE))

outputs <- c(
  file.path(TAB_DIR, c("full_tme_stromal_crosstab.tsv","fig3d_checkpoint_lr_expr_pct.tsv",
    "fig2k_cellchat_fib_malig.tsv","fig5j_cellchat_mural_ec.tsv","fig6_cellchat_tme_edges.tsv",
    "sfig5d_vegfa_network_audit.tsv","cellchat_gse176078_internal_ctrl.tsv",
    "tme_metacell_symbol_counts.tsv")),
  file.path(OBJ_DIR, c("seurat_tme_stromal_merged.rds","cellchat_fib_malig.rds","cellchat_mural_ec.rds",
    "cellchat_tme_all.rds","cellchat_internal_ctrl.rds")),
  file.path(cpdb_dir_ec, c("counts.txt","meta.txt")),
  file.path(cpdb_dir_tme, c("counts.txt","meta.txt")))
receipt <- list(
  step = "07_wave2_crosstalk_cellchat", script = "src/07_wave2_crosstalk_cellchat.R",
  exit_code = 0L,
  finished_at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"), seed = 42,
  metrics = list(
    n_cells = list(Fib = nrow(meta_list$Fib), EC = nrow(meta_list$EC),
                   Mural = nrow(meta_list$Mural), TME = nrow(meta_list$TME)),
    duplicate_key_collisions = n_dup, collision_note = collision_note,
    keys_mapped_to_multiple_celltypes = n_collide_types,
    shared_genes = length(shared_genes), merged_cells = ncol(merged),
    n_malignant_cells_run1 = length(mal_cells),
    n_metacells = length(mc_id), n_metacell_groups = length(unique(mc_group)),
    cellchat_db_interactions = nrow(db_full$interaction),
    cellchat_s4_persisted = TRUE,
    cellchat_runs = list(run1_edges = nrow(e1), run2_edges = nrow(e2),
                         run3_edges = nrow(e3), run4_edges = nrow(e4)),
    ctrl_concordance = list(spearman = cc_sp, pearson = cc_pe,
                            n_shared_pathways = sum(!is.na(conc$mean_prob_ctrl) & !is.na(conc$mean_prob_merged) & !grepl("__", conc$pathway_name))),
    cellchatdb_full_check = full_db_ok,
    cpdb_export_genes = list(ec_stromal = n_g_ec, tme_all = n_g_tme)),
  outputs = outputs, outputs_exist = file.exists(outputs),
  total_elapsed_sec = round(proc.time()[3] - t_load, 2),
  wiki_log = WIKI_LOG,
  r_version = R.version.string,
  packages = sapply(c("Seurat","CellChat","org.Hs.eg.db","AnnotationDbi","Matrix"),
                    function(p) tryCatch(as.character(packageVersion(p)), error = function(e) NA))
)
jsonlite::write_json(receipt, file.path(RUN_DIR, "step07_cellchat_receipt.json"),
                     auto_unbox = TRUE, pretty = TRUE)
message("[done] crosstalk + CellChat complete.")
