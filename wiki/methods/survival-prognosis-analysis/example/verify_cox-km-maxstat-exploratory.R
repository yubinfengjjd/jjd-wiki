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
source(file.path(args$code, "cox_km_fixed_cutpoint.R"))

tcga <- utils::read.csv(file.path(args$example, "tcga_skcm_s100b_120.csv"), stringsAsFactors = FALSE)
markers <- intersect(c("S100B", "SOX10", "PMEL", "CDK2", "TYR"), colnames(tcga))

# 1) Real TCGA-SKCM cohort run
res <- run_cox_km_maxstat_exploratory(tcga, marker_cols = markers, minprop = 0.2)
st <- res$stats
pu <- res$params_used

stopifnot(
  nrow(st) == length(markers),
  all(st$cutpoint_mode == "exploratory_maxstat"),
  all(st$high_rule == ">"),
  all(st$inference_scope == "exploratory_post_selection_requires_external_validation"),
  all(st$n_candidate_cutpoints >= 1L),
  all(is.finite(st$frozen_cutpoint)),
  all(is.finite(st$bonferroni_adjusted_p) & st$bonferroni_adjusted_p >= st$nominal_logrank_p - 1e-6 & st$bonferroni_adjusted_p <= 1.0),
  all(is.finite(st$maxstat_lau92_p) & st$maxstat_lau92_p >= 0 & st$maxstat_lau92_p <= 1.0),
  identical(names(res$frozen_cutpoints), markers),
  identical(pu$high_rule, ">"),
  identical(pu$inference_scope, "exploratory_post_selection_requires_external_validation"),
  identical(pu$estimator, "maxstat_exploratory_optimal_cutpoint_km_cox"),
  nzchar(pu$survival_version),
  nzchar(pu$maxstat_version)
)

# 2) Exact tie-consistency regression against independent native maxstat::maxstat.test
# (21-row tied marker: x > 6 => High=7, Low=14; NEVER mismatched x >= 6 => High=10)
tie_df <- data.frame(
  OS.time = c(10,12,14,15,16,18,20,22,25,28,30,32,35,38,4,5,6,7,2,3,8) * 365.25,
  OS = rep(1L, 21L),
  M = c(1,1,1,2,2,2,2,3,3,4,5,6,6,6,9,9,9,9,10,10,10)
)
res_tie <- run_cox_km_maxstat_exploratory(tie_df, marker_cols = "M", minprop = 0.25)
mt_ref <- maxstat::maxstat.test(
  survival::Surv(OS.time / 365.25, OS) ~ M,
  data = tie_df, smethod = "LogRank", pmethod = "Lau92", minprop = 0.25, maxprop = 0.75
)
stopifnot(
  abs(res_tie$stats$frozen_cutpoint[1] - as.numeric(mt_ref$estimate)) < 1e-12,
  identical(res_tie$stats$frozen_cutpoint[1], 6),
  identical(res_tie$stats$n_high[1], sum(tie_df$M > as.numeric(mt_ref$estimate))),
  identical(res_tie$stats$n_high[1], 7L),
  identical(res_tie$stats$n_low[1], 14L),
  identical(res_tie$stats$n_candidate_cutpoints[1], as.integer(length(mt_ref$cuts))),
  abs(res_tie$stats$maxstat_lau92_p[1] - signif(as.numeric(mt_ref$p.value), 6)) < 1e-12
)

# 3) Full lossless 17-digit IEEE-754 frozen_cutpoint CSV & JSON round-trip into cox-km-fixed-cutpoint (external_fixed)
# 3a) Tiny-scale marker 4e-7 + (1:12)*1e-8 MUST NOT truncate to 0!
tiny_df <- data.frame(
  OS.time = c(50, 48, 45, 10, 12, 8, 9, 7, 6, 5, 4, 3) * 365.25,
  OS = rep(1L, 12L),
  TINY = 4e-7 + seq_len(12L) * 1e-8
)
res_tiny <- run_cox_km_maxstat_exploratory(tiny_df, marker_cols = "TINY", minprop = 0.2)
stopifnot(
  res_tiny$stats$frozen_cutpoint[1] > 0,
  identical(res_tiny$stats$n_low[1], 3L),
  identical(res_tiny$stats$n_high[1], 9L)
)
tmp_tiny_dir <- file.path(args$out, "_tmp_tiny_rt")
on.exit(unlink(tmp_tiny_dir, recursive = TRUE, force = TRUE), add = TRUE)
tiny_paths <- write_maxstat_exploratory_outputs(res_tiny, tmp_tiny_dir)
cut_from_csv <- utils::read.csv(tiny_paths$stats_path, stringsAsFactors = FALSE)$frozen_cutpoint[1]
cut_from_json <- as.numeric(jsonlite::fromJSON(tiny_paths$params_path)$frozen_cutpoints$TINY)
unlink(tmp_tiny_dir, recursive = TRUE, force = TRUE)
stopifnot(
  identical(cut_from_csv, res_tiny$frozen_cutpoints[["TINY"]]),
  identical(cut_from_json, res_tiny$frozen_cutpoints[["TINY"]])
)
ext_csv_res <- run_cox_km_fixed_cutpoint(tiny_df, marker_cols = "TINY", cutpoint_mode = "external_fixed", fixed_cutpoint = cut_from_csv, high_rule = ">")
ext_json_res <- run_cox_km_fixed_cutpoint(tiny_df, marker_cols = "TINY", cutpoint_mode = "external_fixed", fixed_cutpoint = cut_from_json, high_rule = ">")
stopifnot(
  identical(ext_csv_res$stats$n_low[1], 3L),
  identical(ext_csv_res$stats$n_high[1], 9L),
  identical(ext_json_res$stats$n_low[1], 3L),
  identical(ext_json_res$stats$n_high[1], 9L),
  abs(ext_csv_res$stats$logrank_p[1] - res_tiny$stats$nominal_logrank_p[1]) < 1e-12
)

# 3b) 17-digit tied-boundary regression: 0.5234567891234563 + (M - 6)*0.001
# Default 15-digit write.csv/write_json drops the last 2 digits causing 3 tied samples to cross High/Low (14/7 -> 11/10);
# lossless 17-digit serialization MUST recover bit-identical cutpoint and preserve exact Low=14, High=7!
tie17_df <- tie_df
tie17_df$M17 <- 0.5234567891234563 + (tie_df$M - 6) * 0.001
res_tie17 <- run_cox_km_maxstat_exploratory(tie17_df, marker_cols = "M17", minprop = 0.25)
cut17_mem <- res_tie17$frozen_cutpoints[["M17"]]
stopifnot(identical(res_tie17$stats$n_low[1], 14L), identical(res_tie17$stats$n_high[1], 7L))
tmp_17_dir <- file.path(args$out, "_tmp_17digit_rt")
on.exit(unlink(tmp_17_dir, recursive = TRUE, force = TRUE), add = TRUE)
p17 <- write_maxstat_exploratory_outputs(res_tie17, tmp_17_dir)
cut17_csv <- utils::read.csv(p17$stats_path, stringsAsFactors = FALSE)$frozen_cutpoint[1]
cut17_json <- as.numeric(jsonlite::fromJSON(p17$params_path)$frozen_cutpoints$M17)
unlink(tmp_17_dir, recursive = TRUE, force = TRUE)
stopifnot(
  identical(cut17_csv, cut17_mem),
  identical(cut17_json, cut17_mem)
)
ext17_csv <- run_cox_km_fixed_cutpoint(tie17_df, marker_cols = "M17", cutpoint_mode = "external_fixed", fixed_cutpoint = cut17_csv, high_rule = ">")
ext17_json <- run_cox_km_fixed_cutpoint(tie17_df, marker_cols = "M17", cutpoint_mode = "external_fixed", fixed_cutpoint = cut17_json, high_rule = ">")
stopifnot(
  identical(ext17_csv$stats$n_low[1], 14L),
  identical(ext17_csv$stats$n_high[1], 7L),
  identical(ext17_json$stats$n_low[1], 14L),
  identical(ext17_json$stats$n_high[1], 7L),
  abs(ext17_csv$stats$logrank_p[1] - res_tie17$stats$nominal_logrank_p[1]) < 1e-12
)

# 4) Negative guards:
# Constant/degenerate marker with 0 valid candidate cutpoints MUST error (NO silent median fallback!)
tcga_const <- tcga; tcga_const$CONST_MK <- 5.0
expect_error(run_cox_km_maxstat_exploratory(tcga_const, marker_cols = "CONST_MK", minprop = 0.2))
# Non-binary event_col (2) rejected
tcga_bad_ev <- tcga; tcga_bad_ev$OS[1] <- 2L
expect_error(run_cox_km_maxstat_exploratory(tcga_bad_ev, marker_cols = markers[1], minprop = 0.2))
# Invalid minprop >= 0.5 rejected
expect_error(run_cox_km_maxstat_exploratory(tcga, marker_cols = markers[1], minprop = 0.6))

write_maxstat_exploratory_outputs(res, args$out)
writeLines(sprintf(
  '{"scope":"Real TCGA-SKCM 120-patient cohort (%d markers) + 21-row tied-marker native maxstat parity + 12-row 4e-7 & 21-row 17-digit lossless IEEE-754 CSV/JSON round-trip into external_fixed; verified strict x > cut consistency, Lau92/Bonferroni parity, zero-valid-cutpoint refusal, and complete params_used.","checks":["cohort_n=%d, markers=%d","tied_21row_native_maxstat_exact_parity=true (cut=6, High=7, Low=14)","tiny_4e-7_and_17digit_csv_json_roundtrip_bit_identical=true (Low=14, High=7)","zero_valid_cutpoint_and_nonbinary_event_rejected=true","params_used_with_versions_complete=true"]}',
  length(markers), nrow(tcga), length(markers)
), file.path(args$out, "checks.json"), useBytes = TRUE)
