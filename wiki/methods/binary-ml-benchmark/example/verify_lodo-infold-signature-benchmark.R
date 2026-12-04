#!/usr/bin/env Rscript
parse_args <- function(a) {
  o <- list(); i <- 1L
  while (i <= length(a)) {
    if (startsWith(a[i], "--") && i < length(a)) {
      o[[substring(a[i], 3L)]] <- a[i + 1L]; i <- i + 2L
    } else i <- i + 1L
  }
  o
}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "lodo_infold_signature_benchmark.R"))

set.seed(2026L)
n_genes <- 80L
genes <- paste0("G", sprintf("%02d", seq_len(n_genes)))
n_ds <- 3L
cells_per_ds <- 60L
n_cells <- n_ds * cells_per_ds

ds_vec <- rep(paste0("DS", 1:n_ds), each = cells_per_ds)
don_vec <- unlist(lapply(1:n_ds, function(d) rep(paste0("DS", d, "_D", 1:2), each = cells_per_ds / 2L)))
is_target <- rep(c(rep(TRUE, 18L), rep(FALSE, 12L)), times = n_ds * 2L)
cell_names <- paste0("MYE_", seq_len(n_cells))

# Base Poisson counts; genes G01..G15 upregulated in Target, G11..G15 also high in non-lineage
mat <- matrix(stats::rpois(n_genes * n_cells, lambda = 1.5), nrow = n_genes, ncol = n_cells,
              dimnames = list(genes, cell_names))
mat[1:15, is_target] <- mat[1:15, is_target] + stats::rpois(15L * sum(is_target), lambda = 10)

meta_df <- data.frame(
  dataset = ds_vec,
  donor_id = don_vec,
  is_target = is_target,
  stringsAsFactors = FALSE
)
rownames(meta_df) <- cell_names

# Non-lineage cells across same 3 datasets & donors (high in G11..G15)
nl_cells <- 90L
nl_ds <- rep(paste0("DS", 1:n_ds), each = 30L)
nl_don <- unlist(lapply(1:n_ds, function(d) rep(paste0("DS", d, "_D", 1:2), each = 15L)))
nl_names <- paste0("NL_", seq_len(nl_cells))
nl_mat <- matrix(stats::rpois(n_genes * nl_cells, lambda = 1.2), nrow = n_genes, ncol = nl_cells,
                 dimnames = list(genes, nl_names))
nl_mat[11:15, ] <- nl_mat[11:15, ] + stats::rpois(5L * nl_cells, lambda = 18)
nl_meta <- data.frame(dataset = nl_ds, donor_id = nl_don, stringsAsFactors = FALSE)
rownames(nl_meta) <- nl_names

# Explicit small-fixture parameters (production defaults stay c(0.1, 0.2, 0.3) / min_pct = 0.10)
res <- run_lodo_infold_signature_benchmark(
  counts_mat = mat,
  meta_df = meta_df,
  dataset_col = "dataset",
  donor_col = "donor_id",
  label_col = "is_target",
  label_mode = "in_atlas_signature_replay",
  lfc_thresholds = c(0.2),
  min_pct = 0.05,
  auc_max_rank_frac = 0.25,
  non_lineage_counts = nl_mat,
  non_lineage_meta = nl_meta,
  non_lineage_lfc = 0.5,
  seed = 42L
)

# Verify donor-overlap guard triggers error when a donor spans two datasets
meta_leak <- meta_df
meta_leak$donor_id[meta_leak$dataset == "DS2"][1] <- "DS1_D1"
leak_caught <- FALSE
tryCatch(
  run_lodo_infold_signature_benchmark(mat, meta_leak, lfc_thresholds = c(0.2), min_pct = 0.05),
  error = function(e) { leak_caught <<- grepl("Donor leakage", conditionMessage(e)) }
)

# Verify independent_external_label mode is accepted
res_ext <- run_lodo_infold_signature_benchmark(
  counts_mat = mat,
  meta_df = meta_df,
  label_mode = "independent_external_label",
  lfc_thresholds = c(0.2),
  min_pct = 0.05,
  auc_max_rank_frac = 0.25,
  seed = 42L
)

# Regression 1: shuffled row/column order must align strictly by unique cell ID (DS2 exact cell match)
set.seed(999L)
perm_main <- sample.int(nrow(meta_df))
perm_cols <- sample.int(ncol(mat))
perm_nl_r <- sample.int(nrow(nl_meta))
perm_nl_c <- sample.int(ncol(nl_mat))
meta_shuf <- meta_df[perm_main, , drop = FALSE]
meta_shuf$cell_id <- rownames(meta_shuf)
rownames(meta_shuf) <- NULL
mat_shuf <- mat[, perm_cols, drop = FALSE]
nl_meta_shuf <- nl_meta[perm_nl_r, , drop = FALSE]
nl_meta_shuf$cell_id <- rownames(nl_meta_shuf)
rownames(nl_meta_shuf) <- NULL
nl_mat_shuf <- nl_mat[, perm_nl_c, drop = FALSE]

res_shuf <- run_lodo_infold_signature_benchmark(
  counts_mat = mat_shuf,
  meta_df = meta_shuf,
  cell_id_col = "cell_id",
  label_mode = "in_atlas_signature_replay",
  lfc_thresholds = c(0.2),
  min_pct = 0.05,
  auc_max_rank_frac = 0.25,
  non_lineage_counts = nl_mat_shuf,
  non_lineage_meta = nl_meta_shuf,
  non_lineage_lfc = 0.5,
  seed = 42L
)

ds2_orig <- res$metrics[res$metrics$heldout_dataset == "DS2", ]
ds2_shuf <- res_shuf$metrics[res_shuf$metrics$heldout_dataset == "DS2", ]
stopifnot(
  isTRUE(all.equal(res_shuf$metrics, res$metrics, tolerance = 1e-12)),
  identical(ds2_orig$n_test_cells, ds2_shuf$n_test_cells),
  identical(ds2_orig$auroc, ds2_shuf$auroc),
  identical(ds2_orig$auprc, ds2_shuf$auprc),
  isTRUE(res_shuf$params_used$cell_id_strictly_aligned)
)

# Regression 2: missing / duplicated / mismatched cell IDs must error immediately
mat_nokey <- mat
colnames(mat_nokey) <- NULL
nokey_caught <- FALSE
tryCatch(
  run_lodo_infold_signature_benchmark(mat_nokey, meta_df, lfc_thresholds = c(0.2), min_pct = 0.05),
  error = function(e) { nokey_caught <<- grepl("colnames", conditionMessage(e)) }
)

meta_dupkey <- meta_shuf
meta_dupkey$cell_id[2] <- meta_dupkey$cell_id[1]
dupkey_caught <- FALSE
tryCatch(
  run_lodo_infold_signature_benchmark(mat_shuf, meta_dupkey, cell_id_col = "cell_id", lfc_thresholds = c(0.2), min_pct = 0.05),
  error = function(e) { dupkey_caught <<- grepl("duplicated cell IDs", conditionMessage(e)) }
)

meta_badkey <- meta_shuf
meta_badkey$cell_id[1] <- "WRONG_CELL_ID"
badkey_caught <- FALSE
tryCatch(
  run_lodo_infold_signature_benchmark(mat_shuf, meta_badkey, cell_id_col = "cell_id", lfc_thresholds = c(0.2), min_pct = 0.05),
  error = function(e) { badkey_caught <<- grepl("cell ID set mismatch", conditionMessage(e)) }
)

stopifnot(
  nrow(res$metrics) == 3L,
  res$params_used$max_donor_overlap == 0L,
  isTRUE(res$params_used$tie_safe_auprc_unittest$passed),
  identical(res$params_used$label_mode, "in_atlas_signature_replay"),
  identical(res_ext$params_used$label_mode, "independent_external_label"),
  all(res$metrics$auroc > 0.75),
  all(res$metrics$auprc > res$metrics$pos_rate),
  all(res$metrics$n_sig_excluded >= 1L),
  isTRUE(leak_caught),
  isTRUE(nokey_caught),
  isTRUE(dupkey_caught),
  isTRUE(badkey_caught)
)

utils::write.csv(res$metrics, file.path(args$out, "lodo_metrics.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(res$params_used, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}

writeLines(sprintf(
  '{"scope":"Synthetic 3-dataset x 6-donor 180-cell + 90 non-lineage fixture (explicit lfc_thresholds=0.2, min_pct=0.05, auc_max_rank_frac=0.25); verified zero-leakage in-fold FindMarkers + AUCell + tie-safe PRROC AUPRC + donor-overlap rejection + unique cell_id alignment under shuffled order & bad-key rejection.","checks":["n_folds=%d, max_donor_overlap=%d","mean_auroc=%.3f, mean_auprc=%.3f (pos_rate=%.3f)","non_lineage_excluded_per_fold=%s","shuffled_order_ds2_exact_match=true, missing_dup_mismatch_cell_id_rejected=true","donor_leakage_guard_caught=true, tie_safe_auprc_unittest=true","label_modes_verified=in_atlas_signature_replay,independent_external_label"]}',
  nrow(res$metrics), res$params_used$max_donor_overlap,
  mean(res$metrics$auroc), mean(res$metrics$auprc), mean(res$metrics$pos_rate),
  paste(res$metrics$n_sig_excluded, collapse = "/")
), file.path(args$out, "checks.json"), useBytes = TRUE)
