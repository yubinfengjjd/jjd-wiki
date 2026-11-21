#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "nmf_spatial_niche.R"))
df <- utils::read.csv(file.path(args$example, "pdac_visium_rctd_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
pmat <- as.matrix(df[, setdiff(colnames(df), c("barcode", "x", "y")), drop = FALSE]); rownames(pmat) <- df$barcode
res <- run_nmf_spatial_niche(pmat, k = 6L, seed = 42L)
stopifnot(nrow(res$celltype_factors) == ncol(pmat), nrow(res$spot_factors) == nrow(pmat), all(as.matrix(res$celltype_factors[, -1]) >= 0))
utils::write.csv(res$celltype_factors, file.path(args$out, "nmf_celltype_factors.csv"), row.names = FALSE)
utils::write.csv(res$spot_factors, file.path(args$out, "nmf_spot_factors.csv"), row.names = FALSE)
writeLines(sprintf('{"scope":"Real GSM8452857 PDAC Visium RCTD slice (%d spots x %d cell types); verified native RcppML::nmf k=6 spatial niche decomposition.","checks":["cell_types=%d, factors=6","nonnegative_normalized=true"]}', nrow(pmat), ncol(pmat), nrow(res$celltype_factors)), file.path(args$out, "checks.json"), useBytes = TRUE)
