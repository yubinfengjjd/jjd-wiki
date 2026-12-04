# scdist_perturbation_distance.R — Cross-condition cell-type transcriptional distance (scDist)
# Source paper: pmc13788201 (npj Precision Oncology 2026;10:452, Fig. 1G-H, Fig. 3E)
# Three-layer governance compliant: production default d=20L, strict random_col validation,
# refusal of silent random-effect downgrade (allow_fixed_only_fallback=FALSE), explicit
# partial_failure_policy=c("error","record_unestimable") preventing silent disappearance of unestimable
# cell types, pinned RNGkind + canonical ASCII ordering for cross-process determinism, and complete params_used.

run_scdist_perturbation_distance <- function(expr_mat, meta_df,
                                             cell_col = "cell_id",
                                             cluster_col = "celltype",
                                             fixed_col = "condition",
                                             random_col = "donor_id",
                                             d = 20L,
                                             top_n_genes = 20L,
                                             seed = 42L,
                                             allow_fixed_only_fallback = FALSE,
                                             partial_failure_policy = c("error", "record_unestimable")) {
  if (!requireNamespace("scDist", quietly = TRUE)) stop("Missing required R package: scDist")
  partial_failure_policy <- match.arg(partial_failure_policy)
  if (!(is.matrix(expr_mat) || inherits(expr_mat, "Matrix"))) stop("expr_mat must be a matrix or Matrix")
  if (!is.data.frame(meta_df) || nrow(meta_df) == 0L) stop("meta_df must be a non-empty data.frame")
  if (!is.numeric(d) || length(d) != 1L || !is.finite(d) || d < 2 || d != floor(d)) stop("d must be an integer >= 2")
  if (!is.numeric(top_n_genes) || length(top_n_genes) != 1L || !is.finite(top_n_genes) || top_n_genes < 1 || top_n_genes != floor(top_n_genes)) {
    stop("top_n_genes must be a positive integer")
  }
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed)) stop("seed must be a finite numeric value")
  if (!is.logical(allow_fixed_only_fallback) || length(allow_fixed_only_fallback) != 1L || is.na(allow_fixed_only_fallback)) {
    stop("allow_fixed_only_fallback must be TRUE or FALSE")
  }

  req_cols <- c(cluster_col, fixed_col)
  if (!is.null(cell_col)) req_cols <- c(cell_col, req_cols)
  miss_req <- setdiff(req_cols, colnames(meta_df))
  if (length(miss_req) > 0L) stop("Missing required column(s) in meta_df: ", paste(miss_req, collapse = ", "))
  if (!is.null(random_col)) {
    if (!is.character(random_col) || length(random_col) != 1L || is.na(random_col) || !nzchar(trimws(random_col))) {
      stop("random_col must be NULL or one non-empty column name")
    }
    if (!(random_col %in% colnames(meta_df))) {
      stop(sprintf("Declared random_col '%s' is absent from meta_df (refusing silent downgrade to fixed-effects-only)", random_col))
    }
  }

  # Validate matrix values cleanly before coercion
  if (inherits(expr_mat, "sparseMatrix")) {
    sp <- Matrix::drop0(methods::as(methods::as(methods::as(expr_mat, "dMatrix"), "generalMatrix"), "CsparseMatrix"))
    if (any(!is.finite(sp@x))) stop("expr_mat contains NA, NaN, or Inf values")
    cell_ids <- colnames(sp)
    expr_use <- as.matrix(sp)
  } else {
    expr_use <- as.matrix(expr_mat)
    if (!is.numeric(expr_use)) stop("expr_mat must be numeric")
    storage.mode(expr_use) <- "double"
    if (any(!is.finite(expr_use))) stop("expr_mat contains NA, NaN, or Inf values")
    cell_ids <- colnames(expr_use)
  }
  if (is.null(cell_ids) || anyNA(cell_ids) || any(!nzchar(trimws(cell_ids))) || anyDuplicated(cell_ids) > 0L) {
    stop("expr_mat must have unique non-empty cell column names")
  }

  # Symmetric dual-entry cell_col / explicit rownames alignment
  meta_df <- as.data.frame(meta_df, stringsAsFactors = FALSE)
  has_explicit_rn <- is.character(attr(meta_df, "row.names"))
  if (!is.null(cell_col)) {
    meta_ids <- as.character(meta_df[[cell_col]])
    key_source <- paste0("column:", cell_col)
  } else if (has_explicit_rn) {
    meta_ids <- rownames(meta_df)
    key_source <- "rownames"
  } else {
    stop("Either cell_col must be specified or meta_df must have explicit cell rownames")
  }
  if (anyNA(meta_ids) || any(!nzchar(trimws(meta_ids))) || anyDuplicated(meta_ids) > 0L) {
    stop("meta_df contains missing or duplicate cell IDs (", key_source, ")")
  }
  if (has_explicit_rn && !identical(key_source, "rownames")) {
    rn_ids <- rownames(meta_df)
    if (anyNA(rn_ids) || any(!nzchar(trimws(rn_ids))) || anyDuplicated(rn_ids) > 0L) {
      stop("meta_df contains missing or duplicate explicit rownames (", key_source, ")")
    }
    if (!identical(rn_ids, meta_ids)) {
      stop(sprintf("meta_df explicit rownames disagree with %s; refusing ambiguous alignment", key_source))
    }
  }
  miss_cells <- setdiff(cell_ids, meta_ids)
  if (length(miss_cells) > 0L) {
    stop(sprintf("meta_df is missing %d cell IDs present in expr_mat (%s; first: %s)", length(miss_cells), key_source, miss_cells[1]))
  }
  meta_df <- meta_df[match(cell_ids, meta_ids), , drop = FALSE]
  rownames(meta_df) <- cell_ids
  if (ncol(expr_use) < 20L) stop("At least 20 aligned cells are required for scDist")

  for (chk_c in c(cluster_col, fixed_col, if (!is.null(random_col)) random_col)) {
    v <- as.character(meta_df[[chk_c]])
    if (anyNA(v) || any(!nzchar(trimws(v)))) stop(sprintf("Column '%s' contains NA or empty values", chk_c))
  }
  if (length(unique(as.character(meta_df[[fixed_col]]))) < 2L) {
    stop(sprintf("fixed_col '%s' must contain at least 2 distinct conditions", fixed_col))
  }

  requested_celltypes <- sort(unique(as.character(meta_df[[cluster_col]])))

  # Filter zero-variance genes
  n_genes_input <- nrow(expr_use)
  gv <- apply(expr_use, 1, stats::var)
  expr_use <- expr_use[is.finite(gv) & gv > 0, , drop = FALSE]
  if (nrow(expr_use) < as.integer(d) + 2L) {
    stop(sprintf("Insufficient variable genes (%d) for requested d=%d (need >= %d)", nrow(expr_use), as.integer(d), as.integer(d) + 2L))
  }

  collinear <- FALSE
  if (!is.null(random_col)) {
    donors_per_cond <- tapply(meta_df[[random_col]], meta_df[[fixed_col]], function(x) length(unique(x)))
    collinear <- any(donors_per_cond < 2L)
  }

  diagnose_unestimable <- function(ct) {
    sub_m <- meta_df[as.character(meta_df[[cluster_col]]) == ct, , drop = FALSE]
    reasons <- character(0)
    if (nrow(sub_m) < as.integer(d)) {
      reasons <- c(reasons, sprintf("n_cells=%d < d=%d", nrow(sub_m), as.integer(d)))
    }
    n_fix <- length(unique(as.character(sub_m[[fixed_col]])))
    if (n_fix < 2L) {
      reasons <- c(reasons, sprintf("fixed_col '%s' has only %d level(s)", fixed_col, n_fix))
    }
    if (!is.null(random_col)) {
      n_re <- length(unique(as.character(sub_m[[random_col]])))
      if (n_re < 2L) {
        reasons <- c(reasons, sprintf("random_col '%s' has only %d level(s)", random_col, n_re))
      }
    }
    if (length(reasons) == 0L) "unestimable_in_scDist_model_fit" else paste(reasons, collapse = "; ")
  }

  run_one <- function(re_vec) {
    old_kind <- RNGkind()
    on.exit(suppressWarnings(do.call(RNGkind, as.list(old_kind))), add = TRUE)
    suppressWarnings(RNGkind("Mersenne-Twister", "Inversion", "Rejection"))
    set.seed(as.integer(seed))
    scDist::scDist(
      normalized_counts = expr_use,
      meta.data = meta_df,
      fixed.effects = fixed_col,
      random.effects = re_vec,
      clusters = cluster_col,
      d = as.integer(d)
    )
  }

  fixed_only_fallback_used <- FALSE
  random_effect_error_msg <- NULL
  if (!is.null(random_col)) {
    re_res <- tryCatch(suppressWarnings(run_one(random_col)), error = function(e) e)
    re_failed <- inherits(re_res, "error") || is.null(re_res$results) || nrow(as.data.frame(re_res$results)) == 0L
    if (re_failed) {
      fail_msg <- if (inherits(re_res, "error")) {
        conditionMessage(re_res)
      } else {
        sprintf("scDist returned 0 scorable clusters with random_col='%s' (single level or unestimable random effect)", random_col)
      }
      if (!isTRUE(allow_fixed_only_fallback)) {
        stop(sprintf(
          "scDist random-effects fit (random_col='%s') failed: %s. Refusing silent downgrade to fixed-effects-only (set allow_fixed_only_fallback=TRUE explicitly to opt in)",
          random_col, fail_msg
        ))
      }
      fixed_only_fallback_used <- TRUE
      random_effect_error_msg <- fail_msg
      out_primary <- suppressWarnings(run_one(character(0)))
      used_mode <- "random=none_explicit_fallback"
    } else {
      out_primary <- re_res
      used_mode <- paste0("random=", random_col)
    }
  } else {
    out_primary <- suppressWarnings(run_one(character(0)))
    used_mode <- "random=none_requested"
  }

  res_est <- as.data.frame(out_primary$results)
  if (nrow(res_est) == 0L) stop("scDist returned 0 scorable clusters")
  estimated_celltypes <- rownames(res_est)
  unestimable_cts <- setdiff(requested_celltypes, estimated_celltypes)
  unestimable_reasons <- stats::setNames(
    vapply(unestimable_cts, diagnose_unestimable, character(1)),
    unestimable_cts
  )

  if (length(unestimable_cts) > 0L && identical(partial_failure_policy, "error")) {
    detail <- paste(sprintf("%s (%s)", unestimable_cts, unname(unestimable_reasons)), collapse = ", ")
    stop(sprintf(
      "scDist could not estimate %d of %d requested cell type(s): %s. Refusing silent omission (set partial_failure_policy='record_unestimable' to keep explicit unestimable rows)",
      length(unestimable_cts), length(requested_celltypes), detail
    ))
  }

  res_est$celltype <- estimated_celltypes
  res_est$padj_BH <- stats::p.adjust(res_est$p.val, method = "BH")
  res_est$status <- "estimated"
  res_est$unestimable_reason <- NA_character_
  res_est$model_mode <- used_mode
  res_est$donor_collinear_warning <- collinear
  rownames(res_est) <- NULL

  if (length(unestimable_cts) > 0L) {
    unest_rows <- data.frame(
      `Dist.` = rep(NA_real_, length(unestimable_cts)),
      `95% CI (low)` = rep(NA_real_, length(unestimable_cts)),
      `95% CI (upper)` = rep(NA_real_, length(unestimable_cts)),
      p.val = rep(NA_real_, length(unestimable_cts)),
      celltype = unestimable_cts,
      padj_BH = rep(NA_real_, length(unestimable_cts)),
      status = rep("unestimable", length(unestimable_cts)),
      unestimable_reason = unname(unestimable_reasons),
      model_mode = rep(used_mode, length(unestimable_cts)),
      donor_collinear_warning = rep(collinear, length(unestimable_cts)),
      check.names = FALSE,
      stringsAsFactors = FALSE
    )
    res_df <- rbind(res_est, unest_rows)
  } else {
    res_df <- res_est
  }
  # Canonical ASCII ordering by celltype for cross-process determinism
  res_df <- res_df[order(res_df$celltype), , drop = FALSE]
  rownames(res_df) <- NULL

  gene_rows <- list()
  if (!is.null(out_primary$vals)) {
    for (ct in sort(names(out_primary$vals))) {
      bh <- out_primary$vals[[ct]]$beta.hat
      if (!is.null(bh) && length(bh) > 0L) {
        gnames <- rownames(expr_use)
        if (!is.null(names(bh))) gnames <- names(bh)
        ab <- abs(as.numeric(bh))
        ord <- order(-ab, gnames)[seq_len(min(as.integer(top_n_genes), length(bh)))]
        gene_rows[[ct]] <- data.frame(
          celltype = ct,
          gene = gnames[ord],
          beta_hat = as.numeric(bh[ord]),
          abs_beta_hat = ab[ord],
          stringsAsFactors = FALSE
        )
      }
    }
  }
  top_genes_df <- if (length(gene_rows) > 0L) {
    out_tg <- do.call(rbind, gene_rows)
    rownames(out_tg) <- NULL
    out_tg
  } else {
    data.frame(celltype = character(0), gene = character(0), beta_hat = numeric(0), abs_beta_hat = numeric(0))
  }

  params_used <- list(
    cell_col = cell_col,
    cluster_col = cluster_col,
    fixed_col = fixed_col,
    random_col = random_col,
    d = as.integer(d),
    top_n_genes = as.integer(top_n_genes),
    seed = as.integer(seed),
    rng_kind = "Mersenne-Twister/Inversion/Rejection",
    allow_fixed_only_fallback = isTRUE(allow_fixed_only_fallback),
    fixed_only_fallback_used = fixed_only_fallback_used,
    random_effect_error_msg = random_effect_error_msg,
    partial_failure_policy = partial_failure_policy,
    model_mode = used_mode,
    donor_collinear_warning = collinear,
    cell_id_alignment = key_source,
    n_genes_input = n_genes_input,
    n_genes_variable = nrow(expr_use),
    n_cells = ncol(expr_use),
    n_cell_types_requested = length(requested_celltypes),
    n_cell_types_estimated = length(estimated_celltypes),
    n_cell_types_unestimable = length(unestimable_cts),
    unestimable_cell_types = unestimable_cts,
    unestimable_reasons = as.list(unestimable_reasons),
    n_celltypes = nrow(res_df),
    scdist_version = as.character(utils::packageVersion("scDist")),
    estimator = sprintf("scDist::scDist (%s, d=%d)", used_mode, as.integer(d))
  )

  list(
    summary = res_df,
    top_genes = top_genes_df,
    donor_collinear_warning = collinear,
    model_mode = used_mode,
    params_used = params_used
  )
}
