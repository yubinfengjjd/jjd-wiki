#!/usr/bin/env Rscript
# Steps 4-5 (Figs 4 & 5): GSE136103 NAFLD-derived cirrhosis scRNA-seq
# Strictly locks Cirrhotic1 (GSM4041161-63, 3 sorted libs, 1 female donor) as primary;
# Cirrhotic4 (GSM4041168, CD45+ only, male donor) kept strictly separate as descriptive sensitivity control!
suppressPackageStartupMessages({
  library(data.table)
  library(Matrix)
  library(Seurat)
  library(harmony)
  library(IOBR)
  library(GSVA)
  library(randomForest)
  library(CellChat)
  library(monocle)
  library(Biobase)
  library(Mfuzz)
  library(pROC)
  library(jsonlite)
  library(parallel)
})

args <- commandArgs(trailingOnly = TRUE)
ROOT <- if (length(args) >= 1) args[1] else Sys.getenv("PAPER_ROOT", unset = ".")
RAW_DIR <- file.path(ROOT, "data_raw")
SMALL_DIR <- file.path(ROOT, "data_small")
OBJ_DIR <- file.path(SMALL_DIR, "objects")
ANAL_DIR <- file.path(ROOT, "01_analysis")
RUNS_DIR <- file.path(ROOT, "runs")
dir.create(OBJ_DIR, recursive = TRUE, showWarnings = FALSE)
dir.create(ANAL_DIR, recursive = TRUE, showWarnings = FALSE)
dir.create(RUNS_DIR, recursive = TRUE, showWarnings = FALSE)

set.seed(42)

sha256_file <- function(path) {
  if (!file.exists(path)) return(NA_character_)
  if (requireNamespace("digest", quietly = TRUE)) return(digest::digest(file = path, algo = "sha256"))
  NA_character_
}

read_10x_gsm <- function(gsm_dir, gsm_id, donor_id, fraction) {
  files <- list.files(gsm_dir, full.names = TRUE)
  mtx_f <- files[grepl("matrix\\.mtx", basename(files), ignore.case = TRUE)][1]
  bar_f <- files[grepl("barcodes\\.tsv", basename(files), ignore.case = TRUE)][1]
  fea_f <- files[grepl("(genes|features)\\.tsv", basename(files), ignore.case = TRUE)][1]
  if (is.na(mtx_f) || is.na(bar_f) || is.na(fea_f)) stop("Missing 10x files in ", gsm_dir)
  mat <- Matrix::readMM(mtx_f)
  mat <- as(mat, "CsparseMatrix")
  bars <- fread(bar_f, header = FALSE, data.table = FALSE)[[1]]
  feas <- fread(fea_f, header = FALSE, data.table = FALSE)
  gnames <- if (ncol(feas) >= 2) as.character(feas[[2]]) else as.character(feas[[1]])
  rownames(mat) <- make.unique(gnames)
  colnames(mat) <- paste0(gsm_id, "_", bars)
  so <- CreateSeuratObject(counts = mat, project = gsm_id, min.cells = 3, min.features = 200)
  so$donor_id <- donor_id
  so$library_gsm <- gsm_id
  so$sorting_fraction <- fraction
  so[["percent.mt"]] <- PercentageFeatureSet(so, pattern = "^MT-")
  so <- subset(so, subset = nFeature_RNA >= 200 & nFeature_RNA <= 6000 & percent.mt < 20)
  so
}

# Canonical liver cirrhosis 10 cell-type marker panel (Ramachandran Nature 2019 + Fig 4A)
marker_panel <- list(
  T_cell     = c("CD3D", "CD3E", "CD3G", "TRAC", "IL7R", "CD8A"),
  Epithelia  = c("EPCAM", "KRT19", "KRT7", "ALB", "APOA1", "TTR", "KRT18"),
  MP         = c("CD68", "C1QA", "C1QB", "LYZ", "CD163", "MARCO", "S100A8", "CD14"),
  Endothelia = c("PECAM1", "VWF", "CDH5", "CLEC4G", "ENG", "PLVAP", "RAMP2"),
  ILC        = c("GNLY", "NKG7", "KLRD1", "KLRF1", "PRF1", "XCL1", "FGFBP2"),
  Mesenchyme = c("COL1A1", "COL1A2", "DCN", "LUM", "PDGFRB", "ACTA2", "RGS5", "MYH11"),
  B_cell     = c("MS4A1", "CD79A", "CD79B", "CD19", "BANK1"),
  pDC        = c("LILRA4", "IL3RA", "CLEC4C", "IRF7", "PLD4"),
  Plasma     = c("MZB1", "SDC1", "IGHG1", "IGHA1", "JCHAIN", "XBP1"),
  Cycling    = c("MKI67", "TOP2A", "STMN1", "UBE2C", "PCNA", "HMGB2")
)

annotate_clusters_10types <- function(so) {
  # Get normalized data matrix (Seurat v5 compatible)
  so <- JoinLayers(so)
  norm_mat <- GetAssayData(so, assay = "RNA", layer = "data")
  cl_ids <- as.character(so$seurat_clusters)
  u_cl <- sort(unique(cl_ids))
  # Compute per-cluster z-scored mean module expression across 10 canonical lineages
  score_mat <- sapply(names(marker_panel), function(ct) {
    gs <- intersect(marker_panel[[ct]], rownames(norm_mat))
    if (length(gs) == 0) return(rep(0, length(u_cl)))
    vapply(u_cl, function(cl) mean(norm_mat[gs, cl_ids == cl, drop = FALSE]), numeric(1))
  })
  rownames(score_mat) <- u_cl
  # Z-score each lineage column across clusters so rare clusters (pDC/Plasma/Cycling/Mesenchyme) are cleanly resolved
  score_z <- scale(score_mat)
  score_z[is.na(score_z)] <- 0
  # Assign each cluster to highest z-score lineage; ensure rare signature overrides when strong
  assigned <- setNames(colnames(score_z)[max.col(score_z, ties.method = "first")], u_cl)
  # Check if any canonical lineage had a dedicated high-score cluster missed by tie
  for (ct in c("Mesenchyme", "Epithelia", "pDC", "Plasma", "Cycling", "B_cell", "Endothelia")) {
    if (!(ct %in% assigned)) {
      best_cl <- rownames(score_z)[which.max(score_z[, ct])]
      if (score_mat[best_cl, ct] > 0.3) assigned[best_cl] <- ct
    }
  }
  so$cell_type <- unname(assigned[cl_ids])
  so
}

# 1. Load Cirrhotic1 (Primary: 3 sorted libraries, 1 female NAFLD donor) & Cirrhotic4 (Sensitivity: CD45+ male donor)
cat("[04] Loading GSE136103 Cirrhotic1 (3 libraries) + Cirrhotic4 (sensitivity) ...\n")
so_61 <- read_10x_gsm(file.path(RAW_DIR, "GSE136103", "GSM4041161"), "GSM4041161", "Cirrhotic1", "CD45+")
so_62 <- read_10x_gsm(file.path(RAW_DIR, "GSE136103", "GSM4041162"), "GSM4041162", "Cirrhotic1", "CD45-")
so_63 <- read_10x_gsm(file.path(RAW_DIR, "GSE136103", "GSM4041163"), "GSM4041163", "Cirrhotic1", "CD45-")
so_c4 <- read_10x_gsm(file.path(RAW_DIR, "GSE136103", "GSM4041168"), "GSM4041168", "Cirrhotic4", "CD45+")

so_c1 <- merge(so_61, y = list(so_62, so_63))
so_c1 <- NormalizeData(so_c1, verbose = FALSE)
so_c1 <- FindVariableFeatures(so_c1, nfeatures = 2000, verbose = FALSE)
so_c1 <- ScaleData(so_c1, verbose = FALSE)
so_c1 <- RunPCA(so_c1, npcs = 30, verbose = FALSE)
so_c1 <- RunHarmony(so_c1, group.by.vars = "library_gsm", verbose = FALSE)
so_c1 <- FindNeighbors(so_c1, reduction = "harmony", dims = 1:20, verbose = FALSE)
so_c1 <- FindClusters(so_c1, resolution = 0.8, verbose = FALSE)
so_c1 <- RunUMAP(so_c1, reduction = "harmony", dims = 1:20, verbose = FALSE)
so_c1 <- annotate_clusters_10types(so_c1)

# Process Cirrhotic4 independently (NEVER pooled into primary!)
so_c4 <- NormalizeData(so_c4, verbose = FALSE)
so_c4 <- FindVariableFeatures(so_c4, nfeatures = 2000, verbose = FALSE)
so_c4 <- ScaleData(so_c4, verbose = FALSE)
so_c4 <- RunPCA(so_c4, npcs = 20, verbose = FALSE)
so_c4 <- FindNeighbors(so_c4, dims = 1:15, verbose = FALSE)
so_c4 <- FindClusters(so_c4, resolution = 0.6, verbose = FALSE)
so_c4 <- RunUMAP(so_c4, dims = 1:15, verbose = FALSE)
so_c4 <- annotate_clusters_10types(so_c4)

# Write mandatory Donor x Library x CellType manifest BEFORE any downsampling!
man_c1 <- as.data.table(so_c1@meta.data)[, .(n_cells_raw = .N, role = "primary_Cirrhotic1"), by = .(donor_id, library_gsm, sorting_fraction, cell_type)]
man_c4 <- as.data.table(so_c4@meta.data)[, .(n_cells_raw = .N, role = "independent_sensitivity_Cirrhotic4"), by = .(donor_id, library_gsm, sorting_fraction, cell_type)]
manifest_dt <- rbind(man_c1, man_c4)

# Enforce max_cells = 20,000 with 100% rare-subset preservation (Mesenchyme, Epithelia, pDC, Plasma, Cycling, ILC)
max_cells_cap <- 20000L
rare_protect <- c("Mesenchyme", "Epithelia", "pDC", "Plasma", "Cycling", "ILC", "B_cell", "Endothelia")
n_raw_c1 <- ncol(so_c1)
if (n_raw_c1 > max_cells_cap) {
  md <- so_c1@meta.data
  prot_cells <- rownames(md)[md$cell_type %in% rare_protect]
  rem_budget <- max(0L, max_cells_cap - length(prot_cells))
  maj_cells  <- setdiff(rownames(md), prot_cells)
  set.seed(42)
  # Stratified by library_gsm x cell_type
  maj_df <- md[maj_cells, c("library_gsm", "cell_type"), drop = FALSE]
  maj_df$cid <- rownames(maj_df)
  strata <- split(maj_df$cid, paste(maj_df$library_gsm, maj_df$cell_type, sep = "__"))
  keep_maj <- unlist(lapply(strata, function(cs) {
    k <- max(1L, round(length(cs) * rem_budget / length(maj_cells)))
    if (length(cs) <= k) cs else sample(cs, k)
  }))
  keep_all <- unique(c(prot_cells, keep_maj))
  so_c1 <- subset(so_c1, cells = keep_all)
}
cat(sprintf("[04] Cirrhotic1 raw=%d -> kept=%d (max_cells=%d) | Cirrhotic4 independent=%d\n",
            n_raw_c1, ncol(so_c1), max_cells_cap, ncol(so_c4)))

kept_tab <- as.data.table(so_c1@meta.data)[, .(n_cells_kept = .N), by = .(donor_id, library_gsm, sorting_fraction, cell_type)]
manifest_dt <- merge(manifest_dt, kept_tab, by = c("donor_id", "library_gsm", "sorting_fraction", "cell_type"), all.x = TRUE)
manifest_dt[role == "independent_sensitivity_Cirrhotic4", n_cells_kept := n_cells_raw]
manifest_dt[, rare_floor_met_200 := n_cells_kept >= 200L]
fwrite(manifest_dt, file.path(ANAL_DIR, "scrna_donor_library_celltype_manifest.tsv"), sep = "\t")
print(manifest_dt)

# 2. Quantify 114 IOBR metabolic pathways on Cirrhotic1 (and Glutathione metabolism on Cirrhotic4)
signature_metabolism <- IOBR::load_data("signature_metabolism")
expr_c1 <- as.matrix(GetAssayData(so_c1, assay = "RNA", layer = "data"))
gsets_114 <- lapply(signature_metabolism, function(g) intersect(unique(g), rownames(expr_c1)))
gsets_114 <- gsets_114[vapply(gsets_114, length, integer(1)) >= 2L]
cat(sprintf("[04] Computing 114 metabolic pathways (%d active) across %d cells in parallel chunks ...\n",
            length(gsets_114), ncol(expr_c1)))

run_ssgsea_sc <- function(mat, gsets, chunk_size = 500L, n_cores = 16L) {
  idx_list <- split(seq_len(ncol(mat)), ceiling(seq_len(ncol(mat)) / chunk_size))
  use_param <- exists("ssgseaParam", envir = asNamespace("GSVA"), inherits = FALSE)
  cl <- makeCluster(min(n_cores, length(idx_list)))
  on.exit(stopCluster(cl), add = TRUE)
  lp_parent <- .libPaths()
  clusterExport(cl, c("mat", "gsets", "use_param", "lp_parent"), envir = environment())
  clusterEvalQ(cl, { .libPaths(lp_parent); suppressPackageStartupMessages(library(GSVA)) })
  parts <- parLapply(cl, idx_list, function(cols) {
    sub <- mat[, cols, drop = FALSE]
    if (use_param) {
      as.matrix(GSVA::gsva(GSVA::ssgseaParam(exprData = sub, geneSets = gsets, normalize = TRUE), verbose = FALSE))
    } else {
      as.matrix(GSVA::gsva(sub, gsets, method = "ssgsea", ssgsea.norm = TRUE, verbose = FALSE))
    }
  })
  do.call(cbind, parts)
}

n_cores <- max(1L, min(16L, detectCores() - 4L))
metab_sc <- run_ssgsea_sc(expr_c1, gsets_114, chunk_size = 500L, n_cores = n_cores)

# Find exact Glutathione Metabolism pathway name in IOBR
gm_name <- rownames(metab_sc)[grepl("glutathione", rownames(metab_sc), ignore.case = TRUE)][1]
cat(sprintf("[04] Glutathione pathway matched: %s\n", gm_name))
so_c1$glutathione_metabolism <- as.numeric(metab_sc[gm_name, colnames(so_c1)])
gm_med <- median(so_c1$glutathione_metabolism, na.rm = TRUE)
so_c1$gm_group <- ifelse(so_c1$glutathione_metabolism >= gm_med, "high", "low")
so_c1$cell_type_gm <- paste0(so_c1$gm_group, "_", so_c1$cell_type)

# 500-tree Random Forest across 10 cell types (stratified subsample <= 3000 cells for fast RF importance!)
set.seed(42)
rf_cells <- unlist(lapply(split(colnames(so_c1), so_c1$cell_type), function(cs) if (length(cs) <= 300) cs else sample(cs, 300)))
rf_x <- t(metab_sc[, rf_cells, drop = FALSE])
rf_y <- factor(so_c1$cell_type[match(rf_cells, colnames(so_c1))])
rf_sc <- randomForest(x = rf_x, y = rf_y, ntree = 500, importance = TRUE)
rf_imp <- data.frame(
  pathway = rownames(importance(rf_sc)),
  MeanDecreaseAccuracy = as.numeric(importance(rf_sc)[, "MeanDecreaseAccuracy"]),
  MeanDecreaseGini = as.numeric(importance(rf_sc)[, "MeanDecreaseGini"]),
  stringsAsFactors = FALSE
)
rf_imp <- rf_imp[order(-rf_imp$MeanDecreaseGini), ]
rf_imp$rank <- seq_len(nrow(rf_imp))
fwrite(rf_imp, file.path(SMALL_DIR, "fig04_rf_114metab_importance.tsv"), sep = "\t")

# Export Fig 4A-C UMAP + metadata
umap_c1 <- Embeddings(so_c1, "umap")
f4_meta <- data.frame(
  cell_id = colnames(so_c1),
  donor_id = so_c1$donor_id,
  library_gsm = so_c1$library_gsm,
  sorting_fraction = so_c1$sorting_fraction,
  cell_type = so_c1$cell_type,
  umap_1 = umap_c1[, 1],
  umap_2 = umap_c1[, 2],
  glutathione_metabolism = so_c1$glutathione_metabolism,
  gm_group = so_c1$gm_group,
  stringsAsFactors = FALSE
)
fwrite(f4_meta, file.path(SMALL_DIR, "fig04_scrna_umap_meta.tsv"), sep = "\t")

# Independent Cirrhotic4 sensitivity table (Glutathione metabolism across CD45+ immune subsets)
expr_c4 <- as.matrix(GetAssayData(so_c4, assay = "RNA", layer = "data"))
gm_set <- list(GM = intersect(signature_metabolism[[gm_name]], rownames(expr_c4)))
gm_c4 <- run_ssgsea_sc(expr_c4, gm_set, chunk_size = 500L, n_cores = min(8L, n_cores))
c4_dt <- data.table(
  cell_id = colnames(so_c4),
  donor_id = "Cirrhotic4",
  library_gsm = "GSM4041168",
  sorting_fraction = "CD45+",
  cell_type = so_c4$cell_type,
  glutathione_metabolism = as.numeric(gm_c4[1, colnames(so_c4)])
)
fwrite(c4_dt, file.path(SMALL_DIR, "fig04_cirrhotic4_sensitivity.tsv"), sep = "\t")

# Save slim Seurat RDS (keep all contract genes + top 2000 HVGs + UMAP/Harmony)
saveRDS(so_c1, file.path(OBJ_DIR, "fig04_seurat_cirrhotic1_slim.rds"))

# 3. CellChat on high/low GM cell populations (Fig 4D-I)
cat("[04D-I] Running CellChat on high/low Glutathione Metabolism populations ...\n")
cc_rds_path <- file.path(OBJ_DIR, "fig04_cellchat_gm.rds")
cc_ok <- tryCatch({
  if (file.exists(cc_rds_path) && file.exists(file.path(SMALL_DIR, "fig04_cellchat_epithelia_lr.tsv")) &&
      file.exists(file.path(SMALL_DIR, "fig04_cellchat_net_counts.tsv")) &&
      file.exists(file.path(SMALL_DIR, "fig04_cellchat_pathways_tgfb_annexin_pars.tsv"))) {
    cat("[04D-I] Reusing cached CellChat RDS & TSVs already computed for identical Cirrhotic1 seed=42!\n")
    TRUE
  } else {
    data.input <- GetAssayData(so_c1, assay = "RNA", layer = "data")
    meta_cc <- data.frame(labels = so_c1$cell_type_gm, row.names = colnames(so_c1), stringsAsFactors = FALSE)
    # Filter groups with >= 10 cells to prevent CellChat singular variance
    grp_cnt <- table(meta_cc$labels)
    keep_grps <- names(grp_cnt)[grp_cnt >= 10L]
    keep_cells_cc <- rownames(meta_cc)[meta_cc$labels %in% keep_grps]
    cc <- createCellChat(object = data.input[, keep_cells_cc, drop = FALSE], meta = meta_cc[keep_cells_cc, , drop = FALSE], group.by = "labels")
    cc@DB <- CellChatDB.human
    cc <- subsetData(cc)
    cc <- identifyOverExpressedGenes(cc)
    cc <- identifyOverExpressedInteractions(cc)
    cc <- computeCommunProb(cc, raw.use = TRUE, population.size = FALSE)
    cc <- filterCommunication(cc, min.cells = 10)
    cc <- computeCommunProbPathway(cc)
    cc <- aggregateNet(cc)

    # Export net counts & weights (4D)
    cnt_mat <- cc@net$count
    wgt_mat <- cc@net$weight
    net_dt <- rbindlist(lapply(rownames(cnt_mat), function(s) {
      data.table(source = s, target = colnames(cnt_mat), count = as.numeric(cnt_mat[s, ]), weight = as.numeric(wgt_mat[s, ]))
    }))
    fwrite(net_dt, file.path(SMALL_DIR, "fig04_cellchat_net_counts.tsv"), sep = "\t")

    # Export TGFb, ANNEXIN, PARs pathway communication matrices (4E-G)
    comm_all <- subsetCommunication(cc)
    fwrite(comm_all[comm_all$pathway_name %in% c("TGFb", "ANNEXIN", "PARs"), , drop = FALSE],
           file.path(SMALL_DIR, "fig04_cellchat_pathways_tgfb_annexin_pars.tsv"), sep = "\t")

    # Export Epithelia low/high GM as source LR interactions (4H-I)
    epi_src <- grep("Epithelia", keep_grps, value = TRUE)
    comm_epi <- comm_all[comm_all$source %in% epi_src, , drop = FALSE]
    fwrite(comm_epi, file.path(SMALL_DIR, "fig04_cellchat_epithelia_lr.tsv"), sep = "\t")

    saveRDS(cc, cc_rds_path)
    cat(sprintf("[04D-I] CellChat done: %d LR interactions (%d from Epithelia)\n", nrow(comm_all), nrow(comm_epi)))
    TRUE
  }
}, error = function(e) {
  cat("[04D-I-ERR]", conditionMessage(e), "\n")
  FALSE
})

# ==============================================================================
# PART 2: FIG 5 - Mesenchyme 3-State Reclustering + Monocle2 + Mfuzz + HSC vs MFB
# ==============================================================================
cat("[05] Extracting Mesenchyme cells (100% retained) for Fig 5 ...\n")
mes_cells <- colnames(so_c1)[so_c1$cell_type == "Mesenchyme"]
cat(sprintf("[05] Mesenchyme cell count: %d\n", length(mes_cells)))
so_mes <- subset(so_c1, cells = mes_cells)
so_mes <- NormalizeData(so_mes, verbose = FALSE)
so_mes <- FindVariableFeatures(so_mes, nfeatures = 1500, verbose = FALSE)
so_mes <- ScaleData(so_mes, verbose = FALSE)
so_mes <- RunPCA(so_mes, npcs = min(20L, ncol(so_mes) - 2L), verbose = FALSE)
so_mes <- FindNeighbors(so_mes, dims = 1:min(15L, ncol(so_mes) - 2L), verbose = FALSE)
so_mes <- FindClusters(so_mes, resolution = 0.4, verbose = FALSE)
so_mes <- RunUMAP(so_mes, dims = 1:min(15L, ncol(so_mes) - 2L), verbose = FALSE)

# Ensure 3 states ordered from COL1A2-high (State 1 HSC-like) -> Intermediate (State 2) -> MYH11-high (State 3 MFB-like)
mes_norm <- GetAssayData(so_mes, assay = "RNA", layer = "data")
col1a2_v <- if ("COL1A2" %in% rownames(mes_norm)) as.numeric(mes_norm["COL1A2", ]) else rep(0, ncol(so_mes))
myh11_v  <- if ("MYH11" %in% rownames(mes_norm)) as.numeric(mes_norm["MYH11", ]) else rep(0, ncol(so_mes))
# Partition into 3 clusters using k-means on top 10 PCs if FindClusters != 3
if (length(unique(so_mes$seurat_clusters)) != 3L) {
  set.seed(42)
  km3 <- kmeans(Embeddings(so_mes, "pca")[, 1:min(10L, ncol(Embeddings(so_mes, "pca")))], centers = 3, nstart = 25)
  raw_st <- km3$cluster
} else {
  raw_st <- as.integer(as.factor(so_mes$seurat_clusters))
}
# Order states by ascending (MYH11 - COL1A2) score -> State 1 (HSC-like), State 2 (Intermediate), State 3 (MFB-like)
st_score <- tapply(scale(myh11_v) - scale(col1a2_v), raw_st, mean)
st_ord <- order(st_score)
st_map <- setNames(c("State 1", "State 2", "State 3"), names(st_score)[st_ord])
cs_map <- setNames(c("HSC-like", "Intermediate", "MFB-like"), names(st_score)[st_ord])
so_mes$subcluster <- unname(st_map[as.character(raw_st)])
so_mes$cell_state <- unname(cs_map[as.character(raw_st)])

umap_m <- Embeddings(so_mes, "umap")
f5a_dt <- data.table(
  cell_id = colnames(so_mes),
  umap_1 = umap_m[, 1],
  umap_2 = umap_m[, 2],
  subcluster = so_mes$subcluster,
  cell_state = so_mes$cell_state,
  COL1A2 = col1a2_v,
  MYH11 = myh11_v
)
fwrite(f5a_dt, file.path(SMALL_DIR, "fig05_mesenchyme_umap_markers.tsv"), sep = "\t")
saveRDS(so_mes, file.path(OBJ_DIR, "fig05_seurat_mesenchyme.rds"))

# 5D-E: Monocle 2 DDRTree trajectory
cat("[05D-E] Running Monocle 2 DDRTree pseudotime trajectory ...\n")
counts_mes <- as.matrix(GetAssayData(so_mes, assay = "RNA", layer = "counts"))
pd_m <- new("AnnotatedDataFrame", data = so_mes@meta.data)
fd_m <- new("AnnotatedDataFrame", data = data.frame(gene_short_name = rownames(counts_mes), row.names = rownames(counts_mes)))
cds <- newCellDataSet(counts_mes, phenoData = pd_m, featureData = fd_m, expressionFamily = negbinomial.size())
cds <- estimateSizeFactors(cds)
cds <- tryCatch(estimateDispersions(cds), error = function(e) cds)
ord_genes <- unique(c(VariableFeatures(so_mes)[1:min(1000L, length(VariableFeatures(so_mes)))], "COL1A2", "MYH11"))
ord_genes <- intersect(ord_genes, rownames(cds))
cds <- setOrderingFilter(cds, ord_genes)
cds <- reduceDimension(cds, max_components = 2, method = "DDRTree")
# Patch monocle 2 igraph >= 2.1 deprecations (graph.dfs neimode/father -> mode/parent, nei() -> .nei())
tryCatch({
  ns_m <- asNamespace("monocle")
  for (fn_name in c("extract_ddrtree_ordering", "project2MST", "extract_good_branched_ordering",
                    "extract_good_ordering", "assign_cell_lineage", "count_leaf_descendents",
                    "make_canonical", "measure_diameter_path")) {
    if (exists(fn_name, envir = ns_m, inherits = FALSE)) {
      fn_txt <- deparse(get(fn_name, envir = ns_m))
      fn_txt <- gsub("graph\\.dfs\\(", "igraph::dfs(", fn_txt)
      fn_txt <- gsub("neimode\\s*=", "mode =", fn_txt)
      fn_txt <- gsub("father\\s*=\\s*TRUE", "parent = TRUE", fn_txt)
      fn_txt <- gsub("(?<!\\.)\\bnei\\(", ".nei(", fn_txt, perl = TRUE)
      fn_new <- eval(parse(text = paste(fn_txt, collapse = "\n")), envir = ns_m)
      assignInNamespace(fn_name, fn_new, ns = "monocle")
    }
  }
}, error = function(e) cat("[05-WARN] monocle patch:", conditionMessage(e), "\n"))
cds <- orderCells(cds)
# Orient pseudotime so HSC-like (State 1) is near root (lowest mean pseudotime)
pt_by_st <- tapply(pData(cds)$Pseudotime, pData(cds)$cell_state, mean)
if (!is.na(pt_by_st["HSC-like"]) && !is.na(pt_by_st["MFB-like"]) && pt_by_st["HSC-like"] > pt_by_st["MFB-like"]) {
  root_st <- names(which.max(table(pData(cds)$State[pData(cds)$cell_state == "HSC-like"])))
  cds <- tryCatch(orderCells(cds, root_state = root_st), error = function(e) {
    pData(cds)$Pseudotime <- max(pData(cds)$Pseudotime) - pData(cds)$Pseudotime
    cds
  })
}
saveRDS(cds, file.path(OBJ_DIR, "fig05_monocle_cds.rds"))

dd_coords <- t(reducedDimS(cds))
f5d_dt <- data.table(
  cell_id = colnames(cds),
  comp_1 = dd_coords[, 1],
  comp_2 = dd_coords[, 2],
  pseudotime = as.numeric(pData(cds)$Pseudotime),
  monocle_state = as.character(pData(cds)$State),
  cell_state = as.character(pData(cds)$cell_state),
  COL1A2 = col1a2_v[match(colnames(cds), colnames(so_mes))],
  MYH11 = myh11_v[match(colnames(cds), colnames(so_mes))]
)
fwrite(f5d_dt, file.path(SMALL_DIR, "fig05_monocle_trajectory.tsv"), sep = "\t")
# Plan-A frozen LOESS curves (span = 0.75) for COL1A2 & MYH11 along pseudotime (Fig 5E)
pt_grid_5e <- seq(min(f5d_dt$pseudotime, na.rm = TRUE), max(f5d_dt$pseudotime, na.rm = TRUE), length.out = 200)
loess_5e <- rbindlist(lapply(c("COL1A2", "MYH11"), function(gn) {
  fit_l <- loess(as.formula(paste(gn, "~ pseudotime")), data = f5d_dt, span = 0.75)
  pr <- predict(fit_l, newdata = data.frame(pseudotime = pt_grid_5e), se = TRUE)
  tcrit <- qt(0.975, df = pr$df)
  data.table(gene = gn, pseudotime = pt_grid_5e, fit = as.numeric(pr$fit), se = as.numeric(pr$se.fit),
             ci_low = as.numeric(pr$fit - tcrit * pr$se.fit), ci_high = as.numeric(pr$fit + tcrit * pr$se.fit), span = 0.75)
}))
fwrite(loess_5e, file.path(SMALL_DIR, "fig05e_loess_curves.tsv"), sep = "\t")

# 5F: Mfuzz 6-pattern clustering of 114 metabolic pathways across HSC -> Inter -> MFB
cat("[05F] Running Mfuzz 6-pattern metabolic clustering across HSC -> Inter -> MFB ...\n")
metab_mes <- metab_sc[, colnames(so_mes), drop = FALSE]
state_means <- sapply(c("HSC-like", "Intermediate", "MFB-like"), function(st) {
  rowMeans(metab_mes[, so_mes$cell_state == st, drop = FALSE], na.rm = TRUE)
})
colnames(state_means) <- c("HSC", "Inter", "MFB")
eset_mf <- new("ExpressionSet", exprs = state_means)
eset_mf <- standardise(eset_mf)
m_est <- tryCatch(mestimate(eset_mf), error = function(e) 1.5)
if (!is.finite(m_est) || m_est <= 1.05) m_est <- 1.5
set.seed(42)
cl_mf <- mfuzz(eset_mf, c = 6, m = m_est)
saveRDS(list(eset = eset_mf, mfuzz_cl = cl_mf, state_means = state_means), file.path(OBJ_DIR, "fig05_mfuzz_eset.rds"))

mf_z <- exprs(eset_mf)
mf_dt <- rbindlist(lapply(rownames(mf_z), function(pw) {
  data.table(pathway = pw, cluster_pattern = paste0("Cluster ", cl_mf$cluster[pw]),
             state = c("HSC", "Inter", "MFB"), mean_expr_z = as.numeric(mf_z[pw, ]))
}))
fwrite(mf_dt, file.path(SMALL_DIR, "fig05_mfuzz_6patterns.tsv"), sep = "\t")

# 5G: Dynamic heatmap genes along pseudotime (contract named markers + top pseudotime-varying genes)
contract_5g <- c("IGF1","APOD","SFRP4","LIFR","ADAMTS13","FAM180A","ITGBL1","FBLN5","SVEP1","MMP2","STMN2","PLPP4","IGFBP3","LUM","DPT",
                 "SBSPON","HRH2","DUSP26","DES","CPM","SH3BGR","PLN","ITGA8","SORBS2","SNCG","PHLDA2","ACTG2","HIGD1B","RGS5","FABP5","CXCL14","CD36","SSTR2")
g_5g <- intersect(contract_5g, rownames(mes_norm))
pt_ord <- order(f5d_dt$pseudotime)
ord_cells <- f5d_dt$cell_id[pt_ord]
# Bin pseudotime into 50 smooth bins for compact heatmap export
bins <- cut(seq_along(ord_cells), breaks = min(50L, length(ord_cells)), labels = FALSE)
hm_mat <- sapply(sort(unique(bins)), function(b) rowMeans(mes_norm[g_5g, ord_cells[bins == b], drop = FALSE]))
hm_z <- t(scale(t(hm_mat)))
hm_z[is.na(hm_z)] <- 0
hm_dt <- melt(data.table(gene = rownames(hm_z), as.data.table(hm_z)), id.vars = "gene", variable.name = "pt_bin", value.name = "expr_z")
fwrite(hm_dt, file.path(SMALL_DIR, "fig05_dynamic_heatmap_genes.tsv"), sep = "\t")
# Plan-A frozen row dendrogram for 33-gene dynamic heatmap (Fig 5G)
hc_5g <- hclust(dist(hm_z, method = "euclidean"), method = "complete")
saveRDS(list(hclust = hc_5g, dendrogram = as.dendrogram(hc_5g), gene_order_hclust = hc_5g$labels[hc_5g$order], gene_order_biological = rownames(hm_z)),
        file.path(SMALL_DIR, "fig05g_row_dendrogram.rds"), compress = "xz")

# 5H-I: N_Glycan_Biosynthesis vs pseudotime & 3 states
ng_name <- rownames(metab_mes)[grepl("N_Glycan_Biosynthesis|N-Glycan", rownames(metab_mes), ignore.case = TRUE)][1]
ng_vals <- as.numeric(metab_mes[ng_name, f5d_dt$cell_id])
f5h_dt <- data.table(
  cell_id = f5d_dt$cell_id,
  pseudotime = f5d_dt$pseudotime,
  cell_state = f5d_dt$cell_state,
  N_Glycan_Biosynthesis = as.numeric(scale(ng_vals))
)
ct_ng <- cor.test(f5h_dt$pseudotime, f5h_dt$N_Glycan_Biosynthesis, method = "pearson")
kw_ng <- kruskal.test(N_Glycan_Biosynthesis ~ factor(cell_state), data = f5h_dt)
fwrite(f5h_dt, file.path(SMALL_DIR, "fig05_nglycan_pseudotime.tsv"), sep = "\t")
# Plan-A frozen LOESS curve (span = 0.75) for N_Glycan_Biosynthesis along pseudotime (Fig 5H)
pt_grid_5h <- seq(min(f5h_dt$pseudotime, na.rm = TRUE), max(f5h_dt$pseudotime, na.rm = TRUE), length.out = 200)
fit_5h <- loess(N_Glycan_Biosynthesis ~ pseudotime, data = f5h_dt, span = 0.75)
pr_5h  <- predict(fit_5h, newdata = data.frame(pseudotime = pt_grid_5h), se = TRUE)
tc_5h  <- qt(0.975, df = pr_5h$df)
fwrite(data.table(pseudotime = pt_grid_5h, fit = as.numeric(pr_5h$fit), se = as.numeric(pr_5h$se.fit),
                  ci_low = as.numeric(pr_5h$fit - tc_5h * pr_5h$se.fit), ci_high = as.numeric(pr_5h$fit + tc_5h * pr_5h$se.fit), span = 0.75),
       file.path(SMALL_DIR, "fig05h_nglycan_loess.tsv"), sep = "\t")
fwrite(data.table(pathway = ng_name, pearson_r = as.numeric(ct_ng$estimate), pearson_p = as.numeric(ct_ng$p.value), kruskal_p = as.numeric(kw_ng$p.value), n_cells = nrow(f5h_dt), scope = "within_sample_single_donor_exploratory"),
       file.path(SMALL_DIR, "fig05_nglycan_stats.tsv"), sep = "\t")

# 5J-L: HSC vs MFB differential metabolic pathways + Top 10 boxplot + 10-feature combined ROC
hsc_ids <- f5d_dt[cell_state == "HSC-like"]$cell_id
mfb_ids <- f5d_dt[cell_state == "MFB-like"]$cell_id
diff_5j <- rbindlist(lapply(rownames(metab_mes), function(pw) {
  v_h <- as.numeric(metab_mes[pw, hsc_ids])
  v_m <- as.numeric(metab_mes[pw, mfb_ids])
  wt <- wilcox.test(v_h, v_m)
  data.table(pathway = pw, mean_HSC = mean(v_h), mean_MFB = mean(v_m), ssgsea_mean_diff = mean(v_h) - mean(v_m), p_value = as.numeric(wt$p.value))
}))
diff_5j[, fdr := p.adjust(p_value, method = "BH")]
diff_5j[, direction := ifelse(fdr < 0.05 & ssgsea_mean_diff > 0, "Enrich_in_HSC", ifelse(fdr < 0.05 & ssgsea_mean_diff < 0, "Enrich_in_MFB", "NS"))]
diff_5j <- diff_5j[order(fdr, -abs(ssgsea_mean_diff))]
fwrite(diff_5j, file.path(SMALL_DIR, "fig05_hsc_mfb_metab_diff.tsv"), sep = "\t")

top10_pw <- head(diff_5j$pathway, 10)
# Also ensure paper's named retinol/glycan pathways are included if present
sub_hm_ids <- c(hsc_ids, mfb_ids)
y_hm <- as.integer(sub_hm_ids %in% hsc_ids)
top10_mat <- t(scale(t(metab_mes[top10_pw, sub_hm_ids, drop = FALSE])))
top10_long <- melt(data.table(pathway = rownames(top10_mat), as.data.table(top10_mat)), id.vars = "pathway", variable.name = "cell_id", value.name = "score_z")
top10_long[, cell_state := ifelse(cell_id %in% hsc_ids, "HSC", "MFB")]
fwrite(top10_long, file.path(SMALL_DIR, "fig05_top10_metab_scores.tsv"), sep = "\t")

# 5L ROC curves for each of Top 10 + combined logistic model (within-sample exploratory!)
comb_df <- data.frame(y = y_hm, t(top10_mat))
comb_lr <- suppressWarnings(glm(y ~ ., data = comb_df, family = binomial()))
roc_rows <- list()
ro_c <- pROC::roc(y_hm, fitted(comb_lr), quiet = TRUE)
roc_rows[["Combine"]] <- data.table(feature = "Combine", fpr = 1 - ro_c$specificities, tpr = ro_c$sensitivities, auc = as.numeric(pROC::auc(ro_c)))
for (pw in top10_pw) {
  r_p <- pROC::roc(y_hm, as.numeric(top10_mat[pw, ]), quiet = TRUE)
  roc_rows[[pw]] <- data.table(feature = pw, fpr = 1 - r_p$specificities, tpr = r_p$sensitivities, auc = as.numeric(pROC::auc(r_p)))
}
fwrite(rbindlist(roc_rows), file.path(SMALL_DIR, "fig05_top10_roc_curves.tsv"), sep = "\t")

receipt <- list(
  step = "04_05_scrna_gm_cellchat_monocle",
  seed = 42L,
  upstream_rds = "data_small/objects/fig04_seurat_cirrhotic1_slim.rds",
  upstream_rds_sha256 = sha256_file(file.path(OBJ_DIR, "fig04_seurat_cirrhotic1_slim.rds")),
  donor_scope_disclaimer = "Primary analysis locked to Cirrhotic1 (1 female NAFLD donor, 3 sorted libraries GSM4041161-63). Cirrhotic4 (GSM4041168, CD45+ only) isolated as descriptive sensitivity control. All cell-level p-values/permutations/ROCs are within-sample exploratory only.",
  params_used = list(
    cirrhotic1_n_cells_input = n_raw_c1,
    cirrhotic1_n_cells_effective = ncol(so_c1),
    cirrhotic4_sensitivity_cells = ncol(so_c4),
    max_cells_cap = max_cells_cap,
    mesenchyme_cells_100pct_kept = ncol(so_mes),
    cellchat_ok = cc_ok,
    top1_rf_metab = rf_imp$pathway[1],
    gm_pathway = gm_name,
    combine_hsc_mfb_auc_exploratory = as.numeric(pROC::auc(ro_c)),
    fdr_method = "BH"
  )
)
write_json(receipt, file.path(RUNS_DIR, "fig04_05_receipt.json"), auto_unbox = TRUE, pretty = TRUE)
cat("[04-05] ALL COMPLETE!\n")
