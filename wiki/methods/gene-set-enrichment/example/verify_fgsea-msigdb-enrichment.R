#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "fgsea_msigdb_enrichment.R"))
df <- utils::read.csv(file.path(args$example, "pdac_lmic_ranked_genes.csv"), stringsAsFactors = FALSE)
ranks <- stats::setNames(as.numeric(df$avg_log2FC), df$gene)
res <- run_fgsea_msigdb(ranks, collection = "H", min_size = 3L)
stopifnot(nrow(res) >= 5L, all(is.finite(res$NES)), all(res$pval >= 0 & res$pval <= 1))
utils::write.csv(res, file.path(args$out, "fgsea_hallmark_results.csv"), row.names = FALSE)
writeLines(sprintf('{"scope":"Real GSE197177 PDAC LMIC vs Other ranked gene slice (%d genes); verified native fgseaMultilevel + msigdbr Hallmark GSEA.","checks":["pathways_tested=%d","nes_finite=true","pvals_valid=true"]}', length(ranks), nrow(res)), file.path(args$out, "checks.json"), useBytes = TRUE)
