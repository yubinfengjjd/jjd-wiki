# ============================================================
# Stage 5 Wave 2A - Script 1: CAF pipeline + all-stromal merge + decoupleR fix
# Input : data_raw/zenodo_19562098/sub_CAF_re_analysis.qs (47,327 x 114,225)
# Seed  : 42 | single-threaded | NEVER as.matrix() the full 114,225-cell object
# Spec  : runs/devin_spec_wave2a_caf_crosstalk.md
# ============================================================
set.seed(42)
options(timeout = 600)  # KEGG REST calls can be slow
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
QS_CAF  <- file.path(PAPER_ROOT, "data_raw", "zenodo_19562098", "sub_CAF_re_analysis.qs")
MOESM3  <- file.path(PAPER_ROOT, "intake", "supp", "41698_2026_1718_MOESM3_ESM.xlsx")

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

step <- "06_caf"

# canonical paper labels (MOESM4 higher-order class + MOESM7 / Fig 2D row labels)
CAF_PAPER_LABEL <- c(
  "C1_Fib_ACTA2"    = "C1_mFib_ACTA2",
  "C2_Fib_HSPA6"    = "C2_ifnFib_HSPA6",
  "C3_Fib_PLA2G2A"  = "C3_lpFib_PLA2G2A",
  "C4_Fib_BNC2"     = "C4_iFib_BNC2",
  "C5_Fib_CXCL8"    = "C5_iFib_CXCL8",
  "C6_Fib_NFKB1"    = "C6_iFib_NFKB1",
  "C7_Fib_APOD"     = "C7_lpFib_APOD",
  "C8_Fib_CCL19"    = "C8_iFib_CCL19",
  "C9_Fib_COL12A1"  = "C9_mFib_COL12A1",
  "C10_Fib_ABCA8"   = "C10_lpFib_ABCA8",
  "C11_Fib_ENO1"    = "C11_tFib_ENO1",
  "C12_Fib_CD74"    = "C12_apFib_CD74",
  "C13_Fib_LUM"     = "C13_lpFib_LUM",
  "C14_Fib_A2M"     = "C14_tFib_A2M"
)

# ============================================================
# STEP 1: Load & clean metadata (full 114,225 cells)
# ============================================================
message("[1] loading CAF object (114,225 cells) ...")
t_load <- proc.time()[3]
obj <- qs::qread(QS_CAF, nthreads = 1L)
if (!(obj@active.assay %in% names(obj@assays))) {
  DefaultAssay(obj) <- names(obj@assays)[1]
}
stopifnot(inherits(obj, "Seurat"))

md <- obj@meta.data
md <- trim_chr_meta(md, c("GSE_number", "Tissue", "Molecular_subtype", "Case_ID", "orig.ident", "subclusters"))
md$patient_id <- paste0(md$GSE_number, "::", ifelse(nzchar(md$Case_ID), md$Case_ID, md$orig.ident))
md$paper_label <- unname(CAF_PAPER_LABEL[as.character(md$subclusters)])
md$lineage <- "Fib"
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

counts_full <- get_layer(obj, "counts")
detected_genes <- rownames(counts_full)[Matrix::rowSums(counts_full > 0) > 0]

caf_markers <- c("COL1A1","COL1A2","DCN","ACTA2","ABCA8","CCL19","COL12A1","ENO1",
                 "CD74","A2M","APOD","LUM","CXCL8","PLA2G2A","LGALS9","CD86")
mk_in <- intersect(caf_markers, rownames(counts_full))
marker_hit <- Matrix::colSums(counts_full[mk_in, , drop = FALSE] > 0) > 0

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
fwrite(recon, file.path(TAB_DIR, "caf_full_cohort_reconciliation.tsv"), sep = "\t")

# master 233,518-cell 3-lineage reconciliation (CAF + Endo + PVL)
recon_endo <- fread(file.path(TAB_DIR, "endo_full_cohort_reconciliation.tsv"))
recon_pvl  <- fread(file.path(TAB_DIR, "pvl_full_cohort_reconciliation.tsv"))
recon$lineage <- "Fib"; recon_endo$lineage <- "EC"; recon_pvl$lineage <- "Mural"
n_endo <- recon_endo[section == "summary" & key == "n_cells", as.numeric(value)]
n_pvl  <- recon_pvl[section == "summary" & key == "n_cells", as.numeric(value)]
n_all  <- n_cells + n_endo + n_pvl
master <- rbindlist(list(
  data.frame(section = "combined_summary", key = c("n_cells_total","n_cells_Fib","n_cells_EC","n_cells_Mural",
                                                   "expected_total_233518"),
             subkey = NA, value = c(n_all, n_cells, n_endo, n_pvl, 233518L), lineage = "all"),
  recon, recon_endo, recon_pvl), fill = TRUE)
fwrite(master, file.path(TAB_DIR, "all_stromal_233518_reconciliation.tsv"), sep = "\t")
message(sprintf("    all-stromal reconciliation: Fib=%d EC=%d Mural=%d total=%d", n_cells, n_endo, n_pvl, n_all))

# ============================================================
# STEP 2: Ro/e (DIRECT wiki call, full cohort) + patient proportions
# ============================================================
message("[2] Ro/e enrichment + patient-level proportions ...")
source(file.path(RWIKI_ROOT, "wiki/methods/cell-proportion-composition/code/roe_tissue_enrichment.R"))

roe_tissue <- timed_wiki_call(
  step, "wiki/methods/cell-proportion-composition/code/roe_tissue_enrichment.R",
  "direct_use", "meta_df=full CAF meta.data (114,225); cluster_col=subclusters, group_col=Tissue",
  function() run_roe_tissue_enrichment(md, cluster_col = "subclusters", group_col = "Tissue"))
subtype5 <- intersect(c("Normal","Luminal_A","Luminal_B","HER2","TNBC"), subtype_lv)
md_subtype <- md[md$Molecular_subtype %in% subtype5, , drop = FALSE]
roe_subtype <- timed_wiki_call(
  step, "wiki/methods/cell-proportion-composition/code/roe_tissue_enrichment.R",
  "param_or_interface_adapt",
  sprintf("meta_df=CAF meta filtered to 5 canonical Molecular_subtype rows (%s); cluster_col=subclusters, group_col=Molecular_subtype",
          paste(subtype5, collapse = ",")),
  function() run_roe_tissue_enrichment(md_subtype, cluster_col = "subclusters", group_col = "Molecular_subtype"))

for (nm in c("roe_tissue", "roe_subtype")) {
  r <- get(nm)
  out <- r$roe_long
  out$chi2_statistic <- r$chi_square$statistic
  out$chi2_df <- r$chi_square$df
  out$chi2_p <- r$chi_square$p_value
  out$chi2_warning <- ifelse(is.null(r$chi_square$warning), NA, r$chi_square$warning)
  fwrite(out, file.path(TAB_DIR, paste0("caf_", nm, ".tsv")), sep = "\t")
}

pt <- expand.grid(patient_id = unique(md$patient_id), Tissue = tissue_lv,
                  subcluster = sub_levels, stringsAsFactors = FALSE)
pt <- pt[paste(pt$patient_id, pt$Tissue) %in% paste(md$patient_id, md$Tissue), ]
obs <- as.data.frame(table(patient_id = md$patient_id, Tissue = md$Tissue, subcluster = md$subclusters))
colnames(obs)[4] <- "count"
pt <- merge(pt, obs, by = c("patient_id","Tissue","subcluster"), all.x = TRUE)
pt$count[is.na(pt$count)] <- 0L
totals <- aggregate(count ~ patient_id + Tissue, data = pt, sum)
colnames(totals)[3] <- "total_caf"
pt <- merge(pt, totals, by = c("patient_id","Tissue"))
pt$proportion <- pt$count / pmax(pt$total_caf, 1)
fwrite(pt, file.path(TAB_DIR, "caf_patient_proportions.tsv"), sep = "\t")

npat_tissue <- aggregate(patient_id ~ Tissue, data = unique(pt[, c("patient_id","Tissue")]), FUN = length)
colnames(npat_tissue)[2] <- "n_patients"
stats_rows <- list(); pairwise_p <- data.frame()
for (sc in sub_levels) {
  d <- pt[pt$subcluster == sc, ]
  kw <- tryCatch(stats::kruskal.test(proportion ~ Tissue, data = d), error = function(e) NULL)
  stats_rows[[length(stats_rows) + 1]] <- data.frame(
    subcluster = sc, test = "kruskal_wallis", comparison = paste(tissue_lv, collapse = " vs "),
    statistic = ifelse(is.null(kw), NA, unname(kw$statistic)),
    p_value = ifelse(is.null(kw), NA, kw$p.value))
  for (pr in combn(tissue_lv, 2, simplify = FALSE)) {
    d1 <- d$proportion[d$Tissue == pr[1]]; d2 <- d$proportion[d$Tissue == pr[2]]
    w <- tryCatch(suppressWarnings(stats::wilcox.test(d1, d2, exact = FALSE)), error = function(e) NULL)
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
stats_df$n_patients_per_tissue <- paste(sprintf("%s=%d", npat_tissue$Tissue, npat_tissue$n_patients), collapse = ";")
fwrite(stats_df, file.path(TAB_DIR, "caf_patient_prop_stats.tsv"), sep = "\t")

# ============================================================
# STEP 3: unbiased (2500) vs display (2500) subsets, then free full object
# ============================================================
message("[3] stratified unbiased + display sampling (n=2500 each) ...")
set.seed(42)
TARGET_N <- 2500L
cells_by_sc <- split(colnames(obj), md$subclusters)
# deterministic per-subcluster quota: floor(TARGET/k) + remainder to largest clusters
alloc_quota <- function(n_avail, target) {
  k <- length(n_avail); base <- floor(target / k); rem <- target - base * k
  quota <- rep(base, k); names(quota) <- names(n_avail)
  big <- names(sort(n_avail, decreasing = TRUE))
  for (i in seq_len(rem)) quota[big[i]] <- quota[big[i]] + 1L
  quota <- pmin(quota, n_avail)
  deficit <- target - sum(quota)
  if (deficit > 0) {  # redistribute to clusters with headroom, largest first
    for (nm in big) {
      add <- min(n_avail[nm] - quota[nm], deficit)
      quota[nm] <- quota[nm] + add; deficit <- deficit - add
      if (deficit <= 0) break
    }
  }
  quota
}
n_avail <- lengths(cells_by_sc)
quota_unb <- alloc_quota(n_avail, TARGET_N)

unbiased_cells <- unlist(lapply(names(cells_by_sc), function(sc) {
  cells <- cells_by_sc[[sc]]
  quota <- quota_unb[sc]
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

quota_disp <- alloc_quota(n_avail, TARGET_N)
display_cells <- unlist(lapply(names(cells_by_sc), function(sc) {
  cells <- cells_by_sc[[sc]]
  quota <- quota_disp[sc]
  pos <- cells[marker_hit[cells]]; neg <- cells[!marker_hit[cells]]
  take <- c(sample(pos, min(quota, length(pos))))
  if (length(take) < quota) take <- c(take, sample(neg, min(quota - length(take), length(neg))))
  take
}))
display_cells <- as.character(display_cells)
message(sprintf("    unbiased=%d display=%d | min/subcluster unbiased=%d display=%d",
                length(unbiased_cells), length(display_cells),
                min(table(md[unbiased_cells, "subclusters"])),
                min(table(md[display_cells, "subclusters"]))))

caf_unbiased <- subset(obj, cells = unbiased_cells)
caf_display  <- subset(obj, cells = display_cells)
rm(obj, counts_full, marker_hit, cells_by_sc); invisible(gc(verbose = FALSE))

# ============================================================
# STEP 4: Harmony (wiki) + clustering(dims=2:15, res=0.6) + SCP check
# ============================================================
message("[4] harmony recompute + clustering + SCP check ...")
caf_unbiased <- NormalizeData(caf_unbiased, normalization.method = "LogNormalize",
                              scale.factor = 10000, verbose = FALSE)
caf_unbiased <- FindVariableFeatures(caf_unbiased, selection.method = "vst",
                                     nfeatures = 2000, verbose = FALSE)
hvg2000 <- VariableFeatures(caf_unbiased)

source(file.path(RWIKI_ROOT, "wiki/methods/batch-integration/code/harmony_seurat.R"))
harm <- timed_wiki_call(
  step, "wiki/methods/batch-integration/code/harmony_seurat.R",
  "param_or_interface_adapt",
  "batch_col=GSE_number; input=top-2000 HVG counts of caf_unbiased; n_pcs=15 max_iter=15 seed=42",
  function() run_harmony_integration(counts_mat = get_layer(caf_unbiased, "counts")[hvg2000, , drop = FALSE],
                                     col_data = caf_unbiased@meta.data,
                                     batch_col = "GSE_number", n_pcs = 15L, max_iter = 15L, seed = 42L))
hem <- harm$harmony_embeddings
harm_mat <- as.matrix(hem[, setdiff(colnames(hem), c("cell_id", "batch")), drop = FALSE])
rownames(harm_mat) <- hem$cell_id
harm_mat <- harm_mat[colnames(caf_unbiased), , drop = FALSE]
caf_unbiased[["harmony_recomputed"]] <- CreateDimReducObject(
  embeddings = harm_mat, key = "harmonyrecomp_", assay = DefaultAssay(caf_unbiased))

source(file.path(RWIKI_ROOT, "wiki/methods/cell-clustering/code/clustering.R"))
clu <- timed_wiki_call(
  step, "wiki/methods/cell-clustering/code/clustering.R",
  "param_or_interface_adapt",
  "reduction=harmony_recomputed (wiki harmony wrapper, batch=GSE_number); dims=2:15; resolution=0.6",
  function() run_seurat_clustering(caf_unbiased, reduction = "harmony_recomputed",
                                   dims = 2:15, resolution = 0.6))
fwrite(clu, file.path(TAB_DIR, "caf_clustering_recomputed.tsv"), sep = "\t")

scp_status <- "not_run"
t0 <- proc.time()[3]
scp_status <- tryCatch({
  p1 <- SCP::CellDimPlot(caf_display, group.by = "subclusters", reduction = "HarmonyUMAP2D")
  p2 <- SCP::FeatureDimPlot(caf_display, features = "COL1A1", reduction = "HarmonyUMAP2D")
  if (inherits(p1, "ggplot") && inherits(p2, "ggplot")) "ok" else "not_ggplot"
}, error = function(e) paste0("error: ", conditionMessage(e)))
log_wiki_call(step, "SCP 0.5.6 native API check (CellDimPlot/FeatureDimPlot)",
              "native_check", scp_status, proc.time()[3] - t0,
              "ggplot objects built only; no Stage-6 figure saved")

# ============================================================
# STEP 5: Markers + Fig 2D functional z-score + module scores
# ============================================================
message("[5] FindAllMarkers + Fig2D z-score + module scores ...")
Idents(caf_unbiased) <- "subclusters"
mk <- FindAllMarkers(caf_unbiased, only.pos = TRUE, min.pct = 0.1,
                     logfc.threshold = 0.25, test.use = "wilcox", verbose = FALSE)
dash2orig <- setNames(sub_levels, gsub("_", "-", sub_levels))
mk$cluster <- ifelse(as.character(mk$cluster) %in% names(dash2orig),
                     unname(dash2orig[as.character(mk$cluster)]), as.character(mk$cluster))
fwrite(as.data.frame(mk), file.path(TAB_DIR, "caf_markers_deg.tsv"), sep = "\t")

# Fig 2D panel: 33 chemokines + 5 MHC-I + 9 MHC-II (read off the paper figure)
fig2d_genes <- list(
  Chemokine = c("CCL4L2","CCL4","CCL3L3","CCL17","CCL26","CCL11","CCL1","CXCL13","CCL5",
                "CXCL11","CXCL10","CCL19","CXCL9","CXCL6","CXCL1","CXCL3","CXCL2","CCL20",
                "CXCL8","CXCL5","CCL3","CCL28","XCL1","CCL16","CCL2","CCL8","CCL21",
                "CCL13","CCL15","CCL14","CCL23","CCL22","CCL24"),
  MHC_I  = c("HLA-A","HLA-B","HLA-C","MICA","MICB"),
  MHC_II = c("HLA-DRB5","HLA-DQA1","HLA-DQB1","HLA-DQA2","HLA-DQB2","HLA-DRA","HLA-DRB1",
             "HLA-DPB1","HLA-DPA1")
)
fig2d_flat <- unlist(fig2d_genes)
fig2d_in <- intersect(fig2d_flat, rownames(caf_unbiased))
avg <- AverageExpression(caf_unbiased, assays = DefaultAssay(caf_unbiased),
                         features = fig2d_in, group.by = "subclusters", verbose = FALSE)[[1]]
colnames(avg) <- ifelse(colnames(avg) %in% names(dash2orig), unname(dash2orig[colnames(avg)]), colnames(avg))
cnt <- get_layer(caf_unbiased, "data")[fig2d_in, , drop = FALSE]
pct <- sapply(colnames(avg), function(sc) {
  cs <- colnames(caf_unbiased)[caf_unbiased$subclusters == sc]
  Matrix::rowMeans(cnt[, cs, drop = FALSE] > 0)
})
avg_z <- t(scale(t(as.matrix(avg))))
fg <- data.frame(
  gene = rep(rownames(avg), ncol(avg)),
  gene_set = rep(names(fig2d_genes)[match(rownames(avg), fig2d_flat)], ncol(avg)),
  subcluster = rep(colnames(avg), each = nrow(avg)),
  paper_label = rep(unname(CAF_PAPER_LABEL[colnames(avg)]), each = nrow(avg)),
  mean_expr = as.vector(as.matrix(avg)),
  zscore = as.vector(avg_z),
  pct_expressing = as.vector(pct[, colnames(avg), drop = FALSE]),
  stringsAsFactors = FALSE)
fwrite(fg, file.path(TAB_DIR, "caf_functional_genes_zscore.tsv"), sep = "\t")

# CAF functional modules - verbatim upstream caf_programs lists
# (Fig2_CAF_program_distribution_progeny.R) + Angiogenic stand-in (as in PVL)
caf_programs <- list(
  lpCAF = c("APOA2","FABP1","FABP4","FRZB","CFD","APOD"),              # upstream LipCAF (lipid/lipomatous CAF)
  mCAF  = c("MMP11","COL1A2","POSTN","CDH11","COL10A1","COL11A1","COL8A1",
            "COL12A1","COL3A1","COL5A2","COMP","LRRC15","LRRC17","ASPN",
            "SULF1","INHBA","VCAN","CTHRC1","MGP"),
  tCAF  = c("PDPN","MME","TMEM158","NDRG1","ENO1","VEGFA","CA9","CAIX",
            "HSPH1","GAPDH","HSP90AA1"),
  ifnCAF = c("IDO1","IL32","CXCL9","CXCL10","CXCL11"),
  Angiogenic = c("APLN","APP","CAV1","CCND2","COL3A1","COL5A2","CXCL6","FGFR1","FSTL1",
                 "ITGAV","JAG2","KCNJ8","LECT1","LEPR","LPL","LRPAP1","LUM","MSX1",
                 "NRP1","OLR1","PDGFA","PF4","PGLYRP1","POSTN","PRG2","PTK2","SERPINA5",
                 "SLCO2A1","SPP1","STC1","THBD","TIMP2","TNFRSF21","VAV2","VCAN","VEGFA")
)
for (s in names(caf_programs)) {
  for (target in c("caf_unbiased", "caf_display")) {
    o <- get(target)
    o <- AddModuleScore(o, features = list(intersect(caf_programs[[s]], rownames(o))),
                        name = paste0(s, "_Score"), verbose = FALSE)
    colnames(o@meta.data)[colnames(o@meta.data) == paste0(s, "_Score1")] <- s
    assign(target, o)
  }
}
meta_unb <- data.frame(cell = colnames(caf_unbiased),
                       subcluster = as.character(caf_unbiased$subclusters),
                       stringsAsFactors = FALSE)
# persist display object now (module scores + paper_label included), then free its memory
saveRDS(caf_display, file.path(OBJ_DIR, "seurat_caf_display.rds"))
rm(caf_display); invisible(gc(verbose = FALSE))

# ============================================================
# STEP 6: Trajectories - destiny (+embedded + PVL Harmony cross-check) + monocle3 + scTour export
# ============================================================
message("[6] destiny + monocle3 + scTour export ...")
source(file.path(RWIKI_ROOT, "wiki/methods/trajectory-inference/code/destiny_diffusionmap.R"))
counts_hvg <- get_layer(caf_unbiased, "counts")[hvg2000, , drop = FALSE]
dm_wiki <- timed_wiki_call(
  step, "wiki/methods/trajectory-inference/code/destiny_diffusionmap.R",
  "param_or_interface_adapt",
  "input=top-2000 HVG counts of caf_unbiased; n_pcs=12 n_eigs=4 seed=42",
  function() run_destiny_diffusionmap(counts_hvg, n_pcs = 12L, n_eigs = 4L, seed = 42L))

# cross-check vs Zenodo embedded 'destiny' reduction carried through the subset
emb_dest <- Embeddings(caf_unbiased, "destiny")[, seq_len(min(3L, ncol(Embeddings(caf_unbiased, "destiny")))), drop = FALSE]
cc <- sapply(seq_len(min(3L, ncol(emb_dest))), function(j) {
  suppressWarnings(cor(dm_wiki$DC1[match(rownames(emb_dest), dm_wiki$cell_id)], emb_dest[, j],
                       method = "spearman"))
})
dest_cross <- data.frame(embedded_dim = paste0("DC", seq_along(cc)),
                         spearman_vs_recomputed_DC1 = cc)
message("    embedded-destiny cross-check vs recomputed DC1 (spearman): ",
        paste(round(cc, 3), collapse = ", "))
dm_tab <- merge(dm_wiki,
                data.frame(cell_id = rownames(emb_dest),
                           DC1_embedded = emb_dest[, 1], DC2_embedded = emb_dest[, 2],
                           stringsAsFactors = FALSE),
                by = "cell_id", all.x = TRUE)
fwrite(dm_tab, file.path(TAB_DIR, "caf_diffusionmap.tsv"), sep = "\t")
saveRDS(list(wiki_counts_dm = dm_wiki, embedded_destiny = emb_dest,
             crosscheck = dest_cross),
        file.path(OBJ_DIR, "destiny_dm_caf.rds"))

# PVL Harmony-space DiffusionMap cross-check (spec: destiny on Embeddings(pvl,"Harmony")[,1:15])
pvl_unbiased <- readRDS(file.path(OBJ_DIR, "seurat_mural_unbiased.rds"))
pvl_harm <- Embeddings(pvl_unbiased, "Harmony")[, seq_len(min(15L, ncol(Embeddings(pvl_unbiased, "Harmony")))), drop = FALSE]
t0 <- proc.time()[3]
pvl_dm <- tryCatch({
  dm <- destiny::DiffusionMap(as.matrix(pvl_harm))
  emb <- as.data.frame(dm@eigenvectors)
  colnames(emb) <- paste0("DC", seq_len(ncol(emb)))
  emb$cell_id <- rownames(pvl_harm)
  emb
}, error = function(e) e)
if (inherits(pvl_dm, "error")) {
  log_wiki_call(step, "destiny::DiffusionMap on PVL Harmony space (native cross-check)",
                "native_new_branch", paste0("error: ", conditionMessage(pvl_dm)), proc.time()[3] - t0,
                "DiffusionMap(Embeddings(pvl_unbiased,'Harmony')[,1:k]) vs Zenodo embedded destiny")
  fwrite(data.frame(note = paste0("pvl harmony-space diffusionmap failed: ", conditionMessage(pvl_dm))),
         file.path(TAB_DIR, "pvl_destiny_harmony_crosscheck.tsv"), sep = "\t")
  pvl_dest_tab <- NULL
} else {
  pvl_emb_dest <- Embeddings(pvl_unbiased, "destiny")[, seq_len(min(3L, ncol(Embeddings(pvl_unbiased, "destiny")))), drop = FALSE]
  pvl_cc <- sapply(seq_len(min(3L, ncol(pvl_dm) - 1L)), function(j) {
    suppressWarnings(cor(pvl_dm[[paste0("DC", j + 1L)]][match(rownames(pvl_emb_dest), pvl_dm$cell_id)],
                         pvl_emb_dest[, j], method = "spearman"))
  })
  log_wiki_call(step, "destiny::DiffusionMap on PVL Harmony space (native cross-check)",
                "native_new_branch", "ok", proc.time()[3] - t0,
                sprintf("DiffusionMap on Harmony[,1:%d] of seurat_mural_unbiased; spearman vs embedded DC1-3: %s",
                        ncol(pvl_harm), paste(round(pvl_cc, 3), collapse = ",")))
  pvl_dest_tab <- merge(pvl_dm,
                        data.frame(cell_id = rownames(pvl_emb_dest),
                                   DC1_embedded = pvl_emb_dest[, 1],
                                   DC2_embedded = pvl_emb_dest[, 2],
                                   stringsAsFactors = FALSE),
                        by = "cell_id", all.x = TRUE)
  pvl_dest_tab$spearman_harmonyDC2_vs_embedded_DC1 <- pvl_cc[1]
  fwrite(pvl_dest_tab, file.path(TAB_DIR, "pvl_destiny_harmony_crosscheck.tsv"), sep = "\t")
}
rm(pvl_unbiased, pvl_harm); if (exists("pvl_dm")) rm(pvl_dm); if (exists("pvl_emb_dest")) rm(pvl_emb_dest)
invisible(gc(verbose = FALSE))

# monocle3 with embedded HarmonyUMAP2D, deterministic root = modal vertex of C8_Fib_CCL19
cds <- monocle3::new_cell_data_set(
  get_layer(caf_unbiased, "counts"),
  cell_metadata = caf_unbiased@meta.data,
  gene_metadata = data.frame(gene_short_name = rownames(caf_unbiased),
                             row.names = rownames(caf_unbiased)))
cds <- monocle3::preprocess_cds(cds, num_dim = 30)
cds <- monocle3::reduce_dimension(cds, reduction_method = "UMAP", preprocess_method = "PCA")
umap_emb <- Embeddings(caf_unbiased, "HarmonyUMAP2D")
cds@int_colData$reducedDims$UMAP <- umap_emb[colnames(cds), , drop = FALSE]
cds <- monocle3::cluster_cells(cds, reduction_method = "UMAP")
cds <- monocle3::learn_graph(cds)
cv <- cds@principal_graph_aux[["UMAP"]]$pr_graph_cell_proj_closest_vertex
cv_vec <- if (is.null(dim(cv))) as.character(cv[colnames(cds)]) else as.character(cv[colnames(cds), 1])
names(cv_vec) <- colnames(cds)
root_cells <- colnames(cds)[as.character(SummarizedExperiment::colData(cds)$subclusters) == "C8_Fib_CCL19"]
root_tab <- sort(table(cv_vec[root_cells]), decreasing = TRUE)
pg_names <- igraph::V(cds@principal_graph$UMAP)$name
root_node <- pg_names[match(names(root_tab)[1], gsub("^Y_", "", pg_names))]
if (is.na(root_node)) root_node <- names(root_tab)[1]
message(sprintf("    monocle3 root node=%s (C8_Fib_CCL19 modal vertex; %d/%d root cells)",
                root_node, as.integer(root_tab[1]), length(root_cells)))
cds <- monocle3::order_cells(cds, root_pr_nodes = root_node)
ptime <- monocle3::pseudotime(cds, reduction_method = "UMAP")
pv <- tryCatch(monocle3::partitions(cds), error = function(e) NULL)
if (is.null(pv)) pv <- tryCatch(cds@clusters[["UMAP"]]$partitions, error = function(e) NULL)
if (is.null(pv) || length(pv) != ncol(cds)) {
  part_vec <- rep(NA_character_, ncol(cds))
} else if (!is.null(names(pv)) && all(colnames(cds) %in% names(pv))) {
  part_vec <- as.character(pv[colnames(cds)])
} else {
  part_vec <- as.character(pv)
}
names(part_vec) <- colnames(cds)
pt_tab <- data.frame(cell_id = colnames(cds), pseudotime = as.numeric(ptime),
                     closest_vertex = cv_vec, partition = part_vec,
                     subcluster = as.character(SummarizedExperiment::colData(cds)$subclusters),
                     paper_label = unname(CAF_PAPER_LABEL[as.character(SummarizedExperiment::colData(cds)$subclusters)]),
                     Tissue = as.character(SummarizedExperiment::colData(cds)$Tissue),
                     stringsAsFactors = FALSE)
fwrite(pt_tab, file.path(TAB_DIR, "caf_monocle3_pseudotime.tsv"), sep = "\t")
saveRDS(cds, file.path(OBJ_DIR, "monocle3_cds_caf.rds"))
log_wiki_call(step, "monocle3 native branch (learn_graph + order_cells)",
              "native_new_branch", "ok", 0,
              sprintf("num_dim=30; UMAP replaced with embedded HarmonyUMAP2D; deterministic root=%s (C8_Fib_CCL19 inflammatory intermediate)",
                      root_node))
rm(cds, umap_emb); invisible(gc(verbose = FALSE))

# scTour export: top-2000 HVG counts + cell metadata
sct_counts <- as.matrix(counts_hvg)
sct_df <- data.frame(gene = rownames(sct_counts), sct_counts, check.names = FALSE)
fwrite(sct_df, file.path(TAB_DIR, "caf_sctour_input_counts.tsv.gz"), sep = "\t", compress = "gzip")
fwrite(data.frame(cell_id = colnames(caf_unbiased),
                  subcluster = meta_unb$subcluster,
                  paper_label = unname(CAF_PAPER_LABEL[meta_unb$subcluster]),
                  Tissue = caf_unbiased$Tissue,
                  Molecular_subtype = caf_unbiased$Molecular_subtype,
                  patient_id = caf_unbiased$patient_id,
                  GSE_number = caf_unbiased$GSE_number),
       file.path(TAB_DIR, "caf_sctour_cellmeta.tsv"), sep = "\t")
rm(sct_counts, sct_df, counts_hvg, dm_wiki, dm_tab); invisible(gc(verbose = FALSE))

# ============================================================
# STEP 7: PROGENy + 2-step decoupleR sensitivity (CAF + Endo + PVL)
# ============================================================
source(file.path(RWIKI_ROOT, "wiki/methods/gene-set-scoring/code/progeny_pathway_activity.R"))
expr_log <- get_layer(caf_unbiased, "data")
prog <- timed_wiki_call(
  step, "wiki/methods/gene-set-scoring/code/progeny_pathway_activity.R",
  "param_or_interface_adapt",
  "top=500L organism='Human' perm=1 scale=FALSE; input=caf_unbiased log-normalized genes x cells",
  function() run_progeny_pathway_activity(expr_log, meta_unb,
                                          cell_col = "cell", group_col = "subcluster",
                                          organism = "Human", top = 500L, perm = 1L))
fwrite(prog$subcluster_zscore, file.path(TAB_DIR, "caf_progeny_top500.tsv"), sep = "\t")
fwrite(prog$cell_scores, file.path(TAB_DIR, "caf_progeny_top500_cellscores.tsv"), sep = "\t")

# 2-step sensitivity: progeny::getModel("Human", top=1000) -> long net -> decoupleR::run_aucell
# (replaces wave1 decoupleR::get_progeny which needs uninstalled OmnipathR)
BiocParallel::register(BiocParallel::SerialParam(), default = TRUE)
build_progeny_net <- function() {
  m <- progeny::getModel(organism = "Human", top = 1000)
  net <- data.frame(
    source = rep(colnames(m), each = nrow(m)),
    target = rep(rownames(m), times = ncol(m)),
    mor = as.vector(as.matrix(m)),
    stringsAsFactors = FALSE)
  net[net$mor != 0, , drop = FALSE]
}
decoupler_sensitivity <- function(obj, meta, progeny_zscore_df, tag) {
  net <- build_progeny_net()
  genes_in <- intersect(rownames(obj), unique(net$target))
  auc_mat <- as.matrix(get_layer(obj, "data")[genes_in, , drop = FALSE])
  auc_res <- decoupleR::run_aucell(mat = auc_mat, net = net,
                                 .source = "source", .target = "target",
                                 aucMaxRank = ceiling(0.05 * nrow(auc_mat)),
                                 nproc = 1L)
  auc_df <- as.data.frame(auc_res)
  auc_df$subcluster <- meta$subcluster[match(auc_df$condition, meta$cell)]
  auc_sc <- aggregate(score ~ subcluster + source, data = auc_df, mean)
  pz <- progeny_zscore_df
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
  rownames(per_path) <- NULL
  fwrite(per_path, file.path(TAB_DIR, paste0(tag, "_progeny_decoupler_sensitivity.tsv")), sep = "\t")
  fwrite(merged, file.path(TAB_DIR, paste0(tag, "_progeny_decoupler_subcluster_means.tsv")), sep = "\t")
  list(per_pathway = per_path, n_genes_used = nrow(auc_mat), n_net_edges = nrow(net),
       aucMaxRank = ceiling(0.05 * nrow(auc_mat)))
}

t0 <- proc.time()[3]
sens_caf <- tryCatch(decoupler_sensitivity(caf_unbiased, meta_unb, prog$subcluster_zscore, "caf"),
                     error = function(e) e)
if (inherits(sens_caf, "error")) {
  log_wiki_call(step, "progeny::getModel(top=1000) -> decoupleR::run_aucell (native sensitivity, CAF)",
                "native_new_branch", paste0("error: ", conditionMessage(sens_caf)), proc.time()[3] - t0,
                "2-step decoupleR vs progeny(top=500) concordance; replaces decoupleR::get_progeny (OmnipathR missing)")
  fwrite(data.frame(note = paste0("decoupleR sensitivity failed: ", conditionMessage(sens_caf))),
         file.path(TAB_DIR, "caf_progeny_decoupler_sensitivity.tsv"), sep = "\t")
} else {
  log_wiki_call(step, "progeny::getModel(top=1000) -> decoupleR::run_aucell (native sensitivity, CAF)",
                "native_new_branch", "ok", proc.time()[3] - t0,
                sprintf("net edges=%d; aucMaxRank=%d; genes_used=%d; 5%% rank window; vs progeny(top=500)",
                        sens_caf$n_net_edges, sens_caf$aucMaxRank, sens_caf$n_genes_used))
}

# same 2-step sensitivity for Endo and PVL (updating wave1 failed files with real concordance)
for (tag in c("endo", "pvl")) {
  obj_file <- file.path(OBJ_DIR, sprintf("seurat_%s_unbiased.rds", ifelse(tag == "endo", "ec", "mural")))
  prog_file <- file.path(TAB_DIR, sprintf("%s_progeny_top500.tsv", tag))
  o <- readRDS(obj_file)
  m2 <- data.frame(cell = colnames(o), subcluster = as.character(o$subclusters), stringsAsFactors = FALSE)
  pz <- fread(prog_file)
  t0 <- proc.time()[3]
  sens <- tryCatch(decoupler_sensitivity(o, m2, pz, tag), error = function(e) e)
  if (inherits(sens, "error")) {
    log_wiki_call(step, sprintf("progeny::getModel(top=1000) -> decoupleR::run_aucell (native sensitivity, %s)", tag),
                  "native_new_branch", paste0("error: ", conditionMessage(sens)), proc.time()[3] - t0,
                  "replaces wave1 decoupleR::get_progeny failure (OmnipathR missing)")
    fwrite(data.frame(note = paste0("decoupleR sensitivity failed: ", conditionMessage(sens))),
           file.path(TAB_DIR, sprintf("%s_progeny_decoupler_sensitivity.tsv", tag)), sep = "\t")
  } else {
    log_wiki_call(step, sprintf("progeny::getModel(top=1000) -> decoupleR::run_aucell (native sensitivity, %s)", tag),
                  "native_new_branch", "ok", proc.time()[3] - t0,
                  sprintf("net edges=%d; aucMaxRank=%d; genes_used=%d; vs progeny(top=500); updates wave1 failure file",
                          sens$n_net_edges, sens$aucMaxRank, sens$n_genes_used))
  }
  rm(o, m2); invisible(gc(verbose = FALSE))
}

# ============================================================
# STEP 7b: KEGG ORA + scMetabolism(AUCell) + limma one-vs-rest + VISION
# ============================================================
message("[7b] KEGG ORA + scMetabolism + limma + VISION ...")
moesm3_fib <- as.data.frame(readxl::read_excel(MOESM3, sheet = "Fib"))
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
  ek <- tryCatch(clusterProfiler::enrichKEGG(gene = entrez, organism = "hsa",
                                             universe = universe, pvalueCutoff = 0.05,
                                             pAdjustMethod = "BH"),
                 error = function(e) e)
  if (inherits(ek, "error")) {
    message("    KEGG ORA failed for ", cluster_id, " (", deg_source, "): ", conditionMessage(ek))
    return(list(table = data.frame(cluster = cluster_id, deg_source = deg_source,
                                   n_input_genes = length(genes), n_entrez = length(entrez),
                                   note = paste0("enrichKEGG failed: ", conditionMessage(ek))),
                obj = NULL))
  }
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
for (cld in unique(moesm3_fib$cluster)) {
  g <- moesm3_fib$gene[moesm3_fib$cluster == cld & moesm3_fib$p_val_adj < 0.05]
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
fwrite(kegg_df, file.path(TAB_DIR, "caf_kegg_ora.tsv"), sep = "\t")
saveRDS(kegg_objs, file.path(OBJ_DIR, "enrich_kegg_caf.rds"))
log_wiki_call(step, "clusterProfiler::enrichKEGG (native ORA)", "native_new_branch",
              "ok", 0, sprintf("universe=%d detected-gene ENTREZ; MOESM3[Fib] + recomputed DEGs; BH p.adjust<0.05",
                               length(bg_entrez)))

# scMetabolism AUCell primary run (identical native engine to sc.metabolism.Seurat
# AUCell branch; Seurat v5 assay-attach bypassed - see wave1 scripts for detail).
t0 <- proc.time()[3]
scm <- tryCatch({
  gmt_file <- system.file("data", "KEGG_metabolism_nc.gmt", package = "scMetabolism")
  countexp <- as.matrix(get_layer(caf_unbiased, "counts"))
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
  stop("[7b] scMetabolism AUCell failed: ", conditionMessage(scm))
}
log_wiki_call(step, "scMetabolism(AUCell,KEGG) primary scoring",
              "native_new_branch", "ok", proc.time()[3] - t0,
              "native AUCell engine = sc.metabolism.Seurat AUCell branch (buildRankings+calcAUC+KEGG_metabolism_nc.gmt); Seurat v5 assay-attach bypassed, identical estimator")
saveRDS(scm$score, file.path(OBJ_DIR, "scmetabolism_aucell_caf.rds"))

source(file.path(RWIKI_ROOT, "wiki/methods/differential-expression/code/limma_bulk_de.R"))
limma_out <- timed_wiki_call(
  step, "wiki/methods/differential-expression/code/limma_bulk_de.R",
  "param_or_interface_adapt",
  "one-vs-rest binary contrast per CAF subcluster (sampleGroup2vs1 equivalent), coef=2, BH via topTable",
  function() {
    do.call(rbind, lapply(sub_levels, function(sc) {
      cd <- data.frame(cell = colnames(scm$score),
                       group = ifelse(meta_unb$subcluster[match(colnames(scm$score), meta_unb$cell)] == sc,
                                      "target", "rest"))
      tt <- run_limma_bulk_de(scm$score, cd, group_col = "group",
                              ref_level = "rest", alt_level = "target")
      tt$subcluster <- sc
      tt$KEGGID <- tt$gene
      tt
    }))
  })
fwrite(limma_out, file.path(TAB_DIR, "caf_metabolism_aucell_limma.tsv"), sep = "\t")

source(file.path(RWIKI_ROOT, "wiki/methods/gene-set-scoring/code/scmetabolism_vision.R"))
set.seed(42)
vis_cells <- unlist(lapply(split(colnames(caf_unbiased), meta_unb$subcluster),
                           function(cs) sample(cs, min(43L, length(cs)))))
vision_res <- timed_wiki_call(
  step, "wiki/methods/gene-set-scoring/code/scmetabolism_vision.R",
  "param_or_interface_adapt",
  sprintf("VISION sensitivity only (NOT primary); n=%d stratified ~43/subcluster (<=600 total); KEGG gmt; mc.cores=1", length(vis_cells)),
  function() run_scmetabolism_vision(
    as.matrix(get_layer(caf_unbiased, "counts")[, vis_cells, drop = FALSE]),
    database = "KEGG"))
fwrite(vision_res, file.path(TAB_DIR, "caf_metabolism_vision_sensitivity.tsv"), sep = "\t")
invisible(gc(verbose = FALSE))

# ============================================================
# STEP 8: persist caf_unbiased + combined all-stromal display object + receipt
# ============================================================
message("[8] saving caf_unbiased + all-stromal display merge ...")
saveRDS(caf_unbiased, file.path(OBJ_DIR, "seurat_caf_unbiased.rds"))

# Combined All-Stromal Display Object (Fig 1B-D, SFig 1A-B):
# ~1,000 cells per lineage (~3,000 total), stratified across subclusters, seed=42
set.seed(42)
ec_disp  <- readRDS(file.path(OBJ_DIR, "seurat_ec_display.rds"))
mu_disp  <- readRDS(file.path(OBJ_DIR, "seurat_mural_display.rds"))
cf_disp  <- readRDS(file.path(OBJ_DIR, "seurat_caf_display.rds"))

# per-lineage paper_label maps (MOESM7 canonical celltype universe)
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

balance_lineage <- function(o, tag, n_target = 1000L, label_map = NULL) {
  m2 <- o@meta.data
  if (!("lineage" %in% colnames(m2))) m2$lineage <- tag
  if (!("paper_label" %in% colnames(m2)) && !is.null(label_map)) {
    key <- as.character(m2$subclusters)
    hit <- label_map[key]
    m2$paper_label <- ifelse(is.na(hit), gsub("\\+", "", key), unname(hit))
  }
  cs <- split(colnames(o), m2$subclusters)
  n_per <- lengths(cs); k <- length(cs)
  base <- floor(n_target / k); rem <- n_target - base * k
  quota <- rep(base, k); names(quota) <- names(cs)
  big <- names(sort(n_per, decreasing = TRUE))
  for (i in seq_len(rem)) quota[big[i]] <- quota[big[i]] + 1L
  quota <- pmin(quota, n_per)
  deficit <- n_target - sum(quota)
  if (deficit > 0) {
    for (nm in big) {
      add <- min(n_per[nm] - quota[nm], deficit)
      quota[nm] <- quota[nm] + add; deficit <- deficit - add
      if (deficit <= 0) break
    }
  }
  keep <- unlist(lapply(names(cs), function(sc) sample(cs[[sc]], quota[sc])))
  list(cells = keep, meta = m2)
}
b_caf <- balance_lineage(cf_disp, "Fib", 1000L, CAF_PAPER_LABEL)
b_ec  <- balance_lineage(ec_disp, "EC", 1000L, EC_PAPER_LABEL)
b_mu  <- balance_lineage(mu_disp, "Mural", 1000L, PVL_PAPER_LABEL)

collect_humap <- function(o, cells, tag) {
  emb <- tryCatch(Embeddings(o, "HarmonyUMAP2D")[cells, , drop = FALSE],
                  error = function(e) NULL)
  if (is.null(emb)) {
    emb <- Embeddings(o, "fastMNNUMAP2D")[cells, , drop = FALSE]
    message("    NOTE: ", tag, " display uses fastMNNUMAP2D coords")
  }
  data.frame(humap_1 = emb[, 1], humap_2 = emb[, 2], row.names = cells)
}
umap_all <- rbind(collect_humap(cf_disp, b_caf$cells, "Fib"),
                  collect_humap(ec_disp, b_ec$cells, "EC"),
                  collect_humap(mu_disp, b_mu$cells, "Mural"))

# merge RNA assays only (small: ~3000 cells), keep minimal shared metadata
keep_cols <- c("orig.ident","GSE_number","Tissue","Molecular_subtype","subclusters",
               "paper_label","lineage","patient_id")
metas_kept <- rbindlist(list(
  Fib   = as.data.table(b_caf$meta[b_caf$cells, ], keep.rownames = "cell"),
  EC    = as.data.table(b_ec$meta[b_ec$cells, ], keep.rownames = "cell"),
  Mural = as.data.table(b_mu$meta[b_mu$cells, ], keep.rownames = "cell")),
  fill = TRUE, idcol = "src_lineage")
metas_kept$harmony_umap_1 <- umap_all[metas_kept$cell, 1]
metas_kept$harmony_umap_2 <- umap_all[metas_kept$cell, 2]
metas_kept$merged_cell <- paste0(metas_kept$src_lineage, "_", metas_kept$cell)
sub_objs <- list(
  Fib = subset(cf_disp, cells = b_caf$cells),
  EC = subset(ec_disp, cells = b_ec$cells),
  Mural = subset(mu_disp, cells = b_mu$cells))
sub_objs <- lapply(names(sub_objs), function(nm) {
  RenameCells(sub_objs[[nm]], add.cell.id = nm)
})
meta_all <- as.data.frame(metas_kept)
rownames(meta_all) <- meta_all$merged_cell
all_str <- merge(sub_objs[[1]], y = sub_objs[2:3], project = "all_stromal_display")
sel_cols <- intersect(c(keep_cols, "harmony_umap_1", "harmony_umap_2"), colnames(meta_all))
all_str@meta.data <- meta_all[colnames(all_str), sel_cols, drop = FALSE]
all_str$display_subcluster_n <- as.integer(table(all_str$subclusters)[as.character(all_str$subclusters)])
all_str[["HarmonyUMAP2D"]] <- CreateDimReducObject(
  embeddings = as.matrix(meta_all[colnames(all_str), c("harmony_umap_1","harmony_umap_2")]),
  key = "harmonyumap_", assay = DefaultAssay(all_str))
saveRDS(all_str, file.path(OBJ_DIR, "seurat_all_stromal_display.rds"))
rm(cf_disp, ec_disp, mu_disp, sub_objs, meta_all, umap_all, all_str); invisible(gc(verbose = FALSE))

# Fig 1C nine canonical stromal markers + eponymous genes x 36 subclusters dotplot table
fig1_markers <- c("PECAM1","VWF","RGS5","ACTA2","PDGFRB","COL1A1","DCN","MKI67","CD74")
all_str <- readRDS(file.path(OBJ_DIR, "seurat_all_stromal_display.rds"))
all_str <- NormalizeData(all_str, verbose = FALSE)
epon <- unique(c(CAF_PAPER_LABEL, EC_PAPER_LABEL, PVL_PAPER_LABEL))
epon_genes <- unique(sub(".*_", "", epon))
dot_genes <- unique(c(fig1_markers, epon_genes))
dot_genes <- intersect(dot_genes, rownames(all_str))
avg_d <- AverageExpression(all_str, features = dot_genes, group.by = "subclusters", verbose = FALSE)[[1]]
pct_d <- sapply(colnames(avg_d), function(sc) {
  cs <- colnames(all_str)[all_str$subclusters == sc]
  Matrix::rowMeans(get_layer(all_str, "data")[dot_genes, cs, drop = FALSE] > 0)
})
lab_of <- setNames(as.character(all_str$paper_label), all_str$subclusters)
lab_of <- lab_of[!duplicated(names(lab_of))]
lin_of <- setNames(as.character(all_str$lineage), all_str$subclusters)
lin_of <- lin_of[!duplicated(names(lin_of))]
dot_tab <- data.frame(
  gene = rep(rownames(avg_d), ncol(avg_d)),
  marker_role = ifelse(rep(rownames(avg_d), ncol(avg_d)) %in% fig1_markers, "fig1c_canonical", "eponymous"),
  lineage = rep(unname(lin_of[colnames(avg_d)]), each = nrow(avg_d)),
  subcluster = rep(colnames(avg_d), each = nrow(avg_d)),
  paper_label = rep(unname(lab_of[colnames(avg_d)]), each = nrow(avg_d)),
  mean_expr = as.vector(as.matrix(avg_d)),
  pct_expressed = as.vector(pct_d[, colnames(avg_d), drop = FALSE]),
  stringsAsFactors = FALSE)
fwrite(dot_tab, file.path(TAB_DIR, "fig1_all_stromal_markers_dotplot.tsv"), sep = "\t")
log_wiki_call(step, "seurat_all_stromal_display merge + fig1 dotplot table",
              "native_new_branch", "ok", 0,
              sprintf("merge of 3 display objects, ~%d cells balanced ~1000/lineage; HarmonyUMAP2D preserved as reduction; %d dotplot genes",
                      ncol(all_str), length(dot_genes)))
rm(all_str); invisible(gc(verbose = FALSE))

outputs <- c(
  file.path(TAB_DIR, c("caf_full_cohort_reconciliation.tsv","all_stromal_233518_reconciliation.tsv",
    "caf_roe_tissue.tsv","caf_roe_subtype.tsv","caf_patient_proportions.tsv","caf_patient_prop_stats.tsv",
    "caf_clustering_recomputed.tsv","caf_markers_deg.tsv","caf_functional_genes_zscore.tsv",
    "caf_progeny_top500.tsv","caf_progeny_top500_cellscores.tsv","caf_progeny_decoupler_sensitivity.tsv",
    "caf_progeny_decoupler_subcluster_means.tsv","endo_progeny_decoupler_sensitivity.tsv",
    "endo_progeny_decoupler_subcluster_means.tsv","pvl_progeny_decoupler_sensitivity.tsv",
    "pvl_progeny_decoupler_subcluster_means.tsv","pvl_destiny_harmony_crosscheck.tsv",
    "caf_kegg_ora.tsv","caf_metabolism_aucell_limma.tsv","caf_metabolism_vision_sensitivity.tsv",
    "caf_diffusionmap.tsv","caf_monocle3_pseudotime.tsv",
    "caf_sctour_input_counts.tsv.gz","caf_sctour_cellmeta.tsv","fig1_all_stromal_markers_dotplot.tsv")),
  file.path(OBJ_DIR, c("seurat_caf_unbiased.rds","seurat_caf_display.rds","seurat_all_stromal_display.rds",
    "enrich_kegg_caf.rds","scmetabolism_aucell_caf.rds","destiny_dm_caf.rds","monocle3_cds_caf.rds")))
receipt <- list(
  step = "06_wave2_caf_pipeline", script = "src/06_wave2_caf_pipeline.R",
  finished_at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"), seed = 42,
  input = QS_CAF,
  metrics = list(
    n_cells_full = n_cells, n_samples = n_samples, n_patients = n_patients, n_gse = n_gse,
    n_subclusters = length(sub_levels), subclusters = sub_levels,
    tissue_levels = tissue_lv, subtype_levels = subtype_lv, subtype_roe_5row = subtype5,
    n_paired_PT_LN = length(paired_pt_ln),
    n_unbiased = length(unbiased_cells), n_display = length(display_cells),
    all_stromal_total_cells = n_all,
    n_detected_genes = length(detected_genes), n_bg_entrez = length(bg_entrez),
    n_markers_deg = nrow(mk), n_kegg_rows = nrow(kegg_df),
    scmetabolism_score_dim = dim(scm$score),
    vision_n_cells = length(vis_cells),
    monocle3_root = root_node,
    destiny_embedded_crosscheck_spearman = cc,
    pvl_destiny_harmony_crosscheck_spearman = if (exists("pvl_cc")) pvl_cc else NA,
    scp_check = scp_status),
  signature_provenance = "CAF modules = verbatim upstream caf_programs (Fig2_CAF_program_distribution_progeny.R): lpCAF=upstream LipCAF, mCAF, tCAF, ifnCAF; Angiogenic = MSigDB HALLMARK_ANGIOGENESIS (36 genes, same stand-in as wave1). Fig2D panel = 33 chemokines + 5 MHC-I + 9 MHC-II read off paper Fig 2D.",
  outputs = outputs,
  outputs_exist = file.exists(outputs),
  total_elapsed_sec = round(proc.time()[3] - t_load, 2),
  wiki_log = WIKI_LOG,
  r_version = R.version.string,
  packages = sapply(c("Seurat","harmony","monocle3","destiny","progeny","decoupleR",
                      "scMetabolism","VISION","clusterProfiler","limma","SCP","qs"),
                    function(p) tryCatch(as.character(packageVersion(p)), error = function(e) NA))
)
jsonlite::write_json(receipt, file.path(RUN_DIR, "step06_caf_receipt.json"),
                     auto_unbox = TRUE, pretty = TRUE)
message("[done] CAF pipeline complete.")
