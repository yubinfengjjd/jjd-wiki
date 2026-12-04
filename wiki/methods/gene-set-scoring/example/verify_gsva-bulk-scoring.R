#!/usr/bin/env Rscript
if (.Platform$OS.type == "windows" && requireNamespace("clusterProfiler", quietly = TRUE)) {
  invisible(loadNamespace("clusterProfiler"))
}
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "gsva_bulk_scoring.R"))

expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

df <- utils::read.csv(file.path(args$example, "tcga_paad_expr_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
mat <- as.matrix(df[, -1, drop = FALSE]); rownames(mat) <- df$gene
gs <- list(
  LMIC_sig = c("TSPAN1","NRP1","NRP2","VIM","FN1","HMGA2","TFF3","LGALS4","CEACAM6","FASN","ACACA"),
  EMT = c("VIM","FN1","CDH2","SNAI1","ZEB1","COL1A1","COL3A1","THBS1"),
  Stemness = c("EPCAM","CD44","MYC","SOX2","HES1","HMGA2","NRP1")
)

# Negative guards: invalid kcdf, NA in expr_mat, unnamed gene_sets, zero-overlap gene_sets
expect_error(run_gsva_bulk_scoring(mat, gs, kcdf = "invalid", min_size = 3L))
mat_na <- mat; mat_na[1, 1] <- NA_real_
expect_error(run_gsva_bulk_scoring(mat_na, gs, kcdf = "Gaussian", min_size = 3L))
expect_error(run_gsva_bulk_scoring(mat, unname(gs), kcdf = "Gaussian", min_size = 3L))
expect_error(run_gsva_bulk_scoring(mat, list(EMPTY = c("NO_GENE_A", "NO_GENE_B")), kcdf = "Gaussian", min_size = 1L))

res <- run_gsva_bulk_scoring(mat, gs, kcdf = "Gaussian", min_size = 3L)
stopifnot(nrow(res) == ncol(mat), ncol(res) == 4L, all(is.finite(as.matrix(res[, -1, drop = FALSE]))))
params <- attr(res, "params_used")
stopifnot(
  identical(params$kcdf, "Gaussian"),
  identical(params$min_size, 3L),
  identical(params$max_size, "Inf"),
  identical(params$max_diff, TRUE),
  identical(params$abs_ranking, FALSE),
  identical(params$n_genes, nrow(mat)),
  identical(params$n_samples, ncol(mat)),
  identical(params$n_sets_input, 3L),
  identical(params$n_sets_retained, 3L),
  length(params$dropped_gene_sets) == 0L,
  nzchar(params$gsva_version),
  nzchar(params$estimator)
)

# Verify dropped_gene_sets tracking & kcdf='none' branch
gs_with_drop <- c(gs, list(TOO_SMALL = c("VIM", "FN1")))
res_none <- run_gsva_bulk_scoring(mat, gs_with_drop, kcdf = "none", min_size = 5L)
params_none <- attr(res_none, "params_used")
stopifnot(
  nrow(res_none) == ncol(mat),
  all(is.finite(as.matrix(res_none[, -1, drop = FALSE]))),
  identical(params_none$kcdf, "none"),
  identical(params_none$min_size, 5L),
  identical(params_none$n_sets_input, 4L),
  identical(params_none$n_sets_retained, 3L),
  identical(params_none$dropped_gene_sets, "TOO_SMALL")
)

# MAJOR regression (#9): constant genes dropped internally by native GSVA ->
# final n_sets_retained & dropped_gene_sets MUST match ACTUAL GSVA output (NOT pre-GSVA count)!
set.seed(55L)
syn_g <- matrix(stats::rnorm(6L * 12L), nrow = 6L, ncol = 12L,
                dimnames = list(c("V1", "V2", "V3", "V4", "C1", "C2"), paste0("S", 1:12)))
syn_g["C1", ] <- 5.0
syn_g["C2", ] <- 3.0
gs_const <- list(SET_VAR = c("V1", "V2", "V3"), SET_CONST_DROP = c("V4", "C1", "C2"))
res_const <- suppressWarnings(run_gsva_bulk_scoring(syn_g, gs_const, kcdf = "Gaussian", min_size = 2L))
p_const <- attr(res_const, "params_used")
stopifnot(
  identical(p_const$n_sets_input, 2L),
  identical(p_const$n_sets_pre_gsva, 2L),
  identical(p_const$n_sets_retained, 1L),
  identical(ncol(res_const) - 1L, 1L),
  identical(p_const$dropped_by_gsva, "SET_CONST_DROP"),
  identical(p_const$dropped_gene_sets, "SET_CONST_DROP")
)

utils::write.csv(res, file.path(args$out, "gsva_bulk_scores.csv"), row.names = FALSE)
utils::write.csv(res_none, file.path(args$out, "gsva_bulk_scores_kcdf_none.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(params, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(
  sprintf(
    '{"scope":"Real TCGA-PAAD bulk expression slice (%d genes x %d samples); verified native GSVA kernel-density CDF estimator, dropped_gene_sets audit, kcdf=none branch, NA/unnamed/empty-set rejection, and complete params_used with GSVA version.","checks":["samples=%d, signatures=3","all_scores_finite=true","dropped_gene_sets_and_kcdf_none_verified=true","invalid_kcdf_na_unnamed_and_empty_sets_rejected=true","params_used_with_version_complete=true"]}',
    nrow(mat), ncol(mat), nrow(res)
  ),
  file.path(args$out, "checks.json"),
  useBytes = TRUE
)
