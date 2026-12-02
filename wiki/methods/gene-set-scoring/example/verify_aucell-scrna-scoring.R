args <- commandArgs(trailingOnly = TRUE)
code_dir <- args[match("--code", args) + 1L]
output_dir <- args[match("--out", args) + 1L]
if (.Platform$OS.type == "windows" && Sys.getenv("RWIKI_AUCELL_VERIFY_PRELOAD") == "clusterProfiler") {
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
mat <- Matrix::Matrix(matrix(rpois(ng*nc, lambda=3), nrow=ng, ncol=nc, dimnames=list(gnames, paste0("SYN_C", seq_len(nc)))), sparse=TRUE)
gs <- list(Metab_A = gnames[1:15], Metab_B = gnames[20:35])

expect_error(run_aucell_scrna_scoring(mat, gene_sets=gs, auc_max_rank_frac=0))
expect_error(run_aucell_scrna_scoring(mat, gene_sets=gs, auc_max_rank_frac=1.5))

res <- run_aucell_scrna_scoring(mat, gene_sets=gs, auc_max_rank_frac=0.05)
stopifnot(nrow(res) == nc, all(c("cell_id","Metab_A","Metab_B") %in% colnames(res)))
params <- attr(res, "params_used")
stopifnot(
  identical(params$auc_max_rank_frac, 0.05),
  identical(params$auc_max_rank_effective, max(15L, as.integer(ceiling(0.05 * ng)))),
  identical(params$use_sparse, TRUE),
  identical(params$seed, 42L)
)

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

checks_json <- if (.Platform$OS.type == "windows" && Sys.getenv("RWIKI_AUCELL_VERIFY_PRELOAD") == "clusterProfiler") {
  sub("Synthetic fixture regression", "Synthetic fixture regression, Windows verification preloaded clusterProfiler for rlang teardown", "{\"scope\": \"Synthetic fixture regression\", \"checks\": [\"Legacy third positional rank argument, named rank argument, sparse input, GMT equivalence, Seurat layer extraction, params_used, and invalid rank fractions\"]}", fixed = TRUE)
} else "{\"scope\": \"Synthetic fixture regression\", \"checks\": [\"Legacy third positional rank argument, named rank argument, sparse input, GMT equivalence, Seurat layer extraction, params_used, and invalid rank fractions\"]}"
writeLines(checks_json, file.path(output_dir, "checks.json"), useBytes = TRUE)
