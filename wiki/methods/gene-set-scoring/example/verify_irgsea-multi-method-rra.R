#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "irgsea_multi_method_rra.R"))

expr_df <- utils::read.csv(file.path(args$example, "ptc_epi_irgsea_counts.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta_df <- utils::read.csv(file.path(args$example, "ptc_epi_irgsea_meta.csv"), stringsAsFactors = FALSE)
gsets <- jsonlite::read_json(file.path(args$example, "ptc_epi_irgsea_genesets.json"), simplifyVector = TRUE)
cts <- as.matrix(expr_df[, -1, drop = FALSE])
rownames(cts) <- as.character(expr_df$gene)
cts_sp <- Matrix::Matrix(cts, sparse = TRUE)

# 1. Hallmark 6-method mode (including JASMINE), passing explicit min_cells=3L/min_genes_per_set=3L (prod defaults 10L/5L)
res6 <- run_irgsea_multi_method_rra(
  cts_sp, meta_df, gsets,
  group_col = "celltype",
  methods = c("AUCell", "UCell", "singscore", "ssgsea", "JASMINE", "AddModuleScore"),
  stratum_label = "hallmark_6method",
  min_cells = 3L,
  min_genes_per_set = 3L,
  seed = 42L
)
pu6 <- res6$params_used
stopifnot(
  nrow(res6$rra_table) > 0L,
  all(c("Name", "pvalue", "padj_BH", "direction", "cluster") %in% colnames(res6$rra_table)),
  all(is.finite(res6$rra_table$padj_BH) & res6$rra_table$padj_BH >= 0 & res6$rra_table$padj_BH <= 1),
  all(res6$rra_table$direction %in% c("up", "down")),
  isTRUE(pu6$input_was_sparse),
  isTRUE(pu6$sparse_preserved),
  identical(pu6$min_cells, 3L),
  identical(pu6$min_genes_per_set, 3L),
  nzchar(pu6$irgsea_version),
  nzchar(pu6$seurat_version),
  nzchar(pu6$estimator)
)

# 2. CancerSEA 5-method mode (without JASMINE)
res5 <- run_irgsea_multi_method_rra(
  cts_sp, meta_df, gsets,
  group_col = "celltype",
  methods = c("AUCell", "UCell", "singscore", "ssgsea", "AddModuleScore"),
  stratum_label = "cancersea_5method",
  min_cells = 3L,
  min_genes_per_set = 3L,
  seed = 42L
)
stopifnot(nrow(res5$rra_table) > 0L, all(is.finite(res5$rra_table$padj_BH)))

# 3. Negative guards: negative sparse counts, missing group_col, rownames/cell_id conflict, invalid kcdf, <2 valid sets
cts_neg <- cts_sp; cts_neg@x[1] <- -1
expect_error(run_irgsea_multi_method_rra(cts_neg, meta_df, gsets, min_cells = 3L, min_genes_per_set = 3L))
expect_error(run_irgsea_multi_method_rra(cts_sp, meta_df, gsets, group_col = "ABSENT_COL", min_cells = 3L, min_genes_per_set = 3L))
meta_conf <- meta_df; rownames(meta_conf) <- meta_df$cell_id; meta_conf$cell_id <- rev(meta_df$cell_id)
expect_error(run_irgsea_multi_method_rra(cts_sp, meta_conf, gsets, min_cells = 3L, min_genes_per_set = 3L))
expect_error(run_irgsea_multi_method_rra(cts_sp, meta_df, gsets, kcdf = "BadKernel", min_cells = 3L, min_genes_per_set = 3L))
expect_error(run_irgsea_multi_method_rra(cts_sp, meta_df, list(S1 = c("NO_GENE_A"), S2 = c("NO_GENE_B")), min_cells = 3L, min_genes_per_set = 3L))

utils::write.csv(res6$rra_table, file.path(args$out, "irgsea_rra_6method.csv"), row.names = FALSE)
utils::write.csv(res5$rra_table, file.path(args$out, "irgsea_rra_5method.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu6, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}

n_up6 <- sum(res6$rra_table$direction == "up")
n_dn6 <- sum(res6$rra_table$direction == "down")
writeLines(sprintf(
  '{"scope":"Real pmc13788201 epithelial scRNA sparse slice (%d genes x %d cells across %d subtypes, %d MSigDB Hallmark sets; explicit min_cells=3L/min_genes_per_set=3L, prod defaults=10L/5L); verified sparse preservation, 6-method & 5-method irGSEA RRA, negative guards, and complete params_used.","checks":["mode6_rra_rows=%d (up=%d, down=%d)","mode5_rra_rows=%d","sparse_preserved=true, padj_BH_finite_0_1=true","neg_counts_missing_group_keyconflict_kcdf_rejected=true","params_used_with_versions_complete=true"]}',
  nrow(cts_sp), ncol(cts_sp), res6$n_groups, res6$n_gene_sets,
  nrow(res6$rra_table), n_up6, n_dn6, nrow(res5$rra_table)
), file.path(args$out, "checks.json"), useBytes = TRUE)
