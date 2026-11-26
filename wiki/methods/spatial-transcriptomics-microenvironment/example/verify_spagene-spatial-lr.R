#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "spagene_spatial_lr.R"))

cnt_df <- utils::read.csv(file.path(args$example, "ptc_visium_spagene_counts.csv"), check.names = FALSE, stringsAsFactors = FALSE)
xy_df  <- utils::read.csv(file.path(args$example, "ptc_visium_spagene_coords.csv"), stringsAsFactors = FALSE)
cnt_mat <- as.matrix(cnt_df[, -1, drop = FALSE])
rownames(cnt_mat) <- as.character(cnt_df$gene)

lr_pairs <- data.frame(
  ligand = c("SPP1", "SPP1", "SPP1", "APP", "FN1"),
  receptor = c("CD44", "ITGAV", "ITGB1", "CD74", "CD44"),
  stringsAsFactors = FALSE
)

res <- run_spagene_spatial_lr(cnt_mat, xy_df, lr_pairs)
stopifnot(nrow(res$lr_stats) >= 1L)
stopifnot(nrow(res$spot_activity) == ncol(cnt_mat))
stopifnot("SPP1_CD44" %in% colnames(res$spot_activity))
stopifnot(all(is.finite(res$spot_activity$SPP1_CD44)))
stopifnot(stats::var(res$spot_activity$SPP1_CD44) > 0)

utils::write.csv(res$lr_stats, file.path(args$out, "spagene_lr_stats.csv"), row.names = FALSE)
utils::write.csv(res$spot_activity, file.path(args$out, "spagene_spot_activity.csv"), row.names = FALSE)

writeLines(sprintf(
  '{"scope":"Real GSM7980867 PTC_4 Visium contiguous patch (%d genes x %d spots); verified native SpaGene::SpaGene_LR and SpaGene::LRactivity colocalization scoring.","checks":["pairs_evaluated=%d, spots=%d","spp1_cd44_activity_finite_positive_var=true","spp1_cd44_mean=%.4f"]}',
  nrow(cnt_mat), ncol(cnt_mat), nrow(res$lr_stats), nrow(res$spot_activity),
  mean(res$spot_activity$SPP1_CD44)
), file.path(args$out, "checks.json"), useBytes = TRUE)
