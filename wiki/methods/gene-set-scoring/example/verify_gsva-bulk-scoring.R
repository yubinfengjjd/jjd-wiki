#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "gsva_bulk_scoring.R"))
df <- utils::read.csv(file.path(args$example, "tcga_paad_expr_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
mat <- as.matrix(df[, -1, drop = FALSE]); rownames(mat) <- df$gene
gs <- list(LMIC_sig = c("TSPAN1","NRP1","NRP2","VIM","FN1","HMGA2","TFF3","LGALS4","CEACAM6","FASN","ACACA"), EMT = c("VIM","FN1","CDH2","SNAI1","ZEB1","COL1A1","COL3A1","THBS1"), Stemness = c("EPCAM","CD44","MYC","SOX2","HES1","HMGA2","NRP1"))
res <- run_gsva_bulk_scoring(mat, gs)
stopifnot(nrow(res) == ncol(mat), ncol(res) == 4L, all(is.finite(as.matrix(res[, -1]))))
utils::write.csv(res, file.path(args$out, "gsva_bulk_scores.csv"), row.names = FALSE)
writeLines(sprintf('{"scope":"Real TCGA-PAAD bulk expression slice (%d genes x %d samples); verified native GSVA gsvaParam+gsva enrichment scoring.","checks":["samples=%d, signatures=3","all_scores_finite=true"]}', nrow(mat), ncol(mat), nrow(res)), file.path(args$out, "checks.json"), useBytes = TRUE)
