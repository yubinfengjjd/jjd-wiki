#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "destiny_diffusionmap.R"))

cnt <- utils::read.csv(file.path(args$example, "pdac_mal_counts_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
mat <- as.matrix(cnt[, -1, drop = FALSE]); rownames(mat) <- cnt$gene

# Explicitly pass small-fixture n_pcs=10L, n_eigs=4L (production defaults stay 30L / 10L)
res <- run_destiny_diffusionmap(mat, n_pcs = 10L, n_eigs = 4L, seed = 42L)
pu <- attr(res, "params_used")
stopifnot(
  nrow(res) == ncol(mat),
  all(is.finite(res$DC1)),
  all(is.finite(res$DC2)),
  identical(pu$n_pcs_used, 10L),
  identical(pu$n_eigs, 4L),
  identical(pu$dpt_status, "native_dpt"),
  identical(pu$allow_dc1_rank_fallback, FALSE),
  nzchar(pu$destiny_version),
  nzchar(pu$estimator)
)

# Optional precomputed embedding + explicit root_cell_idx test
emb_test <- cbind(DC1 = res$DC1, DC2 = res$DC2)
rownames(emb_test) <- res$cell_id
res_emb <- run_destiny_diffusionmap(NULL, n_pcs = 2L, n_eigs = 3L, seed = 42L, embedding = emb_test, root_cell_idx = 1L)
stopifnot(
  nrow(res_emb) == ncol(mat),
  identical(attr(res_emb, "params_used")$embedding_source, "precomputed_embedding"),
  identical(attr(res_emb, "params_used")$root_cell_idx, 1L)
)

# Negative guards: n_pcs overflow, negative counts, invalid root_cell_idx, n_eigs < 2
expect_error(run_destiny_diffusionmap(mat, n_pcs = ncol(mat) + 5L, n_eigs = 4L))
mat_neg <- mat; mat_neg[1, 1] <- -1
expect_error(run_destiny_diffusionmap(mat_neg, n_pcs = 10L, n_eigs = 4L))
expect_error(run_destiny_diffusionmap(mat, n_pcs = 10L, n_eigs = 4L, root_cell_idx = "ABSENT_CELL"))
expect_error(run_destiny_diffusionmap(mat, n_pcs = 10L, n_eigs = 1L))

utils::write.csv(res, file.path(args$out, "destiny_dm_dpt.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(sprintf(
  '{"scope":"Real GSE197177 PDAC malignant slice (%d genes x %d cells; explicit n_pcs=10L/n_eigs=4L override, prod defaults=30L/10L); verified native destiny::DiffusionMap + DPT (dpt_status=%s), precomputed embedding + root_cell_idx, negative guards, and complete params_used.","checks":["cells=%d, dpt_status=%s","dc1_dc2_finite=true","precomputed_embedding_and_root_idx_verified=true","npcs_overflow_neg_bad_root_rejected=true","params_used_with_versions_complete=true"]}',
  nrow(mat), ncol(mat), pu$dpt_status, nrow(res), pu$dpt_status
), file.path(args$out, "checks.json"), useBytes = TRUE)
