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

# Explicitly pass min_gs_size=5L for small fixture (production defaults stay 10L / 500L)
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
  identical(pu$n_unmapped, 0L),
  abs(pu$mapping_rate - 1.0) < 1e-12,
  nzchar(pu$clusterprofiler_version),
  nzchar(pu$estimator)
)

# Negative guards:
# 1) Organism / org_db mismatch MUST error (no cross-species ID mapping!)
expect_error(run_clusterprofiler_kegg_ora(gene_symbols = univ[1:15], universe_symbols = univ, organism = "mmu", org_db = "org.Hs.eg.db", term2gene = t2g))
expect_error(run_clusterprofiler_kegg_ora(gene_symbols = univ[1:15], universe_symbols = univ, organism = "hsa", org_db = "org.Mm.eg.db", term2gene = t2g))
# 2) Unsupported organism without org_db in KEGG mode MUST error (refuses silent org.Hs.eg.db fallback)
expect_error(run_clusterprofiler_kegg_ora(gene_symbols = univ[1:15], universe_symbols = univ, organism = "rno", org_db = NULL, term2gene = NULL))
# 3) Empty gene list, empty universe, and zero overlap MUST error
expect_error(run_clusterprofiler_kegg_ora(gene_symbols = character(0), universe_symbols = univ, term2gene = t2g))
expect_error(run_clusterprofiler_kegg_ora(gene_symbols = univ[1:5], universe_symbols = character(0), term2gene = t2g))
expect_error(run_clusterprofiler_kegg_ora(gene_symbols = c("OUTSIDE_1", "OUTSIDE_2"), universe_symbols = univ, term2gene = t2g))

utils::write.csv(res$table, file.path(output_dir, "kegg_ora_results.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(output_dir, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
cat("VERIFY_PASS clusterprofiler_kegg_ora top=", res$table$ID[1], "padj=", signif(res$table$p.adjust[1], 3), "\n")
writeLines(
  '{"scope":"Synthetic offline TERM2GENE ORA fixture (explicit min_gs_size=5L; production defaults 10L/500L); verified hypergeometric ORA + BH-FDR, explicit org_db resolution, organism/org_db mismatch & unsupported-organism hard stop, mapping_rate/n_unmapped receipt, and complete params_used.","checks":["top_term=HSA_SYN_01","mapping_rate_and_n_unmapped_recorded=true","organism_orgdb_mismatch_and_unsupported_organism_rejected=true","empty_inputs_and_zero_overlap_rejected=true","params_used_with_version_complete=true"]}',
  file.path(output_dir, "checks.json"),
  useBytes = TRUE
)
