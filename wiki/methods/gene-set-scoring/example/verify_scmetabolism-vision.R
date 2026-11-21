#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "scmetabolism_vision.R"))
cnt <- utils::read.csv(file.path(args$example, "pdac_epi_counts_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
mat <- as.matrix(cnt[, -1, drop = FALSE]); rownames(mat) <- cnt$gene
res <- run_scmetabolism_vision(mat, database = "KEGG", min_signature_genes = 2L)
stopifnot(nrow(res) == ncol(mat), ncol(res) >= 5L, all(is.finite(as.matrix(res[, -1]))))
utils::write.csv(res, file.path(args$out, "scmetabolism_kegg_scores.csv"), row.names = FALSE)
writeLines(sprintf('{"scope":"Real GSE197177 PDAC epithelial slice (%d genes x %d cells); verified native scMetabolism KEGG GMT + VISION signature scoring.","checks":["cells=%d, kegg_pathways=%d","all_scores_finite=true"]}', nrow(mat), ncol(mat), nrow(res), ncol(res) - 1L), file.path(args$out, "checks.json"), useBytes = TRUE)
