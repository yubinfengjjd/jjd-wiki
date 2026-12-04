# Native LISI batch-mixing & cell-type conservation audit (lisi::compute_lisi).
# Production defaults in signature; small-fixture parameters passed explicitly by verify-method.

run_lisi_batch_mixing_audit <- function(post_emb, meta_df, batch_col = "dataset",
                                        pre_emb = NULL, celltype_col = NULL,
                                        sample_col = NULL, perplexity = 30,
                                        max_cells = 50000L, seed = 42L) {
  if (!requireNamespace("lisi", quietly = TRUE)) stop("Missing required R package: lisi")
  if (!is.matrix(post_emb) && !is.data.frame(post_emb)) stop("post_emb must be a numeric matrix/data.frame")
  post_emb <- as.matrix(post_emb)
  storage.mode(post_emb) <- "numeric"
  if (nrow(post_emb) != nrow(meta_df)) stop("nrow(post_emb) must equal nrow(meta_df)")
  if (!batch_col %in% colnames(meta_df)) stop("batch_col not found in meta_df")
  if (!is.null(celltype_col) && !celltype_col %in% colnames(meta_df)) stop("celltype_col not found in meta_df")
  if (!is.null(sample_col) && !sample_col %in% colnames(meta_df)) stop("sample_col not found in meta_df")
  if (!is.numeric(perplexity) || length(perplexity) != 1L || !is.finite(perplexity) || perplexity < 2) {
    stop("perplexity must be a finite numeric value >= 2")
  }
  if (!is.numeric(max_cells) || length(max_cells) != 1L || max_cells < 10) stop("max_cells must be >= 10")
  if (!is.null(pre_emb)) {
    pre_emb <- as.matrix(pre_emb)
    storage.mode(pre_emb) <- "numeric"
    if (nrow(pre_emb) != nrow(post_emb)) stop("nrow(pre_emb) must equal nrow(post_emb)")
  }

  n_total <- nrow(post_emb)
  keep_idx <- seq_len(n_total)
  sampling_mode <- "full_cells"
  if (n_total > as.integer(max_cells)) {
    set.seed(as.integer(seed))
    keep_idx <- sort(sample.int(n_total, as.integer(max_cells)))
    sampling_mode <- sprintf("random_subsample_%d_seed%d", as.integer(max_cells), as.integer(seed))
  }

  meta_use <- as.data.frame(meta_df[keep_idx, , drop = FALSE])
  post_use <- post_emb[keep_idx, , drop = FALSE]
  label_cols <- c(batch_col, if (!is.null(celltype_col)) celltype_col)
  eff_perp <- min(as.numeric(perplexity), max(2, floor((nrow(post_use) - 1) / 3)))

  set.seed(as.integer(seed))
  lisi_post <- lisi::compute_lisi(post_use, meta_use, label_cols, perplexity = eff_perp)
  cell_id <- if (!is.null(rownames(post_use))) rownames(post_use) else paste0("cell_", keep_idx)
  cell_df <- data.frame(
    cell_id = cell_id,
    batch = as.character(meta_use[[batch_col]]),
    iLISI_post = as.numeric(lisi_post[[batch_col]]),
    stringsAsFactors = FALSE
  )
  if (!is.null(celltype_col)) {
    cell_df$celltype <- as.character(meta_use[[celltype_col]])
    cell_df$cLISI_post <- as.numeric(lisi_post[[celltype_col]])
  }
  if (!is.null(sample_col)) {
    cell_df$sample_id <- as.character(meta_use[[sample_col]])
  }

  if (!is.null(pre_emb)) {
    pre_use <- pre_emb[keep_idx, , drop = FALSE]
    set.seed(as.integer(seed))
    lisi_pre <- lisi::compute_lisi(pre_use, meta_use, label_cols, perplexity = eff_perp)
    cell_df$iLISI_pre <- as.numeric(lisi_pre[[batch_col]])
    if (!is.null(celltype_col)) cell_df$cLISI_pre <- as.numeric(lisi_pre[[celltype_col]])
  }

  # Summary metrics (reported descriptively; median improvement is metric, not hard gate)
  summ <- data.frame(
    metric = "iLISI",
    median_pre = if (!is.null(pre_emb)) stats::median(cell_df$iLISI_pre, na.rm = TRUE) else NA_real_,
    iqr_pre = if (!is.null(pre_emb)) stats::IQR(cell_df$iLISI_pre, na.rm = TRUE) else NA_real_,
    median_post = stats::median(cell_df$iLISI_post, na.rm = TRUE),
    iqr_post = stats::IQR(cell_df$iLISI_post, na.rm = TRUE),
    delta_median = if (!is.null(pre_emb)) stats::median(cell_df$iLISI_post, na.rm = TRUE) - stats::median(cell_df$iLISI_pre, na.rm = TRUE) else NA_real_,
    stringsAsFactors = FALSE
  )
  if (!is.null(celltype_col)) {
    summ <- rbind(summ, data.frame(
      metric = "cLISI",
      median_pre = if (!is.null(pre_emb)) stats::median(cell_df$cLISI_pre, na.rm = TRUE) else NA_real_,
      iqr_pre = if (!is.null(pre_emb)) stats::IQR(cell_df$cLISI_pre, na.rm = TRUE) else NA_real_,
      median_post = stats::median(cell_df$cLISI_post, na.rm = TRUE),
      iqr_post = stats::IQR(cell_df$cLISI_post, na.rm = TRUE),
      delta_median = if (!is.null(pre_emb)) stats::median(cell_df$cLISI_post, na.rm = TRUE) - stats::median(cell_df$cLISI_pre, na.rm = TRUE) else NA_real_,
      stringsAsFactors = FALSE
    ))
  }

  # Independent sample-level summary & optional paired Wilcoxon test (never cell-level p-value!)
  sample_summary <- NULL
  sample_paired_wilcox_p <- NA_real_
  if (!is.null(sample_col)) {
    s_ids <- sort(unique(cell_df$sample_id))
    sample_summary <- data.frame(
      sample_id = s_ids,
      n_cells = sapply(s_ids, function(s) sum(cell_df$sample_id == s)),
      median_iLISI_pre = if (!is.null(pre_emb)) sapply(s_ids, function(s) stats::median(cell_df$iLISI_pre[cell_df$sample_id == s], na.rm = TRUE)) else NA_real_,
      median_iLISI_post = sapply(s_ids, function(s) stats::median(cell_df$iLISI_post[cell_df$sample_id == s], na.rm = TRUE)),
      stringsAsFactors = FALSE
    )
    if (!is.null(pre_emb) && nrow(sample_summary) >= 3L) {
      sample_paired_wilcox_p <- suppressWarnings(
        stats::wilcox.test(sample_summary$median_iLISI_post, sample_summary$median_iLISI_pre, paired = TRUE)$p.value
      )
    }
  }

  params_used <- list(
    batch_col = batch_col,
    celltype_col = celltype_col,
    sample_col = sample_col,
    n_dims_post = ncol(post_use),
    n_dims_pre = if (!is.null(pre_emb)) ncol(pre_emb) else 0L,
    perplexity_requested = as.numeric(perplexity),
    perplexity_effective = eff_perp,
    max_cells = as.integer(max_cells),
    n_cells_total = n_total,
    n_cells_used = nrow(post_use),
    sampling_mode = sampling_mode,
    n_batches = length(unique(cell_df$batch)),
    n_samples = if (!is.null(sample_summary)) nrow(sample_summary) else NA_integer_,
    sample_paired_wilcox_p = sample_paired_wilcox_p,
    inference_unit = if (!is.null(sample_col)) "independent_sample_level" else "descriptive_cell_summary_only",
    seed = as.integer(seed),
    lisi_version = as.character(utils::packageVersion("lisi")),
    estimator = "lisi::compute_lisi"
  )

  list(
    cell_lisi = cell_df,
    summary = summ,
    sample_summary = sample_summary,
    params_used = params_used
  )
}
