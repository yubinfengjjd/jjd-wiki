# Wild-type single-cell GRN virtual knockout via native scTenifoldKnk (R 4.5.0).
# Outputs standard `virtual-ko-gene-rank-table` TSV/CSV + `params_used.json` receipt.

suppressPackageStartupMessages({
  library(Matrix)
  library(jsonlite)
  library(scTenifoldKnk)
})

BOUNDARY_NOTE <- paste(
  "scTenifoldKnk estimates virtual knockout network perturbation distances from wild-type",
  "co-expression/PCNet topology and manifold alignment without perturbation training data;",
  "results prioritize candidate downstream targets and require experimental validation."
)

.read_count_matrix <- function(count_matrix) {
  if (is.character(count_matrix) && length(count_matrix) == 1L) {
    if (!file.exists(count_matrix)) {
      stop(sprintf("count_matrix file not found: %s", basename(count_matrix)), call. = FALSE)
    }
    ext <- tolower(tools::file_ext(count_matrix))
    sep <- if (ext %in% c("tsv", "txt")) "\t" else ","
    df <- utils::read.table(
      count_matrix,
      header = TRUE,
      sep = sep,
      check.names = FALSE,
      stringsAsFactors = FALSE
    )
    if (ncol(df) < 2L || nrow(df) < 1L) {
      stop("count_matrix file must contain a gene column and at least one cell column", call. = FALSE)
    }
    genes <- as.character(df[[1L]])
    if (anyDuplicated(genes) > 0L) {
      stop("count_matrix contains duplicate gene identifiers", call. = FALSE)
    }
    mat <- as.matrix(df[, -1L, drop = FALSE])
    storage.mode(mat) <- "double"
    rownames(mat) <- genes
    colnames(mat) <- as.character(colnames(df)[-1L])
    return(Matrix::Matrix(mat, sparse = TRUE))
  }
  if (inherits(count_matrix, "Matrix") || is.matrix(count_matrix)) {
    if (is.null(rownames(count_matrix)) || is.null(colnames(count_matrix))) {
      stop("count_matrix must have non-null gene rownames and cell colnames", call. = FALSE)
    }
    if (anyDuplicated(rownames(count_matrix)) > 0L) {
      stop("count_matrix contains duplicate gene rownames", call. = FALSE)
    }
    if (anyDuplicated(colnames(count_matrix)) > 0L) {
      stop("count_matrix contains duplicate cell colnames", call. = FALSE)
    }
    return(if (inherits(count_matrix, "Matrix")) count_matrix else Matrix::Matrix(count_matrix, sparse = TRUE))
  }
  stop("count_matrix must be a matrix, dgCMatrix, or CSV/TSV path", call. = FALSE)
}

run_sctenifoldknk_wt_grn_ko <- function(
  count_matrix,
  ko_gene,
  out_dir,
  cell_type = "WT_unspecified",
  qc = TRUE,
  qc_min_lib_size = 1000L,
  qc_remove_outlier_cells = TRUE,
  qc_min_pct = 0.05,
  qc_max_mt_ratio = 0.1,
  nc_n_net = 10L,
  nc_n_cells = 500L,
  nc_n_comp = 3L,
  nc_scale_scores = TRUE,
  nc_symmetric = FALSE,
  nc_q = 0.9,
  td_k = 3L,
  td_max_iter = 1000L,
  td_max_error = 1e-5,
  ma_n_dim = 2L,
  dr_empirical_null = FALSE,
  dr_direction = TRUE,
  n_cores = 1L,
  seed = 42L
) {
  if (!is.character(ko_gene) || length(ko_gene) != 1L || !nzchar(trimws(ko_gene))) {
    stop("ko_gene must be a single non-empty gene symbol", call. = FALSE)
  }
  ko_gene <- trimws(ko_gene)
  if (!is.numeric(n_cores) || length(n_cores) != 1L || n_cores < 1L) {
    stop("n_cores must be an integer >= 1", call. = FALSE)
  }
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed)) {
    stop("seed must be a finite integer", call. = FALSE)
  }
  if (nc_q <= 0 || nc_q >= 1) {
    stop("nc_q must be strictly in (0, 1)", call. = FALSE)
  }

  mat_raw <- .read_count_matrix(count_matrix)
  if (nrow(mat_raw) < 3L || ncol(mat_raw) < 3L) {
    stop("count_matrix must have at least 3 genes and 3 cells", call. = FALSE)
  }
  if (any(!is.finite(mat_raw@x))) {
    stop("count_matrix contains non-finite values", call. = FALSE)
  }
  if (any(mat_raw@x < 0)) {
    stop("count_matrix must contain non-negative counts", call. = FALSE)
  }
  if (!(ko_gene %in% rownames(mat_raw))) {
    stop(sprintf("Target ko_gene '%s' not found in count_matrix rownames", ko_gene), call. = FALSE)
  }

  # Canonical gene & cell ordering guarantees strict row/column shuffle invariance
  gene_ord <- sort(rownames(mat_raw))
  cell_ord <- sort(colnames(mat_raw))
  mat <- mat_raw[gene_ord, cell_ord, drop = FALSE]

  n_genes_input <- nrow(mat)
  n_cells_input <- ncol(mat)
  mat_work <- if (isTRUE(qc)) {
    scTenifoldNet::scQC(
      mat,
      minLibSize = as.integer(qc_min_lib_size),
      removeOutlierCells = isTRUE(qc_remove_outlier_cells),
      minPCT = as.numeric(qc_min_pct),
      maxMTratio = as.numeric(qc_max_mt_ratio)
    )
  } else {
    mat
  }
  n_cells_effective <- ncol(mat_work)
  nc_n_cells_eff <- min(as.integer(nc_n_cells), as.integer(n_cells_effective))

  set.seed(as.integer(seed))
  knk_res <- scTenifoldKnk::scTenifoldKnk(
    countMatrix = mat_work,
    gKO = ko_gene,
    qc = FALSE,
    qc_minLibSize = as.integer(qc_min_lib_size),
    qc_removeOutlierCells = isTRUE(qc_remove_outlier_cells),
    qc_minPCT = as.numeric(qc_min_pct),
    qc_maxMTratio = as.numeric(qc_max_mt_ratio),
    nc_nNet = as.integer(nc_n_net),
    nc_nCells = nc_n_cells_eff,
    nc_nComp = as.integer(nc_n_comp),
    nc_scaleScores = isTRUE(nc_scale_scores),
    nc_symmetric = isTRUE(nc_symmetric),
    nc_q = as.numeric(nc_q),
    td_K = as.integer(td_k),
    td_maxIter = as.integer(td_max_iter),
    td_maxError = as.numeric(td_max_error),
    ma_nDim = as.integer(ma_n_dim),
    dr_empiricalNull = isTRUE(dr_empirical_null),
    dr_direction = isTRUE(dr_direction),
    nCores = as.integer(n_cores),
    seed = as.integer(seed)
  )

  dr <- as.data.frame(knk_res$diffRegulation, stringsAsFactors = FALSE)
  if (nrow(dr) == 0L) {
    stop("scTenifoldKnk returned empty diffRegulation table", call. = FALSE)
  }

  # Deterministic ordering by p.adj asc, distance desc, gene asc
  ord <- order(
    ifelse(is.finite(dr$p.adj), dr$p.adj, 1.0),
    -ifelse(is.finite(dr$distance), dr$distance, -Inf),
    as.character(dr$gene)
  )
  dr <- dr[ord, , drop = FALSE]

  out_tbl <- data.frame(
    perturbation_gene = rep(ko_gene, nrow(dr)),
    gene = as.character(dr$gene),
    distance = as.numeric(dr$distance),
    z_score = as.numeric(dr$Z),
    fc = as.numeric(dr$FC),
    p_value = as.numeric(dr$p.value),
    p_adj = as.numeric(dr$p.adj),
    rank = seq_len(nrow(dr)),
    cell_type = rep(as.character(cell_type), nrow(dr)),
    method_id = rep("sctenifoldknk-wt-grn-ko", nrow(dr)),
    stringsAsFactors = FALSE
  )

  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  tsv_path <- file.path(out_dir, "virtual_ko_gene_rank.tsv")
  csv_path <- file.path(out_dir, "virtual_ko_gene_rank.csv")
  utils::write.table(out_tbl, file = tsv_path, sep = "\t", row.names = FALSE, quote = FALSE)
  utils::write.csv(out_tbl, file = csv_path, row.names = FALSE, quote = FALSE)

  params <- list(
    estimator = "scTenifoldKnk PCNet principal-component regression GRN + CP tensor denoising + virtual edge zeroing + Laplacian manifold alignment + Box-Cox chi-squared test",
    estimator_scope = "Wild-type single-cell GRN topology perturbation ranking without perturbation training data; prioritizes candidate targets rather than experimental fold changes",
    ko_gene = ko_gene,
    cell_type = as.character(cell_type),
    qc = isTRUE(qc),
    qc_min_lib_size = as.integer(qc_min_lib_size),
    qc_remove_outlier_cells = isTRUE(qc_remove_outlier_cells),
    qc_min_pct = as.numeric(qc_min_pct),
    qc_max_mt_ratio = as.numeric(qc_max_mt_ratio),
    nc_n_net = as.integer(nc_n_net),
    nc_n_cells_requested = as.integer(nc_n_cells),
    nc_n_cells_effective = as.integer(nc_n_cells_eff),
    nc_n_comp = as.integer(nc_n_comp),
    nc_scale_scores = isTRUE(nc_scale_scores),
    nc_symmetric = isTRUE(nc_symmetric),
    nc_q = as.numeric(nc_q),
    td_k = as.integer(td_k),
    td_max_iter = as.integer(td_max_iter),
    td_max_error = as.numeric(td_max_error),
    ma_n_dim = as.integer(ma_n_dim),
    dr_empirical_null = isTRUE(dr_empirical_null),
    dr_direction = isTRUE(dr_direction),
    n_cores = as.integer(n_cores),
    seed = as.integer(seed),
    n_genes_input = as.integer(n_genes_input),
    n_genes_effective = as.integer(nrow(out_tbl)),
    n_cells_input = as.integer(n_cells_input),
    n_cells_effective = as.integer(n_cells_effective),
    p_adjust = "Benjamini-Hochberg FDR (scTenifoldKnk native p.adj)",
    r_version = R.version.string,
    sctenifoldknk_version = as.character(utils::packageVersion("scTenifoldKnk")),
    sctenifoldnet_version = as.character(utils::packageVersion("scTenifoldNet")),
    matrix_version = as.character(utils::packageVersion("Matrix")),
    boundary_note = BOUNDARY_NOTE
  )
  params_path <- file.path(out_dir, "params_used.json")
  jsonlite::write_json(params, path = params_path, auto_unbox = TRUE, pretty = TRUE)

  invisible(list(
    table = out_tbl,
    tsv_path = tsv_path,
    csv_path = csv_path,
    params_used_path = params_path,
    params = params,
    raw_result = knk_res
  ))
}
