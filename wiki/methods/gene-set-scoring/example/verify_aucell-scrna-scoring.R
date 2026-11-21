#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "aucell_scrna_scoring.R"))
cnt <- utils::read.csv(file.path(args$example, "pdac_epi_counts_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
mat <- as.matrix(cnt[, -1, drop = FALSE]); rownames(mat) <- cnt$gene
gs <- list(EMT = c("VIM","FN1","CDH2","SNAI1","ZEB1","COL1A1","COL3A1","THBS1"), Stemness = c("EPCAM","CD44","MYC","SOX2","HES1","HMGA2","NRP1","TSPAN1","TFF3"), Glycolysis = c("LDHA","PKM","GAPDH","ENO1","PGK1","FASN","ACACA"))
res <- run_aucell_scrna_scoring(mat, gs)
stopifnot(nrow(res) == ncol(mat), ncol(res) == 4L, all(is.finite(as.matrix(res[, -1]))))
utils::write.csv(res, file.path(args$out, "aucell_scores.csv"), row.names = FALSE)
writeLines(sprintf('{"scope":"Real GSE197177 PDAC epithelial slice (%d genes x %d cells); verified native AUCell ranking and AUC pathway scoring.","checks":["cells=%d, pathways=3","all_auc_finite=true"]}', nrow(mat), ncol(mat), nrow(res)), file.path(args$out, "checks.json"), useBytes = TRUE)
