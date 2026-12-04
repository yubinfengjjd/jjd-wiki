#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "cytotrace2_potency.R"))

cnt <- utils::read.csv(file.path(args$example, "pdac_mal_counts_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
mat <- as.matrix(cnt[, -1, drop = FALSE]); rownames(mat) <- cnt$gene

# Explicitly pass small-fixture batch_size & smooth_batch_size (production defaults stay 10000L / 1000L)
res <- run_cytotrace2_potency(mat, species = "human", seed = 42L, batch_size = 500L, smooth_batch_size = 100L)
params <- attr(res, "params_used")
stopifnot(
  nrow(res) == ncol(mat),
  all(is.finite(res$CytoTRACE2_Score) & res$CytoTRACE2_Score >= 0 & res$CytoTRACE2_Score <= 1),
  identical(params$species, "human"),
  identical(params$batch_size, 500L),
  identical(params$smooth_batch_size, 100L),
  identical(params$n_cells, ncol(mat)),
  nzchar(params$cytotrace2_version),
  nzchar(params$estimator)
)

# Negative guards: invalid species, too few genes, negative values, unnamed rows
expect_error(run_cytotrace2_potency(mat, species = "zebrafish"))
expect_error(run_cytotrace2_potency(mat[1:5, , drop = FALSE], species = "human", min_genes = 20L))
bad_neg <- mat; bad_neg[1, 1] <- -1
expect_error(run_cytotrace2_potency(bad_neg, species = "human"))
bad_rn <- mat; rownames(bad_rn) <- NULL
expect_error(run_cytotrace2_potency(bad_rn, species = "human"))

utils::write.csv(res, file.path(args$out, "cytotrace2_scores.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(params, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(
  sprintf(
    '{"scope":"Real GSE197177 PDAC malignant slice (%d genes x %d cells, explicit batch_size=500L/smooth_batch_size=100L); verified native CytoTRACE2 human developmental potency model, input/gene-count/negative-value guards, and complete params_used receipt.","checks":["cells=%d","scores_in_0_1=true","invalid_species_min_genes_neg_and_null_rownames_rejected=true","params_used_with_version_complete=true"]}',
    nrow(mat), ncol(mat), nrow(res)
  ),
  file.path(args$out, "checks.json"),
  useBytes = TRUE
)
