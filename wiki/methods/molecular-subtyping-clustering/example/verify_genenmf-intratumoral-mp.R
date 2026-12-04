#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "genenmf_intratumoral_mp.R"))

expr_df <- utils::read.csv(file.path(args$example, "ptc_epi_genenmf_expr.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta_df <- utils::read.csv(file.path(args$example, "ptc_epi_genenmf_meta.csv"), stringsAsFactors = FALSE)
expr_mat <- as.matrix(expr_df[, -1, drop = FALSE])
rownames(expr_mat) <- as.character(expr_df$gene)

# Explicitly pass small-fixture k_grid=2:3, n_mp=3L, nfeatures=100L (production defaults stay 4:9, 6L, 2000L)
res <- run_genenmf_intratumoral_mp(
  expr_mat, meta_df,
  k_grid = 2:3, n_mp = 3L, nfeatures = 100L, min_confidence = 0.2, seed = 42L,
  max_genes = 50L, metric = "cosine"
)
pu <- res$params_used
stopifnot(
  all(res$preflight_ranks$rank_ok),
  nrow(res$metaprogram_genes) >= 3L,
  nrow(res$ucell_scores) == ncol(expr_mat),
  all(is.finite(as.matrix(res$ucell_scores[, -1, drop = FALSE]))),
  identical(pu$k_grid, 2:3),
  identical(pu$nfeatures_requested, 100L),
  pu$nfeatures_effective <= 100L,
  nzchar(pu$genenmf_version),
  nzchar(pu$ucell_version),
  nzchar(pu$seurat_version),
  nzchar(pu$estimator)
)

# Negative guards: negative value, NA/Inf value, k_grid exceeding donor rank, rownames/cell_col conflict
mat_neg <- expr_mat; mat_neg[1, 1] <- -0.5
expect_error(run_genenmf_intratumoral_mp(mat_neg, meta_df, k_grid = 2:3, n_mp = 3L, nfeatures = 100L))
mat_na <- expr_mat; mat_na[1, 1] <- NA_real_
expect_error(run_genenmf_intratumoral_mp(mat_na, meta_df, k_grid = 2:3, n_mp = 3L, nfeatures = 100L))
expect_error(run_genenmf_intratumoral_mp(expr_mat, meta_df, k_grid = 2:500, n_mp = 3L, nfeatures = 100L))
meta_conf <- meta_df; rownames(meta_conf) <- meta_df$cell_id; meta_conf$cell_id <- rev(meta_df$cell_id)
expect_error(run_genenmf_intratumoral_mp(expr_mat, meta_conf, k_grid = 2:3, n_mp = 3L, nfeatures = 100L))

utils::write.csv(res$preflight_ranks, file.path(args$out, "genenmf_rank_preflight.csv"), row.names = FALSE)
utils::write.csv(res$metaprogram_genes, file.path(args$out, "genenmf_mp_genes.csv"), row.names = FALSE)
utils::write.csv(res$ucell_scores, file.path(args$out, "genenmf_ucell_scores.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}

writeLines(sprintf(
  '{"scope":"Real pmc13788201 epithelial scRNA slice (%d genes x %d cells across %d donors; explicit k_grid=2:3/n_mp=3L/nfeatures=100L, prod defaults=4:9/6L/2000L); verified SVD rank preflight, native GeneNMF + UCell scoring, negative/NA/rank/key-conflict guards, and complete params_used.","checks":["donors=%d, min_matrix_rank=%d","metaprograms=%d, total_mp_genes=%d","ucell_scores_finite=true","neg_na_rank_keyconflict_rejected=true","params_used_with_versions_complete=true"]}',
  nrow(expr_mat), ncol(expr_mat), nrow(res$preflight_ranks),
  nrow(res$preflight_ranks), min(res$preflight_ranks$matrix_rank),
  length(unique(res$metaprogram_genes$metaprogram)), nrow(res$metaprogram_genes)
), file.path(args$out, "checks.json"), useBytes = TRUE)
