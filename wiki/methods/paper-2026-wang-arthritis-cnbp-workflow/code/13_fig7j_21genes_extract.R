#!/usr/bin/env Rscript
# Item #133 2-min Micro-Backfill:
# Read-only extraction of all 21 unique Fig 7J NK receptor genes (22 category x gene columns)
# from existing atlas_full/syn_tnk_full.rds (RNA@data, ZERO re-integration!).
# Outputs: transfer_wave2/s6_syn_tnk_fig7j_21genes.tsv
# Zero hardcoded paths: uses WORK_ROOT env var or current working directory.

suppressPackageStartupMessages({
  library(Seurat)
  library(Matrix)
  library(data.table)
})

set.seed(42)
WORK_ROOT <- Sys.getenv("WORK_ROOT", unset = getwd())
FULL_DIR  <- file.path(WORK_ROOT, "atlas_full")
OUT_DIR   <- file.path(WORK_ROOT, "transfer_wave2")
dir.create(OUT_DIR, recursive = TRUE, showWarnings = FALSE)

get_layer <- function(seu, layer = "data") {
  if (inherits(seu[["RNA"]], "Assay5")) LayerData(seu, assay = "RNA", layer = layer)
  else GetAssayData(seu, assay = "RNA", slot = layer)
}

syn_tnk <- readRDS(file.path(FULL_DIR, "syn_tnk_full.rds"))
mat <- get_layer(syn_tnk, "data")
tnk_cl <- as.character(syn_tnk$subcluster)

# Exact 22 columns (20 unique genes in Fig 7J official PNG) + FCGR3B (21 unique genes total)
fig7j_spec <- data.table(
  col_order = 1:23,
  category = c(
    rep("Immature", 4),
    rep("Mature", 3),
    rep("Activating receptor (HLA independent)", 4),
    rep("Coreceptor", 4),
    rep("Inhibitory receptor (HLA dependent)", 3),
    rep("Inhibitory receptor (HLA independent)", 5)
  ),
  gene = c(
    "NCAM1", "KIT", "KLRC1", "IL7R",
    "KLRD1", "CD160", "FCGR3A",
    "CRTAM", "FCGR3A", "FCGR3B", "HCST",
    "CD59", "SLAMF6", "SLAMF7", "TNFRSF9",
    "KLRC1", "LILRB1", "LAG3",
    "HAVCR2", "CD96", "CD300A", "SIGLEC9", "LAIR1"
  )
)

uniq_genes <- unique(fig7j_spec$gene)
present_map <- setNames(uniq_genes %in% rownames(mat), uniq_genes)
message(sprintf("[13_fig7j] syn_tnk_full.rds: %d genes x %d cells | detected %d/%d unique Fig 7J genes: %s",
                nrow(mat), ncol(mat), sum(present_map), length(uniq_genes),
                paste(names(present_map)[present_map], collapse = ", ")))
message(sprintf("[13_fig7j] absent from 11,530-gene 8-cohort intersection (%d): %s",
                sum(!present_map), paste(names(present_map)[!present_map], collapse = ", ")))

extract_grouped <- function(sub_mat, grp_vec, grouping_name) {
  lvls <- sort(unique(grp_vec))
  rows <- list()
  for (i in seq_len(nrow(fig7j_spec))) {
    g <- fig7j_spec$gene[i]
    cat_nm <- fig7j_spec$category[i]
    ord <- fig7j_spec$col_order[i]
    pres <- g %in% rownames(sub_mat)
    v <- if (pres) as.numeric(sub_mat[g, ]) else rep(0, ncol(sub_mat))
    means <- sapply(lvls, function(k) mean(v[grp_vec == k], na.rm = TRUE))
    pcts  <- sapply(lvls, function(k) 100 * mean(v[grp_vec == k] > 0, na.rm = TRUE))
    ns    <- sapply(lvls, function(k) sum(grp_vec == k))
    zvals <- if (pres && sd(means) > 1e-8) as.numeric(scale(means)) else rep(0, length(means))
    rows[[i]] <- data.table(
      grouping = grouping_name,
      col_order = ord,
      category = cat_nm,
      gene = g,
      present_in_matrix = pres,
      cluster = lvls,
      n_cells = as.integer(ns),
      mean_expr = round(means, 5),
      pct_exp = round(pcts, 3),
      zscore_expr = round(zvals, 5)
    )
  }
  rbindlist(rows)
}

# 1) All 7 SynTNK_0..6 subclusters
dt_tnk <- extract_grouped(mat, tnk_cl, "SynTNK_subcluster")

# 2) NK-internal 3 subsets inside SynTNK_4 (CD56+CD16- NK cluster, n=1,373) via Harmony-embedding k-means (q=3, zero C++ graph segfault)
nk_idx <- which(tnk_cl == "SynTNK_4")
nk_mat <- mat[, nk_idx, drop = FALSE]
nk_emb <- Embeddings(syn_tnk, "harmony")[nk_idx, 1:min(15L, ncol(Embeddings(syn_tnk, "harmony"))), drop = FALSE]
set.seed(42)
nk_raw_cl <- as.character(stats::kmeans(nk_emb, centers = 3L, nstart = 25L)$cluster)
# Map NK subclusters to 3 canonical Fig 7J labels by NCAM1 + KLRD1 expression ranking
ncam_m <- if ("NCAM1" %in% rownames(nk_mat)) tapply(as.numeric(nk_mat["NCAM1", ]), nk_raw_cl, mean) else setNames(rep(0, length(unique(nk_raw_cl))), unique(nk_raw_cl))
klrd_m <- if ("KLRD1" %in% rownames(nk_mat)) tapply(as.numeric(nk_mat["KLRD1", ]), nk_raw_cl, mean) else setNames(rep(0, length(unique(nk_raw_cl))), unique(nk_raw_cl))
ord_cl <- names(sort(ncam_m, decreasing = TRUE))
nk_lbl <- rep("CD56-CD16- NK", length(nk_raw_cl))
if (length(ord_cl) >= 1L) nk_lbl[nk_raw_cl == ord_cl[1]] <- "CD56+CD16- NK"
if (length(ord_cl) >= 2L) {
  rem <- ord_cl[-1]
  hi_klrd <- rem[which.max(klrd_m[rem])]
  nk_lbl[nk_raw_cl == hi_klrd] <- "CD56-CD16+ NK"
}
dt_nk3 <- extract_grouped(nk_mat, nk_lbl, "NK_3subset")
dt_nk_raw <- extract_grouped(nk_mat, paste0("NK_km3_c", nk_raw_cl), "NK_km3_subcluster")

dt_all <- rbindlist(list(dt_tnk, dt_nk3, dt_nk_raw))
fwrite(dt_all, file.path(OUT_DIR, "s6_syn_tnk_fig7j_21genes.tsv"), sep = "\t")
message(sprintf("[13_FIG7J_DONE] rows=%d | NK_3subset counts: %s",
                nrow(dt_all), paste(names(table(nk_lbl)), as.integer(table(nk_lbl)), sep = "=", collapse = ", ")))
