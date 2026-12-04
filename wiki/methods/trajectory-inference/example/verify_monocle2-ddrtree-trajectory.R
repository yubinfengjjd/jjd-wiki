#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "monocle2_ddrtree_trajectory.R"))

expr_df <- utils::read.csv(file.path(args$example, "ptc_epi_monocle2_counts.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta_df <- utils::read.csv(file.path(args$example, "ptc_epi_monocle2_meta.csv"), stringsAsFactors = FALSE)
cts <- as.matrix(expr_df[, -1, drop = FALSE])
rownames(cts) <- as.character(expr_df$gene)
cts_sp <- Matrix::Matrix(cts, sparse = TRUE)

root_sub <- if ("nTFCs" %in% meta_df$subtype) "nTFCs" else NULL
# Explicitly pass small-fixture min_cells_per_gene=5L, n_order_genes=150L (prod defaults stay 10L / 1000L)
res <- run_monocle2_ddrtree_trajectory(
  cts_sp, meta_df,
  subtype_col = "subtype",
  potency_col = "CytoTRACE2_Score",
  prefer_root_subtype = root_sub,
  min_cells_per_gene = 5L,
  n_order_genes = 150L,
  seed = 42L
)
pu <- res$params_used
stopifnot(
  inherits(res$cds, "CellDataSet"),
  nrow(res$trajectory) == ncol(cts_sp),
  all(is.finite(res$trajectory$Pseudotime)),
  min(res$trajectory$Pseudotime) >= 0,
  max(res$trajectory$Pseudotime) > 0,
  isTRUE(pu$input_was_sparse),
  isTRUE(pu$sparse_preserved),
  identical(pu$min_cells_per_gene, 5L),
  identical(pu$n_order_genes_requested, 150L),
  nzchar(pu$monocle_version),
  nzchar(pu$ddrtree_version),
  nzchar(pu$igraph_version),
  nzchar(pu$estimator)
)

# Negative guards: absent prefer_root_subtype MUST error (no silent fallback), missing both root & potency, negative sparse counts, rownames/cell_id conflict
expect_error(run_monocle2_ddrtree_trajectory(cts_sp, meta_df, prefer_root_subtype = "ABSENT_SUBTYPE", min_cells_per_gene = 5L, n_order_genes = 150L))
expect_error(run_monocle2_ddrtree_trajectory(cts_sp, meta_df, prefer_root_subtype = NULL, potency_col = "ABSENT_POT", min_cells_per_gene = 5L, n_order_genes = 150L))
cts_neg <- cts_sp; cts_neg@x[1] <- -1
expect_error(run_monocle2_ddrtree_trajectory(cts_neg, meta_df, prefer_root_subtype = root_sub, min_cells_per_gene = 5L, n_order_genes = 150L))
meta_conf <- meta_df; rownames(meta_conf) <- meta_df$cell_id; meta_conf$cell_id <- rev(meta_df$cell_id)
expect_error(run_monocle2_ddrtree_trajectory(cts_sp, meta_conf, prefer_root_subtype = root_sub, min_cells_per_gene = 5L, n_order_genes = 150L))

# Verify native CellDataSet RDS round-trip persistence in a temp file (avoids non-deterministic S4 pointer bytes in output_sha256)
tmp_rds <- tempfile(fileext = ".rds")
on.exit(unlink(tmp_rds), add = TRUE)
saveRDS(res$cds, tmp_rds)
cds_rt <- readRDS(tmp_rds)
stopifnot(
  inherits(cds_rt, "CellDataSet"),
  identical(as.numeric(Biobase::pData(cds_rt)$Pseudotime), as.numeric(Biobase::pData(res$cds)$Pseudotime))
)

utils::write.csv(res$trajectory, file.path(args$out, "monocle2_trajectory.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}

writeLines(sprintf(
  '{"scope":"Real pmc13788201 epithelial scRNA sparse slice (%d genes x %d cells; explicit min_cells_per_gene=5L/n_order_genes=150L, prod defaults=10L/1000L); verified sparse preservation, native monocle 2 DDRTree + objective rooting (%s -> State %s), absent prefer_root_subtype refusal, and complete params_used.","checks":["n_cells=%d, n_states=%d, root_state=%s","pseudotime_finite_non_negative=true, max_pt=%.4f","sparse_preserved=true, absent_root_and_neg_guards_rejected=true","params_used_with_versions_complete=true"]}',
  nrow(cts_sp), ncol(cts_sp), res$root_rule, res$root_state,
  res$n_cells, res$n_states, res$root_state, max(res$trajectory$Pseudotime)
), file.path(args$out, "checks.json"), useBytes = TRUE)
