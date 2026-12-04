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

# Explicitly pass small-fixture d=10L (production default stays 20L)
res <- run_scdist_perturbation_distance(expr_mat, meta_df, d = 10L, top_n_genes = 15L, seed = 42L)
pu <- res$params_used
stopifnot(
  nrow(res$summary) >= 2L,
  all(is.finite(res$summary$Dist)),
  all(res$summary$Dist >= 0),
  all(is.finite(res$summary$padj_BH)),
  identical(pu$d, 10L),
  isFALSE(pu$fixed_only_fallback_used),
  nzchar(pu$scdist_version),
  nzchar(pu$estimator)
)

# Negative guards:
# 1) Missing declared random_col MUST error (never silently downgrade to fixed-only)
expect_error(run_scdist_perturbation_distance(expr_mat, meta_df, random_col = "NONEXISTENT_DONOR", d = 10L))
# 2) Failing random-effects fit (single constant donor) MUST error when allow_fixed_only_fallback=FALSE,
#    and succeed with explicit warning receipt when allow_fixed_only_fallback=TRUE
meta_const_re <- meta_df
meta_const_re$const_donor <- "ONLY_ONE_DONOR"
expect_error(run_scdist_perturbation_distance(expr_mat, meta_const_re, random_col = "const_donor", d = 10L, allow_fixed_only_fallback = FALSE))
res_fb <- run_scdist_perturbation_distance(expr_mat, meta_const_re, random_col = "const_donor", d = 10L, allow_fixed_only_fallback = TRUE)
stopifnot(
  isTRUE(res_fb$params_used$fixed_only_fallback_used),
  identical(res_fb$model_mode, "random=none_explicit_fallback"),
  nzchar(res_fb$params_used$random_effect_error_msg)
)
# 3) Explicit rownames vs cell_col conflict & non-finite expr MUST error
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
  '{"scope":"Real pmc13788201 tumor scRNA slice (%d genes x %d cells across %d celltypes, 3 donors; explicit d=10L, production default 20L); verified native scDist perturbation distance, missing random_col hard stop, refusal of silent fixed-only fallback vs explicit opt-in receipt, key-conflict & NA rejection, and complete params_used.","checks":["celltypes=%d, model_mode=%s","donor_collinear_warning=%s","dist_finite_non_negative=true, top_genes_rows=%d","missing_random_col_and_silent_fallback_rejected=true","explicit_fallback_warning_receipt_verified=true","params_used_with_version_complete=true"]}',
  nrow(expr_mat), ncol(expr_mat), nrow(res$summary),
  nrow(res$summary), res$model_mode, tolower(as.character(res$donor_collinear_warning)),
  nrow(res$top_genes)
), file.path(args$out, "checks.json"), useBytes = TRUE)
