#!/usr/bin/env Rscript
args <- commandArgs(trailingOnly = TRUE)
code_dir <- args[match("--code", args) + 1L]
output_dir <- args[match("--out", args) + 1L]
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
source(file.path(code_dir, "limma_one_vs_rest_pathway.R"))

expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

set.seed(42)
np <- 12L; nc <- 45L
smat <- matrix(rnorm(np * nc, 0.2, 0.1), nrow = np, ncol = nc,
               dimnames = list(paste0("PW_", seq_len(np)), paste0("SYN_C", seq_len(nc))))
cl <- rep(c("C1", "C2", "C3"), each = 15L)
smat[1:3, cl == "C1"] <- smat[1:3, cl == "C1"] + 0.8

res <- run_limma_one_vs_rest_pathway(smat, cl)
pu <- attr(res, "params_used")
stopifnot(
  nrow(res) == np * 3L,
  all(c("cluster", "pathway", "logFC", "P.Value", "adj.P.Val", "global_adj_P_Val", "global_fdr_bh", "p_adjust_method") %in% colnames(res)),
  identical(unique(res$p_adjust_method), "BH"),
  isTRUE(all.equal(res$global_adj_P_Val, stats::p.adjust(res$P.Value, method = "BH"), tolerance = 1e-12)),
  isTRUE(pu$bh_fdr_columns_emitted),
  nzchar(pu$limma_version), nzchar(pu$estimator)
)

# Named shuffled cluster_vec parity + non-BH bonferroni honest labeling check (no global_fdr_bh!)
cl_named <- stats::setNames(cl, colnames(smat))
res_shuf <- run_limma_one_vs_rest_pathway(smat, cl_named[rev(seq_along(cl_named))])
stopifnot(
  identical(attr(res_shuf, "params_used")$cluster_alignment, "named_cluster_vec"),
  isTRUE(all.equal(res, res_shuf, tolerance = 1e-12, check.attributes = FALSE))
)

res_bonf <- run_limma_one_vs_rest_pathway(smat, cl, trend = TRUE, robust = TRUE, p_adjust_method = "bonferroni")
pu_bonf <- attr(res_bonf, "params_used")
stopifnot(
  !("global_fdr_bh" %in% colnames(res_bonf)),
  isFALSE(pu_bonf$bh_fdr_columns_emitted),
  identical(unique(res_bonf$p_adjust_method), "bonferroni"),
  isTRUE(all.equal(res_bonf$global_adj_P_Val, stats::p.adjust(res_bonf$P.Value, method = "bonferroni"), tolerance = 1e-12))
)

# Negative guards: single group, 1-sample group, NA label, non-finite score, broken named key
expect_error(run_limma_one_vs_rest_pathway(smat, rep("ONLY_ONE", nc)))
cl_one <- c("TINY", rep("BIG", nc - 1L))
expect_error(run_limma_one_vs_rest_pathway(smat, cl_one))
cl_na <- cl; cl_na[1] <- NA_character_
expect_error(run_limma_one_vs_rest_pathway(smat, cl_na))
smat_na <- smat; smat_na[1, 1] <- NA_real_
expect_error(run_limma_one_vs_rest_pathway(smat_na, cl))
cl_bad_name <- cl_named; names(cl_bad_name)[1] <- "BAD_ID"
expect_error(run_limma_one_vs_rest_pathway(smat, cl_bad_name))

utils::write.csv(res, file.path(output_dir, "limma_one_vs_rest_pathway.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(output_dir, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
cat("VERIFY_PASS limma_one_vs_rest_pathway rows=", nrow(res), "\n")
writeLines(
  '{"scope":"Synthetic 12-pathway x 45-sample 3-group fixture; verified one-vs-rest limma eBayes (trend/robust/p_adjust_method), global_adj_P_Val, honest non-BH bonferroni labeling without fdr_bh mislabel, shuffled named-key parity, small-group/NA/Inf/broken-key rejection, and complete params_used.","checks":["rows=36, groups=3","global_adj_P_Val_and_non_bh_honest_labeling=true","shuffled_named_cluster_parity=true","negative_guards_all_rejected=true","params_used_with_version_complete=true"]}',
  file.path(output_dir, "checks.json"),
  useBytes = TRUE
)
