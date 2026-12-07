# Native pRRophetic bulk RNA-seq CTRP drug sensitivity prediction (ridge regression + ComBat EB).
# Adapted from Sun et al., Int J Biol Macromol 2025 (2025-sun-hcc-cacnb1, Fig 8A-D).
# Three-layer governance compliant:
#   - Calls native pRRophetic::calcPhenotype() directly (never hand-rolled linear regression).
#   - Production defaults live in function signature (batch_correct="eb", power_transform=TRUE,
#     fdr_method="BH", min_overlap_genes=200L); tests explicitly pass smaller fixture thresholds.
#   - Strictly row/column-order invariant (C-locale radix sorting + per-drug deterministic seed).
#   - Full-family BH FDR across all testable drugs; explicit input/effective counts & direction_note.
#   - Zero absolute-path leakage in returned objects or written params_used.json.

.ctrp_coerce_expr_matrix <- function(x, arg_name) {
  if (is.data.frame(x)) {
    if (ncol(x) < 2L) stop(sprintf("%s data.frame must have >= 2 columns", arg_name))
    rn <- rownames(x)
    default_rn <- identical(rn, as.character(seq_len(nrow(x))))
    if (!is.numeric(x[[1L]]) || (default_rn && is.character(x[[1L]]))) {
      raw_cn <- names(x)[-1L]
      if (is.null(raw_cn) || anyNA(raw_cn) || any(!nzchar(trimws(raw_cn))) || anyDuplicated(raw_cn) > 0L) {
        stop(sprintf("%s must have unique, non-empty sample colnames", arg_name))
      }
      genes <- as.character(x[[1L]])
      mat <- as.matrix(x[, -1L, drop = FALSE])
      rownames(mat) <- genes
      colnames(mat) <- raw_cn
    } else {
      raw_cn <- names(x)
      if (is.null(raw_cn) || anyNA(raw_cn) || any(!nzchar(trimws(raw_cn))) || anyDuplicated(raw_cn) > 0L) {
        stop(sprintf("%s must have unique, non-empty sample colnames", arg_name))
      }
      mat <- as.matrix(x)
      colnames(mat) <- raw_cn
    }
  } else if (is.matrix(x)) {
    mat <- x
  } else {
    stop(sprintf("%s must be a numeric matrix or data.frame", arg_name))
  }
  if (!is.numeric(mat) || nrow(mat) < 2L || ncol(mat) < 2L) {
    stop(sprintf("%s must be numeric with >= 2 rows (genes) and >= 2 columns (samples)", arg_name))
  }
  storage.mode(mat) <- "double"
  rn <- rownames(mat)
  cn <- colnames(mat)
  if (is.null(rn) || anyNA(rn) || any(!nzchar(trimws(rn))) || anyDuplicated(rn) > 0L) {
    stop(sprintf("%s must have unique, non-empty gene rownames", arg_name))
  }
  if (is.null(cn) || anyNA(cn) || any(!nzchar(trimws(cn))) || anyDuplicated(cn) > 0L) {
    stop(sprintf("%s must have unique, non-empty sample colnames", arg_name))
  }
  if (any(!is.finite(mat))) {
    stop(sprintf("%s contains non-finite values (NA/NaN/Inf)", arg_name))
  }
  mat
}

.ctrp_coerce_auc_matrix <- function(x, arg_name) {
  if (is.data.frame(x)) {
    if (ncol(x) < 2L) stop(sprintf("%s data.frame must have >= 2 columns", arg_name))
    rn <- rownames(x)
    default_rn <- identical(rn, as.character(seq_len(nrow(x))))
    if (!is.numeric(x[[1L]]) || (default_rn && is.character(x[[1L]]))) {
      raw_cn <- names(x)[-1L]
      if (is.null(raw_cn) || anyNA(raw_cn) || any(!nzchar(trimws(raw_cn))) || anyDuplicated(raw_cn) > 0L) {
        stop(sprintf("%s must have unique, non-empty drug colnames", arg_name))
      }
      ccls <- as.character(x[[1L]])
      mat <- as.matrix(x[, -1L, drop = FALSE])
      rownames(mat) <- ccls
      colnames(mat) <- raw_cn
    } else {
      raw_cn <- names(x)
      if (is.null(raw_cn) || anyNA(raw_cn) || any(!nzchar(trimws(raw_cn))) || anyDuplicated(raw_cn) > 0L) {
        stop(sprintf("%s must have unique, non-empty drug colnames", arg_name))
      }
      mat <- as.matrix(x)
      colnames(mat) <- raw_cn
    }
  } else if (is.matrix(x)) {
    mat <- x
  } else {
    stop(sprintf("%s must be a numeric matrix or data.frame (cell_lines x drugs)", arg_name))
  }
  if (!is.numeric(mat) || nrow(mat) < 2L || ncol(mat) < 1L) {
    stop(sprintf("%s must be numeric with >= 2 cell lines and >= 1 drug", arg_name))
  }
  storage.mode(mat) <- "double"
  rn <- rownames(mat)
  cn <- colnames(mat)
  if (is.null(rn) || anyNA(rn) || any(!nzchar(trimws(rn))) || anyDuplicated(rn) > 0L) {
    stop(sprintf("%s must have unique, non-empty cell-line rownames", arg_name))
  }
  if (is.null(cn) || anyNA(cn) || any(!nzchar(trimws(cn))) || anyDuplicated(cn) > 0L) {
    stop(sprintf("%s must have unique, non-empty drug colnames", arg_name))
  }
  bad_inf <- is.infinite(mat) | is.nan(mat)
  if (any(bad_inf)) {
    stop(sprintf("%s contains NaN or Inf values", arg_name))
  }
  mat
}

.ctrp_sort_c <- function(x) {
  sort(as.character(x), method = "radix")
}

.ctrp_is_scalar_flag <- function(x) {
  is.logical(x) && length(x) == 1L && !is.na(x)
}

run_ctrp_prrophetic_bulk_drug <- function(
    train_expr,
    train_auc,
    test_expr,
    sample_meta,
    sample_id_col = "sample_id",
    score_col = "score",
    group_col = "group",
    high_label = NULL,
    low_label = NULL,
    batch_correct = "eb",
    power_transform = TRUE,
    remove_low_varying_genes = 0.2,
    min_num_samples = 10L,
    selection = 1L,
    fdr_method = "BH",
    min_overlap_genes = 200L,
    max_drug_na_frac = 0.20,
    min_group_size = 3L,
    output_dir = NULL,
    seed = 42L) {
  if (!requireNamespace("pRRophetic", quietly = TRUE)) {
    stop("Missing required R package: pRRophetic")
  }
  if (!is.character(batch_correct) || length(batch_correct) != 1L ||
      !(batch_correct %in% c("eb", "qn", "none"))) {
    stop("batch_correct must be one of 'eb', 'qn', 'none' (native pRRophetic::homogenizeData options)")
  }
  if (!.ctrp_is_scalar_flag(power_transform)) {
    stop("power_transform must be TRUE or FALSE")
  }
  if (!is.numeric(remove_low_varying_genes) || length(remove_low_varying_genes) != 1L ||
      !is.finite(remove_low_varying_genes) || remove_low_varying_genes < 0 || remove_low_varying_genes >= 1) {
    stop("remove_low_varying_genes must be a finite numeric value in [0, 1)")
  }
  if (!is.numeric(min_num_samples) || length(min_num_samples) != 1L ||
      !is.finite(min_num_samples) || min_num_samples < 4 || min_num_samples != floor(min_num_samples)) {
    stop("min_num_samples must be an integer >= 4")
  }
  if (!is.numeric(selection) || length(selection) != 1L || !(as.integer(selection) %in% c(1L, 2L))) {
    stop("selection must be 1 (average duplicates) or 2 (remove duplicates) for non-interactive execution")
  }
  if (!is.character(fdr_method) || length(fdr_method) != 1L || !(fdr_method %in% stats::p.adjust.methods)) {
    stop("fdr_method must be a valid stats::p.adjust method")
  }
  if (!is.numeric(min_overlap_genes) || length(min_overlap_genes) != 1L ||
      !is.finite(min_overlap_genes) || min_overlap_genes < 10 || min_overlap_genes != floor(min_overlap_genes)) {
    stop("min_overlap_genes must be an integer >= 10")
  }
  if (!is.numeric(max_drug_na_frac) || length(max_drug_na_frac) != 1L ||
      !is.finite(max_drug_na_frac) || max_drug_na_frac < 0 || max_drug_na_frac >= 1) {
    stop("max_drug_na_frac must be a finite numeric value in [0, 1)")
  }
  if (!is.numeric(min_group_size) || length(min_group_size) != 1L ||
      !is.finite(min_group_size) || min_group_size < 2 || min_group_size != floor(min_group_size)) {
    stop("min_group_size must be an integer >= 2")
  }
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed) || seed != floor(seed)) {
    stop("seed must be a finite integer")
  }

  # Validate and coerce expression & AUC matrices
  tr_expr <- .ctrp_coerce_expr_matrix(train_expr, "train_expr")
  tr_auc  <- .ctrp_coerce_auc_matrix(train_auc, "train_auc")
  te_expr <- .ctrp_coerce_expr_matrix(test_expr, "test_expr")

  # Validate sample_meta without ever mutating it or injecting internal column names
  if (!is.data.frame(sample_meta) || nrow(sample_meta) < 2L) {
    stop("sample_meta must be a non-empty data.frame")
  }
  for (col_arg in list(list(sample_id_col, "sample_id_col"), list(score_col, "score_col"), list(group_col, "group_col"))) {
    cn_val <- col_arg[[1L]]
    cn_nm  <- col_arg[[2L]]
    if (!is.character(cn_val) || length(cn_val) != 1L || !nzchar(cn_val) || !(cn_val %in% names(sample_meta))) {
      stop(sprintf("Required column '%s' (%s) is missing from sample_meta", as.character(cn_val)[1L], cn_nm))
    }
  }

  meta_ids <- as.character(sample_meta[[sample_id_col]])
  if (anyNA(meta_ids) || any(!nzchar(trimws(meta_ids)))) {
    stop("sample_meta sample_id_col contains NA or empty sample IDs")
  }
  if (anyDuplicated(meta_ids) > 0L) {
    stop("sample_meta sample_id_col contains duplicate sample IDs")
  }

  raw_scores <- sample_meta[[score_col]]
  if (is.factor(raw_scores)) {
    raw_chr <- as.character(raw_scores)
    non_empty_s <- !is.na(raw_chr) & nzchar(trimws(raw_chr))
    meta_scores <- suppressWarnings(as.numeric(trimws(raw_chr)))
    if (any(non_empty_s & is.na(meta_scores))) {
      stop(sprintf("score_col '%s' is a factor containing non-numeric level labels", score_col))
    }
  } else if (is.character(raw_scores)) {
    non_empty_s <- !is.na(raw_scores) & nzchar(trimws(raw_scores))
    meta_scores <- suppressWarnings(as.numeric(trimws(raw_scores)))
    if (any(non_empty_s & is.na(meta_scores))) {
      stop(sprintf("score_col '%s' is character and contains non-numeric strings", score_col))
    }
  } else if (is.numeric(raw_scores)) {
    meta_scores <- as.numeric(raw_scores)
  } else {
    stop(sprintf("score_col '%s' must be numeric or numeric-formatted character/factor", score_col))
  }
  meta_groups <- as.character(sample_meta[[group_col]])

  # Align training CCLs in deterministic C-locale order
  n_train_ccls_input <- ncol(tr_expr)
  common_ccls <- .ctrp_sort_c(intersect(colnames(tr_expr), rownames(tr_auc)))
  if (length(common_ccls) < as.integer(min_num_samples)) {
    stop(sprintf(
      "Insufficient shared training cell lines between train_expr and train_auc: %d < min_num_samples=%d",
      length(common_ccls), as.integer(min_num_samples)
    ))
  }

  # Align test samples & metadata in deterministic C-locale order
  n_test_samples_input <- ncol(te_expr)
  n_meta_samples_input <- nrow(sample_meta)
  shared_samples <- .ctrp_sort_c(intersect(colnames(te_expr), meta_ids))
  if (length(shared_samples) == 0L) {
    stop("Zero overlapping sample IDs between test_expr columns and sample_meta")
  }
  m_idx <- match(shared_samples, meta_ids)
  ok_meta <- is.finite(meta_scores[m_idx]) & !is.na(meta_groups[m_idx]) & nzchar(trimws(meta_groups[m_idx]))
  eff_samples <- shared_samples[ok_meta]
  eff_m_idx <- m_idx[ok_meta]
  eff_scores <- meta_scores[eff_m_idx]
  eff_groups <- meta_groups[eff_m_idx]

  # Resolve two-group contrast deterministically (order-invariant)
  uniq_groups <- .ctrp_sort_c(unique(eff_groups))
  if (is.null(high_label) && is.null(low_label)) {
    if (length(uniq_groups) != 2L) {
      stop(sprintf(
        "Expected exactly 2 non-empty groups in '%s' when high_label/low_label are NULL (found %d: %s)",
        group_col, length(uniq_groups), paste(uniq_groups, collapse = ", ")
      ))
    }
    grp_means <- vapply(uniq_groups, function(g) mean(eff_scores[eff_groups == g]), numeric(1L))
    if (grp_means[1L] > grp_means[2L]) {
      high_label <- uniq_groups[1L]
      low_label  <- uniq_groups[2L]
    } else {
      high_label <- uniq_groups[2L]
      low_label  <- uniq_groups[1L]
    }
  } else {
    if (is.null(high_label) || is.null(low_label) ||
        !is.character(high_label) || length(high_label) != 1L ||
        !is.character(low_label) || length(low_label) != 1L ||
        high_label == low_label) {
      stop("When specified, both high_label and low_label must be distinct non-empty strings")
    }
    if (!(high_label %in% uniq_groups) || !(low_label %in% uniq_groups)) {
      stop(sprintf(
        "Specified high_label='%s' and/or low_label='%s' not found in effective sample_meta groups (%s)",
        high_label, low_label, paste(uniq_groups, collapse = ", ")
      ))
    }
    keep_two <- eff_groups %in% c(high_label, low_label)
    eff_samples <- eff_samples[keep_two]
    eff_scores  <- eff_scores[keep_two]
    eff_groups  <- eff_groups[keep_two]
  }

  n_high_eff <- sum(eff_groups == high_label)
  n_low_eff  <- sum(eff_groups == low_label)
  if (n_high_eff < as.integer(min_group_size) || n_low_eff < as.integer(min_group_size)) {
    stop(sprintf(
      "Insufficient effective samples per group: %s=%d, %s=%d (min_group_size=%d)",
      high_label, n_high_eff, low_label, n_low_eff, as.integer(min_group_size)
    ))
  }
  if (!is.finite(stats::sd(eff_scores)) || stats::sd(eff_scores) <= 1e-12) {
    stop("score_col has zero variance across effective samples")
  }

  # Align genes in deterministic C-locale order and keep strictly positive-variance genes in BOTH cohorts
  common_genes <- .ctrp_sort_c(intersect(rownames(tr_expr), rownames(te_expr)))
  n_genes_overlap <- length(common_genes)
  if (n_genes_overlap == 0L) {
    stop("Zero overlapping genes between train_expr and test_expr")
  }
  if (n_genes_overlap < as.integer(min_overlap_genes)) {
    stop(sprintf(
      "Insufficient overlapping genes between train_expr and test_expr: %d < min_overlap_genes=%d",
      n_genes_overlap, as.integer(min_overlap_genes)
    ))
  }

  tr_sub <- tr_expr[common_genes, common_ccls, drop = FALSE]
  te_sub <- te_expr[common_genes, eff_samples, drop = FALSE]
  auc_sub <- tr_auc[common_ccls, .ctrp_sort_c(colnames(tr_auc)), drop = FALSE]

  sd_tr <- apply(tr_sub, 1L, stats::sd)
  sd_te <- apply(te_sub, 1L, stats::sd)
  keep_var <- is.finite(sd_tr) & is.finite(sd_te) & sd_tr > 1e-8 & sd_te > 1e-8
  eff_genes <- common_genes[keep_var]
  if (length(eff_genes) < as.integer(min_overlap_genes)) {
    stop(sprintf(
      "Insufficient positive-variance overlapping genes after filtering: %d < min_overlap_genes=%d",
      length(eff_genes), as.integer(min_overlap_genes)
    ))
  }
  tr_sub <- tr_sub[eff_genes, , drop = FALSE]
  te_sub <- te_sub[eff_genes, , drop = FALSE]

  # Screen candidate drugs in deterministic C-locale order
  n_drugs_input <- ncol(auc_sub)
  na_frac <- colMeans(is.na(auc_sub))
  n_obs   <- colSums(!is.na(auc_sub))
  sd_drug <- apply(auc_sub, 2L, stats::sd, na.rm = TRUE)
  keep_drugs <- which(
    na_frac <= max_drug_na_frac &
      n_obs >= as.integer(min_num_samples) &
      is.finite(sd_drug) &
      sd_drug > 1e-8
  )
  if (length(keep_drugs) == 0L) {
    stop("No drugs passed missingness, sample-count, and variance filters")
  }
  cand_drugs <- colnames(auc_sub)[keep_drugs]

  # Run native pRRophetic::calcPhenotype() per drug with explicit per-drug seed for order invariance
  suppressPackageStartupMessages(library(pRRophetic))
  pred_cols <- list()
  failed_drugs <- character(0L)
  for (dn in cand_drugs) {
    y_all <- as.numeric(auc_sub[, dn])
    ok_c <- which(!is.na(y_all))
    if (length(ok_c) < as.integer(min_num_samples)) {
      failed_drugs <- c(failed_drugs, dn)
      next
    }
    y_ok <- y_all[ok_c]
    if (isTRUE(power_transform) && any(y_ok <= 0)) {
      failed_drugs <- c(failed_drugs, dn)
      next
    }
    set.seed(as.integer(seed))
    pred_v <- tryCatch(
      suppressWarnings(suppressMessages(pRRophetic::calcPhenotype(
        trainingExprData = tr_sub[, ok_c, drop = FALSE],
        trainingPtype = y_ok,
        testExprData = te_sub,
        batchCorrect = batch_correct,
        powerTransformPhenotype = isTRUE(power_transform),
        removeLowVaryingGenes = remove_low_varying_genes,
        minNumSamples = as.integer(min_num_samples),
        selection = as.integer(selection),
        printOutput = FALSE
      ))),
      error = function(e) NULL
    )
    if (is.null(pred_v) || length(pred_v) != length(eff_samples) ||
        any(!is.finite(pred_v)) || stats::sd(pred_v) <= 1e-12) {
      failed_drugs <- c(failed_drugs, dn)
      next
    }
    pred_cols[[dn]] <- as.numeric(pred_v)
  }

  if (length(pred_cols) == 0L) {
    stop("Native pRRophetic::calcPhenotype() produced zero valid drug predictions")
  }

  eff_drugs <- .ctrp_sort_c(names(pred_cols))
  pred_mat <- do.call(cbind, lapply(eff_drugs, function(dn) pred_cols[[dn]]))
  rownames(pred_mat) <- eff_samples
  colnames(pred_mat) <- eff_drugs

  # Exact Pearson correlation & two-sided Wilcoxon test per drug, full-family FDR adjustment
  is_high <- eff_groups == high_label
  is_low  <- eff_groups == low_label
  direction_note <- "CTRP lower predicted AUC = higher sensitivity"

  sum_rows <- lapply(eff_drugs, function(dn) {
    v <- as.numeric(pred_mat[, dn])
    ct <- stats::cor.test(v, eff_scores, method = "pearson")
    wt <- stats::wilcox.test(v[is_high], v[is_low], exact = FALSE)
    m_hi <- mean(v[is_high])
    m_lo <- mean(v[is_low])
    data.frame(
      drug = dn,
      r = unname(as.numeric(ct$estimate)),
      p_value = as.numeric(ct$p.value),
      wilcox_p = as.numeric(wt$p.value),
      mean_auc_high = m_hi,
      mean_auc_low = m_lo,
      diff_mean_high_minus_low = m_hi - m_lo,
      median_auc_high = stats::median(v[is_high]),
      median_auc_low = stats::median(v[is_low]),
      n_samples_effective = as.integer(length(v)),
      n_high_effective = as.integer(n_high_eff),
      n_low_effective = as.integer(n_low_eff),
      stringsAsFactors = FALSE
    )
  })
  drug_summary <- do.call(rbind, sum_rows)
  drug_summary$fdr <- stats::p.adjust(drug_summary$p_value, method = fdr_method)
  drug_summary$wilcox_fdr <- stats::p.adjust(drug_summary$wilcox_p, method = fdr_method)
  drug_summary$neg_log10_p <- -log10(pmax(drug_summary$p_value, 1e-300))
  drug_summary$direction <- ifelse(drug_summary$r < 0, "high_score_sensitive", "low_score_sensitive")
  drug_summary$fdr_method <- fdr_method
  drug_summary$direction_note <- direction_note

  ord <- order(drug_summary$r, drug_summary$drug, method = "radix")
  drug_summary <- drug_summary[ord, , drop = FALSE]
  rownames(drug_summary) <- NULL

  pred_df <- data.frame(
    sample_id = eff_samples,
    score = eff_scores,
    group = eff_groups,
    as.data.frame(pred_mat, check.names = FALSE),
    check.names = FALSE,
    stringsAsFactors = FALSE
  )
  rownames(pred_df) <- NULL

  prr_ver <- as.character(utils::packageVersion("pRRophetic"))
  params_used <- list(
    version = prr_ver,
    prrophetic_version = prr_ver,
    estimator = sprintf(
      "pRRophetic::calcPhenotype (batchCorrect=%s, powerTransform=%s, removeLowVaryingGenes=%.2f, fdr=%s)",
      batch_correct, tolower(as.character(power_transform)), remove_low_varying_genes, fdr_method
    ),
    direction_note = direction_note,
    batch_correct = batch_correct,
    power_transform = isTRUE(power_transform),
    remove_low_varying_genes = as.numeric(remove_low_varying_genes),
    min_num_samples = as.integer(min_num_samples),
    selection = as.integer(selection),
    fdr_method = fdr_method,
    min_overlap_genes = as.integer(min_overlap_genes),
    max_drug_na_frac = as.numeric(max_drug_na_frac),
    min_group_size = as.integer(min_group_size),
    sample_id_col = sample_id_col,
    score_col = score_col,
    group_col = group_col,
    high_label = high_label,
    low_label = low_label,
    seed = as.integer(seed),
    n_train_ccls_input = as.integer(n_train_ccls_input),
    n_train_ccls_effective = as.integer(length(common_ccls)),
    n_test_samples_input = as.integer(n_test_samples_input),
    n_meta_samples_input = as.integer(n_meta_samples_input),
    n_samples_input = as.integer(n_test_samples_input),
    n_samples_effective = as.integer(length(eff_samples)),
    n_high_effective = as.integer(n_high_eff),
    n_low_effective = as.integer(n_low_eff),
    n_genes_train_input = as.integer(nrow(tr_expr)),
    n_genes_test_input = as.integer(nrow(te_expr)),
    n_genes_overlap = as.integer(n_genes_overlap),
    n_genes_pre_prrophetic_positive_var = as.integer(length(eff_genes)),
    n_genes_effective = as.integer(length(eff_genes)),
    prrophetic_low_var_filter_note = sprintf(
      "n_genes_pre_prrophetic_positive_var=%d enter pRRophetic::calcPhenotype(); pRRophetic internally drops the lowest %.0f%% varying genes via doVariableSelection() per drug",
      length(eff_genes), 100 * as.numeric(remove_low_varying_genes)
    ),
    n_drugs_input = as.integer(n_drugs_input),
    n_drugs_screened = as.integer(length(cand_drugs)),
    n_drugs_effective = as.integer(length(eff_drugs)),
    n_drugs_failed = as.integer(length(failed_drugs))
  )

  res <- list(
    drug_summary = drug_summary,
    predicted_auc = pred_df,
    params_used = params_used
  )
  attr(res, "params_used") <- params_used

  if (!is.null(output_dir)) {
    if (!is.character(output_dir) || length(output_dir) != 1L || !nzchar(output_dir)) {
      stop("output_dir must be a non-empty directory path when provided")
    }
    dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
    utils::write.csv(drug_summary, file.path(output_dir, "ctrp_drug_sensitivity_summary.csv"), row.names = FALSE)
    utils::write.csv(pred_df, file.path(output_dir, "ctrp_predicted_auc.csv"), row.names = FALSE)
    if (requireNamespace("jsonlite", quietly = TRUE)) {
      jsonlite::write_json(params_used, file.path(output_dir, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
    }
  }

  res
}
