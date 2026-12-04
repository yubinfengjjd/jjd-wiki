# Registered Bucket B Split (variant): Anti-circular BayesPrism deconvolution-to-target-gene
# median-split Wilcoxon / BH-FDR sensitivity test.
# Cleanly separated from pure Bayesian deconvolution (bayesprism-bulk-deconv) per Layer 1 governance:
# excludes overlapping target genes before deconvolution, supports configurable expr_scale
# ('log2_cpm1' | 'log2_count1'), strictly guards against empty high/low groups from median ties,
# enforces sample/cell key alignment, auto-locates sibling bayesprism_bulk_deconv.R at source()
# time for standalone single-file sourcing, and emits complete params_used receipt.

.capture_anticircular_script_dir <- function() {
  for (i in rev(seq_len(sys.nframe()))) {
    cand <- tryCatch(sys.frame(i)$ofile, error = function(e) NULL)
    if (!is.null(cand) && nzchar(cand)) {
      return(dirname(normalizePath(cand, mustWork = TRUE)))
    }
  }
  cmd_args <- commandArgs(trailingOnly = FALSE)
  file_arg <- grep("^--file=", cmd_args, value = TRUE)
  if (length(file_arg) >= 1L) {
    fpath <- sub("^--file=", "", file_arg[1L])
    if (nzchar(fpath) && file.exists(fpath)) {
      return(dirname(normalizePath(fpath, mustWork = TRUE)))
    }
  }
  NULL
}

.bayesprism_anticircular_script_dir <- .capture_anticircular_script_dir()

.load_bayesprism_deconv_helper <- function() {
  if (exists("run_bayesprism_deconv", mode = "function")) return(invisible(NULL))
  cand_dirs <- character(0)
  if (exists(".bayesprism_anticircular_script_dir") &&
      is.character(.bayesprism_anticircular_script_dir) &&
      length(.bayesprism_anticircular_script_dir) == 1L &&
      nzchar(.bayesprism_anticircular_script_dir)) {
    cand_dirs <- c(cand_dirs, .bayesprism_anticircular_script_dir)
  }
  dyn_dir <- .capture_anticircular_script_dir()
  if (!is.null(dyn_dir) && nzchar(dyn_dir)) {
    cand_dirs <- unique(c(cand_dirs, dyn_dir))
  }
  for (sd in cand_dirs) {
    helper <- file.path(sd, "bayesprism_bulk_deconv.R")
    if (file.exists(helper)) {
      source(helper, local = FALSE)
      if (exists("run_bayesprism_deconv", mode = "function")) {
        return(invisible(NULL))
      }
    }
  }
  stop("Helper function run_bayesprism_deconv not found; source code/bayesprism_bulk_deconv.R alongside this script")
}

# Eagerly load sibling helper on source() when available so standalone single-file sourcing works immediately
if (!exists("run_bayesprism_deconv", mode = "function") && !is.null(.bayesprism_anticircular_script_dir)) {
  .sibling_bp <- file.path(.bayesprism_anticircular_script_dir, "bayesprism_bulk_deconv.R")
  if (file.exists(.sibling_bp)) source(.sibling_bp, local = FALSE)
  rm(.sibling_bp)
}

run_bayesprism_anticircular_group_test <- function(
    bulk_raw_counts,
    sc_counts_mat,
    cell_types,
    anchor_type,
    target_genes,
    feature_genes = NULL,
    chain_length = 1000L,
    burn_in = 500L,
    n_cores = 1L,
    expr_scale = c("log2_cpm1", "log2_count1"),
    update_gibbs = TRUE,
    cell_state_labels = NULL,
    seed = 42L) {
  .load_bayesprism_deconv_helper()
  expr_scale <- match.arg(expr_scale)
  if (!is.character(anchor_type) || length(anchor_type) != 1L || is.na(anchor_type) || !nzchar(trimws(anchor_type))) {
    stop("anchor_type must be a single non-empty cell type string")
  }
  if (!is.character(target_genes) || length(target_genes) < 1L || anyNA(target_genes) || any(!nzchar(trimws(target_genes)))) {
    stop("target_genes must be a non-empty character vector")
  }
  target_genes <- unique(as.character(target_genes))

  bk_raw <- as.matrix(bulk_raw_counts)
  if (!is.numeric(bk_raw) || is.null(rownames(bk_raw)) || is.null(colnames(bk_raw))) {
    stop("bulk_raw_counts must be a numeric matrix with gene rownames and sample colnames")
  }
  storage.mode(bk_raw) <- "double"
  if (any(!is.finite(bk_raw)) || any(bk_raw < 0) || any(abs(bk_raw - round(bk_raw)) > 1e-8)) {
    stop("bulk_raw_counts must contain exact finite non-negative integer counts")
  }

  miss_tg <- setdiff(target_genes, rownames(bk_raw))
  if (length(miss_tg) > 0L) {
    stop("Declared target_genes absent from bulk_raw_counts: ", paste(miss_tg, collapse = ", "))
  }
  if (!(anchor_type %in% unique(as.character(cell_types)))) {
    stop(sprintf("anchor_type '%s' is absent from cell_types", anchor_type))
  }

  all_g <- if (is.null(feature_genes)) intersect(rownames(bk_raw), rownames(sc_counts_mat)) else as.character(feature_genes)
  overlap <- sort(intersect(target_genes, all_g))
  overlap <- overlap[order(overlap, method = "radix")]
  feats_no_overlap <- setdiff(all_g, overlap)

  th_df <- run_bayesprism_deconv(
    bulk_log2_mat = bk_raw,
    sc_counts_mat = sc_counts_mat,
    cell_types = cell_types,
    chain_length = chain_length,
    burn_in = burn_in,
    n_cores = n_cores,
    input_scale = "raw_counts",
    feature_genes = feats_no_overlap,
    exclude_genes = overlap,
    update_gibbs = update_gibbs,
    cell_state_labels = cell_state_labels,
    seed = seed
  )
  if (!(anchor_type %in% colnames(th_df))) {
    stop(sprintf("anchor_type '%s' missing from BayesPrism deconvolution output", anchor_type))
  }

  anc <- as.numeric(th_df[[anchor_type]])
  if (any(!is.finite(anc))) stop("Non-finite anchor_type scores returned by BayesPrism")
  med <- stats::median(anc)
  grp <- ifelse(anc > med, "high", "low")
  n_high <- as.integer(sum(grp == "high"))
  n_low <- as.integer(sum(grp == "low"))
  if (n_high < 1L || n_low < 1L) {
    stop(sprintf(
      "Median split produced an empty group (n_high=%d, n_low=%d; median=%.6g due to ties); refusing biased two-group Wilcoxon test",
      n_high, n_low, med
    ))
  }

  samp_ids <- as.character(th_df$sample)
  if (!all(samp_ids %in% colnames(bk_raw))) {
    stop("Sample ID mismatch between BayesPrism output and bulk_raw_counts")
  }
  sub_raw <- bk_raw[target_genes, samp_ids, drop = FALSE]
  if (identical(expr_scale, "log2_cpm1")) {
    lib <- pmax(colSums(bk_raw[, samp_ids, drop = FALSE]), 1)
    expr_mat <- log2(t(t(sub_raw) / lib * 1e6) + 1)
    col_suffix <- "_log2cpm1"
  } else {
    expr_mat <- log2(sub_raw + 1)
    col_suffix <- "_log2count1"
  }

  sample_groups <- data.frame(
    sample = samp_ids,
    anchor_score_no_overlap = anc,
    group_no_overlap = grp,
    median_threshold = med,
    stringsAsFactors = FALSE
  )

  tg_sorted <- target_genes[order(target_genes, method = "radix")]
  stats_rows <- lapply(tg_sorted, function(g) {
    v <- as.numeric(expr_mat[g, ])
    sample_groups[[paste0(g, col_suffix)]] <<- v
    w <- suppressWarnings(stats::wilcox.test(v[grp == "high"], v[grp == "low"]))
    data.frame(
      gene = g,
      expr_scale = expr_scale,
      n_high = n_high,
      n_low = n_low,
      median_high = stats::median(v[grp == "high"]),
      median_low = stats::median(v[grp == "low"]),
      wilcox_p = as.numeric(w$p.value),
      n_excluded_overlap = as.integer(length(overlap)),
      stringsAsFactors = FALSE
    )
  })
  stats_df <- do.call(rbind, stats_rows)
  stats_df$p_adj_BH <- stats::p.adjust(stats_df$wilcox_p, method = "BH")
  stats_df <- stats_df[order(stats_df$wilcox_p, stats_df$gene, method = "radix"), , drop = FALSE]
  rownames(stats_df) <- NULL

  bp_pu <- attr(th_df, "params_used")
  params_used <- list(
    anchor_type = anchor_type,
    target_genes = tg_sorted,
    excluded_overlap_genes = overlap,
    n_excluded_overlap = as.integer(length(overlap)),
    expr_scale = expr_scale,
    chain_length = as.integer(chain_length),
    burn_in = as.integer(burn_in),
    n_cores = as.integer(n_cores),
    update_gibbs = isTRUE(update_gibbs),
    seed = as.integer(seed),
    n_samples = length(samp_ids),
    n_high = n_high,
    n_low = n_low,
    median_threshold = med,
    n_common_genes_after_exclusion = bp_pu$n_common_genes,
    bayesprism_version = bp_pu$bayesprism_version,
    stats_version = as.character(utils::packageVersion("stats")),
    estimator = "bayesprism_anticircular_median_split_wilcoxon_sensitivity"
  )

  list(
    sample_groups = sample_groups,
    stats = stats_df,
    excluded_overlap_genes = overlap,
    params_used = params_used
  )
}
