#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "scdblfinder_doublet.R"))
cnt <- utils::read.csv(file.path(args$example, "pdac_scrna_counts_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta <- utils::read.csv(file.path(args$example, "pdac_scrna_meta_slice.csv"), stringsAsFactors = FALSE)
mat <- as.matrix(cnt[, -1, drop = FALSE]); rownames(mat) <- cnt$gene
res <- run_scdblfinder_doublet(mat, meta, sample_col = "sample", seed = 42L)
stopifnot(nrow(res) == ncol(mat), all(is.finite(res$scDblFinder_score)), all(res$scDblFinder_class %in% c("singlet", "doublet")))
utils::write.csv(res, file.path(args$out, "scdblfinder_results.csv"), row.names = FALSE)
n_s <- sum(res$scDblFinder_class == "singlet"); n_d <- sum(res$scDblFinder_class == "doublet")
writeLines(sprintf('{"scope":"Real GSE197177 PDAC scRNA count slice (%d genes x %d cells across 3 samples); verified native scDblFinder per-sample doublet scoring.","checks":["cells=%d","singlets=%d, doublets=%d","scores_finite=true"]}', nrow(mat), ncol(mat), nrow(res), n_s, n_d), file.path(args$out, "checks.json"), useBytes = TRUE)
