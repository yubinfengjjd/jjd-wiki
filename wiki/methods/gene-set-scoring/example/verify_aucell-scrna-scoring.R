#!/usr/bin/env Rscript
args <- commandArgs(trailingOnly = TRUE)
code_dir <- args[match("--code", args) + 1L]
output_dir <- args[match("--out", args) + 1L]
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
if (.Platform$OS.type == "windows" && requireNamespace("clusterProfiler", quietly = TRUE)) {
  invisible(loadNamespace("clusterProfiler"))
}
source(file.path(code_dir, "aucell_scrna_scoring.R"))
set.seed(42)

expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

ng <- 120; nc <- 40
gnames <- paste0("G", seq_len(ng))
raw_mat <- matrix(rpois(ng*nc, lambda=3), nrow=ng, ncol=nc, dimnames=list(gnames, paste0("SYN_C", seq_len(nc))))
raw_mat[1:6, ] <- 50L
raw_mat[7:21, ] <- 20L
mat <- Matrix::Matrix(raw_mat, sparse=TRUE)
gs <- list(Metab_A = gnames[7:21], Metab_B = gnames[22:36])

expect_error(run_aucell_scrna_scoring(mat, gene_sets=gs, auc_max_rank_frac=0))
expect_error(run_aucell_scrna_scoring(mat, gene_sets=gs, auc_max_rank_frac=1.5))

res <- run_aucell_scrna_scoring(mat, gene_sets=gs, auc_max_rank_frac=0.05)
stopifnot(nrow(res) == nc, all(c("cell_id","Metab_A","Metab_B") %in% colnames(res)))
params <- attr(res, "params_used")
stopifnot(
  identical(params$auc_max_rank_frac, 0.05),
  identical(params$auc_max_rank, 6L),
  identical(params$auc_max_rank_effective, 6L),
  identical(params$use_sparse, TRUE),
  identical(params$seed, 42L),
  identical(params$n_sets_retained, 2L),
  nzchar(params$aucell_version),
  nzchar(params$estimator)
)

res_25 <- run_aucell_scrna_scoring(mat, gene_sets=gs, auc_max_rank_frac=0.25)
params_25 <- attr(res_25, "params_used")
stopifnot(
  identical(params_25$auc_max_rank, 30L),
  params$auc_max_rank != params_25$auc_max_rank,
  !isTRUE(all.equal(as.matrix(res[, -1, drop=FALSE]), as.matrix(res_25[, -1, drop=FALSE]), tolerance = 1e-12))
)

# De-overlapping sensitivity dual output test
res_sens <- run_aucell_scrna_scoring(mat, gene_sets=gs, auc_max_rank_frac=0.25, exclude_overlap_genes=gnames[7:10])
sens_df <- attr(res_sens, "sensitivity_excluded_scores")
ov_aud <- attr(res_sens, "overlap_audit")
stopifnot(
  is.data.frame(sens_df),
  nrow(sens_df) == nc,
  is.data.frame(ov_aud),
  ov_aud$n_genes_excluded[ov_aud$gene_set == "Metab_A"] == 4L,
  ov_aud$n_genes_excluded[ov_aud$gene_set == "Metab_B"] == 0L,
  isTRUE(attr(res_sens, "params_used")$exclude_overlap_enabled)
)
# Negative guard: excluding all genes must error
expect_error(run_aucell_scrna_scoring(mat, gene_sets=gs, auc_max_rank_frac=0.25, exclude_overlap_genes=gnames))

small_mat <- mat[1:10, 1:10, drop=FALSE]
res_small <- run_aucell_scrna_scoring(small_mat, gene_sets=list(SmallSet = rownames(small_mat)[1:3]), auc_max_rank_frac=0.20)
params_small <- attr(res_small, "params_used")
stopifnot(identical(params_small$auc_max_rank, 2L), params_small$auc_max_rank <= nrow(small_mat))

stopifnot(requireNamespace("Seurat", quietly = TRUE))
srt <- Seurat::CreateSeuratObject(counts = mat)
res_srt <- run_aucell_scrna_scoring(srt, gene_sets=gs, auc_max_rank_frac=0.05, assay_layer="counts")
stopifnot(identical(res_srt$cell_id, res$cell_id), identical(as.matrix(res_srt[, -1, drop=FALSE]), as.matrix(res[, -1, drop=FALSE])))
params_srt <- attr(res_srt, "params_used")
stopifnot(identical(params_srt$assay_layer, "counts"))

gmt <- tempfile(fileext = ".gmt")
writeLines(vapply(names(gs), function(name) paste(c(name, "synthetic", gs[[name]]), collapse = "\t"), ""), gmt)
set.seed(123)
old <- run_aucell_scrna_scoring(as.matrix(mat), gs, 0.25)
set.seed(123)
named <- run_aucell_scrna_scoring(as.matrix(mat), gs, auc_max_rank_frac = 0.25)
set.seed(123)
new <- run_aucell_scrna_scoring(as.matrix(mat), auc_max_rank_frac = 0.25, gmt_path = gmt)
unlink(gmt)
stopifnot(identical(old, named), identical(old, new), identical(res$cell_id, colnames(mat)))

if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(params, file.path(output_dir, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
checks_json <- "{\"scope\": \"Synthetic fixture regression\", \"checks\": [\"Legacy third positional rank argument, named rank argument, sparse input, GMT equivalence, Seurat layer extraction, exclude_overlap_genes dual sensitivity output + empty-exclusion error guard, no hardcoded 15-gene rank floor, complete params_used with package versions\"]}"
writeLines(checks_json, file.path(output_dir, "checks.json"), useBytes = TRUE)
