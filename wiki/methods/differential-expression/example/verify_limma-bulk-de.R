#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "limma_bulk_de.R"))

df <- utils::read.csv(file.path(args$example, "tcga_paad_expr_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta <- utils::read.csv(file.path(args$example, "tcga_paad_meta_slice.csv"), stringsAsFactors = FALSE)
mat <- as.matrix(df[, -1, drop = FALSE]); rownames(mat) <- df$gene
mat <- mat[, meta$sample, drop = FALSE]

res <- run_limma_bulk_de(mat, meta, group_col = "group", ref_level = "LMIC_Low", alt_level = "LMIC_High")
pu <- attr(res, "params_used")
stopifnot(
  nrow(res) == nrow(mat),
  all(is.finite(res$logFC)),
  all(res$P.Value >= 0 & res$P.Value <= 1),
  identical(pu$ref_level, "LMIC_Low"),
  identical(pu$alt_level, "LMIC_High"),
  identical(pu$sample_id_alignment, "column:sample"),
  isFALSE(pu$trend), isFALSE(pu$robust),
  nzchar(pu$limma_version), nzchar(pu$estimator)
)

# Shuffled metadata parity + covariate & trend/robust options
set.seed(123L)
meta_shuf <- meta[sample.int(nrow(meta)), , drop = FALSE]
res_shuf <- run_limma_bulk_de(mat, meta_shuf, group_col = "group", ref_level = "LMIC_Low", alt_level = "LMIC_High", sample_id_col = "sample")
stopifnot(isTRUE(all.equal(res, res_shuf, tolerance = 1e-12, check.attributes = FALSE)))

res_cov <- run_limma_bulk_de(mat, meta, group_col = "group", ref_level = "LMIC_Low", alt_level = "LMIC_High", covariate_cols = "batch", trend = TRUE, robust = TRUE)
pu_cov <- attr(res_cov, "params_used")
stopifnot(isTRUE(pu_cov$trend), isTRUE(pu_cov$robust), identical(pu_cov$covariate_cols, "batch"))

# BLOCKER regression: covariate literally named 'grp' MUST NOT collide with internal contrast column!
# (a) 8-sample arm (A/B) + reversed collinear covariate named 'grp' MUST error on collinearity
set.seed(7L)
syn_e <- matrix(stats::rnorm(10L * 8L, 5, 0.1), nrow = 10L, ncol = 8L,
                dimnames = list(paste0("SG", 1:10), paste0("SS", 1:8)))
syn_e[1, 5:8] <- syn_e[1, 5:8] + 4.0
syn_m_collin <- data.frame(
  sample_id = colnames(syn_e),
  arm = c(rep("A", 4L), rep("B", 4L)),
  grp = c(rep("B", 4L), rep("A", 4L)),
  stringsAsFactors = FALSE
)
expect_error(run_limma_bulk_de(syn_e, syn_m_collin, group_col = "arm", ref_level = "A", alt_level = "B", covariate_cols = "grp"))
# (b) Non-collinear covariate named 'grp' runs cleanly AND main effect SG1 is strictly positive (~ +4.0, B vs A, never sign-flipped!)
syn_m_ok <- data.frame(
  sample_id = colnames(syn_e),
  arm = c(rep("A", 4L), rep("B", 4L)),
  grp = c("X", "Y", "X", "Y", "X", "Y", "X", "Y"),
  stringsAsFactors = FALSE
)
res_grp_cov <- run_limma_bulk_de(syn_e, syn_m_ok, group_col = "arm", ref_level = "A", alt_level = "B", covariate_cols = "grp")
sg1_fc <- res_grp_cov$logFC[res_grp_cov$gene == "SG1"]
stopifnot(length(sg1_fc) == 1L, sg1_fc > 3.0)

# Negative guards: omitted ref/alt_level, rownames vs sample conflict, non-finite expr, <2 samples/arm
expect_error(run_limma_bulk_de(mat, meta, group_col = "group"))
meta_conf <- meta; rownames(meta_conf) <- meta$sample; meta_conf$sample <- rev(meta$sample)
expect_error(run_limma_bulk_de(mat, meta_conf, group_col = "group", ref_level = "LMIC_Low", alt_level = "LMIC_High", sample_id_col = "sample"))
mat_na <- mat; mat_na[1, 1] <- NA_real_
expect_error(run_limma_bulk_de(mat_na, meta, group_col = "group", ref_level = "LMIC_Low", alt_level = "LMIC_High"))
meta_one <- meta; meta_one$group <- "LMIC_Low"; meta_one$group[1] <- "LMIC_High"
expect_error(run_limma_bulk_de(mat, meta_one, group_col = "group", ref_level = "LMIC_Low", alt_level = "LMIC_High"))

utils::write.csv(res, file.path(args$out, "limma_de_results.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
n_sig <- sum(res$adj.P.Val < 0.05, na.rm = TRUE)
writeLines(
  sprintf(
    '{"scope":"Real TCGA-PAAD bulk expression slice (%d genes x %d samples, LMIC_High vs LMIC_Low); verified explicit ref/alt levels, covariate & trend/robust options, dual-entry sample_id/rownames parity & conflict rejection, finite & >=2/arm guards, and complete params_used receipt.","checks":["genes_tested=%d","fdr_lt_0.05=%d","pvals_valid=true","covariate_trend_robust_and_shuffled_parity=true","missing_levels_na_keyconflict_and_small_arm_rejected=true","params_used_with_version_complete=true"]}',
    nrow(res), ncol(mat), nrow(res), n_sig
  ),
  file.path(args$out, "checks.json"),
  useBytes = TRUE
)
