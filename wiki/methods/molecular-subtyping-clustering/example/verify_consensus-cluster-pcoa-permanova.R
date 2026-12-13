#!/usr/bin/env Rscript
parse_args <- function(a) {
  o <- list()
  i <- 1L
  while (i <= length(a)) {
    if (startsWith(a[i], "--") && i < length(a)) {
      o[[substring(a[i], 3L)]] <- a[i + 1L]
      i <- i + 2L
    } else {
      i <- i + 1L
    }
  }
  o
}

expect_error <- function(expr, msg_hint = NULL) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  if (!is.null(msg_hint)) {
    stopifnot(grepl(msg_hint, conditionMessage(err), fixed = TRUE))
  }
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "consensus_cluster_pcoa_permanova.R"))

df <- utils::read.csv(
  file.path(args$example, "gse63142_asthma_lactylation_slice.csv"),
  check.names = FALSE,
  stringsAsFactors = FALSE
)
mat <- as.matrix(df[, -1, drop = FALSE])
storage.mode(mat) <- "numeric"
rownames(mat) <- as.character(df$feature)

# Run inside isolated temp cwd to assert zero Rplots.pdf side-effect leak
tmp_cwd <- tempfile("cc_cwd_")
dir.create(tmp_cwd, recursive = TRUE)
old_cwd <- getwd()
on.exit({ setwd(old_cwd); unlink(tmp_cwd, recursive = TRUE) }, add = TRUE)
setwd(tmp_cwd)

# 1. Engineering replay on public GEO GSE63142 24x36 slice (not a replay of original single-cell ssGSEA script)
res_bray <- run_consensus_cluster_pcoa_permanova(
  feature_mat = mat,
  max_k = 3L,
  k_select = 2L,
  reps = 30L,
  p_item = 0.8,
  p_feature = 1.0,
  cluster_alg = "pam",
  distance = "euclidean",
  scale_rows = TRUE,
  pcoa_distance = "bray",
  analysis_unit = "sample",
  seed = 123456L,
  min_feature_sd = 0
)

pu <- res_bray$params_used
sep <- res_bray$descriptive_separation
stopifnot(
  !file.exists(file.path(tmp_cwd, "Rplots.pdf")),
  nrow(res_bray$assignments) == ncol(mat),
  length(unique(res_bray$assignments$subtype)) == 2L,
  all(is.finite(res_bray$assignments$pcoa_dim1)),
  all(is.finite(res_bray$assignments$pcoa_dim2)),
  nrow(res_bray$pac_summary) == 2L,
  all(res_bray$pac_summary$pac >= 0 & res_bray$pac_summary$pac <= 1),
  is.finite(sep$descriptive_r2) && sep$descriptive_r2 >= 0 && sep$descriptive_r2 <= 1,
  is.na(sep$p_value),
  is.na(sep$f_stat),
  identical(sep$valid_p_value, FALSE),
  identical(sep$inference_allowed, FALSE),
  identical(sep$pseudoreplication_warning, FALSE),
  !("external_permanova" %in% names(res_bray)),
  identical(pu$n_features_input, nrow(mat)),
  identical(pu$n_features_effective, nrow(mat)),
  identical(pu$n_entities_input, ncol(mat)),
  identical(pu$n_entities_effective, ncol(mat)),
  identical(pu$min_feature_sd, 0),
  identical(pu$distance_requested, "euclidean"),
  identical(pu$distance_effective, "euclidean"),
  identical(pu$self_cluster_p_value_suppressed, TRUE),
  identical(pu$inferential_permanova_supported, FALSE),
  !("external_permanova_executed" %in% names(pu)),
  !("permanova_perms_executed" %in% names(pu)),
  nzchar(pu$consensusclusterplus_version),
  nzchar(pu$vegan_version),
  identical(pu$estimator, "ConsensusClusterPlus_PAC_PCoA_DescriptiveR2")
)

# 2. Key-shuffle invariance
mat_shuf <- mat[rev(seq_len(nrow(mat))), rev(seq_len(ncol(mat))), drop = FALSE]
res_shuf <- run_consensus_cluster_pcoa_permanova(
  feature_mat = mat_shuf,
  max_k = 3L,
  k_select = 2L,
  reps = 30L,
  p_item = 0.8,
  p_feature = 1.0,
  cluster_alg = "pam",
  distance = "euclidean",
  scale_rows = TRUE,
  pcoa_distance = "bray",
  analysis_unit = "sample",
  seed = 123456L
)
stopifnot(
  identical(res_bray$assignments$entity_id, res_shuf$assignments$entity_id),
  identical(res_bray$assignments$subtype, res_shuf$assignments$subtype),
  max(abs(res_bray$pac_summary$pac - res_shuf$pac_summary$pac)) < 1e-12,
  abs(sep$descriptive_r2 - res_shuf$descriptive_separation$descriptive_r2) < 1e-12,
  is.na(res_shuf$descriptive_separation$p_value)
)

# 3. Null noise regression guard: 6x30 i.i.d. N(0,1) seeds 49..55 MUST NEVER emit a valid p-value
for (s in 49L:55L) {
  set.seed(s)
  nm <- matrix(stats::rnorm(6L * 30L), nrow = 6L, ncol = 30L,
               dimnames = list(paste0("G", 1:6), paste0("S", sprintf("%02d", 1:30))))
  rn <- run_consensus_cluster_pcoa_permanova(nm, max_k = 3L, k_select = 2L, reps = 20L, seed = 123456L)
  stopifnot(
    is.na(rn$descriptive_separation$p_value),
    identical(rn$descriptive_separation$valid_p_value, FALSE),
    is.finite(rn$descriptive_separation$descriptive_r2)
  )
}

# 4. Cell-level analysis_unit flag + removed external_groups/permanova_perms inference guards (R2 split)
res_cell <- run_consensus_cluster_pcoa_permanova(
  feature_mat = mat, max_k = 3L, k_select = 2L, reps = 20L,
  pcoa_distance = "euclidean", analysis_unit = "cell", seed = 123456L
)
stopifnot(
  identical(res_cell$descriptive_separation$pseudoreplication_warning, TRUE),
  is.na(res_cell$descriptive_separation$p_value)
)
ext_grp_df <- data.frame(
  entity_id = res_bray$assignments$entity_id,
  group = res_bray$assignments$subtype,
  stringsAsFactors = FALSE
)
expect_error(
  run_consensus_cluster_pcoa_permanova(mat, max_k = 3L, reps = 20L, external_groups = ext_grp_df),
  "unused argument"
)
expect_error(
  run_consensus_cluster_pcoa_permanova(mat, max_k = 3L, reps = 20L, permanova_perms = 99L),
  "unused argument"
)

# 5. Negative counterexample guards (R1 Item 362 hardening)
expect_error(
  run_consensus_cluster_pcoa_permanova(mat, max_k = 3L, reps = 20L, cluster_alg = "km", distance = "pearson"),
  "refusing silent distance coercion"
)
mat_na_name <- mat; colnames(mat_na_name)[1L] <- NA_character_
expect_error(run_consensus_cluster_pcoa_permanova(mat_na_name, max_k = 3L, reps = 20L), "NA values")
mat_ws_name <- mat; colnames(mat_ws_name)[1L] <- paste0(colnames(mat_ws_name)[1L], " ")
expect_error(run_consensus_cluster_pcoa_permanova(mat_ws_name, max_k = 3L, reps = 20L), "leading or trailing whitespace")
mat_dup <- mat; colnames(mat_dup)[2L] <- colnames(mat_dup)[1L]
expect_error(run_consensus_cluster_pcoa_permanova(mat_dup, max_k = 3L, reps = 20L), "unique values")
mat_na <- mat; mat_na[1L, 1L] <- NA_real_
expect_error(run_consensus_cluster_pcoa_permanova(mat_na, max_k = 3L, reps = 20L), "NA, NaN, or Inf")
mat_const <- matrix(5.0, nrow = 4L, ncol = 10L, dimnames = list(paste0("G", 1:4), paste0("S", 1:10)))
expect_error(run_consensus_cluster_pcoa_permanova(mat_const, max_k = 3L, reps = 20L), "Fewer than 2 variable features")
mat_neg <- mat - 100.0
expect_error(run_consensus_cluster_pcoa_permanova(mat_neg, max_k = 3L, reps = 20L, pcoa_distance = "bray"), "non-negative")
expect_error(run_consensus_cluster_pcoa_permanova(mat, max_k = 3.5, reps = 20L), "single finite integer")
expect_error(run_consensus_cluster_pcoa_permanova(mat, max_k = 3L, reps = 20L, scale_rows = 1), "logical TRUE/FALSE")
expect_error(run_consensus_cluster_pcoa_permanova(mat, max_k = 3L, k_select = 4L, reps = 20L), "k_select")
stopifnot(!file.exists(file.path(tmp_cwd, "Rplots.pdf")))

# 6. Write deterministic full-precision outputs
setwd(old_cwd)
utils::write.csv(res_bray$assignments, file.path(args$out, "consensus_assignments.csv"), row.names = FALSE)
utils::write.csv(res_bray$pac_summary, file.path(args$out, "consensus_pac_summary.csv"), row.names = FALSE)
utils::write.csv(res_bray$pcoa_variance, file.path(args$out, "pcoa_variance.csv"), row.names = FALSE)
utils::write.csv(res_bray$descriptive_separation, file.path(args$out, "descriptive_separation.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE, digits = NA)
}

writeLines(sprintf(
  '{"scope":"Non-reproduction engineering replay on public GEO GSE63142 asthma bulk slice (%d lactylation-intersection genes x %d samples; explicit max_k=3L/reps=30L, prod defaults=6L/1000L); strictly descriptive-only ConsensusClusterPlus + PAC + PCoA + descriptive distance R^2 with circular PERMANOVA p-values suppressed (7/7 i.i.d. N(0,1) noise runs NA), optional external_groups/permanova_perms inference path removed, zero Rplots.pdf leak, km+pearson/NA-name/whitespace/non-int/non-bool guards, and key-shuffle invariance.","checks":["entities=%d, features=%d, k_select=2","pac_k2=%.4f, descriptive_r2=%.4f, self_cluster_p_value=NA","inferential_permanova_supported=false, external_groups_and_perms_args_rejected=true","null_noise_7_of_7_p_suppressed=true","rplots_pdf_leaked=false","key_shuffle_invariant=true","km_pearson_na_ws_type_guards_rejected=true","params_used_with_versions_complete=true"]}',
  nrow(mat), ncol(mat), ncol(mat), nrow(mat),
  res_bray$pac_summary$pac[res_bray$pac_summary$k == 2L],
  sep$descriptive_r2
), file.path(args$out, "checks.json"), useBytes = TRUE)
