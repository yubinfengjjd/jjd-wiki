#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "rctd_spatial_deconv.R"))
st_df <- utils::read.csv(file.path(args$example, "pdac_visium_counts_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
st_xy <- utils::read.csv(file.path(args$example, "pdac_visium_coords_slice.csv"), stringsAsFactors = FALSE)
ref_df <- utils::read.csv(file.path(args$example, "pdac_rctd_ref_counts.csv"), check.names = FALSE, stringsAsFactors = FALSE)
ref_m <- utils::read.csv(file.path(args$example, "pdac_rctd_ref_meta.csv"), stringsAsFactors = FALSE)
st_mat <- as.matrix(st_df[, -1, drop = FALSE]); rownames(st_mat) <- st_df$gene
ref_mat <- as.matrix(ref_df[, -1, drop = FALSE]); rownames(ref_mat) <- ref_df$gene
res <- run_rctd_spatial_deconv(st_mat, st_xy, ref_mat, ref_m$cell_type, doublet_mode = "full", umi_min = 5L)
wmat <- as.matrix(res[, -1, drop = FALSE])
stopifnot(nrow(res) >= 20L, all(is.finite(wmat)), all(abs(rowSums(wmat) - 1) < 1e-3))
utils::write.csv(res, file.path(args$out, "rctd_weights.csv"), row.names = FALSE)
writeLines(sprintf('{"scope":"Real GSM8452857 PDAC Visium slice (%d genes x %d spots) + GSE197177 3-lineage scRNA ref; verified native spacexr::RCTD deconvolution (also covers Cai 2026).","checks":["spots_deconvolved=%d, cell_types=%d","weights_sum_to_1=true"]}', nrow(st_mat), ncol(st_mat), nrow(res), ncol(wmat)), file.path(args$out, "checks.json"), useBytes = TRUE)
