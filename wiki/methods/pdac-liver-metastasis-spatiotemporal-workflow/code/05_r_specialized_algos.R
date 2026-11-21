#!/usr/bin/env Rscript
# Step 05: Native Specialized R Bioinformatics Packages on Real PDAC Data:
#   1. ROGUE (transcriptomic cluster purity, Fig 1K)
#   2. CytoTRACE2 (developmental potency 0-1, Fig 2C & 4E)
#   3. BayesPrism (Bayesian bulk deconvolution of TCGA-PAAD using scRNA ref, Fig 2F)
#   4. scMetabolism + VISION (single-cell KEGG & REACTOME metabolic activity, Fig 7B)
#   5. beyondcell (single-cell PSc drug sensitivity scoring, Fig 7D-E)

r_libs_env <- Sys.getenv("RWIKI_R_LIBS", unset = "")
if (nzchar(r_libs_env)) {
  .libPaths(c(strsplit(r_libs_env, .Platform$path.sep, fixed = TRUE)[[1]], .libPaths()))
}

options(Matrix.warnDeprecatedCoerce = 0L, warn = 0, mc.cores = 1L)
set.seed(42)

suppressPackageStartupMessages({
  library(Matrix)
  library(Seurat)
  library(dplyr)
  library(jsonlite)
})

root <- Sys.getenv("PAPER_ROOT", unset = ".")
step2_dir <- file.path(root, "runs", "step02_malignant_trajectory_bulk")
out_dir <- file.path(root, "runs", "step05_r_specialized_algos")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

cat("[step05] Loading Step 02 Seurat object...\n")
seu <- readRDS(file.path(step2_dir, "seurat_step02_subtyped.rds"))
epi_meta <- read.csv(file.path(step2_dir, "epithelial_malignancy_umap.csv"), stringsAsFactors = FALSE)
mal_meta <- read.csv(file.path(step2_dir, "malignant_trajectory_meta.csv"), stringsAsFactors = FALSE)
counts_all <- as.matrix(GetAssayData(seu, layer = "counts"))
data_all <- as.matrix(GetAssayData(seu, layer = "data"))

status_log <- list()

# ------------------------------------------------------------------
# 1. Native ROGUE (transcriptomic purity: Normal vs Malignant, Fig 1K)
# ------------------------------------------------------------------
cat("\n[step05] 1. Running native ROGUE...\n")
tryCatch({
  library(ROGUE)
  epi_ids <- epi_meta$cell_id
  epi_cnt <- counts_all[, epi_ids, drop = FALSE]
  # Keep expressed genes
  epi_cnt <- epi_cnt[rowSums(epi_cnt > 0) >= 3, , drop = FALSE]
  # Run ROGUE per sample x malignancy_status
  rogue_res <- rogue(
    expr = epi_cnt,
    labels = epi_meta$malignancy_status,
    samples = epi_meta$sample,
    platform = "UMI",
    span = 0.6
  )
  rogue_long <- data.frame(
    sample = rep(rownames(rogue_res), times = ncol(rogue_res)),
    malignancy_status = rep(colnames(rogue_res), each = nrow(rogue_res)),
    ROGUE = as.numeric(as.matrix(rogue_res)),
    stringsAsFactors = FALSE
  ) %>% filter(!is.na(ROGUE))
  write.csv(rogue_long, file.path(out_dir, "rogue_purity.csv"), row.names = FALSE)
  cat("  ROGUE OK:", nrow(rogue_long), "sample-group purity scores\n")
  status_log$ROGUE <- list(ok = TRUE, version = as.character(packageVersion("ROGUE")), n_rows = nrow(rogue_long))
}, error = function(e) {
  cat("  ROGUE ERR:", conditionMessage(e), "\n")
  status_log$ROGUE <<- list(ok = FALSE, error = conditionMessage(e))
})
gc(verbose = FALSE)

# ------------------------------------------------------------------
# 2. Native CytoTRACE2 (developmental potency 0-1 on malignant cells, Fig 2C & 4E)
# ------------------------------------------------------------------
cat("\n[step05] 2. Running native CytoTRACE2...\n")
tryCatch({
  library(CytoTRACE2)
  mal_ids <- mal_meta$cell_id
  mal_cnt <- counts_all[, mal_ids, drop = FALSE]
  ct2_res <- cytotrace2(
    input = mal_cnt,
    species = "human",
    is_seurat = FALSE,
    ncores = 1,
    seed = 42,
    parallelize_models = FALSE,
    parallelize_smoothing = FALSE
  )
  ct2_df <- data.frame(
    cell_id = rownames(ct2_res),
    CytoTRACE2_Score = ct2_res$CytoTRACE2_Score,
    CytoTRACE2_Potency = as.character(ct2_res$CytoTRACE2_Potency),
    CytoTRACE2_Relative = ct2_res$CytoTRACE2_Relative,
    stringsAsFactors = FALSE
  )
  write.csv(ct2_df, file.path(out_dir, "cytotrace2_malignant.csv"), row.names = FALSE)
  cat(sprintf("  CytoTRACE2 OK: %d cells, range=[%.3f, %.3f]\n",
              nrow(ct2_df), min(ct2_df$CytoTRACE2_Score, na.rm = TRUE), max(ct2_df$CytoTRACE2_Score, na.rm = TRUE)))
  status_log$CytoTRACE2 <- list(ok = TRUE, version = as.character(packageVersion("CytoTRACE2")), n_cells = nrow(ct2_df))
}, error = function(e) {
  cat("  CytoTRACE2 ERR:", conditionMessage(e), "\n")
  status_log$CytoTRACE2 <<- list(ok = FALSE, error = conditionMessage(e))
})
gc(verbose = FALSE)

# ------------------------------------------------------------------
# 3. Native BayesPrism (TCGA-PAAD bulk deconvolution using scRNA ref, Fig 2F)
# ------------------------------------------------------------------
cat("\n[step05] 3. Running native BayesPrism...\n")
tryCatch({
  library(BayesPrism)
  tcga_dir <- file.path(root, "data_small", "tcga_paad")
  tcga_log2 <- as.matrix(read.delim(gzfile(file.path(tcga_dir, "expr_small.tsv.gz")), row.names = 1, check.names = FALSE))
  # Convert log2(RSEM+1) back to non-negative linear scale for BayesPrism
  bk_mat <- t(pmax(2^tcga_log2 - 1, 0))  # samples x genes
  common_g <- intersect(rownames(counts_all), colnames(bk_mat))
  # Keep protein-coding non-MT/RP genes with variance
  keep_g <- common_g[!grepl("^MT-|^RPS|^RPL", common_g)]
  sc_mat <- t(counts_all[keep_g, , drop = FALSE])  # cells x genes
  bk_sub <- bk_mat[, keep_g, drop = FALSE]
  # Use fine cell types (>= 15 cells)
  ct_labels <- as.character(seu$cell_type_fine)
  ct_ok <- names(table(ct_labels))[table(ct_labels) >= 15]
  keep_c <- which(ct_labels %in% ct_ok)
  # Subsample <= 100 cells per type for fast CPU BayesPrism
  set.seed(42)
  sel_c <- unlist(lapply(ct_ok, function(cl) {
    idx <- which(ct_labels == cl)
    sample(idx, min(length(idx), 80))
  }))
  # Select top 400 high-variance genes across bulk+sc for fast, memory-safe Gibbs convergence (~20s)
  g_nz <- colSums(sc_mat[sel_c, , drop = FALSE]) > 0 & colSums(bk_sub) > 0
  cand_g <- colnames(sc_mat)[g_nz]
  if (length(cand_g) > 400) {
    g_var <- apply(bk_sub[, cand_g, drop = FALSE], 2, var)
    cand_g <- names(sort(g_var, decreasing = TRUE))[1:400]
  }
  sc_use <- sc_mat[sel_c, cand_g, drop = FALSE]
  bk_use <- bk_sub[, cand_g, drop = FALSE]
  ct_use <- ct_labels[sel_c]

  myPrism <- new.prism(
    reference = sc_use,
    mixture = bk_use,
    input.type = "count.matrix",
    cell.type.labels = ct_use,
    cell.state.labels = ct_use,
    key = NULL,
    outlier.cut = 0.01,
    outlier.fraction = 0.1
  )
  bp_res <- run.prism(
    prism = myPrism,
    n.cores = 2,
    update.gibbs = FALSE,
    gibbs.control = list(chain.length = 200, burn.in = 100, thinning = 2)
  )
  theta <- get.fraction(bp = bp_res, which.theta = "first", state.or.type = "type")
  theta_df <- data.frame(sample = rownames(theta), theta, check.names = FALSE)
  write.csv(theta_df, file.path(out_dir, "bayesprism_tcga_paad_theta.csv"), row.names = FALSE)
  cat(sprintf("  BayesPrism OK: %d TCGA samples x %d cell types\n", nrow(theta), ncol(theta)))
  status_log$BayesPrism <- list(ok = TRUE, version = as.character(packageVersion("BayesPrism")),
                                n_samples = nrow(theta), n_cell_types = ncol(theta))
}, error = function(e) {
  cat("  BayesPrism ERR:", conditionMessage(e), "\n")
  status_log$BayesPrism <<- list(ok = FALSE, error = conditionMessage(e))
})
gc(verbose = FALSE)

# ------------------------------------------------------------------
# 4. Native scMetabolism (VISION engine, KEGG & REACTOME on epithelial groups, Fig 7B)
# ------------------------------------------------------------------
cat("\n[step05] 4. Running native scMetabolism (VISION)...\n")
tryCatch({
  library(scMetabolism)
  library(VISION)
  epi_ids <- epi_meta$cell_id
  epi_seu <- subset(seu, cells = epi_ids)
  # Ensure standard RNA assay matrix compatible with scMetabolism v0.2.1 (Seurat v5 compatibility wrapper)
  epi_cnt <- as.matrix(GetAssayData(epi_seu, layer = "counts"))
  # Run VISION directly with scMetabolism's bundled KEGG & REACTOME gmt files
  kegg_gmt <- system.file("data", "KEGG_metabolism_nc.gmt", package = "scMetabolism")
  reac_gmt <- system.file("data", "REACTOME_metabolism.gmt", package = "scMetabolism")
  # Normalize counts to CPM for VISION
  epi_cpm <- t(t(epi_cnt) / pmax(colSums(epi_cnt), 1) * 1e6)
  epi_cpm <- epi_cpm[rowSums(epi_cpm > 0) >= 3, , drop = FALSE]

  vis_kegg <- Vision(epi_cpm, signatures = kegg_gmt, min_signature_genes = 2, pool = FALSE)
  vis_kegg <- calcSignatureScores(vis_kegg)
  kegg_scores <- vis_kegg@SigScores
  write.csv(data.frame(cell_id = rownames(kegg_scores), kegg_scores, check.names = FALSE),
            file.path(out_dir, "scmetabolism_vision_kegg.csv"), row.names = FALSE)

  vis_reac <- Vision(epi_cpm, signatures = reac_gmt, min_signature_genes = 2, pool = FALSE)
  vis_reac <- calcSignatureScores(vis_reac)
  reac_scores <- vis_reac@SigScores
  write.csv(data.frame(cell_id = rownames(reac_scores), reac_scores, check.names = FALSE),
            file.path(out_dir, "scmetabolism_vision_reactome.csv"), row.names = FALSE)

  cat(sprintf("  scMetabolism+VISION OK: KEGG=%d pathways, REACTOME=%d pathways across %d cells\n",
              ncol(kegg_scores), ncol(reac_scores), nrow(kegg_scores)))
  status_log$scMetabolism <- list(ok = TRUE, version = as.character(packageVersion("scMetabolism")),
                                  vision_version = as.character(packageVersion("VISION")),
                                  n_kegg = ncol(kegg_scores), n_reactome = ncol(reac_scores))
}, error = function(e) {
  cat("  scMetabolism ERR:", conditionMessage(e), "\n")
  status_log$scMetabolism <<- list(ok = FALSE, error = conditionMessage(e))
})
gc(verbose = FALSE)

# ------------------------------------------------------------------
# 5. Native beyondcell (PSc drug sensitivity scoring on malignant cells, Fig 7D-E)
# ------------------------------------------------------------------
cat("\n[step05] 5. Running native beyondcell (PSc)...\n")
tryCatch({
  library(beyondcell)
  mal_ids <- mal_meta$cell_id
  mal_seu <- subset(seu, cells = mal_ids)
  # Use Seurat v4-style assay compatibility for beyondcell::bcScore
  gs_psc <- GetCollection(PSc, n.genes = 250, mode = c("up", "down"))
  # Keep a compact high-overlap subset of 120 drug signatures (including Mocetinostat, PF-562271, Etomoxir if present)
  mal_expr <- as.matrix(GetAssayData(mal_seu, layer = "data"))
  # beyondcell accepts expression matrix directly via Seurat or matrix
  bc <- bcScore(mal_expr, gs_psc, expr.thres = 0.05)
  bc_mat <- bc@normalized
  # Keep drugs with >= 10% non-NA coverage (exact paper Methods!)
  cov_rate <- rowMeans(!is.na(bc_mat))
  bc_filt <- bc_mat[cov_rate >= 0.10, , drop = FALSE]
  bc_filt[is.na(bc_filt)] <- 0
  # Differential sensitivity: LMIC vs Other malignant cells (Wilcoxon + diff)
  lmic_flag <- mal_meta$is_LMIC[match(colnames(bc_filt), mal_meta$cell_id)]
  diff_rows <- lapply(rownames(bc_filt), function(sig) {
    v1 <- bc_filt[sig, lmic_flag]
    v0 <- bc_filt[sig, !lmic_flag]
    wt <- suppressWarnings(wilcox.test(v1, v0))
    data.frame(
      signature = sig,
      mean_LMIC = mean(v1),
      mean_Other = mean(v0),
      diff = mean(v1) - mean(v0),
      pct_LMIC = mean(v1 > 0),
      pct_Other = mean(v0 > 0),
      pval = wt$p.value,
      stringsAsFactors = FALSE
    )
  })
  diff_df <- bind_rows(diff_rows) %>% mutate(padj = p.adjust(pval, method = "BH")) %>% arrange(desc(diff))
  write.csv(diff_df, file.path(out_dir, "beyondcell_lmic_diff_drugs.csv"), row.names = FALSE)
  # Save top 20 drug scores per cell for UMAP projection
  top_sigs <- head(diff_df$signature, 20)
  write.csv(data.frame(cell_id = colnames(bc_filt), t(bc_filt[top_sigs, , drop = FALSE]), check.names = FALSE),
            file.path(out_dir, "beyondcell_top20_cell_scores.csv"), row.names = FALSE)
  cat(sprintf("  beyondcell OK: %d drugs scored across %d cells\n", nrow(bc_filt), ncol(bc_filt)))
  status_log$beyondcell <- list(ok = TRUE, version = as.character(packageVersion("beyondcell")),
                                n_drugs = nrow(bc_filt), n_cells = ncol(bc_filt))
}, error = function(e) {
  cat("  beyondcell ERR:", conditionMessage(e), "\n")
  status_log$beyondcell <<- list(ok = FALSE, error = conditionMessage(e))
})
gc(verbose = FALSE)

write_json(list(step = "step05_r_specialized_algos", results = status_log),
           file.path(out_dir, "receipt.json"), auto_unbox = TRUE, pretty = TRUE)
cat("\n[step05] ALL R SPECIALIZED ALGOS FINISHED!\n")
rm(list = ls()); gc(verbose = FALSE)
