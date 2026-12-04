#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "monocle3_principal_graph.R"))

RNGkind("Mersenne-Twister", "Inversion", "Rejection")
set.seed(42L)
nc <- 120L; ng <- 60L
t_true <- seq(0, 1, length.out = nc)
cnt <- matrix(stats::rpois(ng * nc, lambda = 3), nrow = ng, ncol = nc,
              dimnames = list(paste0("G", seq_len(ng)), paste0("SYN_C", seq_len(nc))))
cnt_sp <- Matrix::Matrix(cnt, sparse = TRUE)
umap <- cbind(UMAP_1 = t_true * 5 + stats::rnorm(nc, 0, 0.2), UMAP_2 = sin(t_true * pi) + stats::rnorm(nc, 0, 0.2))
rownames(umap) <- colnames(cnt)
cmeta <- data.frame(cell_type = ifelse(t_true < 0.25, "Root", "Branch"), row.names = colnames(cnt), stringsAsFactors = FALSE)

res <- run_monocle3_principal_graph(cnt_sp, cmeta, umap, root_col = "cell_type", root_value = "Root", seed = 42L)
pu <- res$params_used
stopifnot(
  inherits(res$cds, "cell_data_set"),
  nrow(res$pseudotime_df) == nc,
  all(is.finite(res$pseudotime_df$pseudotime)),
  identical(pu$root_rule, "explicit_root_value"),
  isTRUE(pu$input_was_sparse),
  isTRUE(pu$sparse_preserved),
  nzchar(pu$monocle3_version),
  nzchar(pu$igraph_version),
  nzchar(pu$matrix_version),
  nzchar(pu$estimator)
)

# 3-way shuffled cell_meta + shuffled umap_coords MUST produce identical pseudotime!
rev_idx <- rev(seq_len(nc))
res_shuf <- run_monocle3_principal_graph(
  cnt_sp, cmeta[rev_idx, , drop = FALSE], umap[rev_idx, , drop = FALSE],
  root_col = "cell_type", root_value = "Root", seed = 42L
)
stopifnot(
  identical(res$root_pr_node, res_shuf$root_pr_node),
  max(abs(res$pseudotime_df$pseudotime - res_shuf$pseudotime_df$pseudotime)) < 1e-12
)

# Explicit opt-in for arbitrary first vertex root when root_value=NULL
res_arb <- run_monocle3_principal_graph(cnt_sp, cmeta, umap, root_value = NULL, allow_arbitrary_first_vertex_root = TRUE, seed = 42L)
stopifnot(identical(res_arb$params_used$root_rule, "arbitrary_first_vertex_opt_in"))

# Negative guards: misspelled root_value, missing root_col, NULL root_value without opt-in, mismatched umap rownames, meta conflict, negative counts
expect_error(run_monocle3_principal_graph(cnt_sp, cmeta, umap, root_col = "cell_type", root_value = "TYPO_ROOT"))
expect_error(run_monocle3_principal_graph(cnt_sp, cmeta, umap, root_col = "ABSENT_COL", root_value = "Root"))
expect_error(run_monocle3_principal_graph(cnt_sp, cmeta, umap, root_value = NULL))
umap_bad <- umap; rownames(umap_bad)[1] <- "WRONG_CELL"
expect_error(run_monocle3_principal_graph(cnt_sp, cmeta, umap_bad, root_col = "cell_type", root_value = "Root"))
cmeta_conf <- cmeta; cmeta_conf$cell_id <- rev(rownames(cmeta))
expect_error(run_monocle3_principal_graph(cnt_sp, cmeta_conf, umap, root_col = "cell_type", root_value = "Root"))
cnt_neg <- cnt_sp; cnt_neg@x[1] <- -1
expect_error(run_monocle3_principal_graph(cnt_neg, cmeta, umap, root_col = "cell_type", root_value = "Root"))

utils::write.csv(res$pseudotime_df, file.path(args$out, "monocle3_pseudotime.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(sprintf(
  '{"scope":"Synthetic 120-cell sparse Monocle3 fixture; verified 3-way symmetric cell_id alignment across counts/meta/UMAP, explicit root_value enforcement (forbids silent V(g)[1] fallback), negative guards, and complete params_used.","checks":["n_cells=%d, root_pr_node=%s, root_rule=%s","shuffled_3way_alignment_parity=true","absent_root_null_root_umap_mismatch_neg_rejected=true","params_used_with_versions_complete=true"]}',
  nc, res$root_pr_node, pu$root_rule
), file.path(args$out, "checks.json"), useBytes = TRUE)
