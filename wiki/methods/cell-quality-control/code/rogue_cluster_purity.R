# Native ROGUE single-cell transcriptomic cluster purity wrapper (R package ROGUE).
# Adapted from Li et al., JTM 2026 (PMC13508459, Fig 1K) & Wang et al., JTM 2026 (PMC13169754).
# Three-layer governance compliant: batch resolution sweep, 64-bit count-matrix overflow guard
# with per-sample chunked ROGUE execution, explicit dual <0.9 statistical units
# (cluster_x_sample_entries vs clusters), and complete params_used receipt.

run_rogue_cluster_purity <- function(counts_mat, col_data, label_col = "cluster",
                                     sample_col = "sample", platform = "UMI",
                                     span = 0.6, min_cells_per_gene = 3L,
                                     purity_threshold = 0.9,
                                     label_cols_sweep = NULL,
                                     max_dense_entries = 1e9,
                                     cell_id_col = NULL) {
  if (!requireNamespace("ROGUE", quietly = TRUE)) stop("Missing required R package: ROGUE")
  if (!is.data.frame(col_data) || nrow(col_data) == 0L) stop("col_data must be a non-empty data.frame")
  if (!is.character(platform) || length(platform) != 1L || !(platform %in% c("UMI", "full-length"))) {
    stop("platform must be 'UMI' or 'full-length'")
  }
  if (!is.numeric(span) || length(span) != 1L || !is.finite(span) || span <= 0 || span > 1) {
    stop("span must be in (0, 1]")
  }
  if (!is.numeric(min_cells_per_gene) || length(min_cells_per_gene) != 1L || !is.finite(min_cells_per_gene) || min_cells_per_gene < 1) {
    stop("min_cells_per_gene must be an integer >= 1")
  }
  if (!is.numeric(purity_threshold) || length(purity_threshold) != 1L || !is.finite(purity_threshold) || purity_threshold <= 0 || purity_threshold >= 1) {
    stop("purity_threshold must be in (0, 1)")
  }
  if (!is.numeric(max_dense_entries) || length(max_dense_entries) != 1L || !is.finite(max_dense_entries) || max_dense_entries < 100) {
    stop("max_dense_entries must be a finite numeric value >= 100")
  }
  if (!(sample_col %in% colnames(col_data))) stop("Missing sample_col in col_data: ", sample_col)

  cols_to_run <- if (!is.null(label_cols_sweep)) {
    if (!is.character(label_cols_sweep) || length(label_cols_sweep) < 1L || anyNA(label_cols_sweep) || any(!nzchar(label_cols_sweep))) {
      stop("label_cols_sweep must be a non-empty character vector of column names")
    }
    unique(c(label_col, label_cols_sweep))
  } else {
    label_col
  }
  missing_lbl <- setdiff(cols_to_run, colnames(col_data))
  if (length(missing_lbl) > 0L) stop("Missing label column(s) in col_data: ", paste(missing_lbl, collapse = ", "))

  suppressPackageStartupMessages({
    library(tibble)
    library(ROGUE)
  })

  # Align counts_mat and col_data cleanly without triggering 32-bit dense overflow
  is_sparse <- inherits(counts_mat, "sparseMatrix")
  n_genes_in <- as.numeric(nrow(counts_mat))
  n_cells_in <- as.numeric(ncol(counts_mat))
  if (n_genes_in < 10 || n_cells_in < 10) stop("counts_mat must have at least 10 genes and 10 cells")

  cell_ids <- colnames(counts_mat)
  col_data <- as.data.frame(col_data, stringsAsFactors = FALSE)
  key_source <- "positional"
  if (!is.null(cell_ids)) {
    if (anyNA(cell_ids) || any(!nzchar(cell_ids)) || anyDuplicated(cell_ids) > 0L) {
      stop("counts_mat colnames contain missing or duplicated cell IDs")
    }
    has_explicit_rn <- is.character(attr(col_data, "row.names"))
    if (!is.null(cell_id_col)) {
      if (!(cell_id_col %in% colnames(col_data))) stop("Declared cell_id_col absent from col_data: ", cell_id_col)
      meta_ids <- as.character(col_data[[cell_id_col]])
      key_source <- paste0("column:", cell_id_col)
    } else if ("cell_id" %in% colnames(col_data)) {
      meta_ids <- as.character(col_data[["cell_id"]])
      key_source <- "column:cell_id"
    } else if (has_explicit_rn) {
      meta_ids <- rownames(col_data)
      key_source <- "rownames"
    } else {
      meta_ids <- NULL
    }
    if (!is.null(meta_ids)) {
      if (anyNA(meta_ids) || anyDuplicated(meta_ids) > 0L) stop("col_data contains missing or duplicate cell IDs")
      if (!all(cell_ids %in% meta_ids)) stop("col_data is missing cell IDs present in counts_mat")
      col_data <- col_data[match(cell_ids, meta_ids), , drop = FALSE]
    } else if (nrow(col_data) != ncol(counts_mat)) {
      stop("nrow(col_data) must equal ncol(counts_mat)")
    }
  } else if (nrow(col_data) != ncol(counts_mat)) {
    stop("nrow(col_data) must equal ncol(counts_mat)")
  }

  samples_vec <- as.character(col_data[[sample_col]])
  if (anyNA(samples_vec) || any(!nzchar(trimws(samples_vec)))) stop("sample_col contains NA or empty values")

  # 64-bit safe gene-detection count (never uses 32-bit integer product nrow*ncol)
  nz_gene <- if (is_sparse) {
    Matrix::rowSums(counts_mat > 0)
  } else {
    rowSums(counts_mat > 0)
  }
  keep_g <- which(nz_gene >= as.integer(min_cells_per_gene))
  if (length(keep_g) < 10L) stop("Too few expressed genes remain after min_cells_per_gene filtering")
  counts_filt <- counts_mat[keep_g, , drop = FALSE]

  # 64-bit matrix-entry check to prevent 32-bit R integer index overflow (2^31 - 1)
  entries_64bit <- as.double(nrow(counts_filt)) * as.double(ncol(counts_filt))
  r_int32_limit <- 2147483647.0
  use_per_sample_slice <- (entries_64bit > as.double(max_dense_entries)) || (entries_64bit >= r_int32_limit)
  overflow_mode <- if (use_per_sample_slice) "per_sample_sliced_64bit_safe" else "single_matrix_checked_64bit"

  run_one_label_col <- function(lcol) {
    lbl_vec <- as.character(col_data[[lcol]])
    if (anyNA(lbl_vec) || any(!nzchar(trimws(lbl_vec)))) stop("label column '", lcol, "' contains NA or empty values")
    all_samples <- sort(unique(samples_vec))
    all_clusters <- sort(unique(lbl_vec))
    full_grid <- expand.grid(
      sample = all_samples,
      cluster = all_clusters,
      stringsAsFactors = FALSE
    )
    if (use_per_sample_slice) {
      parts <- lapply(all_samples, function(sam) {
        idx <- which(samples_vec == sam)
        sub_m <- counts_filt[, idx, drop = FALSE]
        if (as.double(nrow(sub_m)) * as.double(ncol(sub_m)) >= r_int32_limit) {
          stop(sprintf("Single sample '%s' dense matrix exceeds R 32-bit index limit (%d x %d)", sam, nrow(sub_m), ncol(sub_m)))
        }
        sub_dense <- as.matrix(sub_m)
        rmat <- suppressWarnings(ROGUE::rogue(
          expr = sub_dense,
          labels = lbl_vec[idx],
          samples = samples_vec[idx],
          platform = platform,
          span = span
        ))
        data.frame(
          sample = rep(rownames(rmat), times = ncol(rmat)),
          cluster = rep(colnames(rmat), each = nrow(rmat)),
          ROGUE = as.numeric(as.matrix(rmat)),
          stringsAsFactors = FALSE
        )
      })
      df_raw <- do.call(rbind, parts)
    } else {
      dense_m <- as.matrix(counts_filt)
      res_mat <- suppressWarnings(ROGUE::rogue(
        expr = dense_m,
        labels = lbl_vec,
        samples = samples_vec,
        platform = platform,
        span = span
      ))
      df_raw <- data.frame(
        sample = rep(rownames(res_mat), times = ncol(res_mat)),
        cluster = rep(colnames(res_mat), each = nrow(res_mat)),
        ROGUE = as.numeric(as.matrix(res_mat)),
        stringsAsFactors = FALSE
      )
    }
    # Align both single-matrix and per-sample sliced paths to the identical (sample x cluster) Cartesian key denominator
    df_all <- merge(full_grid, df_raw, by = c("sample", "cluster"), all.x = TRUE, sort = FALSE)
    df_all <- df_all[order(df_all$sample, df_all$cluster), , drop = FALSE]
    n_na_dropped <- as.integer(sum(is.na(df_all$ROGUE)))
    df_valid <- df_all[!is.na(df_all$ROGUE), , drop = FALSE]
    rownames(df_valid) <- NULL

    # Dual statistical unit summaries:
    # Unit A: cluster_x_sample_entries (every valid sample x cluster ROGUE entry)
    # Unit B: clusters (per-cluster median ROGUE across samples)
    cl_names <- sort(unique(df_valid$cluster))
    cl_med <- vapply(cl_names, function(cl) stats::median(df_valid$ROGUE[df_valid$cluster == cl]), numeric(1))
    cl_mean <- vapply(cl_names, function(cl) mean(df_valid$ROGUE[df_valid$cluster == cl]), numeric(1))
    cl_n_sam <- vapply(cl_names, function(cl) sum(df_valid$cluster == cl), integer(1))
    cluster_summary <- data.frame(
      cluster = cl_names,
      n_samples = cl_n_sam,
      median_ROGUE = cl_med,
      mean_ROGUE = cl_mean,
      below_threshold = cl_med < purity_threshold,
      stringsAsFactors = FALSE
    )

    unit_summary <- list(
      label_col = lcol,
      purity_threshold = purity_threshold,
      cluster_x_sample_entries = list(
        n_total = nrow(df_valid),
        n_below_threshold = sum(df_valid$ROGUE < purity_threshold),
        frac_below_threshold = if (nrow(df_valid) > 0L) mean(df_valid$ROGUE < purity_threshold) else NA_real_,
        median_rogue = if (nrow(df_valid) > 0L) stats::median(df_valid$ROGUE) else NA_real_
      ),
      clusters = list(
        n_total = nrow(cluster_summary),
        n_below_threshold = sum(cluster_summary$below_threshold),
        frac_below_threshold = if (nrow(cluster_summary) > 0L) mean(cluster_summary$below_threshold) else NA_real_,
        cluster_table = cluster_summary
      ),
      n_na_entries_dropped = n_na_dropped
    )
    list(df = df_valid, unit_summary = unit_summary)
  }

  primary_res <- run_one_label_col(label_col)
  out_df <- primary_res$df
  unit_sum <- primary_res$unit_summary

  sweep_df <- NULL
  if (!is.null(label_cols_sweep)) {
    sweep_rows <- lapply(cols_to_run, function(lc) {
      r <- if (identical(lc, label_col)) primary_res else run_one_label_col(lc)
      u <- r$unit_summary
      data.frame(
        label_col = lc,
        n_entries = u$cluster_x_sample_entries$n_total,
        n_entries_below_thr = u$cluster_x_sample_entries$n_below_threshold,
        frac_entries_below_thr = round(u$cluster_x_sample_entries$frac_below_threshold, 4),
        n_clusters = u$clusters$n_total,
        n_clusters_below_thr = u$clusters$n_below_threshold,
        frac_clusters_below_thr = round(u$clusters$frac_below_threshold, 4),
        median_rogue = round(u$cluster_x_sample_entries$median_rogue, 4),
        stringsAsFactors = FALSE
      )
    })
    sweep_df <- do.call(rbind, sweep_rows)
    rownames(sweep_df) <- NULL
  }

  attr(out_df, "unit_summary") <- unit_sum
  if (!is.null(sweep_df)) attr(out_df, "sweep_summary") <- sweep_df
  attr(out_df, "params_used") <- list(
    label_col = label_col,
    sample_col = sample_col,
    platform = platform,
    span = as.numeric(span),
    min_cells_per_gene = as.integer(min_cells_per_gene),
    purity_threshold = as.numeric(purity_threshold),
    label_cols_sweep = if (!is.null(label_cols_sweep)) cols_to_run else NULL,
    cell_id_alignment = key_source,
    matrix_entries_64bit = entries_64bit,
    overflow_guard_mode = overflow_mode,
    n_genes_input = as.integer(n_genes_in),
    n_genes_retained = nrow(counts_filt),
    n_cells = as.integer(n_cells_in),
    n_samples = length(unique(samples_vec)),
    n_cluster_x_sample_entries = unit_sum$cluster_x_sample_entries$n_total,
    n_cluster_x_sample_entries_below_thr = unit_sum$cluster_x_sample_entries$n_below_threshold,
    n_clusters = unit_sum$clusters$n_total,
    n_clusters_below_thr = unit_sum$clusters$n_below_threshold,
    n_na_entries_dropped = unit_sum$n_na_entries_dropped,
    rogue_version = as.character(utils::packageVersion("ROGUE")),
    estimator = "ROGUE::rogue (entropy-based purity with dual cluster_x_sample vs cluster units)"
  )
  out_df
}
