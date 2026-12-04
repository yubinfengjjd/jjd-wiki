#!/usr/bin/env Rscript
# Verification driver for differential-expression / deseq2-mrseq-de

parse_args <- function(argv) {
  out <- list()
  i <- 1L
  while (i <= length(argv)) {
    if (startsWith(argv[i], "--") && i < length(argv)) {
      out[[substring(argv[i], 3L)]] <- argv[i + 1L]
      i <- i + 2L
    } else {
      i <- i + 1L
    }
  }
  out
}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "deseq2_mrseq_de.R"))

cnt_df <- utils::read.csv(file.path(args$example, "mrseq_counts_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta_df <- utils::read.csv(file.path(args$example, "mrseq_meta_slice.csv"), stringsAsFactors = FALSE)
rownames(meta_df) <- meta_df$sample_id
counts_mat <- as.matrix(cnt_df[, -1, drop = FALSE])
rownames(counts_mat) <- cnt_df$gene_id
storage.mode(counts_mat) <- "integer"

res <- run_deseq2_mrseq_de(
  counts_mat = counts_mat,
  col_data = meta_df,
  group_col = "site",
  ref_level = "EM",
  alt_level = "IM",
  min_row_sum = 10L
)

deg <- res$results
pu <- res$params_used
stopifnot(
  nrow(deg) >= 100L,
  all(is.finite(deg$baseMean) & deg$baseMean >= 0),
  length(deg$pvalue[!is.na(deg$pvalue)]) >= 100L,
  all(deg$pvalue[!is.na(deg$pvalue)] >= 0 & deg$pvalue[!is.na(deg$pvalue)] <= 1),
  all(is.finite(res$size_factors) & res$size_factors > 0),
  identical(pu$ref_level, "EM"),
  identical(pu$alt_level, "IM"),
  identical(pu$design_formula, "~ site"),
  identical(pu$integer_tol, 0),
  nzchar(pu$deseq2_version),
  nzchar(pu$estimator)
)

# Shuffled metadata parity + covariate_cols adjustment test
set.seed(123L)
perm <- sample.int(nrow(meta_df))
meta_shuf <- meta_df[perm, , drop = FALSE]
res_shuf <- run_deseq2_mrseq_de(counts_mat, meta_shuf, group_col = "site", ref_level = "EM", alt_level = "IM", min_row_sum = 10L)
stopifnot(isTRUE(all.equal(res$results, res_shuf$results, tolerance = 1e-10)))

meta_cov <- meta_df
meta_cov$batch_cov <- ifelse(seq_len(nrow(meta_cov)) %% 2L == 0L, "B1", "B2")
res_cov <- run_deseq2_mrseq_de(
  counts_mat, meta_cov, group_col = "site", ref_level = "EM", alt_level = "IM",
  covariate_cols = "batch_cov", min_row_sum = 10L
)
stopifnot(identical(res_cov$params_used$covariate_cols, "batch_cov"), grepl("batch_cov", res_cov$params_used$design_formula))

# BLOCKER regression: covariate literally named 'group' MUST NOT collide with internal contrast column!
set.seed(19L)
syn_cnt <- matrix(stats::rpois(25L * 8L, lambda = 40), nrow = 25L, ncol = 8L,
                  dimnames = list(paste0("G", 1:25), paste0("S", 1:8)))
syn_cnt[1, 5:8] <- syn_cnt[1, 5:8] * 4L
syn_m_collin <- data.frame(
  sample_id = colnames(syn_cnt),
  arm = c(rep("A", 4L), rep("B", 4L)),
  group = c(rep("B", 4L), rep("A", 4L)),
  stringsAsFactors = FALSE
)
expect_error(run_deseq2_mrseq_de(syn_cnt, syn_m_collin, group_col = "arm", ref_level = "A", alt_level = "B", covariate_cols = "group"))
syn_m_ok <- data.frame(
  sample_id = colnames(syn_cnt),
  arm = c(rep("A", 4L), rep("B", 4L)),
  group = c("X", "Y", "X", "Y", "X", "Y", "X", "Y"),
  stringsAsFactors = FALSE
)
res_gcov <- run_deseq2_mrseq_de(syn_cnt, syn_m_ok, group_col = "arm", ref_level = "A", alt_level = "B", covariate_cols = "group")
g1_lfc <- res_gcov$results$log2FoldChange[res_gcov$results$gene_id == "G1"]
stopifnot(length(g1_lfc) == 1L, g1_lfc > 1.0)

# MAJOR regression (#8b): 162 - 1e-9 MUST be rejected under default integer_tol=0,
# and under explicit integer_tol=1e-6 MUST round to 162L (NOT truncate to 161L)!
syn_exact <- syn_cnt; syn_exact[2, 1] <- 162L
syn_eps   <- syn_exact; storage.mode(syn_eps) <- "double"; syn_eps[2, 1] <- 162 - 1e-9
expect_error(run_deseq2_mrseq_de(syn_eps, syn_m_ok, group_col = "arm", ref_level = "A", alt_level = "B"))
res_exact162 <- run_deseq2_mrseq_de(syn_exact, syn_m_ok, group_col = "arm", ref_level = "A", alt_level = "B")
res_eps162   <- run_deseq2_mrseq_de(syn_eps, syn_m_ok, group_col = "arm", ref_level = "A", alt_level = "B", integer_tol = 1e-6)
stopifnot(isTRUE(all.equal(res_exact162$results, res_eps162$results, tolerance = 1e-12)))

# Negative guards: missing ref_level/alt_level, float counts, negative counts, NA counts, rownames conflict, <2 samples/arm
expect_error(run_deseq2_mrseq_de(counts_mat, meta_df, group_col = "site"))
cnt_float <- counts_mat; storage.mode(cnt_float) <- "double"; cnt_float[1, 1] <- 12.5
expect_error(run_deseq2_mrseq_de(cnt_float, meta_df, group_col = "site", ref_level = "EM", alt_level = "IM"))
cnt_neg <- counts_mat; cnt_neg[1, 1] <- -1L
expect_error(run_deseq2_mrseq_de(cnt_neg, meta_df, group_col = "site", ref_level = "EM", alt_level = "IM"))
cnt_na <- counts_mat; cnt_na[1, 1] <- NA_integer_
expect_error(run_deseq2_mrseq_de(cnt_na, meta_df, group_col = "site", ref_level = "EM", alt_level = "IM"))
meta_conf <- meta_df; meta_conf$sample_id <- rev(meta_df$sample_id)
expect_error(run_deseq2_mrseq_de(counts_mat, meta_conf, group_col = "site", ref_level = "EM", alt_level = "IM", sample_id_col = "sample_id"))
meta_one <- meta_df; meta_one$site <- "EM"; meta_one$site[1] <- "IM"
expect_error(run_deseq2_mrseq_de(counts_mat, meta_one, group_col = "site", ref_level = "EM", alt_level = "IM"))

utils::write.csv(deg, file.path(args$out, "deseq2_results.csv"), row.names = FALSE)
norm_out <- data.frame(gene_id = rownames(res$log2_norm), res$log2_norm, check.names = FALSE)
utils::write.csv(norm_out, file.path(args$out, "deseq2_norm_log2.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}

n_sig <- sum(!is.na(deg$padj) & deg$padj < 0.05)
checks_json <- sprintf(
  '{\n  "scope": "Real PickSeq mrSEQ integer count slice (Nirmal 2022, %d genes x %d mROIs: IM vs EM); verified explicit ref/alt contrast, covariate_cols design, strict pre-coercion non-negative integer count validation, dual-entry sample_id/rownames parity & conflict rejection, >=2/arm guard, and complete params_used receipt.",\n  "checks": [\n    "genes_tested=%d, samples=%d",\n    "padj_lt_0.05_genes=%d",\n    "size_factors_positive_finite=true",\n    "covariate_design_and_shuffled_parity_verified=true",\n    "float_neg_na_keyconflict_and_small_arm_rejected=true",\n    "params_used_with_version_complete=true"\n  ]\n}\n',
  nrow(deg), nrow(meta_df), nrow(deg), nrow(meta_df), n_sig
)
writeLines(checks_json, con = file.path(args$out, "checks.json"), useBytes = TRUE)
