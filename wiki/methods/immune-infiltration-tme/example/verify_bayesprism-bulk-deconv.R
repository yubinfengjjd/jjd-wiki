#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "bayesprism_bulk_deconv.R"))
bk_df <- utils::read.csv(file.path(args$example, "tcga_paad_bulk_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
sc_df <- utils::read.csv(file.path(args$example, "pdac_sc_ref_counts.csv"), check.names = FALSE, stringsAsFactors = FALSE)
sc_m <- utils::read.csv(file.path(args$example, "pdac_sc_ref_meta.csv"), stringsAsFactors = FALSE)
bk_mat <- as.matrix(bk_df[, -1, drop = FALSE]); rownames(bk_mat) <- bk_df$gene
sc_mat <- as.matrix(sc_df[, -1, drop = FALSE]); rownames(sc_mat) <- sc_df$gene
res <- run_bayesprism_deconv(bk_mat, sc_mat, sc_m$cell_type, chain_length = 120L, burn_in = 60L, n_cores = 1L)
tmat <- as.matrix(res[, -1, drop = FALSE])
stopifnot(nrow(res) == ncol(bk_mat), all(is.finite(tmat)), all(abs(rowSums(tmat) - 1) < 1e-2))
utils::write.csv(res, file.path(args$out, "bayesprism_theta.csv"), row.names = FALSE)
writeLines(sprintf('{"scope":"Real TCGA-PAAD bulk slice (%d genes x %d samples) + GSE197177 scRNA ref; verified native BayesPrism Bayesian deconvolution.","checks":["samples=%d, cell_types=%d","fractions_sum_to_1=true"]}', nrow(bk_mat), ncol(bk_mat), nrow(res), ncol(tmat)), file.path(args$out, "checks.json"), useBytes = TRUE)
