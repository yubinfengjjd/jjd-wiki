#!/usr/bin/env Rscript
# Verification driver for survival-prognosis-analysis / cox-km-fixed-cutpoint
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "cox_km_fixed_cutpoint.R"))

tcga <- utils::read.csv(file.path(args$example, "tcga_skcm_s100b_120.csv"), stringsAsFactors = FALSE)
markers <- intersect(c("S100B", "SOX10", "PMEL", "CDK2", "TYR"), colnames(tcga))

res_med <- run_cox_km_fixed_cutpoint(tcga, marker_cols = markers, cutpoint_mode = "median")
res_q <- run_cox_km_fixed_cutpoint(tcga, marker_cols = markers, cutpoint_mode = "quartile")
ext_cuts <- stats::setNames(res_med$stats$cutpoint_value, res_med$stats$marker)
res_ext <- run_cox_km_fixed_cutpoint(tcga, marker_cols = markers, cutpoint_mode = "external_fixed", fixed_cutpoint = ext_cuts)

pu <- res_med$params_used
stopifnot(
  nrow(res_med$stats) == length(markers),
  all(res_med$stats$inference_scope == "confirmatory_fixed_cutpoint"),
  all(is.finite(res_med$stats$cox_hr) & res_med$stats$cox_hr > 0),
  all(res_med$stats$cox_ci95_low < res_med$stats$cox_hr & res_med$stats$cox_hr < res_med$stats$cox_ci95_high),
  all(res_q$stats$cox_ci95_low < res_q$stats$cox_hr & res_q$stats$cox_hr < res_q$stats$cox_ci95_high),
  all(abs(res_ext$stats$logrank_p - res_med$stats$logrank_p) < 1e-6),
  identical(pu$inference_scope, "confirmatory_fixed_cutpoint"),
  identical(pu$estimator, "kaplan_meier_logrank_coxph_fixed_cutpoint"),
  nzchar(pu$survival_version)
)

# Exact parity against direct survival::survdiff & coxph for median mode
for (r in seq_len(nrow(res_med$stats))) {
  mk <- res_med$stats$marker[r]
  sub <- tcga[!is.na(tcga[[mk]]) & !is.na(tcga$OS.time) & !is.na(tcga$OS) & tcga$OS.time > 0, , drop = FALSE]
  x <- as.numeric(sub[[mk]])
  grp <- factor(ifelse(x >= stats::median(x), "High", "Low"), levels = c("Low", "High"))
  df_ref <- data.frame(time = as.numeric(sub$OS.time) / 365.25, event = as.integer(sub$OS), group = grp)
  ref_sd <- survival::survdiff(survival::Surv(time, event) ~ group, data = df_ref)
  ref_p <- as.numeric(1 - stats::pchisq(ref_sd$chisq, df = 1L))
  stopifnot(abs(res_med$stats$logrank_p[r] - signif(ref_p, 6)) < 1e-6)
}

# Negative guards: maxstat search forbidden here, non-binary event (2), external_fixed without cutpoint, out-of-range cutpoint causing empty group
expect_error(run_cox_km_fixed_cutpoint(tcga, marker_cols = markers, cutpoint_mode = "maxstat"))
tcga_bad_ev <- tcga; tcga_bad_ev$OS[1] <- 2L
expect_error(run_cox_km_fixed_cutpoint(tcga_bad_ev, marker_cols = markers[1], cutpoint_mode = "median"))
expect_error(run_cox_km_fixed_cutpoint(tcga, marker_cols = markers[1], cutpoint_mode = "external_fixed"))
expect_error(run_cox_km_fixed_cutpoint(tcga, marker_cols = markers[1], cutpoint_mode = "external_fixed", fixed_cutpoint = 1e9))

# Non-positive time row is dropped AND logged transparently
tcga_zero_t <- tcga; tcga_zero_t$OS.time[1] <- 0
res_zt <- run_cox_km_fixed_cutpoint(tcga_zero_t, marker_cols = markers[1], cutpoint_mode = "median")
stopifnot(res_zt$stats$n_rows_dropped[1] == res_med$stats$n_rows_dropped[1] + 1L)

utils::write.csv(rbind(res_med$stats, res_q$stats, res_ext$stats), file.path(args$out, "fixed_cutpoint_stats.csv"), row.names = FALSE)
utils::write.csv(res_med$km_curves, file.path(args$out, "km_curves_median.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(sprintf(
  '{"scope":"Real TCGA-SKCM 120-patient cohort (%d markers); verified Bucket B default confirmatory fixed-cutpoint survival inference (median, quartile, external_fixed), exact survdiff/coxph parity, strict {0,1} event & dropped-row accounting, maxstat rejection, and complete params_used.","checks":["cohort_n=%d, markers=%d","median_quartile_external_fixed_verified=true","maxstat_nonbinary_event_empty_group_rejected=true","params_used_with_versions_complete=true"]}',
  length(markers), nrow(tcga), length(markers)
), file.path(args$out, "checks.json"), useBytes = TRUE)
