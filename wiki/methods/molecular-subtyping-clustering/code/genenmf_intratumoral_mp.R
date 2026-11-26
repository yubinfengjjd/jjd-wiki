# genenmf_intratumoral_mp.R — Multi-donor GeneNMF intratumoral metaprograms + SVD rank preflight + UCell
# Source paper: pmc13788201 (npj Precision Oncology 2026;10:452, Fig. 2A-E, SFig. 2-3)

run_genenmf_intratumoral_mp <- function(expr_mat, meta_df,
                                        cell_col = "cell_id",
                                        donor_col = "patient_id",
                                        k_grid = 2:3,
                                        n_mp = 3L,
                                        nfeatures = 100L,
                                        min_confidence = 0.2,
                                        seed = 42L) {
  stopifnot(is.matrix(expr_mat) || inherits(expr_mat, "Matrix"))
  stopifnot(is.data.frame(meta_df), all(c(cell_col, donor_col) %in% colnames(meta_df)))

  common <- intersect(colnames(expr_mat), as.character(meta_df[[cell_col]]))
  stopifnot(length(common) >= 15L)
  expr_mat <- as.matrix(expr_mat[, common, drop = FALSE])
  meta_df <- meta_df[match(common, as.character(meta_df[[cell_col]])), , drop = FALSE]
  rownames(meta_df) <- common

  expr_mat[!is.finite(expr_mat)] <- 0
  expr_mat[expr_mat < 0] <- 0
  nz_mask <- rowSums(expr_mat) > 0
  n_allzero_removed <- sum(!nz_mask)
  expr_nz <- expr_mat[nz_mask, , drop = FALSE]

  donors <- unique(as.character(meta_df[[donor_col]]))
  rank_rows <- lapply(donors, function(d) {
    sub_m <- expr_nz[, meta_df[[donor_col]] == d, drop = FALSE]
    sub_m <- sub_m[rowSums(sub_m) > 0, , drop = FALSE]
    sv <- svd(sub_m, nu = 0, nv = 0)$d
    rk <- as.integer(sum(sv > 1e-8))
    data.frame(donor = d, n_cells = ncol(sub_m), n_nonzero_genes = nrow(sub_m),
               matrix_rank = rk, rank_ok = rk >= max(k_grid), stringsAsFactors = FALSE)
  })
  rank_df <- do.call(rbind, rank_rows)
  stopifnot(all(rank_df$rank_ok))

  sp_nz <- Matrix::Matrix(expr_nz, sparse = TRUE)
  obj_list <- lapply(donors, function(d) {
    c_d <- common[meta_df[[donor_col]] == d]
    o <- Seurat::CreateSeuratObject(counts = sp_nz[, c_d, drop = FALSE],
                                    meta.data = meta_df[c_d, , drop = FALSE])
    SeuratObject::LayerData(o, assay = "RNA", layer = "data") <- sp_nz[, c_d, drop = FALSE]
    o
  })
  names(obj_list) <- donors

  set.seed(seed)
  nmf_res <- GeneNMF::multiNMF(
    obj_list, assay = "RNA", slot = "data",
    k = k_grid, nfeatures = min(as.integer(nfeatures), nrow(expr_nz)),
    L1 = c(0, 0), seed = seed
  )

  mp_res <- GeneNMF::getMetaPrograms(
    nmf_res, nMP = as.integer(n_mp), metric = "cosine", hclust.method = "ward.D2",
    specificity.weight = 5, weight.explained = 0.5, max.genes = 50L,
    min.confidence = min_confidence, remove.empty = TRUE
  )
  mp_genes <- mp_res$metaprograms.genes
  stopifnot(length(mp_genes) >= 1L)

  gene_tbl <- do.call(rbind, lapply(names(mp_genes), function(nm) {
    data.frame(metaprogram = nm, gene = mp_genes[[nm]], stringsAsFactors = FALSE)
  }))

  uc_scores <- as.data.frame(UCell::ScoreSignatures_UCell(
    matrix = sp_nz, features = mp_genes, name = NULL, ncores = 1L
  ))
  uc_df <- data.frame(cell_id = rownames(uc_scores), uc_scores,
                      check.names = FALSE, row.names = NULL, stringsAsFactors = FALSE)

  list(
    preflight_ranks = rank_df,
    n_allzero_removed = n_allzero_removed,
    metaprogram_genes = gene_tbl,
    ucell_scores = uc_df,
    metrics = mp_res$metaprograms.metrics
  )
}
