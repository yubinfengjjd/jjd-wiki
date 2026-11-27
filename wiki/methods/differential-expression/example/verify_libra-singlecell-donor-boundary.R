#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "libra_singlecell_donor_boundary.R"))

expr_df <- utils::read.csv(file.path(args$example, "ptc_myeloid_libra_counts.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta_df <- utils::read.csv(file.path(args$example, "ptc_myeloid_libra_meta.csv"), stringsAsFactors = FALSE)
cts <- as.matrix(expr_df[, -1, drop = FALSE])
rownames(cts) <- as.character(expr_df$gene)

res <- run_libra_singlecell_donor_boundary(
  cts, meta_df,
  replicate_col = "replicate",
  cell_type_col = "cell_type",
  label_col = "label",
  case_label = "LN+",
  ref_label = "LN-",
  min_cells = 3L,
  min_reps = 1L
)

stopifnot(nrow(res$de_table) >= 50L)
stopifnot(isTRUE(res$donor_collinear_warning))
stopifnot(identical(res$inference_scope, "descriptive_singlecell_only"))
stopifnot(is.finite(res$aligned_sign_cor) && res$aligned_sign_cor > 0.5)
stopifnot(all(is.finite(res$de_table$delta_pct)))
stopifnot(all(is.finite(res$de_table$p_val_adj_BH)))

utils::write.csv(res$de_table, file.path(args$out, "libra_de_table.csv"), row.names = FALSE)

writeLines(sprintf(
  '{"scope":"Real pmc13788201 tumor myeloid scRNA slice (%d genes x %d cells; LN+ n=%d donor vs LN- n=%d donors); verified native Libra::run_de single-cell Wilcoxon, delta_pct calculation, empirical sign-alignment self-check, and mandatory donor-collinearity boundary downgrade to descriptive_singlecell_only.","checks":["genes_tested=%d, aligned_sign_cor=%.4f, sign_flipped=%s","donor_collinear_warning=%s, inference_scope=%s","delta_pct_and_padj_BH_finite=true"]}',
  nrow(cts), ncol(cts), res$n_donors_case, res$n_donors_ref,
  nrow(res$de_table), res$aligned_sign_cor, tolower(as.character(res$sign_flipped)),
  tolower(as.character(res$donor_collinear_warning)), res$inference_scope
), file.path(args$out, "checks.json"), useBytes = TRUE)
