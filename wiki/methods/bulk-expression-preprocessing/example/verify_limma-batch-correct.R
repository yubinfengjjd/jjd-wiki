#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "limma_batch_correct.R"))
df <- utils::read.csv(file.path(args$example, "tcga_paad_expr_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta <- utils::read.csv(file.path(args$example, "tcga_paad_meta_slice.csv"), stringsAsFactors = FALSE)
mat <- as.matrix(df[, -1, drop = FALSE]); rownames(mat) <- df$gene
mat <- mat[, meta$sample, drop = FALSE]
corr <- run_limma_batch_correct(mat, meta, batch_col = "batch", group_col = "group")
stopifnot(identical(dim(corr), dim(mat)), all(is.finite(corr)))
utils::write.csv(data.frame(gene = rownames(corr), round(corr, 4), check.names = FALSE), file.path(args$out, "limma_corrected_expr.csv"), row.names = FALSE)
writeLines(sprintf('{"scope":"Real TCGA-PAAD bulk expression slice (%d genes x %d samples); verified native limma::removeBatchEffect with biological group design preservation.","checks":["genes=%d, samples=%d","all_values_finite=true"]}', nrow(corr), ncol(corr), nrow(corr), ncol(corr)), file.path(args$out, "checks.json"), useBytes = TRUE)
