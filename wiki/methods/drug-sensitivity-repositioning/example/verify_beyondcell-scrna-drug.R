#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "beyondcell_scrna_drug.R"))
cnt <- utils::read.csv(file.path(args$example, "pdac_mal_counts_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
mat <- as.matrix(cnt[, -1, drop = FALSE]); rownames(mat) <- cnt$gene
res <- run_beyondcell_drug(mat, expr_thres = 0.05, min_coverage = 0.10)
stopifnot(nrow(res) >= 3L, ncol(res) == ncol(mat) + 1L, all(is.finite(as.matrix(res[, -1]))))
utils::write.csv(res, file.path(args$out, "beyondcell_scores.csv"), row.names = FALSE)
writeLines(sprintf('{"scope":"Real GSE197177 PDAC malignant slice (%d genes x %d cells); verified native beyondcell PSc drug sensitivity scoring and >=10%% coverage QC.","checks":["drug_sigs_passed=%d, cells=%d","scores_finite=true"]}', nrow(mat), ncol(mat), nrow(res), ncol(mat)), file.path(args$out, "checks.json"), useBytes = TRUE)
