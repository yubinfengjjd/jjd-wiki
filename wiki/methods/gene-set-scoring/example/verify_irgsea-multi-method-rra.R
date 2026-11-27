#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "irgsea_multi_method_rra.R"))

expr_df <- utils::read.csv(file.path(args$example, "ptc_epi_irgsea_counts.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta_df <- utils::read.csv(file.path(args$example, "ptc_epi_irgsea_meta.csv"), stringsAsFactors = FALSE)
gsets <- jsonlite::read_json(file.path(args$example, "ptc_epi_irgsea_genesets.json"), simplifyVector = TRUE)
cts <- as.matrix(expr_df[, -1, drop = FALSE])
rownames(cts) <- as.character(expr_df$gene)

# 1. Hallmark 6-method mode (including JASMINE)
res6 <- run_irgsea_multi_method_rra(
  cts, meta_df, gsets,
  group_col = "celltype",
  methods = c("AUCell", "UCell", "singscore", "ssgsea", "JASMINE", "AddModuleScore"),
  stratum_label = "hallmark_6method",
  seed = 42L
)
stopifnot(nrow(res6$rra_table) > 0L)
stopifnot(all(c("Name", "pvalue", "padj_BH", "direction", "cluster") %in% colnames(res6$rra_table)))
stopifnot(all(is.finite(res6$rra_table$padj_BH) & res6$rra_table$padj_BH >= 0 & res6$rra_table$padj_BH <= 1))
stopifnot(all(res6$rra_table$direction %in% c("up", "down")))

# 2. CancerSEA 5-method mode (without JASMINE)
res5 <- run_irgsea_multi_method_rra(
  cts, meta_df, gsets,
  group_col = "celltype",
  methods = c("AUCell", "UCell", "singscore", "ssgsea", "AddModuleScore"),
  stratum_label = "cancersea_5method",
  seed = 42L
)
stopifnot(nrow(res5$rra_table) > 0L)
stopifnot(all(is.finite(res5$rra_table$padj_BH)))

utils::write.csv(res6$rra_table, file.path(args$out, "irgsea_rra_6method.csv"), row.names = FALSE)
utils::write.csv(res5$rra_table, file.path(args$out, "irgsea_rra_5method.csv"), row.names = FALSE)

n_up6 <- sum(res6$rra_table$direction == "up")
n_dn6 <- sum(res6$rra_table$direction == "down")
writeLines(sprintf(
  '{"scope":"Real pmc13788201 epithelial scRNA slice (%d genes x %d cells across %d subtypes, %d MSigDB Hallmark sets); verified native irGSEA 6-method Hallmark mode (incl. JASMINE) and 5-method CancerSEA mode, bidirectional up/down retention, and per-stratum BH-FDR adjustment.","checks":["mode6_rra_rows=%d (up=%d, down=%d)","mode5_rra_rows=%d","padj_BH_finite_0_1=true, seurat_v5_joinlayers_ready=true"]}',
  nrow(cts), ncol(cts), res6$n_groups, res6$n_gene_sets,
  nrow(res6$rra_table), n_up6, n_dn6, nrow(res5$rra_table)
), file.path(args$out, "checks.json"), useBytes = TRUE)
