# Zero-leakage Leave-One-Dataset-Out (LODO) single-cell signature benchmark.
# Rebuilds positive markers and optional non-lineage exclusions STRICTLY inside each training fold,
# enforces donor_overlap == 0, scores test fold with AUCell, and evaluates AUROC + tie-safe PRROC AUPRC.
# Explicitly distinguishes in_atlas_signature_replay vs independent_external_label.

compute_tie_safe_auprc <- function(scores, labels01) {
  if (!requireNamespace("PRROC", quietly = TRUE)) stop("Missing required R package: PRROC")
  ok <- is.finite(scores) & !is.na(labels01)
  s <- as.numeric(scores[ok]); y <- as.integer(labels01[ok])
  if (length(unique(y)) < 2L) return(NA_real_)
  pr <- PRROC::pr.curve(scores.class0 = s[y == 1L], scores.class1 = s[y == 0L], curve = FALSE)
  as.numeric(pr$auc.integral)
}

.align_counts_and_meta <- function(mat, meta, cell_id_col = NULL, tag = "primary") {
  mat_ids <- colnames(mat)
  if (is.null(mat_ids) || length(mat_ids) != ncol(mat) || anyNA(mat_ids) || any(!nzchar(mat_ids))) {
    stop(sprintf("[%s] counts matrix must have non-empty, non-NA unique colnames (cell IDs)", tag))
  }
  if (anyDuplicated(mat_ids) > 0L) {
    stop(sprintf("[%s] duplicated cell IDs found in counts matrix colnames", tag))
  }
  meta <- as.data.frame(meta, stringsAsFactors = FALSE)
  if (!is.null(cell_id_col)) {
    if (!cell_id_col %in% colnames(meta)) {
      stop(sprintf("[%s] declared cell_id_col '%s' not found in metadata", tag, cell_id_col))
    }
    meta_ids <- as.character(meta[[cell_id_col]])
    key_src <- paste0("column:", cell_id_col)
  } else if ("cell_id" %in% colnames(meta)) {
    meta_ids <- as.character(meta[["cell_id"]])
    key_src <- "column:cell_id"
  } else {
    meta_ids <- rownames(meta)
    key_src <- "rownames"
  }
  if (is.null(meta_ids) || length(meta_ids) != nrow(meta) || anyNA(meta_ids) || any(!nzchar(meta_ids))) {
    stop(sprintf("[%s] metadata must provide non-empty, non-NA unique cell IDs (%s)", tag, key_src))
  }
  if (anyDuplicated(meta_ids) > 0L) {
    stop(sprintf("[%s] duplicated cell IDs found in metadata (%s)", tag, key_src))
  }
  if (length(mat_ids) != length(meta_ids) || !setequal(mat_ids, meta_ids)) {
    miss_in_meta <- setdiff(mat_ids, meta_ids)
    extra_in_meta <- setdiff(meta_ids, mat_ids)
    stop(sprintf(
      "[%s] cell ID set mismatch between counts colnames and metadata (%s): missing_in_meta=%d, extra_in_meta=%d",
      tag, key_src, length(miss_in_meta), length(extra_in_meta)
    ))
  }
  idx <- match(mat_ids, meta_ids)
  meta_aligned <- meta[idx, , drop = FALSE]
  rownames(meta_aligned) <- mat_ids
  list(meta = meta_aligned, key_source = key_src)
}

run_lodo_infold_signature_benchmark <- function(counts_mat, meta_df,
                                                dataset_col = "dataset",
                                                donor_col = "donor_id",
                                                label_col = "is_target",
                                                cell_id_col = NULL,
                                                label_mode = c("in_atlas_signature_replay", "independent_external_label"),
                                                lfc_thresholds = c(0.1, 0.2, 0.3),
                                                min_pct = 0.10,
                                                auc_max_rank_frac = 0.10,
                                                non_lineage_counts = NULL,
                                                non_lineage_meta = NULL,
                                                non_lineage_lfc = 0.5,
                                                seed = 42L) {
  for (pkg in c("Seurat", "AUCell", "pROC", "PRROC", "Matrix")) {
    if (!requireNamespace(pkg, quietly = TRUE)) stop("Missing required R package: ", pkg)
  }
  label_mode <- match.arg(label_mode)
  if (ncol(counts_mat) != nrow(meta_df)) stop("ncol(counts_mat) must equal nrow(meta_df)")
  aligned_main <- .align_counts_and_meta(counts_mat, meta_df, cell_id_col = cell_id_col, tag = "primary")
  meta_df <- aligned_main$meta
  if (!is.null(non_lineage_counts) || !is.null(non_lineage_meta)) {
    if (is.null(non_lineage_counts) || is.null(non_lineage_meta)) {
      stop("non_lineage_counts and non_lineage_meta must both be provided together")
    }
    aligned_nl <- .align_counts_and_meta(non_lineage_counts, non_lineage_meta, cell_id_col = cell_id_col, tag = "non_lineage")
    non_lineage_meta <- aligned_nl$meta
  }
  for (req_c in c(dataset_col, donor_col, label_col)) {
    if (!req_c %in% colnames(meta_df)) stop("Missing required column in meta_df: ", req_c)
  }
  if (!is.numeric(auc_max_rank_frac) || auc_max_rank_frac <= 0 || auc_max_rank_frac > 1) {
    stop("auc_max_rank_frac must be in (0, 1]")
  }

  # Built-in tie-safe AUPRC unit test (tied opposite-label fixture must yield 0.5 and be order-invariant)
  t1 <- compute_tie_safe_auprc(c(1, 1, 1, 1), c(1, 0, 1, 0))
  t2 <- compute_tie_safe_auprc(c(1, 1, 1, 1), c(0, 1, 0, 1))
  if (!isTRUE(all.equal(t1, 0.5, tolerance = 1e-6)) || !isTRUE(all.equal(t2, 0.5, tolerance = 1e-6))) {
    stop("Tie-safe AUPRC unit test failed")
  }

  ds_vec <- as.character(meta_df[[dataset_col]])
  don_vec <- as.character(meta_df[[donor_col]])
  y_all <- as.integer(as.logical(meta_df[[label_col]]))
  datasets <- sort(unique(ds_vec))
  if (length(datasets) < 2L) stop("LODO requires at least 2 distinct datasets")

  # LogNormalize once per cell (monotone single-cell library scaling; zero cross-cell leakage)
  if (!inherits(counts_mat, "dgCMatrix")) counts_mat <- Matrix::Matrix(as.matrix(counts_mat), sparse = TRUE)
  lib <- pmax(Matrix::colSums(counts_mat), 1)
  norm_mat <- counts_mat %*% Matrix::Diagonal(x = 10000 / lib)
  norm_mat@x <- log1p(norm_mat@x)
  colnames(norm_mat) <- colnames(counts_mat)

  metrics_rows <- list()
  fold_audit <- list()

  for (held in datasets) {
    te_idx <- which(ds_vec == held)
    tr_idx <- which(ds_vec != held)
    te_don <- unique(don_vec[te_idx])
    tr_don <- unique(don_vec[tr_idx])
    ov_mye <- length(intersect(tr_don, te_don))
    if (ov_mye > 0L) stop(sprintf("Donor leakage detected in fold %s: overlap=%d", held, ov_mye))

    y_tr <- y_all[tr_idx]; y_te <- y_all[te_idx]
    if (length(unique(y_tr)) < 2L || length(unique(y_te)) < 2L) next

    # Strict in-fold positive marker discovery via Seurat::FindMarkers
    seu_tr <- Seurat::CreateSeuratObject(counts = counts_mat[, tr_idx, drop = FALSE])
    seu_tr <- Seurat::NormalizeData(seu_tr, verbose = FALSE)
    Seurat::Idents(seu_tr) <- factor(ifelse(y_tr == 1L, "Target", "Other"))
    fm <- Seurat::FindMarkers(
      seu_tr, ident.1 = "Target", ident.2 = "Other",
      only.pos = TRUE, min.pct = min_pct, logfc.threshold = min(lfc_thresholds),
      verbose = FALSE
    )
    fm$gene <- rownames(fm)

    # Optional strict in-fold non-lineage exclusion (must have zero donor overlap with test fold)
    excl_genes <- character(0)
    ov_full <- 0L
    if (!is.null(non_lineage_counts) && !is.null(non_lineage_meta)) {
      nl_ds <- as.character(non_lineage_meta[[dataset_col]])
      nl_don <- as.character(non_lineage_meta[[donor_col]])
      nl_tr <- which(nl_ds != held & !(nl_don %in% te_don))
      ov_full <- length(intersect(unique(nl_don[nl_tr]), te_don))
      if (ov_full > 0L) stop("Non-lineage exclusion donor overlap > 0")
      if (length(nl_tr) >= 10L) {
        nl_m <- non_lineage_counts[, nl_tr, drop = FALSE]
        if (!inherits(nl_m, "dgCMatrix")) nl_m <- Matrix::Matrix(as.matrix(nl_m), sparse = TRUE)
        nl_lib <- pmax(Matrix::colSums(nl_m), 1)
        nl_norm <- nl_m %*% Matrix::Diagonal(x = 10000 / nl_lib)
        nl_norm@x <- log1p(nl_norm@x)
        common_g <- intersect(rownames(norm_mat), rownames(nl_norm))
        diff_nl <- Matrix::rowMeans(nl_norm[common_g, , drop = FALSE]) - Matrix::rowMeans(norm_mat[common_g, tr_idx, drop = FALSE])
        excl_genes <- common_g[diff_nl >= non_lineage_lfc]
      }
    }

    # Build AUCell rankings on test fold ONLY
    set.seed(as.integer(seed))
    te_rank <- AUCell::AUCell_buildRankings(norm_mat[, te_idx, drop = FALSE], plotStats = FALSE, verbose = FALSE)
    max_rank <- max(3L, as.integer(ceiling(auc_max_rank_frac * nrow(te_rank))))
    pos_rate <- mean(y_te == 1L)

    thr_audit <- list()
    for (thr in lfc_thresholds) {
      raw_g <- fm$gene[fm$avg_log2FC >= thr & fm$p_val_adj < 0.05]
      if (length(raw_g) < 3L) raw_g <- fm$gene[fm$avg_log2FC >= thr]
      clean_g <- setdiff(raw_g, excl_genes)
      n_used <- length(clean_g)
      auroc <- NA_real_; auprc <- NA_real_
      if (n_used >= 3L) {
        auc_res <- AUCell::AUCell_calcAUC(list(sig = clean_g), te_rank, aucMaxRank = max_rank, verbose = FALSE)
        sc <- as.numeric(AUCell::getAUC(auc_res)["sig", ])
        roc_obj <- pROC::roc(response = y_te, predictor = sc, levels = c(0, 1), direction = "<", quiet = TRUE)
        auroc <- as.numeric(pROC::auc(roc_obj))
        auprc <- compute_tie_safe_auprc(sc, y_te)
      }
      metrics_rows[[paste0(held, "_", thr)]] <- data.frame(
        heldout_dataset = held,
        lfc_threshold = thr,
        label_mode = label_mode,
        n_train_cells = length(tr_idx),
        n_test_cells = length(te_idx),
        n_train_donors = length(tr_don),
        n_test_donors = length(te_don),
        donor_overlap_mye = ov_mye,
        donor_overlap_full = ov_full,
        n_sig_raw = length(raw_g),
        n_sig_excluded = length(intersect(raw_g, excl_genes)),
        n_sig_used = n_used,
        pos_rate = round(pos_rate, 6),
        auroc = round(auroc, 6),
        auprc = round(auprc, 6),
        stringsAsFactors = FALSE
      )
      thr_audit[[paste0("lfc", thr)]] <- list(n_raw = length(raw_g), n_clean = n_used, genes_head10 = utils::head(clean_g, 10))
    }
    fold_audit[[held]] <- list(
      heldout_dataset = held,
      n_train_donors = length(tr_don),
      n_test_donors = length(te_don),
      donor_overlap_mye = ov_mye,
      donor_overlap_full = ov_full,
      n_excl_nonlineage = length(excl_genes),
      signatures_by_thr = thr_audit
    )
  }

  metrics_df <- do.call(rbind, metrics_rows)
  rownames(metrics_df) <- NULL
  params_used <- list(
    dataset_col = dataset_col,
    donor_col = donor_col,
    label_col = label_col,
    cell_id_alignment_key = aligned_main$key_source,
    cell_id_strictly_aligned = TRUE,
    label_mode = label_mode,
    lfc_thresholds = as.numeric(lfc_thresholds),
    min_pct = as.numeric(min_pct),
    auc_max_rank_frac = as.numeric(auc_max_rank_frac),
    non_lineage_exclusion_enabled = !is.null(non_lineage_counts),
    n_folds = length(fold_audit),
    max_donor_overlap = max(c(0L, metrics_df$donor_overlap_mye, metrics_df$donor_overlap_full)),
    tie_safe_auprc_unittest = list(tied_a = t1, tied_b = t2, passed = TRUE),
    seed = as.integer(seed),
    seurat_version = as.character(utils::packageVersion("Seurat")),
    aucell_version = as.character(utils::packageVersion("AUCell")),
    prroc_version = as.character(utils::packageVersion("PRROC")),
    proc_version = as.character(utils::packageVersion("pROC")),
    estimator = "infold_FindMarkers_AUCell_PRROC_pROC"
  )

  list(metrics = metrics_df, fold_audit = fold_audit, params_used = params_used)
}
