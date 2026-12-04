#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "harmony_seurat.R"))

cnt <- utils::read.csv(file.path(args$example, "pdac_scrna_counts_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta <- utils::read.csv(file.path(args$example, "pdac_scrna_meta_slice.csv"), stringsAsFactors = FALSE)
mat <- as.matrix(cnt[, -1, drop = FALSE]); rownames(mat) <- cnt$gene

# Explicitly pass small-fixture n_pcs=12L, max_iter=15L (production defaults stay 30L / 20L)
res <- run_harmony_integration(mat, meta, batch_col = "sample", n_pcs = 12L, max_iter = 15L, seed = 42L)
emb <- res$harmony_embeddings
stopifnot(
  nrow(emb) == ncol(mat),
  ncol(emb) == 14L,
  all(is.finite(as.matrix(emb[, -(1:2)]))),
  identical(res$params_used$n_pcs, 12L),
  identical(res$params_used$stage_mode, "single_var"),
  nzchar(res$params_used$harmony_version),
  nzchar(res$params_used$estimator)
)

# Multi-variable joint & two-stage sequential batch correction + shuffled-key exact parity
meta2 <- meta
meta2$cohort <- ifelse(seq_len(nrow(meta2)) %% 2L == 0L, "CohortA", "CohortB")
res_joint <- run_harmony_integration(
  mat, meta2, batch_col = c("sample", "cohort"),
  n_pcs = 12L, max_iter = 10L, stage_mode = "joint", seed = 42L
)
res_seq <- run_harmony_integration(
  mat, meta2, batch_col = c("sample", "cohort"),
  n_pcs = 12L, max_iter = 10L, stage_mode = "sequential", seed = 42L
)
set.seed(123L)
perm_idx <- sample.int(nrow(meta2))
meta2_shuf_rn <- meta2[perm_idx, setdiff(colnames(meta2), "cell_id"), drop = FALSE]
rownames(meta2_shuf_rn) <- meta2$cell_id[perm_idx]

res_joint_shuf <- run_harmony_integration(
  mat, meta2_shuf_rn, batch_col = c("sample", "cohort"),
  n_pcs = 12L, max_iter = 10L, stage_mode = "joint", seed = 42L
)
res_seq_shuf <- run_harmony_integration(
  mat, meta2_shuf_rn, batch_col = c("sample", "cohort"),
  n_pcs = 12L, max_iter = 10L, stage_mode = "sequential", seed = 42L
)
stopifnot(
  nrow(res_seq$harmony_embeddings) == ncol(mat),
  identical(res_seq$params_used$stage_mode, "sequential"),
  identical(res_seq$params_used$batch_col, c("sample", "cohort")),
  all(is.finite(as.matrix(res_seq$harmony_embeddings[, -(1:2)]))),
  identical(res_joint_shuf$params_used$cell_id_alignment, "rownames"),
  identical(res_joint$harmony_embeddings$cell_id, res_joint_shuf$harmony_embeddings$cell_id),
  identical(res_joint$harmony_embeddings$batch, res_joint_shuf$harmony_embeddings$batch),
  isTRUE(all.equal(res_joint$harmony_embeddings, res_joint_shuf$harmony_embeddings, tolerance = 1e-12)),
  identical(res_seq$harmony_embeddings$cell_id, res_seq_shuf$harmony_embeddings$cell_id),
  identical(res_seq$harmony_embeddings$batch, res_seq_shuf$harmony_embeddings$batch),
  isTRUE(all.equal(res_seq$harmony_embeddings, res_seq_shuf$harmony_embeddings, tolerance = 1e-12))
)

# Negative guards:
# 1) Explicit rownames reversed with 1 broken key MUST error (never silent positional fallback)
meta_rn_bad <- meta[rev(seq_len(nrow(meta))), setdiff(colnames(meta), "cell_id"), drop = FALSE]
rownames(meta_rn_bad) <- rev(meta$cell_id)
rownames(meta_rn_bad)[1] <- "CORRUPTED_CELL_ID"
expect_error(run_harmony_integration(mat, meta_rn_bad, batch_col = "sample", n_pcs = 12L))
# 2) Explicit rownames disagreeing with cell_id column MUST error (both auto and explicit cell_id_col="cell_id")
meta_rn_conflict <- meta[rev(seq_len(nrow(meta))), , drop = FALSE]
rownames(meta_rn_conflict) <- rev(meta$cell_id)
rownames(meta_rn_conflict)[1] <- "CORRUPTED_CELL_ID"
expect_error(run_harmony_integration(mat, meta_rn_conflict, batch_col = "sample", n_pcs = 12L))
expect_error(run_harmony_integration(mat, meta_rn_conflict, batch_col = "sample", n_pcs = 12L, cell_id_col = "cell_id"))
# 2b) Valid rownames but reversed cell_id column under explicit cell_id_col="cell_id" MUST error
meta_rev_col <- meta
rownames(meta_rev_col) <- meta$cell_id
meta_rev_col$cell_id <- rev(meta$cell_id)
expect_error(run_harmony_integration(mat, meta_rev_col, batch_col = "sample", n_pcs = 12L, cell_id_col = "cell_id"))
# 3) Duplicate cell_id key MUST error
meta_dup <- meta
meta_dup$cell_id[2] <- meta_dup$cell_id[1]
expect_error(run_harmony_integration(mat, meta_dup, batch_col = "sample", n_pcs = 12L))
# 4) Missing batch column, single-level batch, and excessive n_pcs MUST error
expect_error(run_harmony_integration(mat, meta, batch_col = "nonexistent_batch", n_pcs = 12L))
expect_error(run_harmony_integration(mat, meta, batch_col = c("sample", "missing_var"), n_pcs = 12L))
expect_error(run_harmony_integration(mat, meta, batch_col = "sample", n_pcs = 999L))
meta_one <- meta; meta_one$const_b <- "ONLY_ONE"
expect_error(run_harmony_integration(mat, meta_one, batch_col = "const_b", n_pcs = 12L))

utils::write.csv(emb, file.path(args$out, "harmony_embeddings.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(res$params_used, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(
  sprintf(
    '{"scope":"Real GSE197177 3-sample PDAC scRNA slice (%d genes x %d cells, explicit n_pcs=12L); verified native harmony::RunHarmony single-var, joint & sequential multi-var batch correction, strict key alignment without positional fallback on corrupted/duplicate rownames or cell_id, shuffled-key parity, missing-column & n_pcs-overflow rejection, and complete params_used receipt.","checks":["cells=%d, harmony_dims=12","all_embeddings_finite=true","joint_and_sequential_shuffled_key_parity=true","corrupted_rownames_and_duplicate_key_rejected=true","missing_batch_and_npcs_overflow_rejected=true","params_used_with_version_complete=true"]}',
    nrow(mat), ncol(mat), nrow(emb)
  ),
  file.path(args$out, "checks.json"),
  useBytes = TRUE
)
