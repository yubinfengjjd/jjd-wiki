#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "scmetabolism_vision.R"))

cnt <- utils::read.csv(file.path(args$example, "pdac_epi_counts_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
mat <- as.matrix(cnt[, -1, drop = FALSE]); rownames(mat) <- cnt$gene

# Explicitly pass small-fixture min_signature_genes=2L (production default stays 5L)
res <- run_scmetabolism_vision(mat, database = "KEGG", min_signature_genes = 2L, min_cells_per_gene = 3L)
pu <- attr(res, "params_used")
stopifnot(
  nrow(res) == ncol(mat),
  ncol(res) >= 5L,
  all(is.finite(as.matrix(res[, -1, drop = FALSE]))),
  identical(pu$database, "KEGG"),
  identical(pu$min_signature_genes, 2L),
  identical(pu$min_cells_per_gene, 3L),
  identical(pu$n_signatures_scored, ncol(res) - 1L),
  nzchar(pu$scmetabolism_version),
  nzchar(pu$vision_version),
  nzchar(pu$estimator)
)

# Negative guards: database typo, negative counts, missing rownames, over-strict min_cells_per_gene
expect_error(run_scmetabolism_vision(mat, database = "KEGG_TYPO", min_signature_genes = 2L))
mat_neg <- mat; mat_neg[1, 1] <- -1
expect_error(run_scmetabolism_vision(mat_neg, database = "KEGG", min_signature_genes = 2L))
mat_norn <- mat; rownames(mat_norn) <- NULL
expect_error(run_scmetabolism_vision(mat_norn, database = "KEGG", min_signature_genes = 2L))
expect_error(run_scmetabolism_vision(mat, database = "KEGG", min_signature_genes = 2L, min_cells_per_gene = ncol(mat) + 5L))

utils::write.csv(res, file.path(args$out, "scmetabolism_kegg_scores.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(sprintf(
  '{"scope":"Real GSE197177 PDAC epithelial slice (%d genes x %d cells; explicit min_signature_genes=2L override, prod default=5L); verified native scMetabolism KEGG/VISION scoring, database typo & negative guards, and complete params_used.","checks":["cells=%d, kegg_pathways=%d","all_scores_finite=true","typo_db_neg_dimnames_overfilter_rejected=true","params_used_with_versions_complete=true"]}',
  nrow(mat), ncol(mat), nrow(res), ncol(res) - 1L
), file.path(args$out, "checks.json"), useBytes = TRUE)
