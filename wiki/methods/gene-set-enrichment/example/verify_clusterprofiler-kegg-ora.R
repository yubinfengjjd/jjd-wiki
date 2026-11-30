args <- commandArgs(trailingOnly = TRUE)
code_dir <- args[match("--code", args) + 1L]
output_dir <- args[match("--out", args) + 1L]
source(file.path(code_dir, "clusterprofiler_kegg_ora.R"))
univ <- paste0("GENE", sprintf("%03d", 1:200))
t2g <- rbind(
  data.frame(term="HSA_SYN_01", gene=univ[1:25], stringsAsFactors=FALSE),
  data.frame(term="HSA_SYN_02", gene=univ[101:130], stringsAsFactors=FALSE)
)
t2n <- data.frame(term=c("HSA_SYN_01","HSA_SYN_02"), name=c("Synthetic Pathway 1","Synthetic Pathway 2"), stringsAsFactors=FALSE)
res <- run_clusterprofiler_kegg_ora(gene_symbols=univ[1:15], universe_symbols=univ, term2gene=t2g, term2name=t2n)
stopifnot(nrow(res$table) >= 1L, "p.adjust" %in% colnames(res$table), res$table$ID[1] == "HSA_SYN_01")
cat("VERIFY_PASS clusterprofiler_kegg_ora top=", res$table$ID[1], "padj=", signif(res$table$p.adjust[1], 3), "\n")

writeLines("{\"scope\": \"Synthetic fixture regression\", \"checks\": [\"Offline synthetic TERM2GENE enricher and adjusted P value\"]}", file.path(output_dir, "checks.json"), useBytes = TRUE)
