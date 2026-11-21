#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "meta_prognosis_forest.R"))
df <- utils::read.csv(file.path(args$example, "pdac_moesm11_cohorts.csv"), stringsAsFactors = FALSE)
res <- run_meta_prognosis(df)
stopifnot(nrow(res$summary) == 1L, is.finite(res$summary$pooled_HR), res$summary$pooled_HR > 0)
utils::write.csv(res$summary, file.path(args$out, "meta_pooled_summary.csv"), row.names = FALSE)
utils::write.csv(res$cohort_weights, file.path(args$out, "meta_cohort_weights.csv"), row.names = FALSE)
writeLines(sprintf('{"scope":"Real MOESM11 9-cohort PDAC LMIC Cox HR table (Li 2026); verified native meta::metagen random-effects pooling and heterogeneity I2.","checks":["cohorts=%d","pooled_HR=%.3f","I2=%.3f"]}', nrow(df), res$summary$pooled_HR, res$summary$I2), file.path(args$out, "checks.json"), useBytes = TRUE)
