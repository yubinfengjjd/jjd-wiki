#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "fgsea_msigdb_enrichment.R"))

df <- utils::read.csv(file.path(args$example, "pdac_lmic_ranked_genes.csv"), stringsAsFactors = FALSE)
ranks <- stats::setNames(as.numeric(df$avg_log2FC), df$gene)

# Explicitly pass small-fixture min_size=3L (production default stays 15L)
res <- run_fgsea_msigdb(ranks, collection = "H", min_size = 3L, eps = 0, seed = 42L)
res2 <- run_fgsea_msigdb(ranks, collection = "H", min_size = 3L, eps = 0, seed = 42L)
pu <- attr(res, "params_used")
stopifnot(
  nrow(res) >= 5L,
  all(is.finite(res$NES)),
  all(res$pval >= 0 & res$pval <= 1),
  identical(res$pathway, res2$pathway),
  isTRUE(all.equal(res$NES, res2$NES, tolerance = 1e-12)),
  identical(pu$min_size, 3L),
  identical(pu$seed, 42L),
  identical(pu$eps, 0),
  nzchar(pu$fgsea_version),
  nzchar(pu$msigdbr_version),
  nzchar(pu$estimator)
)

# Negative guards: unnamed ranks, duplicate gene names, NA rank, invalid min_size
expect_error(run_fgsea_msigdb(unname(ranks), collection = "H", min_size = 3L))
expect_error(run_fgsea_msigdb(c(ranks, ranks[1]), collection = "H", min_size = 3L))
ranks_na <- ranks; ranks_na[1] <- NA_real_
expect_error(run_fgsea_msigdb(ranks_na, collection = "H", min_size = 3L))
expect_error(run_fgsea_msigdb(ranks, collection = "H", min_size = 0L))

utils::write.csv(res, file.path(args$out, "fgsea_hallmark_results.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(
  sprintf(
    '{"scope":"Real GSE197177 PDAC LMIC vs Other ranked gene slice (%d genes; explicit min_size=3L, production default 15L); verified deterministic fgseaMultilevel + msigdbr with seed/subcollection/eps, unnamed/duplicate/NA rank rejection, and complete params_used.","checks":["pathways_tested=%d","nes_finite=true","pvals_valid=true","deterministic_seed_parity=true","unnamed_dup_and_na_ranks_rejected=true","params_used_with_versions_complete=true"]}',
    length(ranks), nrow(res)
  ),
  file.path(args$out, "checks.json"),
  useBytes = TRUE
)
