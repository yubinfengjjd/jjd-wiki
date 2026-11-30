# Native AUCell rank-based single-cell gene set activity scoring (Bioconductor AUCell).
# Calibrated shared-estimator upgrade (Cai et al., 2026 & Li et al., JTM 2026):
#   - Supports sparse dgCMatrix directly (avoids dense as.matrix() OOM on large scRNA objects)
#   - Configurable auc_max_rank_frac (default 0.20 preserves legacy; 0.05 matches decoupleR/scMetabolism)
#   - Optional gmt_path to load KEGG metabolism / MSigDB GMT files directly (Seurat v5.6 compatible)

run_aucell_scrna_scoring <- function(expr_mat, gene_sets = NULL, auc_max_rank_frac = 0.20, gmt_path = NULL) {
  if (!requireNamespace("AUCell", quietly = TRUE)) stop("Missing required R package: AUCell")
  if (is.null(gene_sets) && !is.null(gmt_path)) {
    lines <- readLines(gmt_path, warn = FALSE)
    gene_sets <- lapply(strsplit(lines, "\t"), function(x) unique(x[-(1:2)][nzchar(x[-(1:2)])]))
    names(gene_sets) <- sapply(strsplit(lines, "\t"), `[`, 1L)
  }
  stopifnot(is.list(gene_sets), length(gene_sets) > 0L)
  mat_in <- if (inherits(expr_mat, "dgCMatrix")) expr_mat else as.matrix(expr_mat)
  gs_clean <- lapply(gene_sets, function(g) intersect(g, rownames(mat_in)))
  gs_clean <- gs_clean[sapply(gs_clean, length) >= 2L]
  rankings <- AUCell::AUCell_buildRankings(mat_in, plotStats = FALSE, verbose = FALSE)
  max_r <- max(15L, as.integer(ceiling(auc_max_rank_frac * nrow(mat_in))))
  auc_obj <- AUCell::AUCell_calcAUC(gs_clean, rankings, aucMaxRank = max_r, verbose = FALSE)
  mat <- t(as.matrix(AUCell::getAUC(auc_obj)))
  data.frame(cell_id = rownames(mat), mat, check.names = FALSE, stringsAsFactors = FALSE)
}
