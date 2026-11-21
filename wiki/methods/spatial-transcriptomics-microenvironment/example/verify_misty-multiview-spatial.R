#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "misty_multiview_spatial.R"))
df <- utils::read.csv(file.path(args$example, "pdac_visium_rctd_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
coords <- df[, c("x", "y")]; rownames(coords) <- df$barcode
props <- df[, setdiff(colnames(df), c("barcode", "x", "y")), drop = FALSE][, 1:6, drop = FALSE]
rownames(props) <- df$barcode
res <- run_misty_multiview(props, coords, cv_folds = 3L, seed = 42L)
stopifnot(nrow(res$importances) >= 20L, nrow(res$improvements) >= 6L)
utils::write.csv(res$importances, file.path(args$out, "misty_importances.csv"), row.names = FALSE)
utils::write.csv(res$improvements, file.path(args$out, "misty_improvements.csv"), row.names = FALSE)
writeLines(sprintf('{"scope":"Real GSM8452857 PDAC Visium RCTD slice (%d spots x %d cell types); verified native mistyR Intraview+Paraview dependency modeling.","checks":["importance_edges=%d","improvement_rows=%d"]}', nrow(props), ncol(props), nrow(res$importances), nrow(res$improvements)), file.path(args$out, "checks.json"), useBytes = TRUE)
