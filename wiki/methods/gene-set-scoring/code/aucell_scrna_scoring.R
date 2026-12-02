# Native AUCell rank-based single-cell gene set activity scoring (Bioconductor AUCell).
# Calibrated shared-estimator upgrade (Cai et al., 2026 & Li et al., JTM 2026):
#   - Supports sparse dgCMatrix directly (avoids dense as.matrix() OOM on large scRNA objects)
#   - Configurable auc_max_rank_frac production default 0.10
#   - Optional gmt_path to load KEGG metabolism / MSigDB GMT files directly (Seurat v5.6 compatible)

run_aucell_scrna_scoring <- function(expr_mat, gene_sets = NULL, auc_max_rank_frac = 0.10, gmt_path = NULL,
                                     assay_layer = NULL, use_sparse = TRUE, seed = 42L) {
  if (!requireNamespace("AUCell", quietly = TRUE)) stop("Missing required R package: AUCell")
  if (!requireNamespace("Matrix", quietly = TRUE)) stop("Missing required R package: Matrix")
  if (length(auc_max_rank_frac) != 1L || !is.numeric(auc_max_rank_frac) || !is.finite(auc_max_rank_frac) || auc_max_rank_frac <= 0 || auc_max_rank_frac > 1) {
    stop("auc_max_rank_frac must be in the interval (0, 1]")
  }
  if (!is.logical(use_sparse) || length(use_sparse) != 1L || is.na(use_sparse)) stop("use_sparse must be TRUE or FALSE")
  if (length(seed) != 1L || !is.numeric(seed) || !is.finite(seed)) stop("seed must be one finite numeric value")
  seed <- as.integer(seed)

  assay_layer_used <- NULL
  if (inherits(expr_mat, "Seurat")) {
    if (!requireNamespace("SeuratObject", quietly = TRUE)) stop("Missing required R package: SeuratObject")
    layers <- SeuratObject::Layers(expr_mat)
    assay_layer_used <- if (is.null(assay_layer)) {
      if ("counts" %in% layers) "counts" else if ("data" %in% layers) "data" else stop("Seurat object has neither counts nor data layer")
    } else {
      if (!is.character(assay_layer) || length(assay_layer) != 1L || !nzchar(assay_layer)) stop("assay_layer must be one non-empty layer name")
      assay_layer
    }
    if (!(assay_layer_used %in% layers)) stop(sprintf("assay_layer '%s' is absent from the Seurat object", assay_layer_used))
    expr_mat <- SeuratObject::LayerData(expr_mat, layer = assay_layer_used)
  } else if (!is.null(assay_layer)) {
    stop("assay_layer is only valid when expr_mat is a Seurat object")
  }

  if (is.null(gene_sets) && !is.null(gmt_path)) {
    lines <- readLines(gmt_path, warn = FALSE)
    gene_sets <- lapply(strsplit(lines, "\t"), function(x) unique(x[-(1:2)][nzchar(x[-(1:2)])]))
    names(gene_sets) <- sapply(strsplit(lines, "\t"), `[`, 1L)
  }
  if (!is.list(gene_sets) || length(gene_sets) < 1L) stop("gene_sets must be a non-empty named list or supplied through gmt_path")

  if (isTRUE(use_sparse)) {
    mat_in <- if (inherits(expr_mat, "sparseMatrix")) expr_mat else Matrix::Matrix(as.matrix(expr_mat), sparse = TRUE)
  } else {
    mat_in <- as.matrix(expr_mat)
  }
  if (is.null(rownames(mat_in)) || is.null(colnames(mat_in))) stop("expr_mat must have gene row names and cell column names")

  gs_clean <- lapply(gene_sets, function(g) intersect(g, rownames(mat_in)))
  gs_clean <- gs_clean[sapply(gs_clean, length) >= 2L]
  if (length(gs_clean) < 1L) stop("no gene set has at least 2 genes present in expr_mat")

  set.seed(seed)
  rankings <- AUCell::AUCell_buildRankings(mat_in, plotStats = FALSE, verbose = FALSE)
  max_r <- max(1L, min(nrow(mat_in), as.integer(ceiling(auc_max_rank_frac * nrow(mat_in)))))
  auc_obj <- AUCell::AUCell_calcAUC(gs_clean, rankings, aucMaxRank = max_r, verbose = FALSE)
  mat <- t(as.matrix(AUCell::getAUC(auc_obj)))
  out <- data.frame(cell_id = rownames(mat), mat, check.names = FALSE, stringsAsFactors = FALSE)
  attr(out, "params_used") <- list(
    auc_max_rank_frac = auc_max_rank_frac,
    auc_max_rank = max_r,
    auc_max_rank_effective = max_r,
    assay_layer = assay_layer_used,
    use_sparse = use_sparse,
    seed = seed
  )
  out
}
