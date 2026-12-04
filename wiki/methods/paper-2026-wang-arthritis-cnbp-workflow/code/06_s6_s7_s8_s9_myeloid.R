#!/usr/bin/env Rscript
# Item #133 Stage 5 T2 Round 2/2 — B3 & B4 Complete Remediation:
# - S6: Real in-fold Seurat::FindMarkers + non-myeloid exclusion + AUCell LODO (0.1/0.2/0.3);
#       Hard stop() on ANY donor overlap across BOTH mye AND full training folds;
#       Tie-safe AUPRC via PRROC::pr.curve with built-in 2-row tied opposite-label unit test;
#       Strictly donor-paired DESeq2 (~ donor + group) for BOTH Synovium & PB with rank/donor audit.
# - S7: Fixed GSEA gene-name binding BEFORE sorting + machine assertion on top-5 genes;
#       Official versioned MSigDB (msigdbr) gene sets with version receipt; full detected universe GO-BP.
# - S8: AUCell (aucMaxRank=10%) + donor-level aggregated Wilcoxon & BH-FDR + overlap-gene removal sensitivity.
# - S9: Full-cell DoRothEA + VIPER (no 6,000-cell downsampling!) scale & SFig 8C MYC method="none";
#       Full double-precision MYC metabolic DEG hypergeometric phyper receipt (digits=NA).
# Zero hardcoded paths: uses WORK_ROOT env var or current working directory.

suppressPackageStartupMessages({
  library(Seurat)
  library(Matrix)
  library(data.table)
  library(jsonlite)
  library(pROC)
  library(PRROC)
  library(DESeq2)
  library(clusterProfiler)
  library(org.Hs.eg.db)
  library(msigdbr)
  library(AUCell)
  library(dorothea)
  library(viper)
})

options(future.globals.maxSize = 32 * 1024^3)
set.seed(42)

WORK_ROOT <- Sys.getenv("WORK_ROOT", unset = getwd())
FULL_DIR  <- file.path(WORK_ROOT, "atlas_full")
OUT_DIR   <- file.path(WORK_ROOT, "transfer_wave2")
dir.create(OUT_DIR, recursive = TRUE, showWarnings = FALSE)

get_layer <- function(seu, layer = "data") {
  if (inherits(seu[["RNA"]], "Assay5")) LayerData(seu, assay = "RNA", layer = layer)
  else GetAssayData(seu, assay = "RNA", slot = layer)
}

# ---- B3: Tie-safe AUPRC via PRROC::pr.curve + built-in unit test ----
compute_auprc_tiesafe <- function(scores, labels01) {
  y <- as.integer(labels01)
  n_pos <- sum(y == 1L)
  if (n_pos == 0L || n_pos == length(y)) return(list(auprc = NA_real_, pr_df = data.frame()))
  pr <- PRROC::pr.curve(
    scores.class0 = as.numeric(scores[y == 1L]),
    scores.class1 = as.numeric(scores[y == 0L]),
    curve = TRUE
  )
  curve_m <- pr$curve
  idx <- unique(round(seq(1, nrow(curve_m), length.out = min(200L, nrow(curve_m)))))
  list(
    auprc = as.numeric(pr$auc.integral),
    pr_df = data.frame(recall = curve_m[idx, 1], precision = curve_m[idx, 2])
  )
}

# Mandatory Reviewer-QA unit test: tied scores with opposite labels MUST be order-invariant!
test_a <- compute_auprc_tiesafe(c(0.5, 0.5), c(1L, 0L))$auprc
test_b <- compute_auprc_tiesafe(c(0.5, 0.5), c(0L, 1L))$auprc
stopifnot(is.finite(test_a), is.finite(test_b), abs(test_a - test_b) < 1e-12)
message(sprintf("[B3 AUPRC UNIT TEST PASSED] tied opposite-label order-invariant AUPRC = %.6f == %.6f", test_a, test_b))

# ==============================================================================
# S6: CNBP+ Identification, Real In-Fold FindMarkers+AUCell LODO, Donor-Paired DESeq2
# ==============================================================================
run_s6_compartment <- function(tissue_tag, mye_rds, full_rds) {
  message(sprintf("\n================ S6 %s ================", tissue_tag))
  mye <- readRDS(mye_rds)
  full <- readRDS(full_rds)
  mat_mye <- get_layer(mye, "data")

  cl <- as.character(mye$subcluster)
  cnbp_means <- tapply(as.numeric(mat_mye["CNBP", ]), cl, mean, na.rm = TRUE)
  cnbp_cl <- names(which.max(cnbp_means))
  message(sprintf("  [%s] CNBP+ cluster = %s (mean CNBP=%.3f, n=%d/%d)",
                  tissue_tag, cnbp_cl, max(cnbp_means), sum(cl == cnbp_cl), length(cl)))

  # Full-atlas FindMarkers for S7/S8/S9 downstream signatures
  Idents(mye) <- factor(cl)
  full_fm <- FindMarkers(mye, ident.1 = cnbp_cl, only.pos = TRUE, min.pct = 0.1, logfc.threshold = 0.1, verbose = FALSE)
  full_fm$gene <- rownames(full_fm)
  full_fm <- full_fm[full_fm$p_val_adj < 0.05, , drop = FALSE]
  full_fm <- full_fm[order(full_fm$avg_log2FC, decreasing = TRUE), , drop = FALSE]
  cnbp_sig_top50 <- head(full_fm$gene, 50)

  # In-fold leak-free LODO across datasets using REAL Seurat::FindMarkers + AUCell
  datasets <- sort(unique(as.character(mye$dataset)))
  thrs <- c(0.1, 0.2, 0.3)
  metrics_rows <- list()
  roc_pr_store <- list()
  fold_audits <- list()

  for (d_test in datasets) {
    tr_mye_idx  <- which(as.character(mye$dataset) != d_test)
    te_mye_idx  <- which(as.character(mye$dataset) == d_test)
    tr_full_idx <- which(as.character(full$dataset) != d_test)

    # Hard donor-disjointness audit across BOTH mye AND full training sources!
    tr_donors_mye  <- unique(as.character(mye$donor_id[tr_mye_idx]))
    tr_donors_full <- unique(as.character(full$donor_id[tr_full_idx]))
    te_donors      <- unique(as.character(mye$donor_id[te_mye_idx]))
    ov_mye  <- intersect(tr_donors_mye, te_donors)
    ov_full <- intersect(tr_donors_full, te_donors)
    if (length(ov_mye) > 0L || length(ov_full) > 0L) {
      stop(sprintf("B3 DONOR LEAKAGE HARD BLOCK [%s/%s]: ov_mye=%d, ov_full=%d",
                   tissue_tag, d_test, length(ov_mye), length(ov_full)))
    }

    # 1) Real in-fold non-myeloid exclusion DEGs via Seurat::FindMarkers on full training fold
    tr_full_obj <- full[, tr_full_idx]
    Idents(tr_full_obj) <- factor(as.character(tr_full_obj$cluster))
    excl_genes <- character(0)
    non_mye_cls <- setdiff(levels(Idents(tr_full_obj)), "Myeloid")
    for (nm in non_mye_cls) {
      if (sum(Idents(tr_full_obj) == nm) >= 30L && sum(Idents(tr_full_obj) == "Myeloid") >= 30L) {
        fm_nm <- FindMarkers(tr_full_obj, ident.1 = nm, ident.2 = "Myeloid",
                             only.pos = TRUE, min.pct = 0.1, logfc.threshold = 0.25,
                             max.cells.per.ident = 2000L, random.seed = 42, verbose = FALSE)
        fm_nm <- fm_nm[fm_nm$p_val_adj < 0.05, , drop = FALSE]
        excl_genes <- union(excl_genes, rownames(fm_nm))
      }
    }
    rm(tr_full_obj); gc(FALSE)

    # 2) Real in-fold CNBP+ positive DEGs via Seurat::FindMarkers on myeloid training fold
    tr_mye_obj <- mye[, tr_mye_idx]
    Idents(tr_mye_obj) <- factor(as.character(tr_mye_obj$subcluster))
    if (sum(Idents(tr_mye_obj) == cnbp_cl) < 10L) next
    fm_tr <- FindMarkers(tr_mye_obj, ident.1 = cnbp_cl, only.pos = TRUE,
                         min.pct = 0.1, logfc.threshold = 0.1,
                         max.cells.per.ident = 3000L, random.seed = 42, verbose = FALSE)
    fm_tr$gene <- rownames(fm_tr)
    fm_tr <- fm_tr[fm_tr$p_val_adj < 0.05, , drop = FALSE]
    rm(tr_mye_obj); gc(FALSE)

    # 3) Held-out test fold AUCell rankings (strictly inside test fold)
    te_y <- as.integer(cl[te_mye_idx] == cnbp_cl)
    prev <- mean(te_y)
    te_mat <- mat_mye[, te_mye_idx, drop = FALSE]
    set.seed(42)
    te_rankings <- AUCell::AUCell_buildRankings(te_mat, plotStats = FALSE, verbose = FALSE)
    te_max_rank <- ceiling(0.10 * nrow(te_rankings))

    thr_sigs <- list()
    for (thr in thrs) {
      raw_sig <- fm_tr$gene[fm_tr$avg_log2FC >= thr]
      clean_sig <- setdiff(raw_sig, excl_genes)
      sig_use <- intersect(clean_sig, rownames(te_mat))
      # NO silent fallback to unfiltered signature!
      thr_sigs[[sprintf("lfc%.1f", thr)]] <- list(
        n_raw = length(raw_sig), n_clean = length(clean_sig),
        n_used = length(sig_use), genes_used_head20 = head(sig_use, 20)
      )

      auroc_val <- NA_real_
      auprc_val <- NA_real_
      roc_obj <- NULL
      pr_obj <- NULL
      eval_note <- "ok"
      if (length(sig_use) < 2L) {
        eval_note <- "insufficient_clean_signature_genes_no_fallback"
      } else if (length(unique(te_y)) == 2L) {
        auc_te <- AUCell::AUCell_calcAUC(list(SIG = sig_use), te_rankings, aucMaxRank = te_max_rank, verbose = FALSE)
        scores <- as.numeric(AUCell::getAUC(auc_te)[1, ])
        roc_obj <- pROC::roc(te_y, scores, quiet = TRUE, direction = "<")
        auroc_val <- as.numeric(pROC::auc(roc_obj))
        pr_res <- compute_auprc_tiesafe(scores, te_y)
        auprc_val <- pr_res$auprc
        pr_obj <- pr_res$pr_df
      } else {
        eval_note <- "single_class_in_test_fold"
      }

      key <- sprintf("%s_%s_lfc%.1f", tissue_tag, d_test, thr)
      metrics_rows[[key]] <- data.frame(
        compartment = tissue_tag,
        heldout_dataset = d_test,
        log2fc_thr = thr,
        evaluation_mode = "in_atlas_signature_replay_infold_FindMarkers_AUCell",
        n_train_cells = length(tr_mye_idx),
        n_test_cells = length(te_mye_idx),
        n_test_pos = sum(te_y == 1L),
        pos_prevalence_baseline = round(prev, 4),
        n_sig_raw_infold = length(raw_sig),
        n_excl_nonmye_infold = length(excl_genes),
        n_sig_clean_used = length(sig_use),
        auroc = auroc_val,
        auprc_tiesafe = auprc_val,
        donor_overlap_mye = length(ov_mye),
        donor_overlap_full = length(ov_full),
        eval_note = eval_note,
        stringsAsFactors = FALSE
      )
      roc_pr_store[[key]] <- list(
        compartment = tissue_tag, heldout_dataset = d_test, thr = thr,
        auroc = auroc_val, auprc = auprc_val, prevalence = prev,
        roc_df = if (!is.null(roc_obj)) data.frame(fpr = 1 - roc_obj$specificities, tpr = roc_obj$sensitivities) else NULL,
        pr_df = pr_obj
      )
    }
    fold_audits[[paste0(tissue_tag, "_", d_test)]] <- list(
      compartment = tissue_tag, heldout_dataset = d_test,
      n_train_donors_mye = length(tr_donors_mye),
      n_train_donors_full = length(tr_donors_full),
      n_test_donors = length(te_donors),
      donor_overlap_mye = length(ov_mye),
      donor_overlap_full = length(ov_full),
      n_excl_nonmye_genes = length(excl_genes),
      signatures_by_thr = thr_sigs
    )
    message(sprintf("  [LODO %s/%s] ov_mye=0, ov_full=0, excl=%d, clean_0.2=%d, AUROC_0.2=%.3f, AUPRC_0.2=%.3f",
                    tissue_tag, d_test, length(excl_genes),
                    metrics_rows[[sprintf("%s_%s_lfc0.2", tissue_tag, d_test)]]$n_sig_clean_used,
                    metrics_rows[[sprintf("%s_%s_lfc0.2", tissue_tag, d_test)]]$auroc,
                    metrics_rows[[sprintf("%s_%s_lfc0.2", tissue_tag, d_test)]]$auprc_tiesafe))
  }

  # ---- Strictly Donor-Paired DESeq2 (~ donor + group) for BOTH Synovium & PB ----
  cnt <- get_layer(mye, "counts")
  cnt <- round(cnt)
  meta_pb <- data.frame(
    donor = as.character(mye$donor_id),
    group = ifelse(cl == cnbp_cl, "CNBP_pos", "Other_Mye"),
    stringsAsFactors = FALSE
  )
  meta_pb$sample_key <- paste(meta_pb$donor, meta_pb$group, sep = "__")
  tab_sk <- table(meta_pb$sample_key)
  valid_sk <- names(tab_sk)[tab_sk >= 10L]
  # Keep ONLY strictly paired donors having BOTH CNBP_pos (>=10 cells) AND Other_Mye (>=10 cells)!
  sk_df <- data.frame(
    sample_key = valid_sk,
    donor = sub("__.*$", "", valid_sk),
    group = sub("^.*__", "", valid_sk),
    stringsAsFactors = FALSE
  )
  donor_counts <- table(sk_df$donor)
  paired_donors <- names(donor_counts)[donor_counts == 2L]
  sk_paired <- sk_df[sk_df$donor %in% paired_donors, , drop = FALSE]
  deseq_df <- data.frame()
  deseq_audit <- list(
    compartment = tissue_tag,
    design = "~ donor + group",
    n_paired_donors = length(paired_donors),
    n_pseudobulk_samples = nrow(sk_paired),
    design_rank = NA_integer_,
    status = "insufficient_paired_donors"
  )

  if (length(paired_donors) >= 3L) {
    pb_cols <- list()
    for (sk in sk_paired$sample_key) {
      idx_c <- which(meta_pb$sample_key == sk)
      pb_cols[[sk]] <- Matrix::rowSums(cnt[, idx_c, drop = FALSE])
    }
    pb_mat <- do.call(cbind, pb_cols)
    pb_mat <- pb_mat[rowSums(pb_mat >= 10) >= 3, , drop = FALSE]
    col_d <- data.frame(
      row.names = sk_paired$sample_key,
      donor = factor(sk_paired$donor),
      group = factor(sk_paired$group, levels = c("Other_Mye", "CNBP_pos"))
    )
    mm <- model.matrix(~ donor + group, data = col_d)
    deseq_audit$design_rank <- qr(mm)$rank
    deseq_audit$n_coef <- ncol(mm)
    deseq_audit$full_rank <- (qr(mm)$rank == ncol(mm))
    dds <- tryCatch({
      d <- DESeq2::DESeqDataSetFromMatrix(countData = round(pb_mat), colData = col_d, design = ~ donor + group)
      DESeq2::DESeq(d, quiet = TRUE)
    }, error = function(e) {
      deseq_audit$error <<- conditionMessage(e)
      NULL
    })
    if (!is.null(dds)) {
      res <- as.data.frame(DESeq2::results(dds, contrast = c("group", "CNBP_pos", "Other_Mye")))
      res$gene <- rownames(res)
      res$compartment <- tissue_tag
      res$design <- "~ donor + group"
      res$n_paired_donors <- length(paired_donors)
      res <- res[!is.na(res$padj), ]
      res <- res[order(res$padj, -abs(res$log2FoldChange)), ]
      deseq_df <- res
      deseq_audit$status <- "ok"
      deseq_audit$n_genes_tested <- nrow(res)
      deseq_audit$n_padj_005 <- sum(res$padj < 0.05)
    }
  }
  message(sprintf("  [DESeq2 %s] paired_donors=%d, status=%s, tested=%d, padj<0.05=%d",
                  tissue_tag, length(paired_donors), deseq_audit$status,
                  nrow(deseq_df), if (nrow(deseq_df) > 0) sum(deseq_df$padj < 0.05) else 0L))

  list(
    mye = mye, cnbp_cl = cnbp_cl, cnbp_sig = cnbp_sig_top50, full_fm = full_fm,
    metrics = rbindlist(metrics_rows, fill = TRUE),
    roc_pr = roc_pr_store,
    fold_audits = fold_audits,
    deseq = deseq_df,
    deseq_audit = deseq_audit
  )
}

s6_pb  <- run_s6_compartment("PB_Myeloid", file.path(FULL_DIR, "pb_mye_full.rds"), file.path(FULL_DIR, "pb_harmony_full.rds"))
s6_syn <- run_s6_compartment("Synovium_Myeloid", file.path(FULL_DIR, "syn_mye_full.rds"), file.path(FULL_DIR, "synovium_harmony_full.rds"))

s6_metrics <- rbindlist(list(s6_pb$metrics, s6_syn$metrics), fill = TRUE)
fwrite(s6_metrics, file.path(OUT_DIR, "s6_lodo_metrics.tsv"), sep = "\t")
saveRDS(c(s6_pb$roc_pr, s6_syn$roc_pr), file.path(OUT_DIR, "lodo_roc_pr.rds"))
writeLines(jsonlite::toJSON(list(
  auprc_unit_test = list(tied_opposite_a = test_a, tied_opposite_b = test_b, order_invariant = TRUE),
  deseq_paired_audit = list(PB_Myeloid = s6_pb$deseq_audit, Synovium_Myeloid = s6_syn$deseq_audit),
  folds = c(s6_pb$fold_audits, s6_syn$fold_audits)
), auto_unbox = TRUE, pretty = TRUE, digits = NA), file.path(OUT_DIR, "s6_lodo_fold_audit.json"))

s6_deseq <- rbindlist(list(s6_pb$deseq, s6_syn$deseq), fill = TRUE)
if (nrow(s6_deseq) > 0) fwrite(s6_deseq, file.path(OUT_DIR, "s6_pseudobulk_deseq2.tsv"), sep = "\t")
message(sprintf("[S6 DONE] LODO rows=%d, DESeq2 rows=%d", nrow(s6_metrics), nrow(s6_deseq)))

# ==============================================================================
# S7: GO-BP unique Top 5 (full detected universe) + GSEA (FIXED gene-name binding + MSigDB official sets!)
# ==============================================================================
message("\n================ S7 GO-BP & GSEA (B4 FIXED) ================")
pb_mye <- s6_pb$mye
pb_mat <- get_layer(pb_mye, "data")
pb_universe <- rownames(pb_mat)

# Per-cluster GO-BP for PB Myeloid using Seurat::FindMarkers & full detected gene universe
Idents(pb_mye) <- factor(as.character(pb_mye$subcluster))
gobp_rows <- list()
for (cl_i in sort(unique(as.character(pb_mye$subcluster)))) {
  fm_i <- FindMarkers(pb_mye, ident.1 = cl_i, only.pos = TRUE, min.pct = 0.1, logfc.threshold = 0.25,
                      max.cells.per.ident = 2500L, random.seed = 42, verbose = FALSE)
  fm_i <- fm_i[fm_i$p_val_adj < 0.05, , drop = FALSE]
  genes_i <- head(rownames(fm_i[order(fm_i$avg_log2FC, decreasing = TRUE), , drop = FALSE]), 150)
  if (length(genes_i) >= 5L) {
    ego <- tryCatch(
      clusterProfiler::enrichGO(
        gene = genes_i, universe = pb_universe, OrgDb = org.Hs.eg.db,
        keyType = "SYMBOL", ont = "BP", pAdjustMethod = "BH",
        pvalueCutoff = 0.05, qvalueCutoff = 0.2
      ),
      error = function(e) NULL
    )
    if (!is.null(ego) && nrow(as.data.frame(ego)) > 0) {
      df_e <- as.data.frame(ego)
      df_e$cluster <- cl_i
      gobp_rows[[cl_i]] <- head(df_e, 15)
    }
  }
}
if (length(gobp_rows) > 0) {
  gobp_all <- rbindlist(gobp_rows, fill = TRUE)
  desc_cnt <- gobp_all[, .N, by = Description]
  gobp_uniq <- gobp_all[Description %in% desc_cnt[N == 1L]$Description][order(p.adjust)][, head(.SD, 5), by = cluster]
  fwrite(gobp_uniq, file.path(OUT_DIR, "s7_gobp_unique_top5.tsv"), sep = "\t")
}

# B4 CRITICAL FIX: bind gene names BEFORE sorting + machine assert top-5 genes match raw max positive log2FC!
pb_cl <- as.character(pb_mye$subcluster)
mu1 <- Matrix::rowMeans(expm1(pb_mat[, pb_cl == s6_pb$cnbp_cl, drop = FALSE]))
mu2 <- Matrix::rowMeans(expm1(pb_mat[, pb_cl != s6_pb$cnbp_cl, drop = FALSE]))
fc_raw <- log2((mu1 + 1e-4) / (mu2 + 1e-4))
names(fc_raw) <- rownames(pb_mat)
gene_list <- sort(fc_raw, decreasing = TRUE)

# Hard B4 assertion: top 5 gene names MUST match raw max positive log2FC 100%!
expected_top5 <- rownames(pb_mat)[order(fc_raw, decreasing = TRUE)[1:5]]
observed_top5 <- names(head(gene_list, 5))
stopifnot(identical(observed_top5, expected_top5))
message(sprintf("[B4 GSEA ASSERTION PASSED] top5 genes = %s (log2FC=%.3f..%.3f)",
                paste(observed_top5, collapse = ", "), gene_list[1], gene_list[5]))

# Official versioned MSigDB gene sets via msigdbr (NO hand-typed unversioned pathways!)
msig_h   <- msigdbr::msigdbr(species = "Homo sapiens", category = "H")
msig_c2r <- msigdbr::msigdbr(species = "Homo sapiens", category = "C2", subcategory = "CP:REACTOME")
msig_bp  <- msigdbr::msigdbr(species = "Homo sapiens", category = "C5", subcategory = "GO:BP")

target_h   <- c("HALLMARK_INFLAMMATORY_RESPONSE", "HALLMARK_GLYCOLYSIS", "HALLMARK_TNFA_SIGNALING_VIA_NFKB", "HALLMARK_MYC_TARGETS_V1", "HALLMARK_MYC_TARGETS_V2")
target_c2r <- c("REACTOME_PYRUVATE_METABOLISM", "REACTOME_SPHINGOLIPID_METABOLISM", "REACTOME_CELLULAR_SENESCENCE", "REACTOME_MHC_CLASS_II_ANTIGEN_PRESENTATION", "REACTOME_GLYCOLYSIS")
target_bp  <- c("GOBP_REGULATION_OF_T_CELL_DIFFERENTIATION", "GOBP_LACTATE_METABOLIC_PROCESS", "GOBP_ANTIGEN_PROCESSING_AND_PRESENTATION_OF_PEPTIDE_OR_POLYSACCHARIDE_ANTIGEN_VIA_MHC_CLASS_II", "GOBP_SPHINGOLIPID_METABOLIC_PROCESS", "GOBP_CELLULAR_SENESCENCE", "GOBP_INFLAMMATORY_RESPONSE")

t2g <- rbindlist(list(
  as.data.table(msig_h)[gs_name %in% target_h, .(term = gs_name, gene = gene_symbol)],
  as.data.table(msig_c2r)[gs_name %in% target_c2r, .(term = gs_name, gene = gene_symbol)],
  as.data.table(msig_bp)[gs_name %in% target_bp, .(term = gs_name, gene = gene_symbol)]
))
t2g <- unique(t2g)

set.seed(456)
gsea_res <- clusterProfiler::GSEA(
  geneList = gene_list,
  TERM2GENE = as.data.frame(t2g),
  minGSSize = 3,
  maxGSSize = 500,
  pvalueCutoff = 1,
  pAdjustMethod = "BH",
  seed = TRUE,
  verbose = FALSE
)
saveRDS(gsea_res, file.path(OUT_DIR, "pb_cnbp_gseaResult.rds"))
fwrite(as.data.frame(gsea_res), file.path(OUT_DIR, "s7_gsea_summary.tsv"), sep = "\t")
writeLines(jsonlite::toJSON(list(
  msigdbr_version = as.character(packageVersion("msigdbr")),
  org_hs_eg_db_version = as.character(packageVersion("org.Hs.eg.db")),
  gobp_universe_size = length(pb_universe),
  gsea_top5_genes_verified = observed_top5,
  gsea_top5_log2fc = as.numeric(head(gene_list, 5)),
  n_gene_sets = length(unique(t2g$term)),
  gene_sets = sort(unique(t2g$term))
), auto_unbox = TRUE, pretty = TRUE, digits = NA), file.path(OUT_DIR, "s7_gsea_geneset_receipt.json"))
message(sprintf("[S7 DONE] Official MSigDB GSEA terms=%d", nrow(as.data.frame(gsea_res))))

# ==============================================================================
# S8: AUCell (aucMaxRank=10%) + Donor-Level Aggregated Wilcoxon & BH-FDR + Overlap Sensitivity
# ==============================================================================
message("\n================ S8 AUCell (Cell + Donor Level) & Overlap Sensitivity ================")
pathways_official <- split(t2g$gene, t2g$term)

run_s8_aucell <- function(seu, comp_name, cnbp_cl, cnbp_sig) {
  mat <- get_layer(seu, "data")
  set.seed(42)
  rankings <- AUCell::AUCell_buildRankings(mat, plotStats = FALSE, verbose = FALSE)
  max_rank <- ceiling(0.10 * nrow(rankings))
  sets <- c(pathways_official, list(CNBP_SIGNATURE = cnbp_sig))
  auc_obj <- AUCell::AUCell_calcAUC(sets, rankings, aucMaxRank = max_rank, verbose = FALSE)
  auc_mat <- t(AUCell::getAUC(auc_obj))

  target_pws <- intersect(
    c("GOBP_REGULATION_OF_T_CELL_DIFFERENTIATION",
      "REACTOME_MHC_CLASS_II_ANTIGEN_PRESENTATION",
      "HALLMARK_INFLAMMATORY_RESPONSE",
      "HALLMARK_GLYCOLYSIS"),
    names(pathways_official)
  )
  sens_rows <- list()
  is_cnbp <- (as.character(seu$subcluster) == cnbp_cl)
  donors <- as.character(seu$donor_id)
  for (pw in target_pws) {
    orig_g <- intersect(pathways_official[[pw]], rownames(mat))
    ov_g <- intersect(orig_g, cnbp_sig)
    rem_g <- setdiff(orig_g, cnbp_sig)
    cov_pct <- round(100 * length(rem_g) / max(1, length(orig_g)), 2)
    orig_diff <- mean(auc_mat[is_cnbp, pw]) - mean(auc_mat[!is_cnbp, pw])

    # Donor-level aggregated test on original pathway (CNBP+ vs Other within each donor)
    dt_o <- data.table(donor = donors, grp = ifelse(is_cnbp, "CNBP", "Other"), val = as.numeric(auc_mat[, pw]))
    agg_o <- dcast(dt_o[, .(m = mean(val)), by = .(donor, grp)], donor ~ grp, value.var = "m")
    agg_o <- agg_o[!is.na(CNBP) & !is.na(Other)]
    donor_p_orig <- if (nrow(agg_o) >= 3) suppressWarnings(wilcox.test(agg_o$CNBP, agg_o$Other, paired = TRUE)$p.value) else NA_real_

    if (length(rem_g) >= 2L) {
      auc_rem <- AUCell::AUCell_calcAUC(setNames(list(rem_g), paste0(pw, "_no_ov")), rankings, aucMaxRank = max_rank, verbose = FALSE)
      v_rem <- as.numeric(AUCell::getAUC(auc_rem)[1, ])
      rem_diff <- mean(v_rem[is_cnbp]) - mean(v_rem[!is_cnbp])
      w_p_cell <- suppressWarnings(wilcox.test(v_rem[is_cnbp], v_rem[!is_cnbp])$p.value)
      dt_r <- data.table(donor = donors, grp = ifelse(is_cnbp, "CNBP", "Other"), val = v_rem)
      agg_r <- dcast(dt_r[, .(m = mean(val)), by = .(donor, grp)], donor ~ grp, value.var = "m")
      agg_r <- agg_r[!is.na(CNBP) & !is.na(Other)]
      donor_p_rem <- if (nrow(agg_r) >= 3) suppressWarnings(wilcox.test(agg_r$CNBP, agg_r$Other, paired = TRUE)$p.value) else NA_real_
      n_d_paired <- nrow(agg_r)
      empty_flag <- FALSE
    } else {
      rem_diff <- NA_real_; w_p_cell <- NA_real_; donor_p_rem <- NA_real_; n_d_paired <- 0L; empty_flag <- TRUE
    }
    sens_rows[[pw]] <- data.frame(
      compartment = comp_name, pathway = pw,
      n_orig_detected = length(orig_g), n_overlap_cnbp_sig = length(ov_g),
      n_remaining = length(rem_g), remaining_coverage_pct = cov_pct,
      empty_set_warning = empty_flag,
      orig_mean_diff_cnbp_vs_other = orig_diff,
      orig_donor_paired_wilcox_p = donor_p_orig,
      no_overlap_mean_diff = rem_diff,
      no_overlap_cell_wilcox_p = w_p_cell,
      no_overlap_donor_paired_wilcox_p = donor_p_rem,
      n_paired_donors = n_d_paired,
      stringsAsFactors = FALSE
    )
  }
  sens_dt <- rbindlist(sens_rows, fill = TRUE)
  if (nrow(sens_dt) > 0) {
    sens_dt[, orig_donor_fdr_bh := p.adjust(orig_donor_paired_wilcox_p, method = "BH")]
    sens_dt[, no_overlap_donor_fdr_bh := p.adjust(no_overlap_donor_paired_wilcox_p, method = "BH")]
  }
  list(auc_df = data.frame(cell = rownames(auc_mat), donor_id = donors, subcluster = as.character(seu$subcluster),
                           disease = as.character(seu$disease), dataset = as.character(seu$dataset),
                           auc_mat, check.names = FALSE),
       sens = sens_dt)
}

s8_pb  <- run_s8_aucell(s6_pb$mye, "PB_Myeloid", s6_pb$cnbp_cl, s6_pb$cnbp_sig)
s8_syn <- run_s8_aucell(s6_syn$mye, "Synovium_Myeloid", s6_syn$cnbp_cl, s6_syn$cnbp_sig)
saveRDS(list(PB_Myeloid = s8_pb$auc_df, Synovium_Myeloid = s8_syn$auc_df, aucMaxRank_pct = 0.10),
        file.path(OUT_DIR, "aucell_scores_thin.rds"))
s8_sens <- rbindlist(list(s8_pb$sens, s8_syn$sens), fill = TRUE)
fwrite(s8_sens, file.path(OUT_DIR, "s8_overlap_sensitivity.tsv"), sep = "\t")
message(sprintf("[S8 DONE] AUCell + donor-level & overlap sensitivity rows=%d", nrow(s8_sens)))

# ==============================================================================
# S9: FULL-CELL DoRothEA + VIPER (NO downsampling!) + Full-Precision MYC phyper
# ==============================================================================
message("\n================ S9 Full-Cell DoRothEA/VIPER & MYC Hypergeometric ================")
data("dorothea_hs", package = "dorothea")
regulon_df <- dorothea_hs[dorothea_hs$confidence %in% c("A", "B", "C"), ]
regulon_viper <- dorothea::df2regulon(regulon_df)

run_viper_full <- function(seu, comp_name) {
  # B4: Run on 100% of cells on big-ram (zero downsampling!)
  expr <- as.matrix(get_layer(seu, "data"))
  cl <- as.character(seu$subcluster)
  tf_scale <- viper::viper(expr, regulon_viper, minsize = 4, method = "scale", eset.filter = FALSE, cores = 1, verbose = FALSE)
  tf_means <- sapply(sort(unique(cl)), function(k) rowMeans(tf_scale[, cl == k, drop = FALSE]))
  res <- list(tf_cluster_means = tf_means, n_cells_used = ncol(seu), full_cell_run = TRUE)
  if (comp_name == "Synovium_Myeloid") {
    myc_reg <- regulon_viper[intersect(c("MYC", "KLF16", "ZNF513", "NFKB1", "RELA", "HIF1A"), names(regulon_viper))]
    tf_none <- viper::viper(expr, myc_reg, minsize = 4, method = "none", eset.filter = FALSE, cores = 1, verbose = FALSE)
    res$sfig8c_nes_none <- data.frame(
      cell = colnames(tf_none),
      donor_id = as.character(seu$donor_id),
      subcluster = cl,
      disease = as.character(seu$disease),
      t(tf_none),
      check.names = FALSE
    )
  }
  message(sprintf("  [VIPER %s] full-cell n=%d/%d done", comp_name, ncol(seu), ncol(seu)))
  res
}

s9_pb  <- run_viper_full(s6_pb$mye, "PB_Myeloid")
s9_syn <- run_viper_full(s6_syn$mye, "Synovium_Myeloid")
saveRDS(list(PB_Myeloid = s9_pb, Synovium_Myeloid = s9_syn), file.path(OUT_DIR, "dorothea_viper_nes.rds"))

tf_key <- intersect(c("MYC", "KLF16", "ZNF513", "NFKB1", "RELA", "HIF1A", "STAT1", "IRF1"), rownames(s9_syn$tf_cluster_means))
tf_sum <- data.frame(TF = tf_key, s9_syn$tf_cluster_means[tf_key, , drop = FALSE], check.names = FALSE)
fwrite(tf_sum, file.path(OUT_DIR, "s9_tf_activity_summary.tsv"), sep = "\t")

# MYC target enrichment in metabolic CNBP+ DEGs (exact full-precision phyper, digits=NA!)
syn_universe <- rownames(get_layer(s6_syn$mye, "data"))
myc_targets <- intersect(unique(regulon_df$target[regulon_df$tf == "MYC"]), syn_universe)
metab_genes <- unique(c(pathways_official[["HALLMARK_GLYCOLYSIS"]], pathways_official[["REACTOME_PYRUVATE_METABOLISM"]], pathways_official[["GOBP_LACTATE_METABOLIC_PROCESS"]]))
syn_deg_metab <- intersect(s6_syn$full_fm$gene[s6_syn$full_fm$avg_log2FC >= 0.25], metab_genes)
ov_myc <- intersect(syn_deg_metab, myc_targets)
p_hyp <- phyper(length(ov_myc) - 1, length(myc_targets), length(syn_universe) - length(myc_targets), length(syn_deg_metab), lower.tail = FALSE)
hyp_res <- list(
  universe_n = length(syn_universe),
  myc_targets_n = length(myc_targets),
  metabolic_cnbp_degs_n = length(syn_deg_metab),
  overlap_n = length(ov_myc),
  overlap_genes = sort(ov_myc),
  phyper_p = p_hyp
)
writeLines(jsonlite::toJSON(hyp_res, auto_unbox = TRUE, pretty = TRUE, digits = NA), file.path(OUT_DIR, "s9_myc_hypergeom.json"))
message(sprintf("[S9 DONE] MYC hypergeom: overlap=%d/%d, phyper_p=%.12g", length(ov_myc), length(syn_deg_metab), p_hyp))
message("[ALL S6-S9 B3-B4 DONE]")
