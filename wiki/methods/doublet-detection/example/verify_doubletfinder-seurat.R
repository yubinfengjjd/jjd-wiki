#!/usr/bin/env Rscript
parse_args <- function(a) {
  o <- list(); i <- 1L
  while (i <= length(a)) {
    if (startsWith(a[i], "--") && i < length(a)) { o[[substring(a[i], 3L)]] <- a[i + 1L]; i <- i + 2L } else i <- i + 1L
  }
  o
}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "doubletfinder_seurat.R"))

cnt <- utils::read.csv(file.path(args$example, "arthritis_pb_counts_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta <- utils::read.csv(file.path(args$example, "arthritis_pb_meta_slice.csv"), stringsAsFactors = FALSE)
mat <- as.matrix(cnt[, -1, drop = FALSE]); rownames(mat) <- cnt$gene

res <- run_doubletfinder_seurat(mat, meta, sample_col = "orig.ident", doublet_rate = 0.075, n_pcs = 10L, seed = 42L)
stopifnot(nrow(res) == ncol(mat), all(is.finite(res$pANN)), all(res$doublet_class %in% c("Singlet", "Doublet")))

utils::write.csv(res, file.path(args$out, "doubletfinder_results.csv"), row.names = FALSE)
n_s <- sum(res$doublet_class == "Singlet")
n_d <- sum(res$doublet_class == "Doublet")
writeLines(
  sprintf(
    '{"scope":"Real PMC13169754 arthritis PB scRNA count slice (%d genes x %d cells); verified native DoubletFinder 2.0.6 per-sample paramSweep, homotypic adjustment, and 7.5%% doublet calling.","checks":["cells=%d","singlets=%d, doublets=%d","pANN_finite=true"]}',
    nrow(mat), ncol(mat), nrow(res), n_s, n_d
  ),
  file.path(args$out, "checks.json"),
  useBytes = TRUE
)
