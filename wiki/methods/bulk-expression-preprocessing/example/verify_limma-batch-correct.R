#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "limma_batch_correct.R"))

df <- utils::read.csv(file.path(args$example, "tcga_paad_expr_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta <- utils::read.csv(file.path(args$example, "tcga_paad_meta_slice.csv"), stringsAsFactors = FALSE)
mat <- as.matrix(df[, -1, drop = FALSE]); rownames(mat) <- df$gene
mat <- mat[, meta$sample, drop = FALSE]

corr <- run_limma_batch_correct(mat, meta, batch_col = "batch", group_col = "group")
pu <- attr(corr, "params_used")
stopifnot(
  identical(dim(corr), dim(mat)),
  all(is.finite(corr)),
  isTRUE(pu$design_preserved),
  isTRUE(pu$batch_group_full_rank),
  identical(pu$sample_id_alignment, "column:sample"),
  identical(pu$n_samples, ncol(mat)),
  pu$n_batches >= 2L,
  nzchar(pu$limma_version),
  nzchar(pu$estimator)
)

# Shuffled metadata parity (both column:sample and rownames-only)
set.seed(123L)
perm <- sample.int(nrow(meta))
meta_shuf <- meta[perm, , drop = FALSE]
corr_shuf <- run_limma_batch_correct(mat, meta_shuf, batch_col = "batch", group_col = "group", sample_id_col = "sample")
meta_rn <- meta_shuf[, setdiff(colnames(meta_shuf), "sample"), drop = FALSE]
rownames(meta_rn) <- meta_shuf$sample
corr_rn <- run_limma_batch_correct(mat, meta_rn, batch_col = "batch", group_col = "group")
stopifnot(
  isTRUE(all.equal(unclass(corr), unclass(corr_shuf), tolerance = 1e-12, check.attributes = FALSE)),
  isTRUE(all.equal(unclass(corr), unclass(corr_rn), tolerance = 1e-12, check.attributes = FALSE))
)

# Negative guards (CRITICAL):
# 1) Missing declared group_col MUST error (never silently drop biological design)
expect_error(run_limma_batch_correct(mat, meta, batch_col = "batch", group_col = "NONEXISTENT_GROUP"))
# 2) Explicit rownames conflict with sample_id_col MUST error (symmetric dual-entry guard)
meta_conf <- meta
rownames(meta_conf) <- meta$sample
meta_conf$sample <- rev(meta$sample)
expect_error(run_limma_batch_correct(mat, meta_conf, batch_col = "batch", group_col = "group", sample_id_col = "sample"))
meta_rn_bad <- meta_rn; rownames(meta_rn_bad)[1] <- "CORRUPT_SAMPLE"
expect_error(run_limma_batch_correct(mat, meta_rn_bad, batch_col = "batch", group_col = "group"))
# 3) Single batch & completely confounded batch==group MUST error
meta_oneb <- meta; meta_oneb$batch <- "B1"
expect_error(run_limma_batch_correct(mat, meta_oneb, batch_col = "batch", group_col = "group"))
meta_collin <- meta; meta_collin$batch <- paste0("B_", meta_collin$group)
expect_error(run_limma_batch_correct(mat, meta_collin, batch_col = "batch", group_col = "group"))
# 4) Non-finite values in expr_mat MUST error
mat_na <- mat; mat_na[1, 1] <- NA_real_
expect_error(run_limma_batch_correct(mat_na, meta, batch_col = "batch", group_col = "group"))

utils::write.csv(data.frame(gene = rownames(corr), round(corr, 4), check.names = FALSE), file.path(args$out, "limma_corrected_expr.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(
  sprintf(
    '{"scope":"Real TCGA-PAAD bulk expression slice (%d genes x %d samples); verified native limma::removeBatchEffect biological design preservation, missing-group_col hard stop, dual-entry sample_id/rownames parity & conflict rejection, batch-group collinearity rejection, and complete params_used receipt.","checks":["genes=%d, samples=%d","all_values_finite=true","shuffled_key_parity=true","missing_group_col_collinearity_and_key_conflicts_rejected=true","params_used_with_version_complete=true"]}',
    nrow(corr), ncol(corr), nrow(corr), ncol(corr)
  ),
  file.path(args$out, "checks.json"),
  useBytes = TRUE
)
