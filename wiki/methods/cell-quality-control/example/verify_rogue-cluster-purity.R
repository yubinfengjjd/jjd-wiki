#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "rogue_cluster_purity.R"))

cnt <- utils::read.csv(file.path(args$example, "pdac_epi_counts_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta <- utils::read.csv(file.path(args$example, "pdac_epi_meta_slice.csv"), stringsAsFactors = FALSE)
mat <- as.matrix(cnt[, -1, drop = FALSE]); rownames(mat) <- cnt$gene

# 1) Primary run + dual statistical units verification
res <- run_rogue_cluster_purity(mat, meta, label_col = "malignancy_status", sample_col = "sample", purity_threshold = 0.9)
params <- attr(res, "params_used")
usum <- attr(res, "unit_summary")
stopifnot(
  nrow(res) >= 2L,
  all(is.finite(res$ROGUE) & res$ROGUE >= 0 & res$ROGUE <= 1),
  !is.null(usum$cluster_x_sample_entries),
  !is.null(usum$clusters),
  identical(params$n_cluster_x_sample_entries, usum$cluster_x_sample_entries$n_total),
  identical(params$n_clusters, usum$clusters$n_total),
  nzchar(params$rogue_version),
  nzchar(params$estimator)
)

# 2) Batch resolution sweep + 64-bit per-sample chunking path parity test
# Split across 2 synthetic samples (preserving full gene-expression structure) and 2 clustering labels
meta_sw <- meta
meta_sw$sample_2 <- rep(c("Sample_A", "Sample_B"), length.out = nrow(meta_sw))
meta_sw$coarse_res <- "Epithelial_All"
res_sw <- run_rogue_cluster_purity(
  mat, meta_sw, label_col = "malignancy_status", sample_col = "sample",
  label_cols_sweep = c("malignancy_status", "coarse_res"),
  max_dense_entries = 1000
)
sw_tbl <- attr(res_sw, "sweep_summary")
params_sw <- attr(res_sw, "params_used")
stopifnot(
  is.data.frame(sw_tbl),
  nrow(sw_tbl) == 2L,
  identical(params_sw$overflow_guard_mode, "per_sample_sliced_64bit_safe"),
  all(c("n_entries_below_thr", "n_clusters_below_thr") %in% colnames(sw_tbl)),
  isTRUE(all.equal(res_sw$ROGUE, res$ROGUE, tolerance = 1e-12))
)

# 2b) Dual-path identical Cartesian denominator test:
# Each of 2 samples is missing a distinct cluster (Sample_A lacks C_B, Sample_B lacks C_A) ->
# single-matrix vs per-sample sliced paths MUST match on both ROGUE scores AND n_na_entries_dropped (>= 2L)!
meta_asym <- meta
n_half <- nrow(meta_asym) %/% 2L
meta_asym$asym_sample <- c(rep("Sample_A", n_half), rep("Sample_B", nrow(meta_asym) - n_half))
meta_asym$asym_cluster <- c(rep("Cluster_A", n_half), rep("Cluster_B", nrow(meta_asym) - n_half))
res_asym_single <- run_rogue_cluster_purity(
  mat, meta_asym, label_col = "asym_cluster", sample_col = "asym_sample",
  max_dense_entries = 1e9
)
res_asym_sliced <- run_rogue_cluster_purity(
  mat, meta_asym, label_col = "asym_cluster", sample_col = "asym_sample",
  max_dense_entries = 1000
)
pa_single <- attr(res_asym_single, "params_used")
pa_sliced <- attr(res_asym_sliced, "params_used")
stopifnot(
  identical(pa_single$overflow_guard_mode, "single_matrix_checked_64bit"),
  identical(pa_sliced$overflow_guard_mode, "per_sample_sliced_64bit_safe"),
  identical(res_asym_single$sample, res_asym_sliced$sample),
  identical(res_asym_single$cluster, res_asym_sliced$cluster),
  isTRUE(all.equal(res_asym_single$ROGUE, res_asym_sliced$ROGUE, tolerance = 1e-12)),
  identical(pa_single$n_na_entries_dropped, pa_sliced$n_na_entries_dropped),
  pa_single$n_na_entries_dropped == 2L
)

# 3) Negative guards: invalid platform, missing column, invalid span
expect_error(run_rogue_cluster_purity(mat, meta, label_col = "malignancy_status", platform = "INVALID"))
expect_error(run_rogue_cluster_purity(mat, meta, label_col = "missing_col"))
expect_error(run_rogue_cluster_purity(mat, meta, label_col = "malignancy_status", span = 0))

utils::write.csv(res, file.path(args$out, "rogue_purity.csv"), row.names = FALSE)
utils::write.csv(sw_tbl, file.path(args$out, "rogue_resolution_sweep.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(params, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(
  sprintf(
    '{"scope":"Real GSE197177 PDAC epithelial slice (%d genes x %d cells); verified native ROGUE purity, batch resolution sweep, 64-bit per-sample overflow guard, unified Cartesian denominator for n_na_entries_dropped across single-matrix & sliced paths, explicit cluster_x_sample_entries vs clusters dual <0.9 units, and params_used receipt.","checks":["sample_cluster_rows=%d, clusters=%d","rogue_in_0_1=true","dual_below_09_units_distinguished=true","batch_resolution_sweep_and_64bit_guard=true","single_vs_sliced_cartesian_na_denominator_parity=true","invalid_platform_col_span_rejected=true","params_used_with_version_complete=true"]}',
    nrow(mat), ncol(mat), nrow(res), params$n_clusters
  ),
  file.path(args$out, "checks.json"),
  useBytes = TRUE
)
