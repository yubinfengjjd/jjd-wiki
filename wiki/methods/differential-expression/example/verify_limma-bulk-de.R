#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "limma_bulk_de.R"))
df <- utils::read.csv(file.path(args$example, "tcga_paad_expr_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta <- utils::read.csv(file.path(args$example, "tcga_paad_meta_slice.csv"), stringsAsFactors = FALSE)
mat <- as.matrix(df[, -1, drop = FALSE]); rownames(mat) <- df$gene
mat <- mat[, meta$sample, drop = FALSE]
res <- run_limma_bulk_de(mat, meta, group_col = "group", ref_level = "LMIC_Low", alt_level = "LMIC_High")
stopifnot(nrow(res) == nrow(mat), all(is.finite(res$logFC)), all(res$P.Value >= 0 & res$P.Value <= 1))
utils::write.csv(res, file.path(args$out, "limma_de_results.csv"), row.names = FALSE)
n_sig <- sum(res$adj.P.Val < 0.05, na.rm = TRUE)
writeLines(sprintf('{"scope":"Real TCGA-PAAD bulk expression slice (%d genes x %d samples, LMIC_High vs LMIC_Low); verified native limma lmFit+eBayes empirical Bayes DE.","checks":["genes_tested=%d","fdr_lt_0.05=%d","pvals_valid=true"]}', nrow(res), ncol(mat), nrow(res), n_sig), file.path(args$out, "checks.json"), useBytes = TRUE)
