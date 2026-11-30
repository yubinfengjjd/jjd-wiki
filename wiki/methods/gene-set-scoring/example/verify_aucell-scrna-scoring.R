args <- commandArgs(trailingOnly = TRUE)
code_dir <- args[match("--code", args) + 1L]
output_dir <- args[match("--out", args) + 1L]
# Optional verification-session workaround for a Windows rlang teardown crash.
if (.Platform$OS.type == "windows" && Sys.getenv("RWIKI_AUCELL_VERIFY_PRELOAD") == "clusterProfiler") {
  invisible(loadNamespace("clusterProfiler"))
}
source(file.path(code_dir, "aucell_scrna_scoring.R"))
set.seed(42)
ng <- 120; nc <- 40
gnames <- paste0("G", seq_len(ng))
mat <- Matrix::Matrix(matrix(rpois(ng*nc, lambda=3), nrow=ng, ncol=nc, dimnames=list(gnames, paste0("SYN_C", seq_len(nc)))), sparse=TRUE)
gs <- list(Metab_A = gnames[1:15], Metab_B = gnames[20:35])
res <- run_aucell_scrna_scoring(mat, gene_sets=gs, auc_max_rank_frac=0.05)
stopifnot(nrow(res) == nc, all(c("cell_id","Metab_A","Metab_B") %in% colnames(res)))
cat("VERIFY_PASS aucell_scrna_scoring sparse_dgCMatrix=TRUE rows=", nrow(res), "\n")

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
  sub("Synthetic fixture regression", "Synthetic fixture regression, Windows verification preloaded clusterProfiler for rlang teardown", "{\"scope\": \"Synthetic fixture regression\", \"checks\": [\"Legacy third positional rank argument, named rank argument, sparse input, and GMT equivalence on identical fixture\"]}", fixed = TRUE)
} else "{\"scope\": \"Synthetic fixture regression\", \"checks\": [\"Legacy third positional rank argument, named rank argument, sparse input, and GMT equivalence on identical fixture\"]}"
writeLines(checks_json, file.path(output_dir, "checks.json"), useBytes = TRUE)
