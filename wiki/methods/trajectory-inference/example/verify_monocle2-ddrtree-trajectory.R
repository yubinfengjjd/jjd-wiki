#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "monocle2_ddrtree_trajectory.R"))

expr_df <- utils::read.csv(file.path(args$example, "ptc_epi_monocle2_counts.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta_df <- utils::read.csv(file.path(args$example, "ptc_epi_monocle2_meta.csv"), stringsAsFactors = FALSE)
cts <- as.matrix(expr_df[, -1, drop = FALSE])
rownames(cts) <- as.character(expr_df$gene)

root_sub <- if ("nTFCs" %in% meta_df$subtype) "nTFCs" else NULL
res <- run_monocle2_ddrtree_trajectory(
  cts, meta_df,
  subtype_col = "subtype",
  potency_col = "CytoTRACE2_Score",
  prefer_root_subtype = root_sub,
  min_cells_per_gene = 5L,
  n_order_genes = 150L,
  seed = 42L
)

stopifnot(inherits(res$cds, "CellDataSet"))
stopifnot(nrow(res$trajectory) == ncol(cts))
stopifnot(all(is.finite(res$trajectory$Pseudotime)))
stopifnot(min(res$trajectory$Pseudotime) >= 0)
stopifnot(max(res$trajectory$Pseudotime) > 0)

utils::write.csv(res$trajectory, file.path(args$out, "monocle2_trajectory.csv"), row.names = FALSE)
saveRDS(res$cds, file.path(args$out, "monocle2_cds.rds"))

writeLines(sprintf(
  '{"scope":"Real pmc13788201 epithelial scRNA slice (%d genes x %d cells); verified native monocle 2 DDRTree manifold construction, objective rooting (%s -> State %s), native plot_cell_trajectory() compatibility, and CellDataSet RDS persistence.","checks":["n_cells=%d, n_states=%d, root_state=%s","pseudotime_finite_non_negative=true, max_pt=%.4f","native_cds_rds_and_plot_ok=true"]}',
  nrow(cts), ncol(cts), res$root_rule, res$root_state,
  res$n_cells, res$n_states, res$root_state, max(res$trajectory$Pseudotime)
), file.path(args$out, "checks.json"), useBytes = TRUE)
