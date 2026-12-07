#!/usr/bin/env Rscript
# 8-Negative-Counterexample Automated Regression Suite for ctrp-prrophetic-bulk-drug
invisible(Sys.setlocale("LC_COLLATE", "C"))

args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
test_dir <- if (length(f_arg) > 0L) dirname(normalizePath(sub("^--file=", "", f_arg[1L]), winslash = "/")) else getwd()
method_dir <- normalizePath(file.path(test_dir, ".."), winslash = "/")
code_dir <- file.path(method_dir, "code")
ex_dir   <- file.path(method_dir, "example")

source(file.path(code_dir, "ctrp_prrophetic_bulk_drug.R"))

expect_error <- function(expr, pattern = NULL) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  if (!inherits(err, "error")) stop("Expected error was NOT raised!")
  if (!is.null(pattern) && !grepl(pattern, conditionMessage(err), ignore.case = TRUE)) {
    stop(sprintf("Error message '%s' did not match pattern '%s'", conditionMessage(err), pattern))
  }
  invisible(err)
}

tr_expr_df <- utils::read.csv(file.path(ex_dir, "ctrp_mini_train_expr.csv"), check.names = FALSE, stringsAsFactors = FALSE)
tr_auc_df  <- utils::read.csv(file.path(ex_dir, "ctrp_mini_train_auc.csv"),  check.names = FALSE, stringsAsFactors = FALSE)
te_expr_df <- utils::read.csv(file.path(ex_dir, "ctrp_mini_test_expr.csv"),  check.names = FALSE, stringsAsFactors = FALSE)
meta_df    <- utils::read.csv(file.path(ex_dir, "ctrp_mini_sample_meta.csv"), check.names = FALSE, stringsAsFactors = FALSE)

# Also construct matrix inputs for dual-entry testing
tr_mat <- as.matrix(tr_expr_df[, -1L, drop = FALSE]); rownames(tr_mat) <- tr_expr_df$gene
auc_mat <- as.matrix(tr_auc_df[, -1L, drop = FALSE]); rownames(auc_mat) <- tr_auc_df$cell_line
te_mat <- as.matrix(te_expr_df[, -1L, drop = FALSE]); rownames(te_mat) <- te_expr_df$gene

base_res <- run_ctrp_prrophetic_bulk_drug(
  train_expr = tr_expr_df,
  train_auc  = tr_auc_df,
  test_expr  = te_expr_df,
  sample_meta = meta_df,
  min_overlap_genes = 20L
)

# 1. Row/column shuffle determinism invariance
cat("[Test 1/8] Row/column shuffle determinism ... ")
set.seed(12345L)
tr_s <- tr_expr_df[sample(nrow(tr_expr_df)), c(1L, 1L + sample(ncol(tr_expr_df) - 1L))]
auc_s <- tr_auc_df[sample(nrow(tr_auc_df)), c(1L, 1L + sample(ncol(tr_auc_df) - 1L))]
te_s <- te_expr_df[sample(nrow(te_expr_df)), c(1L, 1L + sample(ncol(te_expr_df) - 1L))]
meta_s <- meta_df[sample(nrow(meta_df)), sample(ncol(meta_df))]
res_1 <- run_ctrp_prrophetic_bulk_drug(tr_s, auc_s, te_s, meta_s, min_overlap_genes = 20L)
stopifnot(
  identical(base_res$drug_summary$drug, res_1$drug_summary$drug),
  max(abs(base_res$drug_summary$r - res_1$drug_summary$r)) < 1e-12,
  max(abs(base_res$drug_summary$p_value - res_1$drug_summary$p_value)) < 1e-12,
  max(abs(base_res$drug_summary$fdr - res_1$drug_summary$fdr)) < 1e-12,
  max(abs(base_res$drug_summary$wilcox_p - res_1$drug_summary$wilcox_p)) < 1e-12,
  identical(base_res$predicted_auc$sample_id, res_1$predicted_auc$sample_id),
  max(abs(as.matrix(base_res$predicted_auc[, -(1:3)]) - as.matrix(res_1$predicted_auc[, -(1:3)]))) < 1e-12
)
cat("PASS\n")

# 2. Dual-entry (matrix vs data.frame) & group-label / score-sign symmetry
cat("[Test 2/8] Dual-entry & group-label symmetry ... ")
res_mat <- run_ctrp_prrophetic_bulk_drug(tr_mat, auc_mat, te_mat, meta_df, min_overlap_genes = 20L)
stopifnot(
  identical(base_res$drug_summary$drug, res_mat$drug_summary$drug),
  max(abs(base_res$drug_summary$r - res_mat$drug_summary$r)) < 1e-12,
  max(abs(base_res$drug_summary$fdr - res_mat$drug_summary$fdr)) < 1e-12
)
res_swap <- run_ctrp_prrophetic_bulk_drug(
  tr_expr_df, tr_auc_df, te_expr_df, meta_df,
  high_label = "MBDS-low", low_label = "MBDS-high",
  min_overlap_genes = 20L
)
m_sw <- match(base_res$drug_summary$drug, res_swap$drug_summary$drug)
stopifnot(
  max(abs(base_res$drug_summary$r - res_swap$drug_summary$r[m_sw])) < 1e-12,
  max(abs(base_res$drug_summary$wilcox_p - res_swap$drug_summary$wilcox_p[m_sw])) < 1e-12,
  max(abs(base_res$drug_summary$wilcox_fdr - res_swap$drug_summary$wilcox_fdr[m_sw])) < 1e-12,
  max(abs(base_res$drug_summary$mean_auc_high - res_swap$drug_summary$mean_auc_low[m_sw])) < 1e-12,
  max(abs(base_res$drug_summary$mean_auc_low - res_swap$drug_summary$mean_auc_high[m_sw])) < 1e-12,
  max(abs(base_res$drug_summary$diff_mean_high_minus_low + res_swap$drug_summary$diff_mean_high_minus_low[m_sw])) < 1e-12
)
meta_neg <- meta_df; meta_neg$score <- -meta_neg$score
res_neg <- run_ctrp_prrophetic_bulk_drug(
  tr_expr_df, tr_auc_df, te_expr_df, meta_neg,
  high_label = "MBDS-high", low_label = "MBDS-low",
  min_overlap_genes = 20L
)
m_ng <- match(base_res$drug_summary$drug, res_neg$drug_summary$drug)
stopifnot(
  max(abs(base_res$drug_summary$r + res_neg$drug_summary$r[m_ng])) < 1e-12,
  max(abs(base_res$drug_summary$p_value - res_neg$drug_summary$p_value[m_ng])) < 1e-12,
  max(abs(base_res$drug_summary$fdr - res_neg$drug_summary$fdr[m_ng])) < 1e-12
)
cat("PASS\n")

# 3. Zero gene overlap OR overlap below min_overlap_genes MUST explicitly error
cat("[Test 3/8] Zero / insufficient gene overlap explicit error ... ")
te_zero <- te_expr_df; te_zero$gene <- paste0("FOREIGN_", seq_len(nrow(te_zero)))
expect_error(run_ctrp_prrophetic_bulk_drug(tr_expr_df, tr_auc_df, te_zero, meta_df, min_overlap_genes = 20L), "Zero overlapping genes")
# Default production threshold min_overlap_genes = 200L MUST reject 60-gene mini fixture!
expect_error(run_ctrp_prrophetic_bulk_drug(tr_expr_df, tr_auc_df, te_expr_df, meta_df), "min_overlap_genes=200")
cat("PASS\n")

# 4. Duplicate sample IDs & missing required metadata columns MUST explicitly error
cat("[Test 4/8] Duplicate sample IDs & missing group column explicit error ... ")
meta_dup <- rbind(meta_df, meta_df[1L, , drop = FALSE])
expect_error(run_ctrp_prrophetic_bulk_drug(tr_expr_df, tr_auc_df, te_expr_df, meta_dup, min_overlap_genes = 20L), "duplicate")
te_dup_col <- te_expr_df; names(te_dup_col)[3L] <- names(te_dup_col)[2L]
expect_error(run_ctrp_prrophetic_bulk_drug(tr_expr_df, tr_auc_df, te_dup_col, meta_df, min_overlap_genes = 20L), "unique")
meta_missing_grp <- meta_df[, c("sample_id", "score"), drop = FALSE]
expect_error(run_ctrp_prrophetic_bulk_drug(tr_expr_df, tr_auc_df, te_expr_df, meta_missing_grp, min_overlap_genes = 20L), "missing")
cat("PASS\n")

# 5. Foreign redundant columns & adversarial internal-name collision safety
cat("[Test 5/8] Foreign redundant columns & zero internal-column collision ... ")
meta_adv <- data.frame(
  custom_pid = meta_df$sample_id,
  custom_mbds = meta_df$score,
  custom_arm = meta_df$group,
  sample_id = paste0("TRAP_", seq_len(nrow(meta_df))),
  score = rep(-999, nrow(meta_df)),
  group = rep("TRAP_GRP", nrow(meta_df)),
  drug = rep("FAKE_DRUG", nrow(meta_df)),
  r = rep(0, nrow(meta_df)),
  p_value = rep(1, nrow(meta_df)),
  fdr = rep(1, nrow(meta_df)),
  stringsAsFactors = FALSE
)
res_adv <- run_ctrp_prrophetic_bulk_drug(
  tr_expr_df, tr_auc_df, te_expr_df, meta_adv,
  sample_id_col = "custom_pid", score_col = "custom_mbds", group_col = "custom_arm",
  min_overlap_genes = 20L
)
stopifnot(
  identical(base_res$drug_summary$drug, res_adv$drug_summary$drug),
  max(abs(base_res$drug_summary$r - res_adv$drug_summary$r)) < 1e-12,
  max(abs(base_res$drug_summary$wilcox_p - res_adv$drug_summary$wilcox_p)) < 1e-12
)
cat("PASS\n")

# 6. Exact Pearson/Wilcoxon & full-family BH FDR math & value-range verification
cat("[Test 6/8] Exact Pearson/Wilcoxon & full-family BH FDR math ... ")
ds <- base_res$drug_summary
pd <- base_res$predicted_auc
stopifnot(
  all(ds$r >= -1 & ds$r <= 1),
  all(ds$p_value >= 0 & ds$p_value <= 1),
  all(ds$fdr >= 0 & ds$fdr <= 1),
  all(ds$wilcox_p >= 0 & ds$wilcox_p <= 1),
  all(ds$wilcox_fdr >= 0 & ds$wilcox_fdr <= 1)
)
re_fdr <- stats::p.adjust(ds$p_value, method = "BH")
re_wfdr <- stats::p.adjust(ds$wilcox_p, method = "BH")
stopifnot(
  max(abs(ds$fdr - re_fdr)) < 1e-15,
  max(abs(ds$wilcox_fdr - re_wfdr)) < 1e-15
)
for (i in seq_len(nrow(ds))) {
  dn <- ds$drug[i]
  v <- pd[[dn]]
  ct_ref <- stats::cor.test(v, pd$score, method = "pearson")
  wt_ref <- stats::wilcox.test(v[pd$group == "MBDS-high"], v[pd$group == "MBDS-low"], exact = FALSE)
  stopifnot(
    abs(ds$r[i] - as.numeric(ct_ref$estimate)) < 1e-12,
    abs(ds$p_value[i] - as.numeric(ct_ref$p.value)) < 1e-12,
    abs(ds$wilcox_p[i] - as.numeric(wt_ref$p.value)) < 1e-12
  )
}
cat("PASS\n")

# 7. Trailing optional parameter positional backward compatibility
cat("[Test 7/8] Positional compatibility with trailing optional parameters ... ")
f_names <- names(formals(run_ctrp_prrophetic_bulk_drug))
stopifnot(identical(f_names[1:4], c("train_expr", "train_auc", "test_expr", "sample_meta")))
# Positional call for first 7 args + named small-fixture min_overlap_genes
res_pos <- run_ctrp_prrophetic_bulk_drug(
  tr_expr_df, tr_auc_df, te_expr_df, meta_df,
  "sample_id", "score", "group",
  min_overlap_genes = 20L
)
stopifnot(
  identical(base_res$drug_summary$drug, res_pos$drug_summary$drug),
  max(abs(base_res$drug_summary$r - res_pos$drug_summary$r)) < 1e-12
)
# Production signature defaults verified directly via formals()
fml <- formals(run_ctrp_prrophetic_bulk_drug)
stopifnot(
  identical(eval(fml$batch_correct), "eb"),
  identical(eval(fml$power_transform), TRUE),
  identical(eval(fml$fdr_method), "BH"),
  identical(eval(fml$min_overlap_genes), 200L)
)
cat("PASS\n")

# 8. Zero absolute drive-path leakage across ALL outputs & params_used.json
cat("[Test 8/8] Zero absolute drive-path leakage across all outputs ... ")
tmp_out <- tempfile("ctrp_test_out_")
on.exit(unlink(tmp_out, recursive = TRUE), add = TRUE)
res_out <- run_ctrp_prrophetic_bulk_drug(
  tr_expr_df, tr_auc_df, te_expr_df, meta_df,
  min_overlap_genes = 20L,
  output_dir = tmp_out
)
out_files <- list.files(tmp_out, full.names = TRUE)
stopifnot(all(c("ctrp_drug_sensitivity_summary.csv", "ctrp_predicted_auc.csv", "params_used.json") %in% basename(out_files)))
abs_pat <- paste0("([A-Za-z]:[/\\\\]|", "/", "Users", "/|", "/", "home", "/)")
for (fp in out_files) {
  txt <- paste(readLines(fp, warn = FALSE), collapse = "\n")
  if (grepl(abs_pat, txt)) {
    stop(sprintf("Absolute path leaked in output file: %s", basename(fp)))
  }
}
cat("PASS\n")

# 9. Factor-encoded numeric score exact equivalence vs numeric (never silent factor-level code coercion)
cat("[Test 9/10] Factor vs numeric score exact equivalence & non-numeric factor rejection ... ")
meta_fac <- meta_df
meta_fac$score <- factor(as.character(meta_df$score), levels = rev(sort(unique(as.character(meta_df$score)))))
res_fac <- run_ctrp_prrophetic_bulk_drug(tr_expr_df, tr_auc_df, te_expr_df, meta_fac, min_overlap_genes = 20L)
stopifnot(
  identical(base_res$drug_summary$drug, res_fac$drug_summary$drug),
  max(abs(base_res$drug_summary$r - res_fac$drug_summary$r)) < 1e-12,
  max(abs(base_res$drug_summary$p_value - res_fac$drug_summary$p_value)) < 1e-12,
  max(abs(base_res$drug_summary$fdr - res_fac$drug_summary$fdr)) < 1e-12
)
meta_bad_fac <- meta_df
meta_bad_fac$score <- factor(paste0("bad_", seq_len(nrow(meta_df))))
expect_error(run_ctrp_prrophetic_bulk_drug(tr_expr_df, tr_auc_df, te_expr_df, meta_bad_fac, min_overlap_genes = 20L), "non-numeric")
cat("PASS\n")

# 10. Unsupported batch_correct='standardize' rejected upfront + pre-pRRophetic gene count note
cat("[Test 10/10] batch_correct='standardize' upfront rejection & pre-pRRophetic gene count field ... ")
expect_error(
  run_ctrp_prrophetic_bulk_drug(tr_expr_df, tr_auc_df, te_expr_df, meta_df, batch_correct = "standardize", min_overlap_genes = 20L),
  "eb.*qn.*none"
)
stopifnot(
  identical(base_res$params_used$n_genes_pre_prrophetic_positive_var, 60L),
  identical(base_res$params_used$n_genes_effective, 60L),
  grepl("doVariableSelection", base_res$params_used$prrophetic_low_var_filter_note)
)
cat("PASS\n")

cat("[ALL 10/10 NEGATIVE COUNTEREXAMPLE & REGRESSION TESTS PASSED]\n")
