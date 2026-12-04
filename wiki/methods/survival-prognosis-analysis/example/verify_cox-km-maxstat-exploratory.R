#!/usr/bin/env Rscript
# Verification driver for survival-prognosis-analysis / cox-km-maxstat-exploratory
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "cox_km_maxstat_exploratory.R"))

tcga <- utils::read.csv(file.path(args$example, "tcga_skcm_s100b_120.csv"), stringsAsFactors = FALSE)
markers <- intersect(c("S100B", "SOX10", "PMEL", "CDK2", "TYR"), colnames(tcga))

res <- run_cox_km_maxstat_exploratory(tcga, marker_cols = markers, minprop = 0.2)
st <- res$stats
pu <- res$params_used

stopifnot(
  nrow(st) == length(markers),
  all(st$cutpoint_mode == "exploratory_maxstat"),
  all(st$inference_scope == "exploratory_post_selection_requires_external_validation"),
  all(st$n_candidate_cutpoints >= 1L),
  all(is.finite(st$frozen_cutpoint)),
  all(is.finite(st$bonferroni_adjusted_p) & st$bonferroni_adjusted_p >= st$nominal_logrank_p - 1e-6 & st$bonferroni_adjusted_p <= 1.0),
  all(is.finite(st$maxstat_lau92_p) & st$maxstat_lau92_p >= 0 & st$maxstat_lau92_p <= 1.0),
  identical(names(res$frozen_cutpoints), markers),
  identical(pu$inference_scope, "exploratory_post_selection_requires_external_validation"),
  identical(pu$estimator, "maxstat_exploratory_optimal_cutpoint_km_cox"),
  nzchar(pu$survival_version),
  nzchar(pu$maxstat_version)
)

# Negative guards:
# 1) Constant/degenerate marker with 0 valid candidate cutpoints MUST error (NO silent median fallback!)
tcga_const <- tcga; tcga_const$CONST_MK <- 5.0
expect_error(run_cox_km_maxstat_exploratory(tcga_const, marker_cols = "CONST_MK", minprop = 0.2))
# 2) Non-binary event_col (2) rejected
tcga_bad_ev <- tcga; tcga_bad_ev$OS[1] <- 2L
expect_error(run_cox_km_maxstat_exploratory(tcga_bad_ev, marker_cols = markers[1], minprop = 0.2))
# 3) Invalid minprop >= 0.5 rejected
expect_error(run_cox_km_maxstat_exploratory(tcga, marker_cols = markers[1], minprop = 0.6))

utils::write.csv(st, file.path(args$out, "maxstat_exploratory_stats.csv"), row.names = FALSE)
utils::write.csv(res$km_curves, file.path(args$out, "km_curves_maxstat.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(sprintf(
  '{"scope":"Real TCGA-SKCM 120-patient cohort (%d markers); verified Bucket B variant discovery-only maxstat optimal-cutpoint search with frozen_cutpoint, Lau92 + Bonferroni adjusted P, zero-valid-cutpoint refusal (no silent median fallback), strict {0,1} event guard, and complete params_used.","checks":["cohort_n=%d, markers=%d","frozen_cutpoints_and_lau92_bonferroni_p_finite=true","zero_valid_cutpoint_and_nonbinary_event_rejected=true","params_used_with_versions_complete=true"]}',
  length(markers), nrow(tcga), length(markers)
), file.path(args$out, "checks.json"), useBytes = TRUE)
