#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "libra_singlecell_donor_boundary.R"))

expr_df <- utils::read.csv(file.path(args$example, "ptc_myeloid_libra_counts.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta_df <- utils::read.csv(file.path(args$example, "ptc_myeloid_libra_meta.csv"), stringsAsFactors = FALSE)
cts <- as.matrix(expr_df[, -1, drop = FALSE])
rownames(cts) <- as.character(expr_df$gene)
cts_sp <- Matrix::Matrix(cts, sparse = TRUE)

# Explicitly pass small-fixture min_cells=3L, min_reps=1L (production defaults stay 10L / 2L)
res <- run_libra_singlecell_donor_boundary(
  cts_sp, meta_df,
  replicate_col = "replicate",
  cell_type_col = "cell_type",
  label_col = "label",
  case_label = "LN+",
  ref_label = "LN-",
  min_cells = 3L,
  min_reps = 1L
)
pu <- res$params_used
stopifnot(
  nrow(res$de_table) >= 50L,
  isTRUE(res$donor_collinear_warning),
  identical(res$inference_scope, "descriptive_singlecell_only"),
  is.finite(res$aligned_sign_cor) && res$aligned_sign_cor > 0.5,
  all(is.finite(res$de_table$delta_pct)),
  all(is.finite(res$de_table$p_val_adj_BH)),
  isTRUE(pu$input_was_sparse),
  isTRUE(pu$sparse_preserved),
  identical(pu$min_cells, 3L),
  identical(pu$min_reps, 1L),
  nzchar(pu$libra_version),
  nzchar(pu$estimator)
)

# Negative guards: omitted labels, empty post-filter arm, production min_reps=2L rejecting 1-donor arm, negative sparse counts, rownames conflict
expect_error(run_libra_singlecell_donor_boundary(cts_sp, meta_df, min_cells = 3L, min_reps = 1L))
expect_error(run_libra_singlecell_donor_boundary(cts_sp, meta_df, case_label = "ABSENT_ARM", ref_label = "LN-", min_cells = 3L, min_reps = 1L))
expect_error(run_libra_singlecell_donor_boundary(cts_sp, meta_df, case_label = "LN+", ref_label = "LN-"))
cts_neg <- cts_sp; cts_neg@x[1] <- -1
expect_error(run_libra_singlecell_donor_boundary(cts_neg, meta_df, case_label = "LN+", ref_label = "LN-", min_cells = 3L, min_reps = 1L))
meta_conf <- meta_df; rownames(meta_conf) <- meta_df$cell_id; meta_conf$cell_id <- rev(meta_df$cell_id)
expect_error(run_libra_singlecell_donor_boundary(cts_sp, meta_conf, case_label = "LN+", ref_label = "LN-", min_cells = 3L, min_reps = 1L))

utils::write.csv(res$de_table, file.path(args$out, "libra_de_table.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}

writeLines(sprintf(
  '{"scope":"Real pmc13788201 tumor myeloid scRNA sparse slice (%d genes x %d cells; LN+ n=%d donor vs LN- n=%d donors; explicit min_cells=3L/min_reps=1L, production defaults 10L/2L); verified sparse dgCMatrix preservation, explicit case/ref labels, post-filter empty-arm & min_reps & negative-count & key-conflict rejection, sign alignment, and complete params_used.","checks":["genes_tested=%d, aligned_sign_cor=%.4f, sign_flipped=%s","donor_collinear_warning=%s, inference_scope=%s","sparse_preserved=true, delta_pct_and_padj_BH_finite=true","missing_labels_empty_arm_neg_and_keyconflict_rejected=true","params_used_with_versions_complete=true"]}',
  nrow(cts_sp), ncol(cts_sp), res$n_donors_case, res$n_donors_ref,
  nrow(res$de_table), res$aligned_sign_cor, tolower(as.character(res$sign_flipped)),
  tolower(as.character(res$donor_collinear_warning)), res$inference_scope
), file.path(args$out, "checks.json"), useBytes = TRUE)
