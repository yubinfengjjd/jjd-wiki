#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "rogue_cluster_purity.R"))
cnt <- utils::read.csv(file.path(args$example, "pdac_epi_counts_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta <- utils::read.csv(file.path(args$example, "pdac_epi_meta_slice.csv"), stringsAsFactors = FALSE)
mat <- as.matrix(cnt[, -1, drop = FALSE]); rownames(mat) <- cnt$gene
res <- run_rogue_cluster_purity(mat, meta, label_col = "malignancy_status", sample_col = "sample")
stopifnot(nrow(res) >= 2L, all(is.finite(res$ROGUE) & res$ROGUE >= 0 & res$ROGUE <= 1))
utils::write.csv(res, file.path(args$out, "rogue_purity.csv"), row.names = FALSE)
writeLines(sprintf('{"scope":"Real GSE197177 PDAC epithelial slice (%d genes x %d cells); verified native ROGUE entropy-based cluster purity.","checks":["sample_cluster_rows=%d","rogue_in_0_1=true"]}', nrow(mat), ncol(mat), nrow(res)), file.path(args$out, "checks.json"), useBytes = TRUE)
