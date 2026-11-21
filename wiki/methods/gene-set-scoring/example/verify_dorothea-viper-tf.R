#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "dorothea_viper_tf.R"))
cnt <- utils::read.csv(file.path(args$example, "pdac_epi_counts_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
mat <- as.matrix(cnt[, -1, drop = FALSE]); rownames(mat) <- cnt$gene
res <- run_dorothea_viper_tf(mat, confidence = c("A", "B", "C"), minsize = 2L)
stopifnot(nrow(res) == ncol(mat), ncol(res) >= 10L, all(is.finite(as.matrix(res[, -1]))))
utils::write.csv(res, file.path(args$out, "dorothea_tf_activity.csv"), row.names = FALSE)
writeLines(sprintf('{"scope":"Real GSE197177 PDAC epithelial slice (%d genes x %d cells); verified native DoRothEA human regulons + VIPER TF activity inference.","checks":["cells=%d, tfs_inferred=%d","all_scores_finite=true"]}', nrow(mat), ncol(mat), nrow(res), ncol(res) - 1L), file.path(args$out, "checks.json"), useBytes = TRUE)
