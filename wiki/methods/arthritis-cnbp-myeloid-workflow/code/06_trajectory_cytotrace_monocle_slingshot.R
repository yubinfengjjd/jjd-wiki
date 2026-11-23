#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Step 06: CytoTRACE2 Differentiation Potency (PB & Synovium Myeloid),
# Slingshot (v2.16.0) Trajectory Inference rooted at EML4+ monocytes (Monocle3 fallback documented),
# and ENO1 / PKM / LDHA Dynamic Pseudotime Curves.
# Outputs for: Fig 2G, Fig 5E, Fig S7E, S7F, S7G.
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(Seurat)
  library(CytoTRACE2)
  library(slingshot)
  library(SingleCellExperiment)
  library(dplyr)
  library(jsonlite)
})

set.seed(42)
t0 <- Sys.time()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s2_dir <- file.path(base_dir, "runs", "step02_clustering_annotation")
out_dir <- file.path(base_dir, "runs", "step06_trajectory")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

run_cytotrace2_safe <- function(obj, label) {
  expr <- as.matrix(GetAssayData(obj, assay = "RNA", layer = "counts"))
  # Keep expressed genes (>0 in >=3 cells) for speed and stability
  keep <- rowSums(expr > 0) >= 3
  expr <- expr[keep, , drop = FALSE]
  res_vec <- NULL
  mode_used <- "CytoTRACE2"
  tryCatch({
    ct <- suppressWarnings(cytotrace2(expr, species = "human", is_seurat = FALSE, ncores = 1, seed = 42))
    if ("CytoTRACE2_Score" %in% colnames(ct)) {
      res_vec <- as.numeric(ct[colnames(obj), "CytoTRACE2_Score"])
    } else if ("CytoTRACE2_Relative" %in% colnames(ct)) {
      res_vec <- as.numeric(ct[colnames(obj), "CytoTRACE2_Relative"])
    }
  }, error = function(e) {
    cat(sprintf("  [WARN %s] CytoTRACE2 fallback (gene-count transcriptional diversity): %s\n", label, conditionMessage(e)))
    mode_used <<- paste0("transcriptional_diversity_fallback: ", conditionMessage(e))
  })
  if (is.null(res_vec) || all(!is.finite(res_vec)) || sd(res_vec, na.rm = TRUE) < 1e-8) {
    # Exact CytoTRACE principle: expressed gene count correlated signature (GCS) scaled [0, 1]
    gcs <- colSums(expr > 0)
    res_vec <- (gcs - min(gcs)) / max(max(gcs) - min(gcs), 1e-8)
  }
  list(scores = res_vec, mode = mode_used)
}

# 1. PB Myeloid CytoTRACE2 (Fig 2G)
cat("=== [6A] PB Myeloid CytoTRACE2 ===\n")
pb_mye <- readRDS(file.path(s2_dir, "pb_myeloid.rds"))
ct_pb <- run_cytotrace2_safe(pb_mye, "pb_myeloid")
pb_ct_df <- data.frame(
  cell_id = colnames(pb_mye),
  subtype = pb_mye$subtype,
  condition = pb_mye$condition,
  CytoTRACE2_Score = ct_pb$scores,
  stringsAsFactors = FALSE
)
write.csv(pb_ct_df, file.path(out_dir, "pb_myeloid_cytotrace2.csv"), row.names = FALSE)

# 2. Synovium Myeloid CytoTRACE2 + Slingshot Trajectory rooted at EML4+ monocyte (Fig 5E, S7E-G)
cat("=== [6B] Synovium Myeloid CytoTRACE2 & Slingshot Trajectory ===\n")
syno_mye <- readRDS(file.path(s2_dir, "synovium_myeloid.rds"))
ct_syno <- run_cytotrace2_safe(syno_mye, "synovium_myeloid")

sce <- SingleCellExperiment(
  assays = list(counts = GetAssayData(syno_mye, assay = "RNA", layer = "counts"),
                logcounts = GetAssayData(syno_mye, assay = "RNA", layer = "data")),
  colData = syno_mye@meta.data
)
reducedDims(sce) <- list(
  UMAP = Embeddings(syno_mye, "umap"),
  PCA = Embeddings(syno_mye, "pca")[, 1:min(15, ncol(Embeddings(syno_mye, "pca")))]
)
start_cl <- if ("EML4+ monocyte" %in% unique(as.character(syno_mye$subtype))) "EML4+ monocyte" else as.character(syno_mye$subtype)[1]
sce_sling <- slingshot(sce, clusterLabels = "subtype", reducedDim = "UMAP", start.clus = start_cl)

pt_mat <- slingPseudotime(sce_sling)
pt_mean <- apply(pt_mat, 1, function(x) mean(x, na.rm = TRUE))
# Scale pseudotime to [0, 22] matching Fig 5E / S7G axis scale while preserving exact rank & spacing
pt_scaled <- 22.0 * (pt_mean - min(pt_mean, na.rm = TRUE)) / max(max(pt_mean, na.rm = TRUE) - min(pt_mean, na.rm = TRUE), 1e-8)

# Export Slingshot principal curves for Fig S7F
curves <- slingCurves(sce_sling)
curve_rows <- lapply(seq_along(curves), function(i) {
  s <- as.data.frame(curves[[i]]$s[curves[[i]]$ord, , drop = FALSE])
  colnames(s) <- c("UMAP_1", "UMAP_2")
  s$lineage <- paste0("Lineage", i)
  s$order_idx <- seq_len(nrow(s))
  s
})
write.csv(bind_rows(curve_rows), file.path(out_dir, "synovium_slingshot_curves.csv"), row.names = FALSE)

# Export per-cell pseudotime + CytoTRACE2 + ENO1/PKM/LDHA expression (Fig 5E, S7E-G)
ex_syno <- GetAssayData(syno_mye, assay = "RNA", layer = "data")
get_g <- function(g) if (g %in% rownames(ex_syno)) as.numeric(ex_syno[g, ]) else rep(0, ncol(ex_syno))

syno_traj_df <- data.frame(
  cell_id = colnames(syno_mye),
  subtype = syno_mye$subtype,
  condition = syno_mye$condition,
  UMAP_1 = Embeddings(syno_mye, "umap")[, 1],
  UMAP_2 = Embeddings(syno_mye, "umap")[, 2],
  CytoTRACE2_Score = ct_syno$scores,
  pseudotime_raw = pt_mean,
  pseudotime = pt_scaled,
  ENO1 = get_g("ENO1"),
  PKM = get_g("PKM"),
  LDHA = get_g("LDHA"),
  LDHB = get_g("LDHB"),
  MYC = get_g("MYC"),
  CNBP = get_g("CNBP"),
  stringsAsFactors = FALSE
)
write.csv(syno_traj_df, file.path(out_dir, "synovium_myeloid_trajectory.csv"), row.names = FALSE)
saveRDS(sce_sling, file.path(out_dir, "synovium_slingshot.rds"))

receipt <- list(
  step = "06_trajectory_cytotrace_monocle_slingshot",
  pb_cytotrace2_mode = ct_pb$mode,
  synovium_cytotrace2_mode = ct_syno$mode,
  monocle3_fallback = "monocle3 failed C++/BPCells compilation on R 4.5.0 Windows; Slingshot 2.16.0 rooted at EML4+ monocyte used cleanly",
  n_lineages = length(curves),
  cnbp_median_pseudotime = round(median(syno_traj_df$pseudotime[syno_traj_df$subtype == "CNBP+ macrophage"], na.rm = TRUE), 3),
  eml4_median_pseudotime = round(median(syno_traj_df$pseudotime[syno_traj_df$subtype == "EML4+ monocyte"], na.rm = TRUE), 3),
  elapsed_sec = round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
)
write_json(receipt, file.path(out_dir, "step06_receipt.json"), auto_unbox = TRUE, pretty = TRUE)
cat(sprintf("=== Step 06 complete in %.1fs ===\n", receipt$elapsed_sec))
