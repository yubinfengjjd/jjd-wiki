# genenmf_intratumoral_mp.R — Multi-donor GeneNMF intratumoral metaprograms + SVD rank preflight + UCell
# Source paper: pmc13788201 (npj Precision Oncology 2026;10:452, Fig. 2A-E, SFig. 2-3)
# Three-layer governance compliant: production defaults k_grid=4:9, n_mp=6L, nfeatures=2000L
# (tests override explicitly), rejects non-finite/negative expression (no silent clamping),
# symmetric dual-entry cell_id alignment, separate nfeatures_requested/effective, and full params_used receipt.

run_genenmf_intratumoral_mp <- function(expr_mat, meta_df,
                                        cell_col = "cell_id",
                                        donor_col = "patient_id",
                                        k_grid = 4:9,
                                        n_mp = 6L,
                                        nfeatures = 2000L,
                                        min_confidence = 0.2,
                                        seed = 42L,
                                        max_genes = 50L,
                                        metric = "cosine",
                                        hclust_method = "ward.D2") {
  for (pkg in c("Matrix", "Seurat", "SeuratObject", "GeneNMF", "UCell")) {
    if (!requireNamespace(pkg, quietly = TRUE)) stop("Missing required R package: ", pkg)
  }
  if (!(is.matrix(expr_mat) || inherits(expr_mat, "Matrix"))) {
    stop("expr_mat must be a matrix or Matrix object")
  }
  if (!is.data.frame(meta_df) || nrow(meta_df) == 0L) stop("meta_df must be a non-empty data.frame")
  if (!is.character(cell_col) || length(cell_col) != 1L || is.na(cell_col) || !(cell_col %in% colnames(meta_df))) {
    stop("cell_col must name a column present in meta_df")
  }
  if (!is.character(donor_col) || length(donor_col) != 1L || is.na(donor_col) || !(donor_col %in% colnames(meta_df))) {
    stop("donor_col must name a column present in meta_df")
  }
  if (!is.numeric(k_grid) || length(k_grid) < 1L || any(!is.finite(k_grid)) || any(k_grid < 2) || any(k_grid != floor(k_grid))) {
    stop("k_grid must be a non-empty vector of integers >= 2")
  }
  k_grid <- sort(unique(as.integer(k_grid)))
  if (!is.numeric(n_mp) || length(n_mp) != 1L || !is.finite(n_mp) || n_mp < 1 || n_mp != floor(n_mp)) {
    stop("n_mp must be a positive integer")
  }
  if (!is.numeric(nfeatures) || length(nfeatures) != 1L || !is.finite(nfeatures) || nfeatures < 10 || nfeatures != floor(nfeatures)) {
    stop("nfeatures must be an integer >= 10")
  }
  if (!is.numeric(min_confidence) || length(min_confidence) != 1L || !is.finite(min_confidence) || min_confidence < 0 || min_confidence > 1) {
    stop("min_confidence must be a finite numeric value in [0, 1]")
  }
  if (!is.numeric(max_genes) || length(max_genes) != 1L || !is.finite(max_genes) || max_genes < 2 || max_genes != floor(max_genes)) {
    stop("max_genes must be an integer >= 2")
  }
  if (!is.character(metric) || length(metric) != 1L || is.na(metric) || !nzchar(trimws(metric))) {
    stop("metric must be a non-empty string (e.g. 'cosine' or 'jaccard')")
  }
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed)) {
    stop("seed must be a finite integer")
  }

  # Validate dimnames & strictly reject non-finite or negative values (zero silent clamping!)
  rn <- rownames(expr_mat)
  cn <- colnames(expr_mat)
  if (is.null(rn) || anyNA(rn) || any(!nzchar(trimws(rn))) || anyDuplicated(rn) > 0L) {
    stop("expr_mat must have unique non-empty gene rownames")
  }
  if (is.null(cn) || anyNA(cn) || any(!nzchar(trimws(cn))) || anyDuplicated(cn) > 0L) {
    stop("expr_mat must have unique non-empty cell colnames")
  }
  if (inherits(expr_mat, "sparseMatrix")) {
    sp_in <- Matrix::drop0(methods::as(methods::as(methods::as(expr_mat, "dMatrix"), "generalMatrix"), "CsparseMatrix"))
    if (any(!is.finite(sp_in@x))) stop("expr_mat contains non-finite values (NA/NaN/Inf)")
    if (any(sp_in@x < 0)) stop("expr_mat contains negative values; NMF requires non-negative expression")
    mat_full <- as.matrix(sp_in)
  } else {
    mat_full <- as.matrix(expr_mat)
    if (!is.numeric(mat_full)) stop("expr_mat must be numeric")
    storage.mode(mat_full) <- "double"
    if (any(!is.finite(mat_full))) stop("expr_mat contains non-finite values (NA/NaN/Inf)")
    if (any(mat_full < 0)) stop("expr_mat contains negative values; NMF requires non-negative expression")
  }

  md <- as.data.frame(meta_df, stringsAsFactors = FALSE)
  meta_ids <- as.character(md[[cell_col]])
  if (anyNA(meta_ids) || any(!nzchar(trimws(meta_ids))) || anyDuplicated(meta_ids) > 0L) {
    stop("meta_df contains missing, blank, or duplicate cell IDs in ", cell_col)
  }
  has_explicit_rn <- is.character(attr(md, "row.names"))
  if (has_explicit_rn && !identical(rownames(md), meta_ids)) {
    stop(sprintf("meta_df explicit rownames disagree with column '%s'; refusing ambiguous alignment", cell_col))
  }
  miss_c <- setdiff(cn, meta_ids)
  if (length(miss_c) > 0L) {
    stop(sprintf("meta_df is missing %d cell IDs present in expr_mat (first: %s)", length(miss_c), miss_c[1L]))
  }
  md <- md[match(cn, meta_ids), , drop = FALSE]
  rownames(md) <- cn

  donor_vals <- as.character(md[[donor_col]])
  if (anyNA(donor_vals) || any(!nzchar(trimws(donor_vals)))) {
    stop(sprintf("Column '%s' contains NA or blank donor labels", donor_col))
  }
  if (ncol(mat_full) < 15L) stop("Need at least 15 cells for multi-donor GeneNMF")

  n_genes_input <- nrow(mat_full)
  nz_mask <- rowSums(mat_full) > 0
  n_allzero_removed <- as.integer(sum(!nz_mask))
  expr_nz <- mat_full[nz_mask, , drop = FALSE]
  if (nrow(expr_nz) < 10L) stop("Fewer than 10 non-zero genes remained")

  donors <- sort(unique(donor_vals))
  rank_rows <- lapply(donors, function(d) {
    sub_m <- expr_nz[, donor_vals == d, drop = FALSE]
    sub_m <- sub_m[rowSums(sub_m) > 0, , drop = FALSE]
    sv <- svd(sub_m, nu = 0, nv = 0)$d
    rk <- as.integer(sum(sv > 1e-8))
    data.frame(
      donor = d,
      n_cells = ncol(sub_m),
      n_nonzero_genes = nrow(sub_m),
      matrix_rank = rk,
      rank_ok = rk >= max(k_grid),
      stringsAsFactors = FALSE
    )
  })
  rank_df <- do.call(rbind, rank_rows)
  rownames(rank_df) <- NULL
  if (!all(rank_df$rank_ok)) {
    bad_d <- rank_df$donor[!rank_df$rank_ok]
    stop(sprintf("Donor matrix rank below max(k_grid)=%d for donor(s): %s", max(k_grid), paste(bad_d, collapse = ", ")))
  }

  sp_nz <- Matrix::Matrix(expr_nz, sparse = TRUE)
  obj_list <- lapply(donors, function(d) {
    c_d <- cn[donor_vals == d]
    o <- Seurat::CreateSeuratObject(counts = sp_nz[, c_d, drop = FALSE], meta.data = md[c_d, , drop = FALSE])
    SeuratObject::LayerData(o, assay = "RNA", layer = "data") <- sp_nz[, c_d, drop = FALSE]
    o
  })
  names(obj_list) <- donors

  nfeatures_requested <- as.integer(nfeatures)
  nfeatures_effective <- min(nfeatures_requested, nrow(expr_nz))

  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(as.integer(seed))
  nmf_res <- GeneNMF::multiNMF(
    obj_list,
    assay = "RNA",
    slot = "data",
    k = k_grid,
    nfeatures = nfeatures_effective,
    L1 = c(0, 0),
    seed = as.integer(seed)
  )

  mp_res <- GeneNMF::getMetaPrograms(
    nmf_res,
    nMP = as.integer(n_mp),
    metric = metric,
    hclust.method = hclust_method,
    specificity.weight = 5,
    weight.explained = 0.5,
    max.genes = as.integer(max_genes),
    min.confidence = min_confidence,
    remove.empty = TRUE
  )
  mp_genes <- mp_res$metaprograms.genes
  if (length(mp_genes) < 1L) stop("GeneNMF::getMetaPrograms returned 0 non-empty metaprograms")

  gene_tbl <- do.call(rbind, lapply(sort(names(mp_genes)), function(nm) {
    data.frame(metaprogram = nm, gene = as.character(mp_genes[[nm]]), stringsAsFactors = FALSE)
  }))
  rownames(gene_tbl) <- NULL

  set.seed(as.integer(seed))
  uc_scores <- as.data.frame(UCell::ScoreSignatures_UCell(
    matrix = sp_nz,
    features = mp_genes,
    name = NULL,
    ncores = 1L
  ))
  uc_scores <- uc_scores[cn, sort(colnames(uc_scores)), drop = FALSE]
  uc_df <- data.frame(
    cell_id = rownames(uc_scores),
    uc_scores,
    check.names = FALSE,
    row.names = NULL,
    stringsAsFactors = FALSE
  )

  params_used <- list(
    cell_col = cell_col,
    donor_col = donor_col,
    k_grid = k_grid,
    n_mp_requested = as.integer(n_mp),
    n_mp_returned = as.integer(length(mp_genes)),
    nfeatures_requested = nfeatures_requested,
    nfeatures_effective = as.integer(nfeatures_effective),
    nfeatures_clamped = isTRUE(nfeatures_effective < nfeatures_requested),
    min_confidence = as.numeric(min_confidence),
    max_genes = as.integer(max_genes),
    metric = metric,
    hclust_method = hclust_method,
    seed = as.integer(seed),
    cell_id_alignment = paste0("column:", cell_col),
    n_donors = as.integer(length(donors)),
    n_cells = ncol(sp_nz),
    n_genes_input = as.integer(n_genes_input),
    n_allzero_removed = n_allzero_removed,
    n_nonzero_genes = nrow(sp_nz),
    genenmf_version = as.character(utils::packageVersion("GeneNMF")),
    ucell_version = as.character(utils::packageVersion("UCell")),
    seurat_version = as.character(utils::packageVersion("Seurat")),
    estimator = sprintf("GeneNMF::multiNMF(k=%s) + getMetaPrograms(metric=%s) + UCell", paste(range(k_grid), collapse = ":"), metric)
  )

  list(
    preflight_ranks = rank_df,
    n_allzero_removed = n_allzero_removed,
    metaprogram_genes = gene_tbl,
    ucell_scores = uc_df,
    metrics = mp_res$metaprograms.metrics,
    params_used = params_used
  )
}
