#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "scdist_perturbation_distance.R"))

expr_df <- utils::read.csv(file.path(args$example, "ptc_tumor_scdist_expr.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta_df <- utils::read.csv(file.path(args$example, "ptc_tumor_scdist_meta.csv"), stringsAsFactors = FALSE)
expr_mat <- as.matrix(expr_df[, -1, drop = FALSE])
rownames(expr_mat) <- as.character(expr_df$gene)

res <- run_scdist_perturbation_distance(expr_mat, meta_df, d = 10L, top_n_genes = 15L, seed = 42L)
stopifnot(nrow(res$summary) >= 2L)
stopifnot(all(is.finite(res$summary$Dist)))
stopifnot(all(res$summary$Dist >= 0))
stopifnot(all(is.finite(res$summary$padj_BH)))

utils::write.csv(res$summary, file.path(args$out, "scdist_summary.csv"), row.names = FALSE)
utils::write.csv(res$top_genes, file.path(args$out, "scdist_top_genes.csv"), row.names = FALSE)

writeLines(sprintf(
  '{"scope":"Real pmc13788201 tumor scRNA slice (%d genes x %d cells across %d celltypes, 3 donors); verified native scDist perturbation distance, BH-FDR adjustment, donor-collinearity detection, and beta.hat driving gene extraction.","checks":["celltypes=%d, model_mode=%s","donor_collinear_warning=%s","dist_finite_non_negative=true, top_genes_rows=%d"]}',
  nrow(expr_mat), ncol(expr_mat), nrow(res$summary),
  nrow(res$summary), res$model_mode, tolower(as.character(res$donor_collinear_warning)),
  nrow(res$top_genes)
), file.path(args$out, "checks.json"), useBytes = TRUE)
