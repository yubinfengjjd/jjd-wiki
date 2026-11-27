#!/usr/bin/env Rscript
## ============================================================================
## pmc13788201 · Step 05b — Native Libra::run_de (LN+ vs LN- tumor myeloid)
## npj Precis Oncol (2026) 10:452 — Fig. 3F
##
## Reuses saved data_small/step05_myeloid_annotated.rds (WITHOUT re-running
## Step 05 clustering/trajectory/GSEA) to execute native Libra::run_de() on
## Tumor(LN+) vs Tumor(LN-) myeloid cells, explicitly preserving the
## LN+ n=1 donor (P02) design boundary and delta_pct / avg_logFC / p_val_adj.
## ============================================================================

.rwiki_libs <- strsplit(Sys.getenv("RWIKI_R_LIBS", ""), .Platform$path.sep, fixed = TRUE)[[1]]
.rwiki_libs <- .rwiki_libs[nzchar(.rwiki_libs)]
if (length(.rwiki_libs) > 0L) .libPaths(c(.rwiki_libs, .libPaths()))
set.seed(42)

suppressPackageStartupMessages({
  library(Seurat)
  library(SeuratObject)
  library(Matrix)
  library(Libra)
  library(data.table)
  library(jsonlite)
})

T0 <- Sys.time()

.resolve_paper_root <- function() {
  env_root <- Sys.getenv("PAPER_ROOT", "")
  if (nzchar(env_root)) return(normalizePath(env_root, winslash = "/", mustWork = FALSE))
  fa <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
  if (length(fa) > 0L) return(normalizePath(file.path(dirname(sub("^--file=", "", fa[1])), ".."), winslash = "/", mustWork = FALSE))
  normalizePath(".", winslash = "/", mustWork = FALSE)
}

PROJ <- .resolve_paper_root()
DSM  <- file.path(PROJ, "data_small")
FIG3 <- file.path(DSM, "fig03")
RUNS <- file.path(PROJ, "runs")
dir.create(FIG3, recursive = TRUE, showWarnings = FALSE)
dir.create(RUNS, recursive = TRUE, showWarnings = FALSE)

msg <- function(...) message(sprintf("[%s] %s", format(Sys.time(), "%H:%M:%S"), sprintf(...)))

mye <- readRDS(file.path(DSM, "step05_myeloid_annotated.rds"))
mye <- suppressWarnings(tryCatch(SeuratObject::JoinLayers(mye), error = function(e) mye))
tum_cells <- colnames(mye)[mye$tissue_group != "ANT"]
mye_tum <- subset(mye, cells = tum_cells)
mye_tum <- suppressWarnings(tryCatch(SeuratObject::JoinLayers(mye_tum), error = function(e) mye_tum))
rm(mye); gc(verbose = FALSE)

donors_ln_pos <- unique(as.character(mye_tum$patient_id[mye_tum$ln_status == "LN+"]))
donors_ln_neg <- unique(as.character(mye_tum$patient_id[mye_tum$ln_status == "LN-"]))
msg("Tumor myeloid cells: %d (LN+ = %d cells / %d donor [%s]; LN- = %d cells / %d donors [%s])",
    ncol(mye_tum),
    sum(mye_tum$ln_status == "LN+"), length(donors_ln_pos), paste(donors_ln_pos, collapse = ","),
    sum(mye_tum$ln_status == "LN-"), length(donors_ln_neg), paste(donors_ln_neg, collapse = ","))

cts  <- LayerData(mye_tum, assay = "RNA", layer = "counts")
dmat <- LayerData(mye_tum, assay = "RNA", layer = "data")

## Factor levels: reference = LN-, contrast = LN+ (checked explicitly below)
meta_df <- data.frame(
  replicate = as.character(mye_tum$patient_id),
  cell_type = rep("Myeloid_all_tumor", ncol(mye_tum)),
  label     = factor(as.character(mye_tum$ln_status), levels = c("LN-", "LN+")),
  row.names = colnames(mye_tum),
  stringsAsFactors = FALSE
)

## Native Libra singlecell Wilcoxon (min_reps = 1 required due to LN+ n=1 donor P02)
de_all <- as.data.frame(Libra::run_de(
  input = cts,
  meta = meta_df,
  replicate_col = "replicate",
  cell_type_col = "cell_type",
  label_col = "label",
  min_cells = 3,
  min_reps = 1,
  min_features = 1,
  de_family = "singlecell",
  de_method = "wilcox",
  de_type = "singlecell",
  n_threads = 1
))

## Compute exact expression percentages and mean log-expr in LN+ vs LN- to verify sign
pos_idx <- mye_tum$ln_status == "LN+"
neg_idx <- mye_tum$ln_status == "LN-"
pct_pos <- Matrix::rowMeans(dmat[, pos_idx, drop = FALSE] > 0)
pct_neg <- Matrix::rowMeans(dmat[, neg_idx, drop = FALSE] > 0)
mean_pos <- Matrix::rowMeans(dmat[, pos_idx, drop = FALSE])
mean_neg <- Matrix::rowMeans(dmat[, neg_idx, drop = FALSE])

de_all$pct_LN_pos <- unname(pct_pos[de_all$gene])
de_all$pct_LN_neg <- unname(pct_neg[de_all$gene])
de_all$delta_pct  <- de_all$pct_LN_pos - de_all$pct_LN_neg
de_all$mean_log_LN_pos <- unname(mean_pos[de_all$gene])
de_all$mean_log_LN_neg <- unname(mean_neg[de_all$gene])
de_all$empirical_diff_LNpos_minus_LNneg <- de_all$mean_log_LN_pos - de_all$mean_log_LN_neg

## Verify direction sign: Libra computes factor level 1 vs level 2 or 2 vs 1 depending on Seurat FindMarkers
cor_sign <- suppressWarnings(cor(de_all$avg_logFC, de_all$empirical_diff_LNpos_minus_LNneg, use = "complete.obs"))
msg("Raw Libra avg_logFC vs (LN+ - LN-) empirical diff Pearson r = %.4f", cor_sign)
sign_flipped <- FALSE
if (is.finite(cor_sign) && cor_sign < 0) {
  de_all$avg_logFC_raw_libra <- de_all$avg_logFC
  de_all$avg_logFC <- -de_all$avg_logFC
  sign_flipped <- TRUE
  msg("Aligned avg_logFC orientation so positive = upregulated in LN+ (vs LN-)")
} else {
  de_all$avg_logFC_raw_libra <- de_all$avg_logFC
}
de_all$contrast <- "Tumor(LN+)_vs_Tumor(LN-)"
de_all$p_val_adj_BH <- p.adjust(de_all$p_val, method = "BH")
de_all$significant <- abs(de_all$avg_logFC) > 0.5 & de_all$p_val_adj < 0.05
de_all$donor_design_note <- "descriptive single-cell Wilcoxon via Libra::run_de (min_reps=1); LN+ stratum has n=1 donor (P02), collinear with patient_id"

de_all <- de_all[order(de_all$p_val_adj, -abs(de_all$avg_logFC)), ]
out_tsv <- file.path(FIG3, "fig03_libra_ln_deg.tsv")
data.table::fwrite(de_all, out_tsv, sep = "\t", quote = FALSE)
msg("wrote %s (%d genes; %d significant at |avg_logFC|>0.5 & p_val_adj<0.05)",
    basename(out_tsv), nrow(de_all), sum(de_all$significant, na.rm = TRUE))

## Cross-check concordance against Step 05 presto::wilcoxauc volcano table
presto_path <- file.path(FIG3, "fig03_ln_deg_volcano.tsv")
conc_r <- NA_real_
if (file.exists(presto_path)) {
  pr <- as.data.frame(data.table::fread(presto_path))
  mm <- merge(de_all[, c("gene", "avg_logFC", "delta_pct")],
              pr[, c("feature", "logFC", "delta_pct")],
              by.x = "gene", by.y = "feature")
  conc_r <- suppressWarnings(cor(mm$avg_logFC, mm$logFC, method = "spearman", use = "complete.obs"))
  msg("Concordance vs Step 05 presto logFC (Spearman rho across %d shared genes) = %.4f", nrow(mm), conc_r)
}

receipt <- list(
  step = "05b_libra_native",
  generated_at = as.character(Sys.time()),
  runtime_minutes = as.numeric(difftime(Sys.time(), T0, units = "mins")),
  seed = 42L,
  engine = paste0("Libra ", as.character(packageVersion("Libra")), "::run_de(de_family='singlecell', de_method='wilcox', min_reps=1)"),
  n_cells_total = ncol(mye_tum),
  n_cells_ln_pos = sum(pos_idx),
  n_cells_ln_neg = sum(neg_idx),
  donors_ln_pos = donors_ln_pos,
  donors_ln_neg = donors_ln_neg,
  donor_collinearity_boundary = "LN+ has n=1 donor (P02); pseudobulk inference not identifiable (min_reps=1 singlecell Wilcoxon used per paper with explicit collinearity note)",
  n_genes_tested = nrow(de_all),
  n_sig_abs_logFC_gt_0.5_padj_lt_0.05 = sum(de_all$significant, na.rm = TRUE),
  n_up_in_ln_pos = sum(de_all$significant & de_all$avg_logFC > 0, na.rm = TRUE),
  n_down_in_ln_pos = sum(de_all$significant & de_all$avg_logFC < 0, na.rm = TRUE),
  sign_flipped_for_LNpos_minus_LNneg = sign_flipped,
  spearman_rho_vs_step05_presto = conc_r,
  outputs = c("data_small/fig03/fig03_libra_ln_deg.tsv")
)
jsonlite::write_json(receipt, file.path(RUNS, "step05b_libra_receipt.json"),
                     auto_unbox = TRUE, pretty = TRUE)
msg("done -> runs/step05b_libra_receipt.json")
