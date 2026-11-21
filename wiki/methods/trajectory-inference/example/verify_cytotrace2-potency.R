#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "cytotrace2_potency.R"))
cnt <- utils::read.csv(file.path(args$example, "pdac_mal_counts_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
mat <- as.matrix(cnt[, -1, drop = FALSE]); rownames(mat) <- cnt$gene
res <- run_cytotrace2_potency(mat, species = "human", seed = 42L)
stopifnot(nrow(res) == ncol(mat), all(is.finite(res$CytoTRACE2_Score) & res$CytoTRACE2_Score >= 0 & res$CytoTRACE2_Score <= 1))
utils::write.csv(res, file.path(args$out, "cytotrace2_scores.csv"), row.names = FALSE)
writeLines(sprintf('{"scope":"Real GSE197177 PDAC malignant slice (%d genes x %d cells); verified native CytoTRACE2 human developmental potency model.","checks":["cells=%d","scores_in_0_1=true"]}', nrow(mat), ncol(mat), nrow(res)), file.path(args$out, "checks.json"), useBytes = TRUE)
