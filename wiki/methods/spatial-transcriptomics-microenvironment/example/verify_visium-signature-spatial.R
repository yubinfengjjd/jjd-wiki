#!/usr/bin/env Rscript
# Verification driver for spatial-transcriptomics-microenvironment / visium-signature-spatial
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "visium_signature_spatial.R"))

spots <- utils::read.csv(file.path(args$example, "visium_caa_st_slice.csv"), stringsAsFactors = FALSE)
score_cols <- c("score_Tumor_cell", "score_C10_lpFib_ABCA8", "score_CD8_Cytotoxic_T", "score_Exhausted_T")
res <- run_visium_signature_spatial(
  spots_df = spots,
  score_cols = score_cols,
  zone_pair = c("score_C10_lpFib_ABCA8", "score_Exhausted_T"),
  lr_pairs = list(c("CD86", "CTLA4"), c("CD8A", "HAVCR2")),
  quantile_shift = 0.05,
  high_quantile = 0.75,
  weight_prefix = "weight_"
)
pu <- res$params_used
w_mat <- as.matrix(res$spots[, res$weight_cols, drop = FALSE])
rsums <- rowSums(w_mat)
stopifnot(
  nrow(res$spots) == nrow(spots),
  all(w_mat >= 0),
  all(abs(rsums[rsums > 0.01] - 1.0) < 1e-5),
  "LR_CD86_CTLA4" %in% colnames(res$spots),
  nrow(res$zone_summary) >= 2L,
  identical(pu$n_spots, nrow(spots)),
  identical(pu$weight_prefix, "weight_"),
  nzchar(pu$stats_version),
  nzchar(pu$estimator)
)

# Negative guards: missing zone_pair col, missing lr_pairs col, colliding weight_prefix='score_', NaN score
expect_error(run_visium_signature_spatial(spots, score_cols, zone_pair = c("score_C10_lpFib_ABCA8", "ABSENT_SCORE")))
expect_error(run_visium_signature_spatial(spots, score_cols, lr_pairs = list(c("CD86", "ABSENT_GENE"))))
expect_error(run_visium_signature_spatial(spots, score_cols, weight_prefix = "score_"))
spots_na <- spots; spots_na$score_Tumor_cell[1] <- NA_real_
expect_error(run_visium_signature_spatial(spots_na, score_cols))

utils::write.csv(res$spots, file.path(args$out, "visium_weights_zones.csv"), row.names = FALSE)
utils::write.csv(res$zone_summary, file.path(args$out, "zone_summary.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}

checks_json <- sprintf(
  '{\n  "scope": "Real Visium CAA_ST spot slice (Cai 2026, %d spots); verified collision-safe weight_prefix, L1 signature weighting, top-quartile zoning, LR colocalization, missing-col/collision/NaN guards, and complete params_used.",\n  "checks": [\n    "input_spots=%d, score_channels=%d",\n    "weights_non_negative_and_l1_normalized=true",\n    "spatial_zones_identified=%d, lr_computed=%d",\n    "missing_zone_lr_and_prefix_collision_rejected=true",\n    "params_used_with_versions_complete=true"\n  ]\n}\n',
  nrow(spots), nrow(spots), length(score_cols), nrow(res$zone_summary), length(pu$lr_pairs_computed)
)
writeLines(checks_json, con = file.path(args$out, "checks.json"), useBytes = TRUE)
