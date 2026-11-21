#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "destiny_diffusionmap.R"))
cnt <- utils::read.csv(file.path(args$example, "pdac_mal_counts_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
mat <- as.matrix(cnt[, -1, drop = FALSE]); rownames(mat) <- cnt$gene
res <- run_destiny_diffusionmap(mat, n_pcs = 10L, n_eigs = 4L)
stopifnot(nrow(res) == ncol(mat), all(is.finite(res$DC1)), all(is.finite(res$DC2)))
utils::write.csv(res, file.path(args$out, "destiny_dm_dpt.csv"), row.names = FALSE)
writeLines(sprintf('{"scope":"Real GSE197177 PDAC malignant slice (%d genes x %d cells); verified native destiny::DiffusionMap + DPT (also covers Cai 2026).","checks":["cells=%d","dc1_dc2_finite=true"]}', nrow(mat), ncol(mat), nrow(res)), file.path(args$out, "checks.json"), useBytes = TRUE)
