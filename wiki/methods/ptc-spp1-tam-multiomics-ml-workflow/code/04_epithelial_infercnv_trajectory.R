# 04_epithelial_infercnv_trajectory.R — pmc13788201
# Fig. 2F-O, SFig. 5: epithelial re-clustering, inferCNV (via infercnvpy python
# subprocess), malignant subtype classification, Ro/e, CytoTRACE2, slingshot
# pseudotime, CancerSEA 14-state 5-method scoring + RRA.
# Inputs : data_small/step03_epi_seurat.rds, data_small/step01_scrna_full_qc.rds
#          data_small/gene_sets/paper_gene_sets.json, data_small/gene_sets/cancersea_14states.json
# Outputs: data_small/step04_epi_annotated.rds
#          data_small/markers_tm4sf1_malig_top300.tsv
#          data_small/fig02/infercnv_input/* (handoff to 04b python)
#          data_small/fig02/{fig02_tsne_cells, fig02_epi_roe, fig02_cytotrace2,
#                           fig02_trajectory_pseudotime, fig02_cancersea_stemness,
#                           fig02_cancersea_rra, fig02_metastasis_aucell,
#                           sfig05_metastasis_5methods, step04_epi_donor_summary}.tsv
#          runs/step04_receipt.json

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
  library(harmony)
  library(org.Hs.eg.db)
  library(AnnotationDbi)
  library(AUCell)
  library(UCell)
  library(singscore)
  library(GSVA)
  library(RobustRankAggreg)
  library(presto)
  library(CytoTRACE2)
  library(slingshot)
})
summarise <- dplyr::summarise; mutate <- dplyr::mutate; arrange <- dplyr::arrange; select <- dplyr::select; rename <- dplyr::rename; filter <- dplyr::filter; group_by <- dplyr::group_by; count <- dplyr::count; ungroup <- dplyr::ungroup; desc <- dplyr::desc
# dplyr guard above prevents plyr/AnnotationDbi masking
suppressPackageStartupMessages({
  library(destiny)
})

.resolve_paper_root <- function() {
  env_root <- Sys.getenv("PAPER_ROOT", "")
  if (nzchar(env_root)) return(normalizePath(env_root, winslash = "/", mustWork = FALSE))
  fa <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
  if (length(fa) > 0L) return(normalizePath(file.path(dirname(sub("^--file=", "", fa[1])), ".."), winslash = "/", mustWork = FALSE))
  normalizePath(".", winslash = "/", mustWork = FALSE)
}
ROOT   <- .resolve_paper_root()
DSM    <- file.path(ROOT, "data_small")
RUNS   <- file.path(ROOT, "runs")
FIG    <- file.path(DSM, "fig02")
IC_DIR <- file.path(FIG, "infercnv_input")
.resolve_python_bin <- function() {
  cand <- c(Sys.getenv("RWIKI_PYTHON", ""), unname(Sys.which(c("python", "python3"))))
  cand <- unique(cand[nzchar(cand)])
  cand <- unique(normalizePath(cand, winslash = "/", mustWork = FALSE))
  cand <- cand[!grepl("WindowsApps", cand, ignore.case = TRUE)]
  for (py in cand) {
    if (!file.exists(py)) next
    out <- tryCatch(
      suppressWarnings(system2(py, c("-c", shQuote("import infercnvpy")), stdout = TRUE, stderr = TRUE)),
      error = function(e) structure(character(0), status = 1L))
    st <- attr(out, "status")
    if (is.null(st) || identical(as.integer(st), 0L)) return(py)
  }
  stop("Please set RWIKI_PYTHON to the bio-python executable containing infercnvpy.")
}
PY     <- .resolve_python_bin()
PY_SCRIPT <- file.path(ROOT, "src", "04b_epithelial_infercnvpy.py")
dir.create(IC_DIR, showWarnings = FALSE, recursive = TRUE)
dir.create(RUNS, showWarnings = FALSE, recursive = TRUE)

TISSUES <- c("ANT", "Tumor(LN-)", "Tumor(LN+)")
REF_MAX <- c("T cell" = 400, "B cell" = 400)
NORMAL_GENES <- c("TFF3", "TPO", "SLC26A4")
TRAJ_GENES <- c("CD44", "CAV1", "EPCAM")
MALIG_SIG <- list(
  "APOE+ Malig"    = c("APOE", "APOC1"),
  "IGSF1+ Malig"   = c("IGSF1", "NMB"),
  "C3+ Malig"      = c("C3", "CXCL14", "CXCL2", "CTSC"),
  "TM4SF1+ Malig"  = c("TM4SF1", "KRT19", "S100A2", "S100A10", "S100A11"),
  "FN1+ Malig"     = c("FN1", "S100A4", "S100A10"))
CANCERSEA_STATES <- c("Angiogenesis", "Apoptosis", "CellCycle", "Differentiation",
                      "DNADamage", "DNARepair", "EMT", "Hypoxia", "Inflammation",
                      "Invasion", "Metastasis", "Proliferation", "Quiescence", "Stemness")

write_tsv <- function(x, path) data.table::fwrite(as.data.frame(x), file = path, sep = "\t", quote = FALSE)
write_mtx_tsv <- function(m, path) write.table(m, file = path, sep = "\t", quote = FALSE, col.names = NA)
write_receipt <- function(name, obj) jsonlite::write_json(obj, file.path(RUNS, name), auto_unbox = TRUE, pretty = TRUE, digits = NA)
msg <- function(...) message(sprintf("[%s] %s", format(Sys.time(), "%H:%M:%S"), sprintf(...)))

roe_long <- function(obs_tbl, level_label) {
  obs <- as.matrix(obs_tbl)
  expd <- outer(rowSums(obs), colSums(obs), "*") / sum(obs)
  roe <- obs / expd
  cls <- cut(roe, breaks = c(-Inf, 0, 0.2, 0.8, 1, 1.5, Inf),
             labels = c("-", "+/-", "+", "++", "+++", "++++"), right = FALSE)
  cls[roe == 0] <- "-"
  p_all <- suppressWarnings(chisq.test(obs)$p.value)
  data.frame(group_level = level_label,
             group = rep(rownames(obs), times = ncol(obs)),
             tissue_group = rep(colnames(obs), each = nrow(obs)),
             observed = as.vector(obs), expected = as.vector(expd),
             roe = as.vector(roe), roe_class = as.vector(cls),
             chisq_p_overall = p_all, row.names = NULL)
}

audit_mat <- function(m, tag) {
  list(matrix = tag, n_rows = nrow(m), n_cols = ncol(m),
       n_nonfinite = if (isS4(m)) sum(!is.finite(m@x)) else sum(!is.finite(as.matrix(m))),
       n_zerovar_rows = if (isS4(m)) sum(sparseMatrixStats::rowVars(m) == 0, na.rm = TRUE)
                        else sum(apply(m, 1, var) == 0, na.rm = TRUE))
}

## ================================================================ A. re-cluster epithelial
msg("Loading step03 epithelial object and step01 QC object")
epi <- readRDS(file.path(DSM, "step03_epi_seurat.rds"))
scr <- readRDS(file.path(DSM, "step01_scrna_full_qc.rds"))
epi <- JoinLayers(epi)

epi <- NormalizeData(epi, normalization.method = "LogNormalize", scale.factor = 1e4, verbose = FALSE)
epi <- FindVariableFeatures(epi, nfeatures = 3000, verbose = FALSE)
epi <- ScaleData(epi, verbose = FALSE)
epi <- RunPCA(epi, npcs = 20, verbose = FALSE)
epi <- harmony::RunHarmony(epi, group.by.vars = "sample_id", dims.use = 1:20,
                           reduction.use = "pca", verbose = FALSE)
epi <- FindNeighbors(epi, reduction = "harmony", dims = 1:20, verbose = FALSE)
epi <- FindClusters(epi, resolution = 1.5, verbose = FALSE)
epi <- RunTSNE(epi, reduction = "harmony", dims = 1:20, seed.use = 42, check_duplicates = FALSE)
epi$epi_cluster <- sprintf("C%02d", as.integer(as.character(epi$seurat_clusters)))
msg("Epithelial clusters: %s", paste(sort(unique(epi$epi_cluster)), collapse = ","))

## ================================================================ B. T/B reference + chr mapping
ref_cells <- subset(scr, subset = celltype %in% c("T cell", "B cell"))
ref_cells <- JoinLayers(ref_cells)
rmd <- ref_cells@meta.data
ref_keep <- unlist(lapply(names(REF_MAX), function(ct) {
  cand <- rownames(rmd)[rmd$celltype == ct]
  if (length(cand) <= REF_MAX[[ct]]) return(cand)
  set.seed(42)
  sm <- table(rmd[cand, "sample_id"])
  quota <- floor(sm / sum(sm) * REF_MAX[[ct]])
  quota[quota < 1] <- 1
  unlist(lapply(names(sm), function(s) {
    c2 <- cand[rmd[cand, "sample_id"] == s]
    sample(c2, min(length(c2), quota[[s]]), replace = FALSE)
  }), use.names = FALSE)
}), use.names = FALSE)

cts_epi <- LayerData(epi, assay = "RNA", layer = "counts")
cts_ref <- LayerData(ref_cells, assay = "RNA", layer = "counts")[, ref_keep, drop = FALSE]
expr_genes <- unique(c(rownames(cts_epi)[Matrix::rowSums(cts_epi) > 0],
                       rownames(cts_ref)[Matrix::rowSums(cts_ref) > 0]))

map <- suppressMessages(AnnotationDbi::select(org.Hs.eg.db, keys = expr_genes,
                                            columns = c("SYMBOL", "CHR", "CHRLOC", "CHRLOCEND"),
                                            keytype = "SYMBOL"))
map <- map[map$CHR %in% as.character(1:22) & !is.na(map$CHRLOC), ]
map$start <- pmin(abs(map$CHRLOC), abs(map$CHRLOCEND), na.rm = TRUE)
map$end   <- pmax(abs(map$CHRLOC), abs(map$CHRLOCEND), na.rm = TRUE)
map$chrn  <- suppressWarnings(as.integer(map$CHR))
map <- map[order(map$chrn, map$start), ]
map <- map[!duplicated(map$SYMBOL), ]
map <- map[order(map$chrn, map$start), ]
mapping_rate <- nrow(map) / length(expr_genes)
msg("Gene->chr mapping: %d/%d expressed genes mapped to chr1-22 (%.1f%%)",
    nrow(map), length(expr_genes), 100 * mapping_rate)

keep_genes <- intersect(map$SYMBOL, rownames(cts_epi))
keep_genes <- intersect(keep_genes, rownames(cts_ref))
cts <- cbind(cts_epi[keep_genes, , drop = FALSE], cts_ref[keep_genes, , drop = FALSE])
cell_meta <- data.frame(
  cell_id = colnames(cts),
  group = c(as.character(epi$epi_cluster),
            as.character(rmd[ref_keep, "celltype"])),
  sample_id = c(epi$sample_id, rmd[ref_keep, "sample_id"]),
  patient_id = c(epi$patient_id, rmd[ref_keep, "patient_id"]),
  tissue_group = c(as.character(epi$tissue_group), as.character(rmd[ref_keep, "tissue_group"])),
  stringsAsFactors = FALSE)
stopifnot(all(cell_meta$cell_id == colnames(cts)))
gene_tab <- map[match(keep_genes, map$SYMBOL), ]
gene_tab <- data.frame(gene = gene_tab$SYMBOL,
                       chromosome = paste0("chr", gene_tab$chrn),
                       start = gene_tab$start, end = gene_tab$end)

Matrix::writeMM(cts, file.path(IC_DIR, "counts.mtx"))
write_tsv(cell_meta, file.path(IC_DIR, "cells.tsv"))
write_tsv(gene_tab, file.path(IC_DIR, "genes_chr.tsv"))
jsonlite::write_json(list(n_genes = nrow(cts), n_cells = ncol(cts),
                          n_epi = ncol(cts_epi), n_ref = ncol(cts_ref),
                          n_ref_t = sum(cell_meta$group == "T cell"),
                          n_ref_b = sum(cell_meta$group == "B cell"),
                          mapping_rate = mapping_rate,
                          chromosomes = paste0("chr", 1:22),
                          reference_cat = c("T cell", "B cell"),
                          window_size = 100, step = 1, seed = 42),
                     file.path(IC_DIR, "manifest.json"), auto_unbox = TRUE, pretty = TRUE)

msg("Calling infercnvpy subprocess")
rc <- system2(PY, c("-X", "utf8", shQuote(PY_SCRIPT), shQuote(IC_DIR), shQuote(FIG)),
              stdout = TRUE, stderr = TRUE)
status <- attr(rc, "status"); if (is.null(status)) status <- 0
if (status != 0 || !file.exists(file.path(IC_DIR, "infercnv_done.json"))) {
  message(paste(rc, collapse = "\n"))
  stop("infercnvpy subprocess failed")
}
cnv_scores <- fread(file.path(FIG, "infercnv_cell_scores.tsv"), data.table = FALSE)
rownames(cnv_scores) <- cnv_scores$cell_id

## ================================================================ C. subtype classification
scored <- epi
scored$CNVscore <- cnv_scores[colnames(scored), "CNVscore"]
scored$CNVscore_msq <- cnv_scores[colnames(scored), "CNVscore_msq"]
ng <- intersect(NORMAL_GENES, rownames(scored))
benign <- AddModuleScore(scored, features = list(normal = ng), name = "benign_", ctrl = 10, seed = 42)
scored$benign_score <- benign$benign_1

cls_df <- scored@meta.data %>%
  group_by(epi_cluster) %>%
  summarise(median_cnv = median(CNVscore, na.rm = TRUE),
            median_benign = median(benign_score, na.rm = TRUE),
            n_cells = n(), .groups = "drop")
cnv_med <- median(cls_df$median_cnv)
ben_med <- median(cls_df$median_benign)
ntfc <- cls_df$epi_cluster[cls_df$median_benign >= ben_med & cls_df$median_cnv <= cnv_med]
if (length(ntfc) == 0) {
  pick <- cls_df$epi_cluster[which.min(scale(cls_df$median_cnv)[, 1] - scale(cls_df$median_benign)[, 1])]
  ntfc <- pick
  msg("No cluster passed benign>=median & cnv<=median; nTFC fallback -> %s", paste(ntfc, collapse = ","))
}
malig_clusters <- setdiff(cls_df$epi_cluster, ntfc)

sig_scores <- scored
sig_scores <- UCell::AddModuleScore_UCell(sig_scores,
                                        features = lapply(MALIG_SIG, intersect, rownames(scored)),
                                        name = "_UCell", assay = "RNA", slot = "data")
ss_cols <- paste0(names(MALIG_SIG), "_UCell")
cl_sig <- sig_scores@meta.data %>%
  group_by(epi_cluster) %>%
  summarise(across(all_of(ss_cols), ~ mean(.x, na.rm = TRUE)), .groups = "drop")
mat <- as.matrix(cl_sig[, ss_cols]); rownames(mat) <- cl_sig$epi_cluster
zmat_m <- scale(mat[malig_clusters, , drop = FALSE])
zmat_m[!is.finite(zmat_m)] <- 0
best_idx <- max.col(zmat_m, ties.method = "first")
cluster_subtype <- setNames(c(rep("nTFCs", length(ntfc)),
                              names(MALIG_SIG)[best_idx]),
                            c(ntfc, malig_clusters))
scored$epi_subtype <- unname(cluster_subtype[scored$epi_cluster])
msg("Cluster -> subtype: %s", paste(sprintf("%s=%s", names(cluster_subtype), cluster_subtype), collapse = "; "))

## ================================================================ D. Ro/e + donor summary (full QC)
ts_lv <- factor(scored$tissue_group, levels = TISSUES)
roe_subtype <- roe_long(table(scored$epi_subtype, ts_lv), "epi_subtype")
roe_cluster <- roe_long(table(scored$epi_cluster, ts_lv), "epi_cluster")
write_tsv(rbind(roe_subtype, roe_cluster), file.path(FIG, "fig02_epi_roe.tsv"))

donor <- scored@meta.data %>%
  count(patient_id, ln_status, tissue_group, epi_subtype, name = "n_cells") %>%
  group_by(patient_id, tissue_group) %>%
  mutate(frac_of_patient_tissue = n_cells / sum(n_cells)) %>%
  ungroup()
write_tsv(donor, file.path(DSM, "step04_epi_donor_summary.tsv"))

## ================================================================ E. CytoTRACE2
msg("Running CytoTRACE2")
cts_full <- LayerData(scored, assay = "RNA", layer = "counts")
ct_res <- tryCatch(
  CytoTRACE2::cytotrace2(cts_full, species = "human", is_seurat = FALSE,
                         slot_type = "counts", ncores = 1, seed = 42),
  error = function(e) e)
options(warn = 0, Matrix.warnDeprecatedCoerce = 0)
if (inherits(ct_res, "error")) {
  msg("CytoTRACE2 failed: %s", conditionMessage(ct_res))
  scored$CytoTRACE2_Score <- NA_real_; scored$CytoTRACE2_Potency <- NA; scored$CytoTRACE2_Relative <- NA_real_
} else if (is.data.frame(ct_res) && "CytoTRACE2_Score" %in% colnames(ct_res)) {
  cids <- colnames(scored)
  idx <- match(cids, rownames(ct_res))
  if (any(is.na(idx))) idx <- match(make.names(cids), rownames(ct_res))
  scored$CytoTRACE2_Score <- as.numeric(ct_res$CytoTRACE2_Score[idx])
  scored$CytoTRACE2_Potency <- if ("CytoTRACE2_Potency" %in% colnames(ct_res)) as.character(ct_res$CytoTRACE2_Potency[idx]) else NA_character_
  scored$CytoTRACE2_Relative <- if ("CytoTRACE2_Relative" %in% colnames(ct_res)) as.numeric(ct_res$CytoTRACE2_Relative[idx]) else NA_real_
} else {
  if (is.list(ct_res) && !is.null(ct_res$CytoTRACE2_Score)) {
    sc_vec <- ct_res$CytoTRACE2_Score
    scored$CytoTRACE2_Score <- as.numeric(sc_vec[colnames(scored)])
    scored$CytoTRACE2_Potency <- as.character(ct_res$CytoTRACE2_Potency[colnames(scored)])
    scored$CytoTRACE2_Relative <- as.numeric(ct_res$CytoTRACE2_Relative[colnames(scored)])
  } else {
    scored$CytoTRACE2_Score <- as.numeric(ct_res[colnames(scored)])
    scored$CytoTRACE2_Potency <- NA; scored$CytoTRACE2_Relative <- NA_real_
  }
}
cyto_df <- data.frame(cell_id = colnames(scored), epi_cluster = scored$epi_cluster,
                      epi_subtype = scored$epi_subtype,
                      cytotrace2_score = scored$CytoTRACE2_Score,
                      cytotrace2_potency = scored$CytoTRACE2_Potency,
                      cytotrace2_relative = scored$CytoTRACE2_Relative)
write_tsv(cyto_df, file.path(FIG, "fig02_cytotrace2.tsv"))

## ================================================================ F. trajectory (slingshot on harmony-tSNE, root = nTFC)
tsne <- Embeddings(scored, "tsne")
colnames(tsne) <- c("tsne_1", "tsne_2")
dm <- tryCatch(destiny::DiffusionMap(Embeddings(scored, "harmony")), error = function(e) { msg("DiffusionMap skipped (%s); using Harmony dims 1:2", conditionMessage(e)); NULL })
dmv <- if (!is.null(dm)) dm@eigenvectors else Embeddings(scored, "harmony")[, 1:2, drop = FALSE]
colnames(dmv) <- paste0("DC", seq_len(ncol(dmv)))

cl_cyto <- scored@meta.data %>%
  group_by(epi_cluster) %>%
  summarise(med = median(CytoTRACE2_Score, na.rm = TRUE), .groups = "drop")
ntfc_cyto <- cl_cyto[cl_cyto$epi_cluster %in% ntfc, ]
root_cluster <- ntfc_cyto$epi_cluster[which.max(ntfc_cyto$med)]
if (is.na(root_cluster) || length(root_cluster) == 0) {
  root_cluster <- cl_cyto$epi_cluster[which.max(cl_cyto$med)]
  msg("nTFC CytoTRACE2 root unavailable; fallback root = %s", root_cluster)
}
stopifnot(root_cluster %in% scored$epi_cluster,
          sum(scored$epi_cluster == root_cluster) >= 5)

sds <- tryCatch(
  slingshot::slingshot(tsne, clusterLabels = scored$epi_cluster, start.clus = root_cluster),
  error = function(e) e)
n_lin <- 0L; pt <- matrix(NA_real_, ncol = 1, nrow = ncol(scored))
lin_w <- matrix(NA_real_, ncol = 1, nrow = ncol(scored))
if (!inherits(sds, "error")) {
  pt <- slingPseudotime(sds)
  lin_w <- slingCurveWeights(sds)
  n_lin <- ncol(pt)
} else {
  msg("slingshot failed: %s", conditionMessage(sds))
}
w_eff <- ifelse(is.na(pt), 0, lin_w)
pt_avg <- if (n_lin > 0) ifelse(rowSums(w_eff) > 0, rowSums(pt * w_eff, na.rm = TRUE) / rowSums(w_eff), NA_real_) else rep(NA_real_, nrow(tsne))

tg <- intersect(TRAJ_GENES, rownames(scored))
tg_mat <- as.matrix(LayerData(scored, assay = "RNA", layer = "data")[tg, , drop = FALSE])
traj_df <- data.frame(cell_id = colnames(scored), epi_cluster = scored$epi_cluster,
                      epi_subtype = scored$epi_subtype,
                      tsne_1 = tsne[, 1], tsne_2 = tsne[, 2],
                      dm_1 = dmv[, 1], dm_2 = dmv[, 2],
                      cytotrace2 = scored$CytoTRACE2_Score,
                      n_lineages = n_lin, root_cluster = root_cluster)
for (i in seq_len(n_lin)) traj_df[[paste0("pseudotime_", i)]] <- pt[, i]
traj_df$pseudotime_avg <- pt_avg
for (g in tg) traj_df[[g]] <- tg_mat[g, ]
write_tsv(traj_df, file.path(FIG, "fig02_trajectory_pseudotime.tsv"))

## ================================================================ G. CancerSEA 14 states, 5 methods + RRA
csea <- jsonlite::read_json(file.path(DSM, "gene_sets", "cancersea_14states.json"), simplifyVector = TRUE)
csea <- lapply(csea[CANCERSEA_STATES], function(g) intersect(g, rownames(scored)))
csea <- csea[lengths(csea) > 0]
dmat <- LayerData(scored, assay = "RNA", layer = "data")
methods <- c("AUCell", "UCell", "singscore", "ssGSEA", "AddModuleScore")

rankings <- AUCell::AUCell_buildRankings(dmat, nCores = 1, verbose = FALSE, plotStats = FALSE)
auc_res <- AUCell::AUCell_calcAUC(csea, rankings, aucMaxRank = ceiling(0.05 * nrow(rankings)),
                                  nCores = 1, verbose = FALSE)
aucell <- AUCell::getAUC(auc_res)

scored <- UCell::AddModuleScore_UCell(scored, features = csea, name = "_UCell",
                                      assay = "RNA", slot = "data")

dmat_dense <- as.matrix(dmat)
rk <- singscore::rankGenes(dmat_dense)
sings <- sapply(csea, function(gs_) singscore::simpleScore(rk, upSet = gs_)$TotalScore)
rm(dmat_dense, rk); gc(verbose = FALSE)
sings <- t(sings)
colnames(sings) <- colnames(dmat)

par <- GSVA::ssgseaParam(exprData = dmat, geneSets = csea, normalize = TRUE)
ssg <- GSVA::gsva(par)

ams <- Seurat::AddModuleScore(scored, features = csea, name = "CS_", ctrl = 50, seed = 42)
ams_mat <- t(as.matrix(ams@meta.data[, paste0("CS_", seq_along(csea))]))
rownames(ams_mat) <- names(csea)

meth_mats <- list(AUCell = aucell, UCell = t(as.matrix(scored@meta.data[, paste0(names(csea), "_UCell")])),
                  singscore = sings, ssGSEA = as.matrix(ssg), AddModuleScore = ams_mat)
meth_mats <- lapply(meth_mats, function(m) { rownames(m) <- names(csea); m })

epi_sub <- setNames(as.character(scored$epi_subtype), colnames(scored))
malig_cells <- colnames(scored)[scored$epi_subtype != "nTFCs"]
malig_subtypes <- sort(unique(epi_sub[malig_cells]))

if ("Stemness" %in% names(csea)) {
  stem_rows <- do.call(rbind, lapply(methods, function(mn) {
    data.frame(cell_id = colnames(scored), epi_subtype = scored$epi_subtype,
               tissue_group = scored$tissue_group, method = mn,
               score = as.numeric(meth_mats[[mn]]["Stemness", ]), row.names = NULL)
  }))
} else {
  msg("Stemness state absent from mapped CancerSEA sets; empty export")
  stem_rows <- data.frame(cell_id = character(), epi_subtype = character(),
                          tissue_group = character(), method = character(), score = numeric())
}
write_tsv(stem_rows, file.path(FIG, "fig02_cancersea_stemness.tsv"))

met_state <- if ("Metastasis" %in% names(csea)) "Metastasis" else names(csea)[1]
met_rows <- do.call(rbind, lapply(methods, function(mn) {
  data.frame(cell_id = malig_cells, epi_subtype = epi_sub[malig_cells],
             method = mn, score = as.numeric(meth_mats[[mn]][met_state, malig_cells]),
             row.names = NULL)
}))
write_tsv(met_rows, file.path(FIG, "sfig05_metastasis_5methods.tsv"))

mean_by_subtype <- lapply(meth_mats, function(m) {
  sapply(malig_subtypes, function(sb) {
    cells_sb <- malig_cells[epi_sub[malig_cells] == sb]
    rowMeans(m[, cells_sb, drop = FALSE])
  })
})
subtype_rank <- lapply(mean_by_subtype, function(mm) apply(mm, 1, function(v) names(sort(v, decreasing = TRUE))))

rra_rows <- list()
for (st in names(csea)) {
  glist <- lapply(subtype_rank, function(rm) rm[, st])
  rra <- RobustRankAggreg::aggregateRanks(glist = glist, N = length(malig_subtypes))
  rra_rows[[st]] <- data.frame(state = st, epi_subtype = rra$Name,
                               rra_score = rra$Score, row.names = NULL)
}
rra_df <- do.call(rbind, rra_rows)
mean_scores <- do.call(rbind, lapply(names(csea), function(st) {
  do.call(rbind, lapply(methods, function(mn) {
    data.frame(state = st, epi_subtype = malig_subtypes, method = mn,
               mean_score = mean_by_subtype[[mn]][st, malig_subtypes], row.names = NULL)
  }))
}))
rra_df$rra_fdr <- p.adjust(rra_df$rra_score, method = "BH")
rra_df <- merge(rra_df, tidyr::pivot_wider(mean_scores, id_cols = c("state", "epi_subtype"),
                                         names_from = "method", values_from = "mean_score"),
                by = c("state", "epi_subtype"))
write_tsv(rra_df, file.path(FIG, "fig02_cancersea_rra.tsv"))

ump <- if ("mp_umap" %in% Reductions(scored)) Embeddings(scored, "mp_umap") else
  matrix(NA_real_, ncol = 2, nrow = ncol(scored), dimnames = list(colnames(scored), c("umap_mp_1", "umap_mp_2")))
au_met <- data.frame(cell_id = colnames(scored), epi_subtype = scored$epi_subtype,
                     epi_cluster = scored$epi_cluster, tsne_1 = tsne[, 1], tsne_2 = tsne[, 2],
                     umap_mp_1 = ump[colnames(scored), 1], umap_mp_2 = ump[colnames(scored), 2],
                     metastasis_aucell = as.numeric(aucell[met_state, ]),
                     metastasis_ucell = scored[[paste0(met_state, "_UCell"), drop = TRUE]],
                     tissue_group = scored$tissue_group, ln_status = scored$ln_status,
                     row.names = NULL)
write_tsv(au_met, file.path(FIG, "fig02_metastasis_aucell.tsv"))

## ================================================================ H. TM4SF1 top-300 markers (full epi QC)
scored$tm4sf1_flag <- ifelse(scored$epi_subtype == "TM4SF1+ Malig", "TM4SF1+ Malig", "other")
mk <- presto::wilcoxauc(LayerData(scored, assay = "RNA", layer = "data"), as.character(scored$tm4sf1_flag))
mk <- mk[mk$group == "TM4SF1+ Malig", ]
mk <- mk[order(-mk$auc, -mk$logFC), ]
mk$rank <- seq_len(nrow(mk))
top300 <- head(mk, 300)
write_tsv(top300[, c("feature", "group", "avgExpr", "logFC", "statistic", "auc",
                     "pval", "padj", "pct_in", "pct_out", "rank")],
          file.path(DSM, "markers_tm4sf1_malig_top300.tsv"))

## ================================================================ I. tsne cells + save + receipt
cnv_cell <- data.frame(cell_id = colnames(scored), epi_cluster = scored$epi_cluster,
                       epi_subtype = scored$epi_subtype, tsne_1 = tsne[, 1], tsne_2 = tsne[, 2],
                       sample_id = scored$sample_id, patient_id = scored$patient_id,
                       tissue_group = scored$tissue_group, ln_status = scored$ln_status,
                       CNVscore = scored$CNVscore, benign_score = scored$benign_score,
                       mp8_ucell = if ("MP8_UCell" %in% colnames(scored@meta.data)) scored$MP8_UCell else NA_real_,
                       is_ntfc = scored$epi_subtype == "nTFCs", row.names = NULL)
write_tsv(cnv_cell, file.path(FIG, "fig02_tsne_cells.tsv"))

scored$epi_cluster <- factor(scored$epi_cluster)
scored$epi_subtype <- factor(scored$epi_subtype)
saveRDS(scored, file.path(DSM, "step04_epi_annotated.rds"))

write_receipt("step04_receipt.json", list(
  step = "04_epithelial_infercnv_trajectory",
  clustering = list(harmony_dims = "1:20", tsne = "harmony", resolution = 1.5,
                    epi_clusters = sort(unique(as.character(scored$epi_cluster)))),
  infercnv = list(engine = "infercnvpy 0.6.1", window_size = 100, step = 10,
                  reference = REF_MAX, ref_cells_used = as.list(table(cell_meta$group)),
                  gene_mapping_rate = mapping_rate, genes_mapped = nrow(map),
                  formula = "sum(X_cnv^2) on infercnvpy reference-centered log-CNV deviations (neutral=0; equivalent to inferCNV sum((CNVi-1)^2) around neutral=1)",
                  matrix_cells = jsonlite::read_json(file.path(IC_DIR, "infercnv_done.json"))$heatmap_cells),
  classification = list(ntfc_clusters = ntfc, cluster_subtype = as.list(cluster_subtype),
                        rule = "nTFC: benign>=median & cnv<=median else min(z(cnv)-z(benign)); malignant: argmax UCell of 5 marker sets"),
  cytotrace2 = list(n_scored = sum(!is.na(scored$CytoTRACE2_Score))),
  trajectory = list(engine = "slingshot on harmony-tSNE", root_cluster = root_cluster,
                    n_lineages = n_lin,
                    root_preflight = paste0("root in clusters: ", root_cluster %in% scored$epi_cluster)),
  cancersea = list(n_states = length(csea), methods = methods,
                   n_malig_cells = length(malig_cells), rra_bh_fdr = TRUE),
  markers_tm4sf1_top300 = nrow(top300),
  audits = list(audit_mat(LayerData(scored, assay = "RNA", layer = "data"), "epi_data_layer"),
                audit_mat(cts, "infercnv_counts")),
  outputs = c("data_small/step04_epi_annotated.rds", "data_small/markers_tm4sf1_malig_top300.tsv",
              paste0("data_small/fig02/", c("fig02_tsne_cells.tsv", "fig02_epi_roe.tsv",
              "fig02_cytotrace2.tsv", "fig02_trajectory_pseudotime.tsv",
              "fig02_cancersea_stemness.tsv", "fig02_cancersea_rra.tsv",
              "fig02_metastasis_aucell.tsv", "sfig05_metastasis_5methods.tsv",
              "step04_epi_donor_summary.tsv", "infercnv_cell_scores.tsv",
              "fig02_infercnv_matrix.tsv", "fig02_infercnv_col_chr.tsv"))),
  session = list(r_version = R.version.string, seurat = as.character(packageVersion("Seurat")))))
msg("Step 04 done.")
