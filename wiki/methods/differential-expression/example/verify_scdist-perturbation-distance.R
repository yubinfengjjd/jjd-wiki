#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "scdist_perturbation_distance.R"))

expr_df <- utils::read.csv(file.path(args$example, "ptc_tumor_scdist_expr.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta_df <- utils::read.csv(file.path(args$example, "ptc_tumor_scdist_meta.csv"), stringsAsFactors = FALSE)
expr_mat <- as.matrix(expr_df[, -1, drop = FALSE])
rownames(expr_mat) <- as.character(expr_df$gene)

# 1) Primary run + determinism repeat check (explicit d=10L; production default stays 20L)
res <- run_scdist_perturbation_distance(expr_mat, meta_df, d = 10L, top_n_genes = 15L, seed = 42L)
res_rep <- run_scdist_perturbation_distance(expr_mat, meta_df, d = 10L, top_n_genes = 15L, seed = 42L)
pu <- res$params_used
stopifnot(
  nrow(res$summary) >= 2L,
  all(res$summary$status == "estimated"),
  all(is.finite(res$summary$Dist)),
  all(res$summary$Dist >= 0),
  all(is.finite(res$summary$padj_BH)),
  identical(res$summary, res_rep$summary),
  identical(res$top_genes, res_rep$top_genes),
  identical(pu$d, 10L),
  identical(pu$n_cell_types_requested, pu$n_cell_types_estimated),
  identical(pu$n_cell_types_unestimable, 0L),
  isFALSE(pu$fixed_only_fallback_used),
  nzchar(pu$scdist_version),
  nzchar(pu$estimator)
)

# 2) MAJOR regression (#6): partial cell-type random-effect failure ('good' with 3 donors/arm + 'one_donor' with 1 donor total)
# Default partial_failure_policy='error' MUST error naming 'one_donor'; 'record_unestimable' retains BOTH rows & full denominator!
set.seed(101L)
ng_p <- 40L; nc_good <- 60L; nc_one <- 30L
mat_p <- matrix(stats::rnorm(ng_p * (nc_good + nc_one), mean = 1, sd = 0.5), nrow = ng_p, ncol = nc_good + nc_one,
                dimnames = list(paste0("PG", seq_len(ng_p)), paste0("PC_", seq_len(nc_good + nc_one))))
meta_p <- data.frame(
  cell_id = colnames(mat_p),
  celltype = c(rep("good", nc_good), rep("one_donor", nc_one)),
  condition = c(rep("Ctrl", nc_good / 2L), rep("Treat", nc_good / 2L), rep("Ctrl", nc_one / 2L), rep("Treat", nc_one / 2L)),
  donor_id = c(
    rep(c("D1", "D2", "D3"), length.out = nc_good / 2L),
    rep(c("D4", "D5", "D6"), length.out = nc_good / 2L),
    rep("D_SOLO", nc_one)
  ),
  stringsAsFactors = FALSE
)
err_pf <- expect_error(run_scdist_perturbation_distance(mat_p, meta_p, d = 5L, top_n_genes = 10L, seed = 42L))
stopifnot(grepl("one_donor", conditionMessage(err_pf), fixed = TRUE))

res_pf <- run_scdist_perturbation_distance(
  mat_p, meta_p, d = 5L, top_n_genes = 10L, seed = 42L,
  partial_failure_policy = "record_unestimable"
)
pu_pf <- res_pf$params_used
row_good <- res_pf$summary[res_pf$summary$celltype == "good", , drop = FALSE]
row_one  <- res_pf$summary[res_pf$summary$celltype == "one_donor", , drop = FALSE]
stopifnot(
  nrow(res_pf$summary) == 2L,
  identical(row_good$status, "estimated"), is.finite(row_good$`Dist.`),
  identical(row_one$status, "unestimable"), is.na(row_one$`Dist.`), nzchar(row_one$unestimable_reason),
  identical(pu_pf$n_cell_types_requested, 2L),
  identical(pu_pf$n_cell_types_estimated, 1L),
  identical(pu_pf$n_cell_types_unestimable, 1L),
  identical(pu_pf$unestimable_cell_types, "one_donor"),
  isFALSE(pu_pf$fixed_only_fallback_used)
)

# 3) Negative guards: missing random_col, failing all-cluster random effect (no silent fallback vs explicit opt-in), key conflict, NA
expect_error(run_scdist_perturbation_distance(expr_mat, meta_df, random_col = "NONEXISTENT_DONOR", d = 10L))
meta_const_re <- meta_df
meta_const_re$const_donor <- "ONLY_ONE_DONOR"
expect_error(run_scdist_perturbation_distance(expr_mat, meta_const_re, random_col = "const_donor", d = 10L, allow_fixed_only_fallback = FALSE))
res_fb <- run_scdist_perturbation_distance(expr_mat, meta_const_re, random_col = "const_donor", d = 10L, allow_fixed_only_fallback = TRUE)
stopifnot(
  isTRUE(res_fb$params_used$fixed_only_fallback_used),
  identical(res_fb$model_mode, "random=none_explicit_fallback"),
  nzchar(res_fb$params_used$random_effect_error_msg)
)
meta_conf <- meta_df; rownames(meta_conf) <- meta_df$cell_id; meta_conf$cell_id <- rev(meta_df$cell_id)
expect_error(run_scdist_perturbation_distance(expr_mat, meta_conf, d = 10L))
expr_na <- expr_mat; expr_na[1, 1] <- NA_real_
expect_error(run_scdist_perturbation_distance(expr_na, meta_df, d = 10L))

utils::write.csv(res$summary, file.path(args$out, "scdist_summary.csv"), row.names = FALSE)
utils::write.csv(res$top_genes, file.path(args$out, "scdist_top_genes.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}

writeLines(sprintf(
  '{"scope":"Real pmc13788201 tumor scRNA slice (%d genes x %d cells across %d celltypes, 3 donors; explicit d=10L, production default 20L); verified deterministic scDist perturbation distance, partial_failure_policy (error vs record_unestimable preventing silent celltype drop), missing random_col & silent-fallback rejection, key-conflict & NA rejection, and complete params_used.","checks":["celltypes=%d, model_mode=%s","donor_collinear_warning=%s","deterministic_repeat_identical=true","partial_failure_error_and_record_unestimable_verified=true","missing_random_col_and_silent_fallback_rejected=true","dist_finite_non_negative=true, top_genes_rows=%d","params_used_with_version_complete=true"]}',
  nrow(expr_mat), ncol(expr_mat), nrow(res$summary),
  nrow(res$summary), res$model_mode, tolower(as.character(res$donor_collinear_warning)),
  nrow(res$top_genes)
), file.path(args$out, "checks.json"), useBytes = TRUE)
