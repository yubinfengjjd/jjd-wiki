#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "mgcv_gam_pseudotime_smooth.R"))

RNGkind("Mersenne-Twister", "Inversion", "Rejection")
set.seed(42L)
nc <- 100L
pt <- seq(0, 10, length.out = nc)
expr <- rbind(
  ACTA2 = sin(pt / 2) + stats::rnorm(nc, 0, 0.15),
  RGS5  = cos(pt / 2) + stats::rnorm(nc, 0, 0.15)
)
colnames(expr) <- paste0("SYN_C", seq_len(nc))
names(pt) <- colnames(expr)

res <- run_mgcv_gam_pseudotime_smooth(expr, pt, genes = c("ACTA2", "RGS5"), n_grid = 50L, k_basis = 6L)
pu <- res$params_used
stopifnot(
  nrow(res$curves) == 100L,
  all(c("gene", "pseudotime", "fitted_expr", "ci_low", "ci_high", "gam_p") %in% colnames(res$curves)),
  all(vapply(res$fits, inherits, logical(1), "gam")),
  identical(pu$pseudotime_alignment, "named_cell_id"),
  identical(pu$method, "REML"),
  identical(pu$bs, "cs"),
  identical(pu$n_genes_fitted, 2L),
  nzchar(pu$mgcv_version),
  nzchar(pu$estimator)
)

# Shuffled named pseudotime MUST align identically to ordered pseudotime
res_shuf <- run_mgcv_gam_pseudotime_smooth(expr, rev(pt), genes = c("ACTA2", "RGS5"), n_grid = 50L, k_basis = 6L)
stopifnot(max(abs(res$curves$fitted_expr - res_shuf$curves$fitted_expr)) < 1e-12)

# Explicit missing_gene_policy='drop' logs missing_genes honestly
res_drop <- run_mgcv_gam_pseudotime_smooth(expr, pt, genes = c("ACTA2", "MISSING_G"), n_grid = 50L, missing_gene_policy = "drop")
stopifnot(identical(res_drop$params_used$missing_genes, "MISSING_G"), identical(res_drop$params_used$n_genes_fitted, 1L))

# Negative guards: missing gene under default 'error', broken named pt, length mismatch, non-finite expr, bad conf_level
expect_error(run_mgcv_gam_pseudotime_smooth(expr, pt, genes = c("ACTA2", "MISSING_G"), n_grid = 50L))
pt_broken <- pt[-1L]
expect_error(run_mgcv_gam_pseudotime_smooth(expr, pt_broken, genes = c("ACTA2"), n_grid = 50L))
expect_error(run_mgcv_gam_pseudotime_smooth(expr, unname(pt[-1L]), genes = c("ACTA2"), n_grid = 50L))
expr_na <- expr; expr_na[1, 1] <- NA_real_
expect_error(run_mgcv_gam_pseudotime_smooth(expr_na, pt, genes = c("ACTA2"), n_grid = 50L))
expect_error(run_mgcv_gam_pseudotime_smooth(expr, pt, genes = c("ACTA2"), conf_level = 1.2))

utils::write.csv(res$curves, file.path(args$out, "gam_curves.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(sprintf(
  '{"scope":"Synthetic 100-cell pseudotime fixture; verified named pseudotime alignment parity, REML/cs GAM smoothing, missing_gene_policy error/drop, negative guards, and complete params_used.","checks":["rows=%d, genes_fitted=%d","shuffled_named_pt_parity=true","missing_gene_broken_pt_na_rejected=true","params_used_with_versions_complete=true"]}',
  nrow(res$curves), pu$n_genes_fitted
), file.path(args$out, "checks.json"), useBytes = TRUE)
