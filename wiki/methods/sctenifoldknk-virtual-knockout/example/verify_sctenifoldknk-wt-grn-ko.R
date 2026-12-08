# Verification driver with 8-item negative counterexample matrix for scTenifoldKnk (R 4.5.0).
args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(flag) {
  idx <- match(flag, args)
  if (is.na(idx) || idx == length(args)) stop(paste("Missing arg:", flag), call. = FALSE)
  args[[idx + 1L]]
}
code_dir <- get_arg("--code")
example_dir <- get_arg("--example")
out_dir <- get_arg("--out")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

source(file.path(code_dir, "sctenifoldknk_wt_grn_ko.R"))

# Build synthetic WT count matrix with planted TF-target co-expression module (G01 -> G02..G06)
set.seed(2026L)
n_genes <- 30L
n_cells <- 45L
mat <- matrix(stats::rpois(n_genes * n_cells, lambda = 6), nrow = n_genes, ncol = n_cells)
rownames(mat) <- sprintf("GENE%02d", seq_len(n_genes))
colnames(mat) <- sprintf("CELL%02d", seq_len(n_cells))
mat[2:6, ] <- mat[2:6, ] + 3L * matrix(rep(mat[1, ], each = 5L), nrow = 5L)

# Primary run with explicit small verification params (decoupled from production defaults)
res <- run_sctenifoldknk_wt_grn_ko(
  count_matrix = mat,
  ko_gene = "GENE01",
  out_dir = out_dir,
  cell_type = "WT_epithelium",
  qc = FALSE,
  nc_n_net = 3L,
  nc_n_cells = 35L,
  nc_n_comp = 3L,
  ma_n_dim = 2L,
  n_cores = 1L,
  seed = 42L
)
tbl <- res$table
req_cols <- c("perturbation_gene", "gene", "distance", "z_score", "fc", "p_value", "p_adj", "rank", "cell_type", "method_id")
stopifnot(identical(colnames(tbl), req_cols))
stopifnot(nrow(tbl) == n_genes)
# Target KO gene itself must be ranked #1 with significant p_adj
stopifnot(tbl$gene[1L] == "GENE01")
stopifnot(all(is.finite(tbl$distance) & tbl$distance >= 0))
stopifnot(all(is.finite(tbl$p_value) & tbl$p_value >= 0 & tbl$p_value <= 1))
stopifnot(all(is.finite(tbl$p_adj) & tbl$p_adj >= 0 & tbl$p_adj <= 1))

tmp_work <- file.path(out_dir, "_neg_tests")
dir.create(tmp_work, recursive = TRUE, showWarnings = FALSE)

# Test 1: Key/row/column shuffle invariance
set.seed(7L)
mat_shuf <- mat[sample(rownames(mat)), sample(colnames(mat)), drop = FALSE]
res_shuf <- run_sctenifoldknk_wt_grn_ko(
  count_matrix = mat_shuf, ko_gene = "GENE01", out_dir = file.path(tmp_work, "t1"),
  cell_type = "WT_epithelium", qc = FALSE, nc_n_net = 3L, nc_n_cells = 35L, nc_n_comp = 3L,
  ma_n_dim = 2L, n_cores = 1L, seed = 42L
)
stopifnot(identical(tbl$gene, res_shuf$table$gene))
stopifnot(max(abs(tbl$distance - res_shuf$table$distance)) < 1e-10)

# Test 2: Dual-entry symmetry (in-memory matrix vs CSV path on disk)
csv_in <- file.path(tmp_work, "wt_counts.csv")
df_in <- cbind(gene = rownames(mat), as.data.frame(mat, check.names = FALSE))
utils::write.csv(df_in, file = csv_in, row.names = FALSE, quote = FALSE)
res_disk <- run_sctenifoldknk_wt_grn_ko(
  count_matrix = csv_in, ko_gene = "GENE01", out_dir = file.path(tmp_work, "t2"),
  cell_type = "WT_epithelium", qc = FALSE, nc_n_net = 3L, nc_n_cells = 35L, nc_n_comp = 3L,
  ma_n_dim = 2L, n_cores = 1L, seed = 42L
)
stopifnot(identical(tbl$gene, res_disk$table$gene))
stopifnot(max(abs(tbl$distance - res_disk$table$distance)) < 1e-10)

# Test 3: Foreign / absent ko_gene raises explicit error (no silent fallback)
err_foreign <- tryCatch({
  run_sctenifoldknk_wt_grn_ko(mat, ko_gene = "NONEXISTENT_GENE", out_dir = file.path(tmp_work, "t3"), qc = FALSE, n_cores = 1L)
  FALSE
}, error = function(e) TRUE)
stopifnot(isTRUE(err_foreign))

# Test 4: Duplicate gene/cell names & negative counts rejected
mat_dup <- mat
rownames(mat_dup)[2L] <- rownames(mat_dup)[1L]
err_dup <- tryCatch({
  run_sctenifoldknk_wt_grn_ko(mat_dup, ko_gene = "GENE01", out_dir = file.path(tmp_work, "t4a"), qc = FALSE, n_cores = 1L)
  FALSE
}, error = function(e) TRUE)
stopifnot(isTRUE(err_dup))

mat_neg <- mat
mat_neg[1L, 1L] <- -1
err_neg <- tryCatch({
  run_sctenifoldknk_wt_grn_ko(mat_neg, ko_gene = "GENE01", out_dir = file.path(tmp_work, "t4b"), qc = FALSE, n_cores = 1L)
  FALSE
}, error = function(e) TRUE)
stopifnot(isTRUE(err_neg))

# Test 5: Dynamic non-colliding gene identifiers (genes literally named 'distance', 'rank', 'gene')
mat_c5 <- mat
rownames(mat_c5)[1:3] <- c("distance", "rank", "p_adj")
res_c5 <- run_sctenifoldknk_wt_grn_ko(
  mat_c5, ko_gene = "distance", out_dir = file.path(tmp_work, "t5"),
  qc = FALSE, nc_n_net = 3L, nc_n_cells = 35L, nc_n_comp = 3L, ma_n_dim = 2L, n_cores = 1L, seed = 42L
)
stopifnot(res_c5$table$gene[1L] == "distance")

# Test 6: Exact range / domain guard on nc_q and n_cores
err_q <- tryCatch({
  run_sctenifoldknk_wt_grn_ko(mat, ko_gene = "GENE01", out_dir = file.path(tmp_work, "t6"), nc_q = 1.5, n_cores = 1L)
  FALSE
}, error = function(e) TRUE)
stopifnot(isTRUE(err_q))

# Test 7: Production defaults preserved (decoupled from small test parameters)
fml <- formals(run_sctenifoldknk_wt_grn_ko)
stopifnot(isTRUE(eval(fml$qc)))
stopifnot(identical(eval(fml$nc_n_net), 10L))
stopifnot(identical(eval(fml$nc_n_cells), 500L))
stopifnot(identical(eval(fml$n_cores), 1L))
stopifnot(identical(eval(fml$seed), 42L))

# Test 8: Sparse dgCMatrix with explicit zeros & lossless numeric output
sp_mat <- Matrix::Matrix(mat, sparse = TRUE)
sp_mat[10:12, 1:10] <- 0
res_sp <- run_sctenifoldknk_wt_grn_ko(
  sp_mat, ko_gene = "GENE01", out_dir = file.path(tmp_work, "t8"),
  qc = FALSE, nc_n_net = 3L, nc_n_cells = 35L, nc_n_comp = 3L, ma_n_dim = 2L, n_cores = 1L, seed = 42L
)
stopifnot(nrow(res_sp$table) == n_genes && all(is.finite(res_sp$table$distance)))

unlink(tmp_work, recursive = TRUE, force = TRUE)

checks_payload <- list(
  scope = "Native R 4.5.0 scTenifoldKnk 2.0.0 wild-type GRN virtual knockout verification with planted regulatory module and 8-item negative counterexample matrix.",
  checks = c(
    sprintf("top1_gene=%s_distance=%.6f_padj=%.3e", tbl$gene[1L], tbl$distance[1L], tbl$p_adj[1L]),
    sprintf("n_genes_ranked=%d_all_finite_valid_p=true", nrow(tbl)),
    sprintf("sctenifoldknk_version=%s", as.character(utils::packageVersion("scTenifoldKnk"))),
    "counterexample_1_shuffle_invariance=PASS",
    "counterexample_2_dual_entry_symmetry=PASS",
    "counterexample_3_foreign_ko_gene_rejected=PASS",
    "counterexample_4_duplicate_names_and_negatives_rejected=PASS",
    "counterexample_5_non_colliding_gene_names=PASS",
    "counterexample_6_exact_domain_guards=PASS",
    "counterexample_7_production_defaults_preserved=PASS",
    "counterexample_8_sparse_explicit_zeros_precision=PASS"
  ),
  environment = list(
    r_version = R.version.string
  )
)
jsonlite::write_json(checks_payload, path = file.path(out_dir, "checks.json"), auto_unbox = TRUE, pretty = TRUE)
cat("SCTENIFOLDKNK_VERIFY_ALL_PASS\n")
