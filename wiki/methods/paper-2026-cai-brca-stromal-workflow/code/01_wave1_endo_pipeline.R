# ============================================================
# Stage 5 Wave 1A - Script 1: Endothelial (EC) pipeline
# Input : data_raw/zenodo_19562098/sub_Endo_re_analysis.qs (47,327 x 83,477)
# Seed  : 42 | single-threaded | peak RSS budget < 5.5 GB
# Spec  : runs/devin_spec_wave1a_endo_pvl.md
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
  library(qs)
  library(data.table)
  library(dplyr)
  library(ggplot2)
})

TAB_DIR <- file.path(PAPER_ROOT, "data_small", "tables")
OBJ_DIR <- file.path(PAPER_ROOT, "data_small", "objects")
RUN_DIR <- file.path(PAPER_ROOT, "runs")
WIKI_LOG <- file.path(RUN_DIR, "wiki_stage5_calls.jsonl")
QS_ENDO <- file.path(PAPER_ROOT, "data_raw", "zenodo_19562098", "sub_Endo_re_analysis.qs")
MOESM3  <- file.path(PAPER_ROOT, "intake", "supp", "41698_2026_1718_MOESM3_ESM.xlsx")

# ---------- helpers ----------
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

trim_chr_meta <- function(md, cols) {
  for (cl in intersect(cols, colnames(md))) {
    if (is.character(md[[cl]]) || is.factor(md[[cl]])) {
      v <- as.character(md[[cl]])
      v <- iconv(v, from = "", to = "UTF-8", sub = "byte")
      md[[cl]] <- trimws(v)
    }
  }
  md
}

step <- "01_endo"

# ============================================================
# STEP 1: Load & clean metadata (full 83,477 cells)
# ============================================================
message("[1] loading Endo object ...")
t_load <- proc.time()[3]
obj <- qs::qread(QS_ENDO, nthreads = 1L)
if (!(obj@active.assay %in% names(obj@assays))) {
  DefaultAssay(obj) <- names(obj@assays)[1]
}
stopifnot(inherits(obj, "Seurat"))

md <- obj@meta.data
md <- trim_chr_meta(md, c("GSE_number", "Tissue", "Molecular_subtype", "Case_ID", "orig.ident", "subclusters"))
md$patient_id <- paste0(md$GSE_number, "::", ifelse(nzchar(md$Case_ID), md$Case_ID, md$orig.ident))
obj@meta.data <- md

n_cells    <- ncol(obj)
n_samples  <- length(unique(md$orig.ident))
n_patients <- length(unique(md$patient_id))
n_gse      <- length(unique(md$GSE_number))
sub_levels <- sort(unique(md$subclusters))
tissue_lv  <- sort(unique(md$Tissue))
subtype_lv <- sort(unique(md$Molecular_subtype))
message(sprintf("    cells=%d samples=%d patients=%d gse=%d | Tissue: %s | subtypes: %s",
                n_cells, n_samples, n_patients, n_gse,
                paste(tissue_lv, collapse = ","), paste(subtype_lv, collapse = ",")))

# detected genes (full-cohort background for KEGG ORA) - sparse rowSums, cheap
counts_full <- get_layer(obj, "counts")
detected_genes <- rownames(counts_full)[Matrix::rowSums(counts_full > 0) > 0]

# marker expression floor for display subset (non-zero marker counts per cell)
endo_markers <- c("PECAM1","VWF","CD34","SEMA3G","DLL4","CD36","PGF","HIF1A","CD74","DOCK4",
                  "CD24","COL1A1","IL6","HMOX1","CCL21","ACKR1","RGCC","LYVE1","FLT1","KDR","NRP1","CCL14")
mk_in <- intersect(endo_markers, rownames(counts_full))
marker_hit <- Matrix::colSums(counts_full[mk_in, , drop = FALSE] > 0) > 0

# reconciliation table
sub_tab <- as.data.frame(table(subcluster = md$subclusters), stringsAsFactors = FALSE)
colnames(sub_tab)[2] <- "n_cells"
pt_tissue <- as.data.frame.matrix(table(patient_id = md$patient_id, tissue = md$Tissue))
pt_tissue$patient_id <- rownames(pt_tissue)
tum_col  <- grep("tumou?r", colnames(pt_tissue), ignore.case = TRUE, value = TRUE)
ln_col   <- grep("lymph|LN", colnames(pt_tissue), ignore.case = TRUE, value = TRUE)
paired_pt_ln <- character(0)
if (length(tum_col) && length(ln_col)) {
  paired_pt_ln <- pt_tissue$patient_id[pt_tissue[[tum_col[1]]] > 0 & pt_tissue[[ln_col[1]]] > 0]
}
recon <- rbind(
  data.frame(section = "summary", key = c("n_cells","n_samples","n_patients","n_gse","n_subclusters"),
             subkey = NA, value = c(n_cells, n_samples, n_patients, n_gse, length(sub_levels))),
  data.frame(section = "subcluster_counts", key = sub_tab$subcluster, subkey = NA, value = sub_tab$n_cells),
  data.frame(section = "tissue_counts", key = names(table(md$Tissue)), subkey = NA, value = as.integer(table(md$Tissue))),
  data.frame(section = "subtype_counts", key = names(table(md$Molecular_subtype)), subkey = NA, value = as.integer(table(md$Molecular_subtype))),
  data.frame(section = "paired_PT_LN", key = "n_patients_with_both_tumor_and_lymphnode",
             subkey = NA, value = length(paired_pt_ln)),
  data.frame(section = "paired_PT_LN", key = "paired_patient_ids",
             subkey = NA, value = paste(paired_pt_ln, collapse = ";")),
  data.frame(section = "patient_tissue_cells", key = rep(pt_tissue$patient_id, length(tissue_lv)),
             subkey = rep(tissue_lv, each = nrow(pt_tissue)),
             value = as.vector(t(as.matrix(pt_tissue[, tissue_lv, drop = FALSE]))))
)
fwrite(recon, file.path(TAB_DIR, "endo_full_cohort_reconciliation.tsv"), sep = "\t")

# ============================================================
# STEP 2: Ro/e (DIRECT wiki call, full cohort) + patient proportions
# ============================================================
message("[2] Ro/e enrichment + patient-level proportions ...")
source(file.path(RWIKI_ROOT, "wiki/methods/cell-proportion-composition/code/roe_tissue_enrichment.R"))

roe_tissue <- timed_wiki_call(
  step, "wiki/methods/cell-proportion-composition/code/roe_tissue_enrichment.R",
  "direct_use", "meta_df=full Endo meta.data; cluster_col=subclusters, group_col=Tissue",
  function() run_roe_tissue_enrichment(md, cluster_col = "subclusters", group_col = "Tissue"))
roe_subtype <- timed_wiki_call(
  step, "wiki/methods/cell-proportion-composition/code/roe_tissue_enrichment.R",
  "direct_use", "meta_df=full Endo meta.data; cluster_col=subclusters, group_col=Molecular_subtype",
  function() run_roe_tissue_enrichment(md, cluster_col = "subclusters", group_col = "Molecular_subtype"))

for (nm in c("roe_tissue", "roe_subtype")) {
  r <- get(nm)
  out <- r$roe_long
  out$chi2_statistic <- r$chi_square$statistic
  out$chi2_df <- r$chi_square$df
  out$chi2_p <- r$chi_square$p_value
  out$chi2_warning <- ifelse(is.null(r$chi_square$warning), NA, r$chi_square$warning)
  fwrite(out, file.path(TAB_DIR, paste0("endo_", nm, ".tsv")), sep = "\t")
}

# Zero-filled patient-level proportions across tissues
pt <- expand.grid(patient_id = unique(md$patient_id), Tissue = tissue_lv,
                  subcluster = sub_levels, stringsAsFactors = FALSE)
pt <- pt[paste(pt$patient_id, pt$Tissue) %in% paste(md$patient_id, md$Tissue), ]
obs <- as.data.frame(table(patient_id = md$patient_id, Tissue = md$Tissue, subcluster = md$subclusters))
colnames(obs)[4] <- "count"
pt <- merge(pt, obs, by = c("patient_id","Tissue","subcluster"), all.x = TRUE)
pt$count[is.na(pt$count)] <- 0L
totals <- aggregate(count ~ patient_id + Tissue, data = pt, sum)
colnames(totals)[3] <- "total_endo"
pt <- merge(pt, totals, by = c("patient_id","Tissue"))
pt$proportion <- pt$count / pmax(pt$total_endo, 1)
fwrite(pt, file.path(TAB_DIR, "endo_patient_proportions.tsv"), sep = "\t")

# KW across tissues per subcluster + pairwise Wilcoxon + BH-FDR
npat_tissue <- aggregate(patient_id ~ Tissue, data = unique(pt[, c("patient_id","Tissue")]),
                         FUN = length)
colnames(npat_tissue)[2] <- "n_patients"
stats_rows <- list()
pairwise_p <- data.frame()
for (sc in sub_levels) {
  d <- pt[pt$subcluster == sc, ]
  kw <- tryCatch(stats::kruskal.test(proportion ~ Tissue, data = d),
                 error = function(e) NULL)
  stats_rows[[length(stats_rows) + 1]] <- data.frame(
    subcluster = sc, test = "kruskal_wallis", comparison = paste(tissue_lv, collapse = " vs "),
    statistic = ifelse(is.null(kw), NA, unname(kw$statistic)),
    p_value = ifelse(is.null(kw), NA, kw$p.value))
  cb <- combn(tissue_lv, 2, simplify = FALSE)
  for (pr in cb) {
    d1 <- d$proportion[d$Tissue == pr[1]]; d2 <- d$proportion[d$Tissue == pr[2]]
    w <- tryCatch(suppressWarnings(stats::wilcox.test(d1, d2, exact = FALSE)),
                  error = function(e) NULL)
    pairwise_p <- rbind(pairwise_p, data.frame(
      subcluster = sc, test = "wilcoxon_pairwise",
      comparison = paste(pr, collapse = " vs "),
      statistic = ifelse(is.null(w), NA, unname(w$statistic)),
      p_value = ifelse(is.null(w), NA, w$p.value),
      n_patients_g1 = length(d1), n_patients_g2 = length(d2)))
  }
}
stats_df <- rbindlist(c(stats_rows, list(pairwise_p)), fill = TRUE)
stats_df$p_adj_BH <- NA
kw_idx <- stats_df$test == "kruskal_wallis" & !is.na(stats_df$p_value)
wx_idx <- stats_df$test == "wilcoxon_pairwise" & !is.na(stats_df$p_value)
stats_df$p_adj_BH[kw_idx] <- p.adjust(stats_df$p_value[kw_idx], method = "BH")
stats_df$p_adj_BH[wx_idx] <- p.adjust(stats_df$p_value[wx_idx], method = "BH")
npat_str <- paste(sprintf("%s=%d", npat_tissue$Tissue, npat_tissue$n_patients), collapse = ";")
stats_df$n_patients_per_tissue <- npat_str
fwrite(stats_df, file.path(TAB_DIR, "endo_patient_prop_stats.tsv"), sep = "\t")

# ============================================================
# STEP 3: unbiased (2400) vs display (2400) subsets, then free full object
# ============================================================
message("[3] stratified unbiased + display sampling ...")
set.seed(42)
cells_by_sc <- split(colnames(obj), md$subclusters)
unbiased_cells <- unlist(lapply(names(cells_by_sc), function(sc) {
  cells <- cells_by_sc[[sc]]
  quota <- min(200L, length(cells))
  strata <- split(cells, md[cells, "Tissue"])
  alloc <- floor(quota * lengths(strata) / length(cells))
  alloc[lengths(strata) > 0 & alloc == 0] <- 1L
  while (sum(alloc) > quota) { i <- which.max(alloc); alloc[i] <- alloc[i] - 1L }
  while (sum(alloc) < quota) {
    i <- which.max(lengths(strata) - alloc)
    if (lengths(strata)[i] <= alloc[i]) break
    alloc[i] <- alloc[i] + 1L
  }
  unlist(mapply(function(cs, k) sample(cs, min(k, length(cs))), strata, alloc, SIMPLIFY = FALSE))
}))
unbiased_cells <- as.character(unbiased_cells)

display_cells <- unlist(lapply(names(cells_by_sc), function(sc) {
  cells <- cells_by_sc[[sc]]
  quota <- min(200L, length(cells))
  pos <- cells[marker_hit[cells]]; neg <- cells[!marker_hit[cells]]
  take <- c(sample(pos, min(quota, length(pos))))
  if (length(take) < quota) take <- c(take, sample(neg, min(quota - length(take), length(neg))))
  take
}))
display_cells <- as.character(display_cells)
message(sprintf("    unbiased=%d display=%d", length(unbiased_cells), length(display_cells)))

endo_unbiased <- subset(obj, cells = unbiased_cells)
endo_display  <- subset(obj, cells = display_cells)
rm(obj, counts_full, marker_hit); invisible(gc(verbose = FALSE))

# ============================================================
# STEP 4: fastMNN + wiki clustering + SCP native check
# ============================================================
message("[4] fastMNN recompute + clustering + SCP check ...")
endo_unbiased <- NormalizeData(endo_unbiased, normalization.method = "LogNormalize",
                               scale.factor = 10000, verbose = FALSE)
endo_unbiased <- FindVariableFeatures(endo_unbiased, selection.method = "vst",
                                      nfeatures = 3000, verbose = FALSE)
hvg3000 <- VariableFeatures(endo_unbiased)
logmat_hvg <- as.matrix(get_layer(endo_unbiased, "data")[hvg3000, , drop = FALSE])
mnn <- batchelor::fastMNN(logmat_hvg, batch = endo_unbiased$GSE_number, d = 20)
corr <- SingleCellExperiment::reducedDim(mnn, "corrected")
corr <- corr[colnames(endo_unbiased), , drop = FALSE]
endo_unbiased[["fastMNN_recomputed"]] <- CreateDimReducObject(
  embeddings = corr, key = "fastMNNrecomp_", assay = DefaultAssay(endo_unbiased))
endo_unbiased <- RunUMAP(endo_unbiased, reduction = "fastMNN_recomputed", dims = 1:20,
                         reduction.name = "umap_fastmnn_recomputed", verbose = FALSE)

source(file.path(RWIKI_ROOT, "wiki/methods/cell-clustering/code/clustering.R"))
clu <- timed_wiki_call(
  step, "wiki/methods/cell-clustering/code/clustering.R",
  "param_or_interface_adapt",
  "reduction=fastMNN_recomputed (batchelor native, batch=GSE_number); dims=1:20; resolution=0.6; seed fixed in wrapper=11",
  function() run_seurat_clustering(endo_unbiased, reduction = "fastMNN_recomputed",
                                   dims = 1:20, resolution = 0.6))
fwrite(clu, file.path(TAB_DIR, "endo_clustering_recomputed.tsv"), sep = "\t")

scp_status <- "not_run"
t0 <- proc.time()[3]
scp_status <- tryCatch({
  p1 <- SCP::CellDimPlot(endo_display, group.by = "subclusters", reduction = "fastMNNUMAP2D")
  p2 <- SCP::FeatureDimPlot(endo_display, features = "PGF", reduction = "fastMNNUMAP2D")
  if (inherits(p1, "ggplot") && inherits(p2, "ggplot")) "ok" else "not_ggplot"
}, error = function(e) paste0("error: ", conditionMessage(e)))
log_wiki_call(step, "SCP 0.5.6 native API check (CellDimPlot/FeatureDimPlot)",
              "native_check", scp_status, proc.time()[3] - t0,
              "ggplot objects built only; no Stage-6 figure saved")

# ============================================================
# STEP 5: Markers + module scores + PROGENy + decoupleR sensitivity
# ============================================================
message("[5] FindAllMarkers + module scores + PROGENy ...")
Idents(endo_unbiased) <- "subclusters"
mk <- FindAllMarkers(endo_unbiased, only.pos = TRUE, min.pct = 0.1,
                     logfc.threshold = 0.25, test.use = "wilcox", verbose = FALSE)
dash2orig <- setNames(sub_levels, gsub("_", "-", sub_levels))
mk$cluster <- ifelse(as.character(mk$cluster) %in% names(dash2orig),
                     unname(dash2orig[as.character(mk$cluster)]), as.character(mk$cluster))
fwrite(as.data.frame(mk), file.path(TAB_DIR, "endo_markers_deg.tsv"), sep = "\t")

# functional gene z-score summary (AverageExpression + pct per subcluster)
avg <- AverageExpression(endo_unbiased, assays = DefaultAssay(endo_unbiased),
                         features = mk_in, group.by = "subclusters", verbose = FALSE)[[1]]
colnames(avg) <- ifelse(colnames(avg) %in% names(dash2orig), unname(dash2orig[colnames(avg)]), colnames(avg))
cnt <- get_layer(endo_unbiased, "data")[mk_in, , drop = FALSE]
pct <- sapply(sub_levels, function(sc) {
  cs <- colnames(endo_unbiased)[endo_unbiased$subclusters == sc]
  Matrix::rowMeans(cnt[, cs, drop = FALSE] > 0)
})
avg_z <- t(scale(t(as.matrix(avg))))
fg <- data.frame(
  gene = rep(rownames(avg), ncol(avg)),
  subcluster = rep(colnames(avg), each = nrow(avg)),
  mean_expr = as.vector(as.matrix(avg)),
  zscore = as.vector(avg_z),
  pct_expressing = as.vector(pct[, colnames(avg), drop = FALSE]),
  stringsAsFactors = FALSE)
fwrite(fg, file.path(TAB_DIR, "endo_functional_genes_zscore.tsv"), sep = "\t")

# module scores: Angiogenic (MSigDB HALLMARK_ANGIOGENESIS, canonical stand-in; upstream
# did not publish its angiogenic list) + upstream Tip/Stalk lists verbatim
Tip_cell <- c("ADM","ANGPT2","ANKRD37","APLN","C1QTNF6","CD93","CLDN5","COL4A1",
              "COL4A2","COTL1","CXCR4","DLL4","EDNRB","ESM1","FSCN1","GPIHBP1",
              "HSPG2","IGFBP3","INHBB","ITGA5","JUP","KCNE3","KCNJ8","KDR",
              "LAMA4","LAMB1","LAMC1","LXN","MARCKS","MARCKSL1","MCAM","MEST",
              "MYH9","MYO1B","N4BP3","NID2","NOTCH4","PDGFB","PGF","PLOD1",
              "PLXND1","PMEPA1","PTN","RAMP3","RBP1","RGCC","RHOC","SMAD1",
              "SOX17","SOX4","SPARC","TCF4","UNC5B","VIM")
Stalk_cell <- c("ACKR1","AQP1","C1QTNF9","CD36","CSRP2","EHD4","FBLN5","HSPB1",
                "LIGP1","IL6ST","JAM2","LGALS3","LRG1","MEOX2","PLSCR2","SDPR",
                "SELP","SPINT2","TGFBI","TGM2","TMEM176A","TMEM176B","TMEM252",
                "TSPAN7","VEGFR1","VWF")
Angiogenic <- c("APLN","APP","CAV1","CCND2","COL3A1","COL5A2","CXCL6","FGFR1","FSTL1",
                "ITGAV","JAG2","KCNJ8","LECT1","LEPR","LPL","LRPAP1","LUM","MSX1",
                "NRP1","OLR1","PDGFA","PF4","PGLYRP1","POSTN","PRG2","PTK2","SERPINA5",
                "SLCO2A1","SPP1","STC1","THBD","TIMP2","TNFRSF21","VAV2","VCAN","VEGFA")
sigs <- list(Angiogenic_Score = Angiogenic, Tip_like_Score = Tip_cell, Stalk_like_Score = Stalk_cell)
for (s in names(sigs)) {
  for (target in c("endo_unbiased", "endo_display")) {
    o <- get(target)
    o <- AddModuleScore(o, features = list(intersect(sigs[[s]], rownames(o))), name = s, verbose = FALSE)
    colnames(o@meta.data)[colnames(o@meta.data) == paste0(s, "1")] <- s
    assign(target, o)
  }
}
meta_unb <- data.frame(cell = colnames(endo_unbiased),
                       subcluster = as.character(endo_unbiased$subclusters),
                       stringsAsFactors = FALSE)
# persist display object now (module scores included), then free its memory
saveRDS(endo_display, file.path(OBJ_DIR, "seurat_ec_display.rds"))
rm(endo_display); invisible(gc(verbose = FALSE))

# ============================================================
# STEP 6: Trajectories - destiny + monocle3 + scTour export
# (runs while memory is cleanest; independent of the metabolism block)
# ============================================================
message("[6] destiny + monocle3 + scTour export ...")
source(file.path(RWIKI_ROOT, "wiki/methods/trajectory-inference/code/destiny_diffusionmap.R"))
hvg2000 <- hvg3000[1:2000]
counts_hvg <- get_layer(endo_unbiased, "counts")[hvg2000, , drop = FALSE]
dm_wiki <- timed_wiki_call(
  step, "wiki/methods/trajectory-inference/code/destiny_diffusionmap.R",
  "param_or_interface_adapt",
  "input=top-2000 HVG counts of endo_unbiased; n_pcs=12 n_eigs=4 seed=42",
  function() run_destiny_diffusionmap(counts_hvg, n_pcs = 12L, n_eigs = 4L, seed = 42L))

mnn_pca <- Embeddings(endo_unbiased, "fastMNN_recomputed")[, 1:20, drop = FALSE]
dm_fm <- suppressWarnings(destiny::DiffusionMap(mnn_pca, n_eigs = 4L, verbose = FALSE))
ev_fm <- destiny::eigenvectors(dm_fm)[, 1:3, drop = FALSE]
dm_tab <- merge(dm_wiki,
                data.frame(cell_id = rownames(ev_fm),
                           DC1_fastMNN = ev_fm[, 1], DC2_fastMNN = ev_fm[, 2],
                           stringsAsFactors = FALSE),
                by = "cell_id")
fwrite(dm_tab, file.path(TAB_DIR, "endo_diffusionmap.tsv"), sep = "\t")
saveRDS(list(wiki_counts_dm = dm_wiki, fastmnn_embed_dm = dm_fm),
        file.path(OBJ_DIR, "destiny_dm_ec.rds"))

# monocle3 with embedded fastMNNUMAP2D, deterministic root = modal vertex of C4_tips_PGF+
cds <- monocle3::new_cell_data_set(
  get_layer(endo_unbiased, "counts"),
  cell_metadata = endo_unbiased@meta.data,
  gene_metadata = data.frame(gene_short_name = rownames(endo_unbiased),
                             row.names = rownames(endo_unbiased)))
cds <- monocle3::preprocess_cds(cds, num_dim = 30)
cds <- monocle3::reduce_dimension(cds, reduction_method = "UMAP", preprocess_method = "PCA")
umap_emb <- Embeddings(endo_unbiased, "fastMNNUMAP2D")
cds@int_colData$reducedDims$UMAP <- umap_emb[colnames(cds), , drop = FALSE]
cds <- monocle3::cluster_cells(cds, reduction_method = "UMAP")
cds <- monocle3::learn_graph(cds)
cv <- cds@principal_graph_aux[["UMAP"]]$pr_graph_cell_proj_closest_vertex
cv_vec <- if (is.null(dim(cv))) as.character(cv[colnames(cds)]) else as.character(cv[colnames(cds), 1])
names(cv_vec) <- colnames(cds)
tip_cells <- colnames(cds)[as.character(SummarizedExperiment::colData(cds)$subclusters) == "C4_tips_PGF+"]
root_tab <- sort(table(cv_vec[tip_cells]), decreasing = TRUE)
pg_names <- igraph::V(cds@principal_graph$UMAP)$name
root_node <- pg_names[match(names(root_tab)[1], gsub("^Y_", "", pg_names))]
if (is.na(root_node)) root_node <- names(root_tab)[1]
message(sprintf("    monocle3 root node=%s (C4_tips_PGF+ modal vertex; %d/%d tip cells)",
                root_node, as.integer(root_tab[1]), length(tip_cells)))
cds <- monocle3::order_cells(cds, root_pr_nodes = root_node)
ptime <- monocle3::pseudotime(cds, reduction_method = "UMAP")
pt_tab <- data.frame(cell_id = colnames(cds), pseudotime = as.numeric(ptime),
                     closest_vertex = cv_vec,
                     subcluster = as.character(SummarizedExperiment::colData(cds)$subclusters),
                     Tissue = as.character(SummarizedExperiment::colData(cds)$Tissue),
                     stringsAsFactors = FALSE)
fwrite(pt_tab, file.path(TAB_DIR, "endo_monocle3_pseudotime.tsv"), sep = "\t")
saveRDS(cds, file.path(OBJ_DIR, "monocle3_cds_ec.rds"))
log_wiki_call(step, "monocle3 native branch (learn_graph + order_cells)",
              "native_new_branch", "ok", 0,
              sprintf("num_dim=30; UMAP replaced with embedded fastMNNUMAP2D; deterministic root=%s", root_node))
rm(cds, umap_emb); invisible(gc(verbose = FALSE))

# scTour export: top-2000 HVG counts + cell metadata
sct_counts <- as.matrix(counts_hvg)
sct_df <- data.frame(gene = rownames(sct_counts), sct_counts, check.names = FALSE)
fwrite(sct_df, file.path(TAB_DIR, "endo_sctour_input_counts.tsv.gz"), sep = "\t", compress = "gzip")
fwrite(data.frame(cell_id = colnames(endo_unbiased),
                  subcluster = meta_unb$subcluster,
                  Tissue = endo_unbiased$Tissue,
                  Molecular_subtype = endo_unbiased$Molecular_subtype,
                  patient_id = endo_unbiased$patient_id,
                  GSE_number = endo_unbiased$GSE_number),
       file.path(TAB_DIR, "endo_sctour_cellmeta.tsv"), sep = "\t")
rm(sct_counts, sct_df, counts_hvg, dm_wiki, dm_fm, dm_tab); invisible(gc(verbose = FALSE))

# ============================================================
# STEP 7: PROGENy + decoupleR + KEGG ORA + scMetabolism(AUCell) + limma + VISION
# ============================================================
# PROGENy via wiki (top=500, organism=Human) on unbiased log-normalized matrix
source(file.path(RWIKI_ROOT, "wiki/methods/gene-set-scoring/code/progeny_pathway_activity.R"))
expr_log <- get_layer(endo_unbiased, "data")
meta_unb <- data.frame(cell = colnames(endo_unbiased),
                       subcluster = as.character(endo_unbiased$subclusters),
                       stringsAsFactors = FALSE)
prog <- timed_wiki_call(
  step, "wiki/methods/gene-set-scoring/code/progeny_pathway_activity.R",
  "param_or_interface_adapt",
  "top=500L organism='Human' perm=1 scale=FALSE per upstream; input=endo_unbiased log-normalized genes x cells",
  function() run_progeny_pathway_activity(expr_log, meta_unb,
                                          cell_col = "cell", group_col = "subcluster",
                                          organism = "Human", top = 500L, perm = 1L))
fwrite(prog$subcluster_zscore, file.path(TAB_DIR, "endo_progeny_top500.tsv"), sep = "\t")
fwrite(prog$cell_scores, file.path(TAB_DIR, "endo_progeny_top500_cellscores.tsv"), sep = "\t")

# decoupleR two-step sensitivity: get_progeny(human, top=1000) -> run_aucell
t0 <- proc.time()[3]
sens <- tryCatch({
  net <- decoupleR::get_progeny(organism = "human", top = 1000)
  genes_in <- intersect(rownames(endo_unbiased), unique(net$target))
  auc_mat <- as.matrix(get_layer(endo_unbiased, "data")[genes_in, , drop = FALSE])
  auc_res <- decoupleR::run_aucell(mat = auc_mat, net = net,
                                 .source = "source", .target = "target",
                                 aucMaxRank = ceiling(0.05 * length(genes_in)))
  auc_df <- as.data.frame(auc_res)
  auc_df$subcluster <- meta_unb$subcluster[match(auc_df$condition, meta_unb$cell)]
  auc_sc <- aggregate(score ~ subcluster + source, data = auc_df, mean)
  pz <- prog$subcluster_zscore
  pz_long <- data.frame(subcluster = rep(pz$subcluster, ncol(pz) - 1),
                        source = rep(colnames(pz)[-1], each = nrow(pz)),
                        progeny_z = as.vector(as.matrix(pz[, -1])))
  merged <- merge(auc_sc, pz_long, by = c("subcluster", "source"))
  per_path <- do.call(rbind, lapply(split(merged, merged$source), function(d) {
    data.frame(pathway = d$source[1],
               pearson = suppressWarnings(cor(d$score, d$progeny_z, method = "pearson")),
               spearman = suppressWarnings(cor(d$score, d$progeny_z, method = "spearman")),
               n_subclusters = nrow(d), stringsAsFactors = FALSE)
  }))
  list(per_pathway = per_path, subcluster_means = merged, n_genes_used = length(genes_in),
       aucMaxRank = ceiling(0.05 * length(genes_in)))
}, error = function(e) e)
if (inherits(sens, "error")) {
  log_wiki_call(step, "decoupleR::get_progeny + run_aucell (native sensitivity)",
                "native_new_branch", paste0("error: ", conditionMessage(sens)),
                proc.time()[3] - t0, "two-step decoupleR vs progeny(top=500) concordance")
  sens_out <- data.frame(note = paste0("decoupleR sensitivity failed: ", conditionMessage(sens)))
  fwrite(sens_out, file.path(TAB_DIR, "endo_progeny_decoupler_sensitivity.tsv"), sep = "\t")
} else {
  log_wiki_call(step, "decoupleR::get_progeny + run_aucell (native sensitivity)",
                "native_new_branch", "ok", proc.time()[3] - t0,
                sprintf("net top=1000; aucMaxRank=%d; genes_used=%d; 5%% rank window",
                        sens$aucMaxRank, sens$n_genes_used))
  fwrite(sens$per_pathway, file.path(TAB_DIR, "endo_progeny_decoupler_sensitivity.tsv"), sep = "\t")
  fwrite(sens$subcluster_means, file.path(TAB_DIR, "endo_progeny_decoupler_subcluster_means.tsv"), sep = "\t")
}

# ============================================================
# STEP 7b: KEGG ORA + scMetabolism(AUCell) + limma one-vs-rest + VISION
# ============================================================
message("[7b] KEGG ORA + scMetabolism + limma + VISION ...")
moesm3_ec <- as.data.frame(readxl::read_excel(MOESM3, sheet = "EC"))
sym2ent <- AnnotationDbi::mapIds(org.Hs.eg.db::org.Hs.eg.db,
                                 keys = detected_genes, column = "ENTREZID",
                                 keytype = "SYMBOL", multiVals = "first")
bg_entrez <- unique(na.omit(unname(sym2ent)))

kegg_one <- function(genes, universe, cluster_id, deg_source) {
  genes <- unique(as.character(genes)); genes <- genes[!is.na(genes) & nzchar(genes)]
  if (length(genes) < 5) return(list(table = NULL, obj = NULL))
  entrez <- unique(na.omit(unname(AnnotationDbi::mapIds(
    org.Hs.eg.db::org.Hs.eg.db, keys = genes, column = "ENTREZID",
    keytype = "SYMBOL", multiVals = "first"))))
  if (length(entrez) < 5) return(list(table = NULL, obj = NULL))
  ek <- clusterProfiler::enrichKEGG(gene = entrez, organism = "hsa",
                                    universe = universe, pvalueCutoff = 0.05,
                                    pAdjustMethod = "BH")
  tab <- NULL
  if (!is.null(ek) && nrow(as.data.frame(ek)) > 0) {
    tab <- as.data.frame(ek)
    tab$cluster <- cluster_id
    tab$deg_source <- deg_source
    tab$n_input_genes <- length(genes)
    tab$n_entrez <- length(entrez)
  }
  list(table = tab, obj = ek)
}

kegg_tables <- list(); kegg_objs <- list()
for (cld in unique(moesm3_ec$cluster)) {
  g <- moesm3_ec$gene[moesm3_ec$cluster == cld & moesm3_ec$p_val_adj < 0.05]
  r <- kegg_one(g, bg_entrez, cld, "moesm3")
  if (!is.null(r$table)) kegg_tables[[paste0(cld, "|moesm3")]] <- r$table
  kegg_objs[[paste0(cld, "|moesm3")]] <- r$obj
}
mk_sig <- mk[!is.na(mk$p_val_adj) & mk$p_val_adj < 0.05, ]
for (cld in unique(mk_sig$cluster)) {
  g <- mk_sig$gene[mk_sig$cluster == cld]
  r <- kegg_one(g, bg_entrez, cld, "recomputed")
  if (!is.null(r$table)) kegg_tables[[paste0(cld, "|recomputed")]] <- r$table
  kegg_objs[[paste0(cld, "|recomputed")]] <- r$obj
}
kegg_df <- if (length(kegg_tables)) rbindlist(kegg_tables, fill = TRUE) else data.frame()
fwrite(kegg_df, file.path(TAB_DIR, "endo_kegg_ora.tsv"), sep = "\t")
saveRDS(kegg_objs, file.path(OBJ_DIR, "enrich_kegg_ec.rds"))
log_wiki_call(step, "clusterProfiler::enrichKEGG (native ORA)", "native_new_branch",
              "ok", 0, sprintf("universe=%d detected-gene ENTREZ; MOESM3[EC] + recomputed DEGs; BH p.adjust<0.05",
                               length(bg_entrez)))

# scMetabolism AUCell primary run.
# sc.metabolism.Seurat(method="AUCell") internally = AUCell_buildRankings +
# AUCell_calcAUC on counts with the package's KEGG_metabolism_nc.gmt.
# Its final assay-attach breaks under Seurat v5 (data.frame check.names mangles
# 10x barcodes -> "Cannot add new cells"), so we run the identical native engine
# calls and keep the pathway x cell score matrix directly (same estimator).
t0 <- proc.time()[3]
scm <- tryCatch({
  gmt_file <- system.file("data", "KEGG_metabolism_nc.gmt", package = "scMetabolism")
  countexp <- as.matrix(get_layer(endo_unbiased, "counts"))
  cells_rankings <- AUCell::AUCell_buildRankings(countexp, plotStats = FALSE)
  geneSets <- GSEABase::getGmt(gmt_file)
  cells_AUC <- AUCell::AUCell_calcAUC(geneSets, cells_rankings)
  score_mat <- as.matrix(AUCell::getAUC(cells_AUC))
  list(score = score_mat)
}, error = function(e) e)
if (inherits(scm, "error")) {
  log_wiki_call(step, "scMetabolism(AUCell,KEGG) primary scoring",
                "native_new_branch", paste0("error: ", conditionMessage(scm)), proc.time()[3] - t0,
                "native AUCell engine (scMetabolism code path); assay-attach workaround for Seurat v5")
  stop("[6] scMetabolism AUCell failed: ", conditionMessage(scm))
}
log_wiki_call(step, "scMetabolism(AUCell,KEGG) primary scoring",
              "native_new_branch", "ok", proc.time()[3] - t0,
              "native AUCell engine = sc.metabolism.Seurat AUCell branch (buildRankings+calcAUC+KEGG_metabolism_nc.gmt); Seurat v5 assay-attach bypassed, identical estimator")
saveRDS(scm$score, file.path(OBJ_DIR, "scmetabolism_aucell_ec.rds"))

# limma one-vs-rest on pathway score matrix (upstream L274-280 design)
source(file.path(RWIKI_ROOT, "wiki/methods/differential-expression/code/limma_bulk_de.R"))
limma_out <- timed_wiki_call(
  step, "wiki/methods/differential-expression/code/limma_bulk_de.R",
  "param_or_interface_adapt",
  "one-vs-rest binary contrast per EC subcluster (sampleGroup2vs1 equivalent), coef=2, BH via topTable",
  function() {
    out <- do.call(rbind, lapply(sub_levels, function(sc) {
      cd <- data.frame(cell = colnames(scm$score),
                       group = ifelse(meta_unb$subcluster[match(colnames(scm$score), meta_unb$cell)] == sc,
                                      "target", "rest"))
      tt <- run_limma_bulk_de(scm$score, cd, group_col = "group",
                              ref_level = "rest", alt_level = "target")
      tt$subcluster <- sc
      tt$KEGGID <- tt$gene
      tt
    }))
    out
  })
fwrite(limma_out, file.path(TAB_DIR, "endo_metabolism_aucell_limma.tsv"), sep = "\t")

# VISION sensitivity on 600-cell stratified sub-sample
source(file.path(RWIKI_ROOT, "wiki/methods/gene-set-scoring/code/scmetabolism_vision.R"))
set.seed(42)
vis_cells <- unlist(lapply(split(colnames(endo_unbiased), meta_unb$subcluster),
                           function(cs) sample(cs, min(50L, length(cs)))))
vision_res <- timed_wiki_call(
  step, "wiki/methods/gene-set-scoring/code/scmetabolism_vision.R",
  "param_or_interface_adapt",
  sprintf("VISION sensitivity only (NOT primary); n=%d stratified <=50/subcluster; KEGG gmt; mc.cores=1", length(vis_cells)),
  function() run_scmetabolism_vision(
    as.matrix(get_layer(endo_unbiased, "counts")[, vis_cells, drop = FALSE]),
    database = "KEGG"))
fwrite(vision_res, file.path(TAB_DIR, "endo_metabolism_vision_sensitivity.tsv"), sep = "\t")
invisible(gc(verbose = FALSE))

# ============================================================
# STEP 8: persist objects + receipt
# ============================================================
message("[8] persisting objects + receipt ...")
saveRDS(endo_unbiased, file.path(OBJ_DIR, "seurat_ec_unbiased.rds"))

outputs <- c(
  file.path(TAB_DIR, c("endo_full_cohort_reconciliation.tsv","endo_roe_tissue.tsv","endo_roe_subtype.tsv",
    "endo_patient_proportions.tsv","endo_patient_prop_stats.tsv","endo_clustering_recomputed.tsv",
    "endo_markers_deg.tsv","endo_functional_genes_zscore.tsv","endo_progeny_top500.tsv",
    "endo_progeny_top500_cellscores.tsv","endo_progeny_decoupler_sensitivity.tsv",
    "endo_progeny_decoupler_subcluster_means.tsv","endo_kegg_ora.tsv",
    "endo_metabolism_aucell_limma.tsv","endo_metabolism_vision_sensitivity.tsv",
    "endo_diffusionmap.tsv","endo_monocle3_pseudotime.tsv",
    "endo_sctour_input_counts.tsv.gz","endo_sctour_cellmeta.tsv")),
  file.path(OBJ_DIR, c("seurat_ec_unbiased.rds","seurat_ec_display.rds","enrich_kegg_ec.rds",
    "scmetabolism_aucell_ec.rds","destiny_dm_ec.rds","monocle3_cds_ec.rds")))
receipt <- list(
  step = "01_wave1_endo_pipeline", script = "src/01_wave1_endo_pipeline.R",
  finished_at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"), seed = 42,
  input = QS_ENDO,
  metrics = list(
    n_cells_full = n_cells, n_samples = n_samples, n_patients = n_patients, n_gse = n_gse,
    n_subclusters = length(sub_levels), subclusters = sub_levels,
    tissue_levels = tissue_lv, subtype_levels = subtype_lv,
    n_paired_PT_LN = length(paired_pt_ln),
    n_unbiased = length(unbiased_cells), n_display = length(display_cells),
    n_detected_genes = length(detected_genes), n_bg_entrez = length(bg_entrez),
    n_markers_deg = nrow(mk), n_kegg_rows = nrow(kegg_df),
    scmetabolism_score_dim = dim(scm$score),
    vision_n_cells = length(vis_cells),
    monocle3_root = root_node,
    scp_check = scp_status),
  signature_provenance = "Tip/Stalk lists verbatim from upstream Endo_Analysis_FullPipeline_Complete.R L204-214; Angiogenic = MSigDB HALLMARK_ANGIOGENESIS (36 genes) canonical stand-in - upstream did not publish its angiogenic list; disclosed for Stage-6 review.",
  outputs = outputs,
  outputs_exist = file.exists(outputs),
  load_elapsed_sec = round(proc.time()[3] - t_load, 2),
  total_elapsed_sec = round(proc.time()[3] - t_load, 2),
  wiki_log = WIKI_LOG,
  r_version = R.version.string,
  packages = sapply(c("Seurat","batchelor","monocle3","destiny","progeny","decoupleR",
                      "scMetabolism","VISION","clusterProfiler","limma","SCP","mgcv","qs"),
                    function(p) tryCatch(as.character(packageVersion(p)), error = function(e) NA))
)
jsonlite::write_json(receipt, file.path(RUN_DIR, "step01_endo_receipt.json"),
                     auto_unbox = TRUE, pretty = TRUE)
message("[done] Endo pipeline complete.")
