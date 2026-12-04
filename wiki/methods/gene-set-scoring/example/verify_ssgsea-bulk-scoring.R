#!/usr/bin/env Rscript
if (.Platform$OS.type == "windows" && requireNamespace("clusterProfiler", quietly = TRUE)) {
  invisible(loadNamespace("clusterProfiler"))
}
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "ssgsea_bulk_scoring.R"))

expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

df <- utils::read.csv(file.path(args$example, "tcga_paad_expr_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
mat <- as.matrix(df[, -1, drop = FALSE]); rownames(mat) <- df$gene
storage.mode(mat) <- "double"
gs <- list(
  LMIC_sig = c("TSPAN1","NRP1","NRP2","VIM","FN1","HMGA2","TFF3","LGALS4","CEACAM6","FASN","ACACA"),
  EMT = c("VIM","FN1","CDH2","SNAI1","ZEB1","COL1A1","COL3A1","THBS1"),
  Stemness = c("EPCAM","CD44","MYC","SOX2","HES1","HMGA2","NRP1")
)

expect_error(run_ssgsea_bulk_scoring(mat, gs, alpha = -1, min_size = 3L))
expect_error(run_ssgsea_bulk_scoring(mat, list(Empty = c("NONEXISTENT_1", "NONEXISTENT_2")), min_size = 3L))

res_norm <- run_ssgsea_bulk_scoring(mat, gs, alpha = 0.25, normalize = TRUE, min_size = 3L)
res_raw <- run_ssgsea_bulk_scoring(mat, gs, alpha = 0.25, normalize = FALSE, min_size = 3L)
stopifnot(
  nrow(res_norm) == ncol(mat), nrow(res_raw) == ncol(mat), ncol(res_raw) == 4L,
  all(is.finite(as.matrix(res_norm[, -1, drop = FALSE]))),
  all(is.finite(as.matrix(res_raw[, -1, drop = FALSE])))
)
params <- attr(res_raw, "params_used")
stopifnot(
  identical(params$alpha, 0.25),
  identical(params$normalize, FALSE),
  identical(params$min_size, 3L),
  identical(params$input_matrix_mode, "dense_matrix"),
  identical(params$estimator, "ssGSEA (Barbie 2009)"),
  nzchar(params$gsva_version)
)

# Visium-like sparse dgCMatrix dense-vs-sparse consistency self-check (r >= 0.9999)
set.seed(2026L)
vis_dense <- matrix(0, nrow = nrow(mat), ncol = 24L, dimnames = list(rownames(mat), paste0("SPOT_", 1:24)))
nz_idx <- sample.int(length(vis_dense), size = floor(0.35 * length(vis_dense)))
vis_dense[nz_idx] <- stats::rexp(length(nz_idx), rate = 0.5)
vis_sparse <- Matrix::Matrix(vis_dense, sparse = TRUE)
res_sp <- run_ssgsea_bulk_scoring(vis_sparse, gs, alpha = 0.25, normalize = TRUE, min_size = 3L)
res_dn <- run_ssgsea_bulk_scoring(vis_dense, gs, alpha = 0.25, normalize = TRUE, min_size = 3L)
sp_params <- attr(res_sp, "params_used")
sp_cors <- vapply(names(gs), function(nm) stats::cor(res_sp[[nm]], res_dn[[nm]]), numeric(1))
sp_max_diff <- max(vapply(names(gs), function(nm) max(abs(res_sp[[nm]] - res_dn[[nm]])), numeric(1)))
stopifnot(
  identical(sp_params$input_matrix_mode, "sparse_dgCMatrix"),
  all(is.finite(sp_cors) & sp_cors >= 0.9999),
  sp_max_diff < 1e-6
)

# Exact Barbie 2009 pure-R formula equivalence
gs_clean <- lapply(gs, function(g) intersect(g, rownames(mat)))
gs_clean <- gs_clean[sapply(gs_clean, length) >= 3L]
ref <- matrix(NA_real_, nrow = ncol(mat), ncol = length(gs_clean),
              dimnames = list(colnames(mat), names(gs_clean)))
alpha <- 0.25
for (sample_id in colnames(mat)) {
  x <- mat[, sample_id]
  n <- length(x)
  ranks_integer <- as.integer(rank(x, ties.method = "average"))
  gene_ranking <- order(ranks_integer, decreasing = TRUE)
  rank_weights <- abs(ranks_integer)^alpha
  for (set_name in names(gs_clean)) {
    hit_idx <- match(gs_clean[[set_name]], rownames(mat))
    hit_pos <- match(hit_idx, gene_ranking)
    n_hit <- length(hit_idx)
    hit_weights <- rank_weights[gene_ranking[hit_pos]]
    step_hit <- sum(hit_weights * (n - hit_pos + 1)) / sum(hit_weights)
    step_miss <- (n * (n + 1) / 2 - sum(n - hit_pos + 1)) / (n - n_hit)
    ref[sample_id, set_name] <- step_hit - step_miss
  }
}
max_diff <- max(vapply(names(gs_clean), function(set_name) max(abs(res_raw[[set_name]] - ref[rownames(ref), set_name])), numeric(1)))
stopifnot(max_diff < 1e-6)

utils::write.csv(res_norm, file.path(args$out, "ssgsea_bulk_scores_normalized.csv"), row.names = FALSE)
utils::write.csv(res_raw, file.path(args$out, "ssgsea_bulk_scores_raw.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(sp_params, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(
  sprintf(
    '{"scope":"Real TCGA-PAAD bulk expression slice (%d genes x %d samples) plus synthetic Visium sparse dgCMatrix fixture; verified native ssGSEA Barbie 2009 estimator, exact pure-R formula equivalence, sparse/dense parity (min_r=%.6f, max_diff=%.3g), and complete params_used receipt.","checks":["samples=%d, signatures=3","all_scores_finite=true","barbie_formula_max_abs_diff=%.3g","visium_sparse_dense_min_cor=%.6f","alpha_negative_and_empty_sets_stop=true","params_used_with_version_complete=true"]}',
    nrow(mat), ncol(mat), min(sp_cors), sp_max_diff, nrow(res_raw), max_diff, min(sp_cors)
  ),
  file.path(args$out, "checks.json"),
  useBytes = TRUE
)
