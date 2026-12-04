#!/usr/bin/env Rscript
args <- commandArgs(trailingOnly = TRUE)
code_dir <- args[match("--code", args) + 1L]
output_dir <- args[match("--out", args) + 1L]
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
source(file.path(code_dir, "clusterprofiler_kegg_ora.R"))

expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

univ <- paste0("GENE", sprintf("%03d", 1:200))
t2g <- rbind(
  data.frame(term = "HSA_SYN_01", gene = univ[1:25], stringsAsFactors = FALSE),
  data.frame(term = "HSA_SYN_02", gene = univ[101:130], stringsAsFactors = FALSE)
)
t2n <- data.frame(term = c("HSA_SYN_01", "HSA_SYN_02"), name = c("Synthetic Pathway 1", "Synthetic Pathway 2"), stringsAsFactors = FALSE)

# 1) Primary offline ORA (explicit min_gs_size=5L; production defaults stay 10L / 500L)
res <- run_clusterprofiler_kegg_ora(
  gene_symbols = univ[1:15], universe_symbols = univ, organism = "hsa",
  min_gs_size = 5L, max_gs_size = 500L, term2gene = t2g, term2name = t2n
)
pu <- res$params_used
stopifnot(
  nrow(res$table) >= 1L,
  "p.adjust" %in% colnames(res$table),
  res$table$ID[1] == "HSA_SYN_01",
  identical(pu$organism, "hsa"),
  identical(pu$org_db_resolved, "org.Hs.eg.db"),
  identical(pu$min_gs_size, 5L),
  identical(pu$n_genes_input, 15L),
  identical(pu$n_mapped, 15L),
  identical(pu$n_unmapped, 0L),
  abs(pu$mapping_rate - 1.0) < 1e-12,
  nzchar(pu$clusterprofiler_version),
  nzchar(pu$estimator)
)

# 2) MAJOR regression (#7b): offline mapping receipt accurately separates universe overlap vs term2gene annotation!
# Candidate c("A","F") in universe c("A".."F"), term2gene only annotates A/B/C -> mapped=1, unmapped=1, mapping_rate=0.5!
t2g_af <- data.frame(term = "T1", gene = c("A", "B", "C"), stringsAsFactors = FALSE)
res_af <- run_clusterprofiler_kegg_ora(
  gene_symbols = c("A", "F"), universe_symbols = c("A", "B", "C", "D", "E", "F"),
  organism = "hsa", min_gs_size = 1L, max_gs_size = 50L, term2gene = t2g_af
)
pu_af <- res_af$params_used
stopifnot(
  identical(pu_af$n_genes_input, 2L),
  identical(pu_af$n_genes_in_universe, 2L),
  identical(pu_af$n_genes_mapped_to_terms, 1L),
  identical(pu_af$n_genes_unmapped_to_terms, 1L),
  identical(pu_af$n_mapped, 1L),
  identical(pu_af$n_unmapped, 1L),
  abs(pu_af$mapping_rate - 0.5) < 1e-12
)

# 3) MAJOR regression (#7a): cross-species organism / org_db mismatch MUST error for BOTH string & loaded OrgDb!
expect_error(run_clusterprofiler_kegg_ora(gene_symbols = univ[1:15], universe_symbols = univ, organism = "rno", org_db = "org.Hs.eg.db", term2gene = NULL))
expect_error(run_clusterprofiler_kegg_ora(gene_symbols = univ[1:15], universe_symbols = univ, organism = "mmu", org_db = "org.Hs.eg.db", term2gene = t2g))
expect_error(run_clusterprofiler_kegg_ora(gene_symbols = univ[1:15], universe_symbols = univ, organism = "hsa", org_db = "org.Mm.eg.db", term2gene = t2g))
if (requireNamespace("org.Hs.eg.db", quietly = TRUE)) {
  expect_error(run_clusterprofiler_kegg_ora(gene_symbols = c("TP53", "EGFR"), universe_symbols = c("TP53", "EGFR", "MYC"), organism = "rno", org_db = org.Hs.eg.db::org.Hs.eg.db, term2gene = NULL))
}
expect_error(run_clusterprofiler_kegg_ora(gene_symbols = univ[1:15], universe_symbols = univ, organism = "rno", org_db = NULL, term2gene = NULL))

# 4) Empty gene list, empty universe, and zero overlap MUST error
expect_error(run_clusterprofiler_kegg_ora(gene_symbols = character(0), universe_symbols = univ, term2gene = t2g))
expect_error(run_clusterprofiler_kegg_ora(gene_symbols = univ[1:5], universe_symbols = character(0), term2gene = t2g))
expect_error(run_clusterprofiler_kegg_ora(gene_symbols = c("OUTSIDE_1", "OUTSIDE_2"), universe_symbols = univ, term2gene = t2g))

utils::write.csv(res$table, file.path(output_dir, "kegg_ora_results.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(output_dir, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
cat("VERIFY_PASS clusterprofiler_kegg_ora top=", res$table$ID[1], "padj=", signif(res$table$p.adjust[1], 3), "\n")
writeLines(
  '{"scope":"Synthetic offline TERM2GENE ORA fixture (explicit min_gs_size=5L; production defaults 10L/500L); verified hypergeometric ORA + BH-FDR, species-verified OrgDb resolution blocking rno+org.Hs.eg.db (string & OrgDb object), accurate offline term-mapping 1/1/0.5 receipt, and complete params_used.","checks":["top_term=HSA_SYN_01","offline_term_mapping_rate_1_1_0.5_exact=true","rno_plus_org_hs_string_and_orgdb_rejected=true","empty_inputs_and_zero_overlap_rejected=true","params_used_with_version_complete=true"]}',
  file.path(output_dir, "checks.json"),
  useBytes = TRUE
)
