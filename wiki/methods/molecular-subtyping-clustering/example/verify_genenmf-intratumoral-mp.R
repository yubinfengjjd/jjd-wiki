#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "genenmf_intratumoral_mp.R"))

expr_df <- utils::read.csv(file.path(args$example, "ptc_epi_genenmf_expr.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta_df <- utils::read.csv(file.path(args$example, "ptc_epi_genenmf_meta.csv"), stringsAsFactors = FALSE)
expr_mat <- as.matrix(expr_df[, -1, drop = FALSE])
rownames(expr_mat) <- as.character(expr_df$gene)

res <- run_genenmf_intratumoral_mp(expr_mat, meta_df, k_grid = 2:3, n_mp = 3L, nfeatures = 100L, min_confidence = 0.2, seed = 42L)
stopifnot(all(res$preflight_ranks$rank_ok))
stopifnot(nrow(res$metaprogram_genes) >= 3L)
stopifnot(nrow(res$ucell_scores) == ncol(expr_mat))
score_mat <- as.matrix(res$ucell_scores[, -1, drop = FALSE])
stopifnot(all(is.finite(score_mat)))

utils::write.csv(res$preflight_ranks, file.path(args$out, "genenmf_rank_preflight.csv"), row.names = FALSE)
utils::write.csv(res$metaprogram_genes, file.path(args$out, "genenmf_mp_genes.csv"), row.names = FALSE)
utils::write.csv(res$ucell_scores, file.path(args$out, "genenmf_ucell_scores.csv"), row.names = FALSE)

writeLines(sprintf(
  '{"scope":"Real pmc13788201 epithelial scRNA slice (%d genes x %d cells across %d donors); verified SVD numerical matrix rank preflight, native GeneNMF::multiNMF + getMetaPrograms, and UCell signature scoring.","checks":["donors=%d, min_matrix_rank=%d","metaprograms=%d, total_mp_genes=%d","ucell_scores_finite=true"]}',
  nrow(expr_mat), ncol(expr_mat), nrow(res$preflight_ranks),
  nrow(res$preflight_ranks), min(res$preflight_ranks$matrix_rank),
  length(unique(res$metaprogram_genes$metaprogram)), nrow(res$metaprogram_genes)
), file.path(args$out, "checks.json"), useBytes = TRUE)
