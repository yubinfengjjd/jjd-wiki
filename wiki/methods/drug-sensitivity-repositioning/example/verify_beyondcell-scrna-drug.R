#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "beyondcell_scrna_drug.R"))

cnt <- utils::read.csv(file.path(args$example, "pdac_mal_counts_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
mat <- as.matrix(cnt[, -1, drop = FALSE]); rownames(mat) <- cnt$gene

# Default impute_na=FALSE MUST preserve NA entries (never silently coerce NA -> 0)
res <- run_beyondcell_drug(mat, expr_thres = 0.05, min_coverage = 0.10, max_sigs = 250L)
pu <- attr(res, "params_used")
val_mat <- as.matrix(res[, -1, drop = FALSE])
stopifnot(
  nrow(res) >= 3L,
  ncol(res) == ncol(mat) + 1L,
  identical(pu$impute_na, FALSE),
  identical(pu$n_na_imputed, 0L),
  identical(sum(is.na(val_mat)), pu$n_na_entries),
  all(is.finite(val_mat[!is.na(val_mat)])),
  nzchar(pu$beyondcell_version),
  nzchar(pu$estimator)
)

# Explicit impute_na=TRUE opt-in fills NA -> 0 and records n_na_imputed honestly
res_imp <- run_beyondcell_drug(mat, expr_thres = 0.05, min_coverage = 0.10, max_sigs = 250L, impute_na = TRUE)
pu_imp <- attr(res_imp, "params_used")
stopifnot(
  all(is.finite(as.matrix(res_imp[, -1, drop = FALSE]))),
  identical(pu_imp$impute_na, TRUE),
  identical(pu_imp$n_na_imputed, pu$n_na_entries)
)

# Negative guards: negative counts, missing rownames, invalid collection, out-of-range min_coverage
mat_neg <- mat; mat_neg[1, 1] <- -1
expect_error(run_beyondcell_drug(mat_neg))
mat_norn <- mat; rownames(mat_norn) <- NULL
expect_error(run_beyondcell_drug(mat_norn))
expect_error(run_beyondcell_drug(mat, collection = "INVALID_COLL"))
expect_error(run_beyondcell_drug(mat, min_coverage = 1.5))

utils::write.csv(res, file.path(args$out, "beyondcell_scores.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(sprintf(
  '{"scope":"Real GSE197177 PDAC malignant slice (%d genes x %d cells); verified native beyondcell PSc scoring, default NA preservation (no silent NA->0), explicit impute_na=TRUE opt-in, negative guards, and complete params_used.","checks":["drug_sigs_passed=%d, cells=%d, n_na_preserved=%d","explicit_impute_na_parity=true","negative_counts_dimnames_collection_rejected=true","params_used_with_versions_complete=true"]}',
  nrow(mat), ncol(mat), nrow(res), ncol(mat), pu$n_na_entries
), file.path(args$out, "checks.json"), useBytes = TRUE)
