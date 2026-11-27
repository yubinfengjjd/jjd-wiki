## Native Libra single-cell DE with donor-collinearity boundary enforcement & sign self-check
## Source provenance: pmc13788201 (npj Precision Oncology 2026;10:452, Step 05b)
## Enforces explicit donor count audit per contrast arm: when any arm has <2 biological
## donors (or donor is collinear with condition), forces descriptive single-cell scope
## and prohibits treating nominal P/FDR as generalizable donor-level inference.

run_libra_singlecell_donor_boundary <- function(
    counts_mat,
    meta_df,
    replicate_col = "replicate",
    cell_type_col = "cell_type",
    label_col = "label",
    case_label = "LN+",
    ref_label = "LN-",
    min_cells = 3L,
    min_reps = 1L,
    logfc_threshold = 0.5,
    padj_threshold = 0.05) {
  suppressPackageStartupMessages({
    library(Matrix)
    library(Seurat)
    library(SeuratObject)
    library(Libra)
  })

  cts <- methods::as(as.matrix(counts_mat), "dgCMatrix")
  md <- as.data.frame(meta_df, stringsAsFactors = FALSE)
  if ("cell_id" %in% colnames(md)) rownames(md) <- as.character(md$cell_id)
  shared <- intersect(colnames(cts), rownames(md))
  stopifnot(length(shared) >= 6L)
  cts <- cts[, shared, drop = FALSE]
  md <- md[shared, , drop = FALSE]
  stopifnot(all(c(replicate_col, cell_type_col, label_col) %in% colnames(md)))

  keep_lbl <- as.character(md[[label_col]]) %in% c(ref_label, case_label)
  cts <- cts[, keep_lbl, drop = FALSE]
  md <- md[keep_lbl, , drop = FALSE]

  donors_case <- sort(unique(as.character(md[[replicate_col]][as.character(md[[label_col]]) == case_label])))
  donors_ref  <- sort(unique(as.character(md[[replicate_col]][as.character(md[[label_col]]) == ref_label])))
  donor_collinear <- (length(donors_case) < 2L) || (length(donors_ref) < 2L)
  inference_scope <- if (donor_collinear) "descriptive_singlecell_only" else "multi_donor_singlecell_check_pseudobulk"

  libra_meta <- data.frame(
    replicate = as.character(md[[replicate_col]]),
    cell_type = as.character(md[[cell_type_col]]),
    label = factor(as.character(md[[label_col]]), levels = c(ref_label, case_label)),
    row.names = rownames(md),
    stringsAsFactors = FALSE
  )

  de_df <- as.data.frame(Libra::run_de(
    input = cts,
    meta = libra_meta,
    replicate_col = "replicate",
    cell_type_col = "cell_type",
    label_col = "label",
    min_cells = as.integer(min_cells),
    min_reps = as.integer(min_reps),
    min_features = 1L,
    de_family = "singlecell",
    de_method = "wilcox",
    de_type = "singlecell",
    n_threads = 1L
  ), stringsAsFactors = FALSE)

  # Normalize log1p counts to compute exact pct_case, pct_ref, delta_pct & verify orientation sign
  lib_sz <- Matrix::colSums(cts)
  lib_sz[lib_sz == 0] <- 1
  dmat <- log1p(t(t(cts) / lib_sz * 10000))
  pos_idx <- as.character(libra_meta$label) == case_label
  neg_idx <- as.character(libra_meta$label) == ref_label
  pct_pos <- Matrix::rowMeans(dmat[, pos_idx, drop = FALSE] > 0)
  pct_neg <- Matrix::rowMeans(dmat[, neg_idx, drop = FALSE] > 0)
  mean_pos <- Matrix::rowMeans(dmat[, pos_idx, drop = FALSE])
  mean_neg <- Matrix::rowMeans(dmat[, neg_idx, drop = FALSE])

  de_df$pct_case <- unname(pct_pos[de_df$gene])
  de_df$pct_ref <- unname(pct_neg[de_df$gene])
  de_df$delta_pct <- de_df$pct_case - de_df$pct_ref
  de_df$empirical_diff_case_minus_ref <- unname(mean_pos[de_df$gene] - mean_neg[de_df$gene])

  cor_sign <- suppressWarnings(stats::cor(de_df$avg_logFC, de_df$empirical_diff_case_minus_ref, use = "complete.obs"))
  sign_flipped <- FALSE
  de_df$avg_logFC_raw_libra <- de_df$avg_logFC
  if (is.finite(cor_sign) && cor_sign < 0) {
    de_df$avg_logFC <- -de_df$avg_logFC
    sign_flipped <- TRUE
  }

  de_df$contrast <- paste0(case_label, "_vs_", ref_label)
  de_df$p_val_adj_BH <- stats::p.adjust(de_df$p_val, method = "BH")
  de_df$significant <- abs(de_df$avg_logFC) > logfc_threshold & de_df$p_val_adj < padj_threshold
  de_df$inference_scope <- inference_scope
  de_df$donor_design_note <- sprintf(
    "descriptive single-cell Wilcoxon (case=%d donors, ref=%d donors); nominal P/FDR not generalizable donor-level inference when min_donors<2",
    length(donors_case), length(donors_ref)
  )
  de_df <- de_df[order(de_df$p_val_adj, -abs(de_df$avg_logFC)), , drop = FALSE]

  list(
    de_table = de_df,
    n_donors_case = length(donors_case),
    n_donors_ref = length(donors_ref),
    donor_collinear_warning = donor_collinear,
    inference_scope = inference_scope,
    sign_flipped = sign_flipped,
    aligned_sign_cor = suppressWarnings(stats::cor(de_df$avg_logFC, de_df$empirical_diff_case_minus_ref, use = "complete.obs"))
  )
}
