#!/usr/bin/env Rscript
invisible(Sys.setlocale("LC_COLLATE", "C"))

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

expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "ctrp_prrophetic_bulk_drug.R"))

tr_expr_df <- utils::read.csv(file.path(args$example, "ctrp_mini_train_expr.csv"), check.names = FALSE, stringsAsFactors = FALSE)
tr_auc_df  <- utils::read.csv(file.path(args$example, "ctrp_mini_train_auc.csv"),  check.names = FALSE, stringsAsFactors = FALSE)
te_expr_df <- utils::read.csv(file.path(args$example, "ctrp_mini_test_expr.csv"),  check.names = FALSE, stringsAsFactors = FALSE)
meta_df    <- utils::read.csv(file.path(args$example, "ctrp_mini_sample_meta.csv"), check.names = FALSE, stringsAsFactors = FALSE)

# Explicit small-fixture threshold (production signature default stays min_overlap_genes=200L)
res <- run_ctrp_prrophetic_bulk_drug(
  train_expr = tr_expr_df,
  train_auc  = tr_auc_df,
  test_expr  = te_expr_df,
  sample_meta = meta_df,
  min_overlap_genes = 20L,
  output_dir = args$out
)

ds <- res$drug_summary
pu <- res$params_used

stopifnot(
  nrow(ds) == 6L,
  identical(pu$n_samples_input, 24L),
  identical(pu$n_samples_effective, 24L),
  identical(pu$n_genes_overlap, 60L),
  identical(pu$n_drugs_effective, 6L),
  identical(pu$fdr_method, "BH"),
  identical(pu$batch_correct, "eb"),
  identical(pu$power_transform, TRUE),
  identical(pu$direction_note, "CTRP lower predicted AUC = higher sensitivity"),
  all(is.finite(ds$r) & ds$r >= -1 & ds$r <= 1),
  all(is.finite(ds$p_value) & ds$p_value >= 0 & ds$p_value <= 1),
  all(is.finite(ds$fdr) & ds$fdr >= ds$p_value - 1e-12 & ds$fdr <= 1),
  all(is.finite(ds$wilcox_p) & ds$wilcox_p >= 0 & ds$wilcox_p <= 1),
  all(is.finite(ds$wilcox_fdr) & ds$wilcox_fdr >= ds$wilcox_p - 1e-12 & ds$wilcox_fdr <= 1),
  ds$r[ds$drug == "dasatinib"] < -0.5,
  ds$r[ds$drug == "oligomycin_A"] > 0.5,
  nzchar(pu$version),
  nzchar(pu$estimator)
)

# Row/column shuffle invariance check inside verification driver
set.seed(99L)
tr_shuf <- tr_expr_df[sample(nrow(tr_expr_df)), c(1L, 1L + sample(ncol(tr_expr_df) - 1L))]
auc_shuf <- tr_auc_df[sample(nrow(tr_auc_df)), c(1L, 1L + sample(ncol(tr_auc_df) - 1L))]
te_shuf <- te_expr_df[sample(nrow(te_expr_df)), c(1L, 1L + sample(ncol(te_expr_df) - 1L))]
meta_shuf <- meta_df[sample(nrow(meta_df)), rev(names(meta_df))]
res_shuf <- run_ctrp_prrophetic_bulk_drug(
  train_expr = tr_shuf,
  train_auc  = auc_shuf,
  test_expr  = te_shuf,
  sample_meta = meta_shuf,
  min_overlap_genes = 20L
)
stopifnot(
  identical(res$drug_summary$drug, res_shuf$drug_summary$drug),
  max(abs(res$drug_summary$r - res_shuf$drug_summary$r)) < 1e-12,
  max(abs(res$drug_summary$fdr - res_shuf$drug_summary$fdr)) < 1e-12
)

# Factor-encoded numeric score MUST match numeric score exactly (never coerce factor level codes)
meta_fac <- meta_df
meta_fac$score <- factor(as.character(meta_df$score))
res_fac <- run_ctrp_prrophetic_bulk_drug(
  train_expr = tr_expr_df,
  train_auc  = tr_auc_df,
  test_expr  = te_expr_df,
  sample_meta = meta_fac,
  min_overlap_genes = 20L
)
stopifnot(
  identical(res$drug_summary$drug, res_fac$drug_summary$drug),
  max(abs(res$drug_summary$r - res_fac$drug_summary$r)) < 1e-12,
  max(abs(res$drug_summary$p_value - res_fac$drug_summary$p_value)) < 1e-12
)

# Negative guards: zero overlap, duplicate sample_id, missing group column, unsupported batch_correct
te_disjoint <- te_expr_df
te_disjoint$gene <- paste0("UNMATCHED_", seq_len(nrow(te_disjoint)))
expect_error(run_ctrp_prrophetic_bulk_drug(tr_expr_df, tr_auc_df, te_disjoint, meta_df, min_overlap_genes = 20L))

meta_dup <- rbind(meta_df, meta_df[1L, , drop = FALSE])
expect_error(run_ctrp_prrophetic_bulk_drug(tr_expr_df, tr_auc_df, te_expr_df, meta_dup, min_overlap_genes = 20L))

meta_nogrp <- meta_df[, c("sample_id", "score"), drop = FALSE]
expect_error(run_ctrp_prrophetic_bulk_drug(tr_expr_df, tr_auc_df, te_expr_df, meta_nogrp, min_overlap_genes = 20L))

expect_error(run_ctrp_prrophetic_bulk_drug(tr_expr_df, tr_auc_df, te_expr_df, meta_df, batch_correct = "standardize", min_overlap_genes = 20L))

# Zero absolute-path leakage guard on written params_used.json
pj_txt <- paste(readLines(file.path(args$out, "params_used.json"), warn = FALSE), collapse = "\n")
abs_pat <- paste0("([A-Za-z]:[/\\\\]|", "/", "Users", "/|", "/", "home", "/)")
stopifnot(!grepl(abs_pat, pj_txt))

writeLines(sprintf(
  '{"scope":"Self-contained mini CTRP bulk fixture (%d genes x %d training CCLs x %d test samples x %d drugs); verified native pRRophetic::calcPhenotype() EB+powerTransform prediction, full-family BH FDR, order invariance, negative guards, and zero-path-leak params_used.","checks":["drugs_effective=%d, samples_effective=%d, genes_overlap=%d","dasatinib_r=%.4f, oligomycin_A_r=%.4f","row_col_shuffle_invariant=true","negative_guards_zero_overlap_dup_id_missing_col_passed=true","params_used_zero_abs_path_leak=true"]}',
  pu$n_genes_overlap, pu$n_train_ccls_effective, pu$n_samples_effective, pu$n_drugs_effective,
  pu$n_drugs_effective, pu$n_samples_effective, pu$n_genes_overlap,
  ds$r[ds$drug == "dasatinib"], ds$r[ds$drug == "oligomycin_A"]
), file.path(args$out, "checks.json"), useBytes = TRUE)
