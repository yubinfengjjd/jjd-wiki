# Standalone Native DoubletFinder (Seurat v5-compatible) Per-Sample Doublet Detection
# Derived from Wang et al. (Journal of Translational Medicine, 2026, PMC13169754) preprocessing workflow.

run_doubletfinder_seurat <- function(counts_mat, meta_df, sample_col = "orig.ident",
                                     doublet_rate = 0.075, n_pcs = 10L, pN = 0.25, seed = 42L) {
  suppressPackageStartupMessages({
    library(Seurat)
    library(DoubletFinder)
    library(Matrix)
  })
  set.seed(seed)
  counts_sparse <- Matrix::Matrix(as.matrix(counts_mat), sparse = TRUE)
  rownames(meta_df) <- meta_df$cell_id
  meta_df <- meta_df[colnames(counts_sparse), , drop = FALSE]

  samples <- unique(as.character(meta_df[[sample_col]]))
  out_list <- list()

  for (sam in samples) {
    idx <- which(as.character(meta_df[[sample_col]]) == sam)
    if (length(idx) < 20L) {
      out_list[[sam]] <- data.frame(
        cell_id = colnames(counts_sparse)[idx],
        sample = sam,
        pANN = 0.0,
        doublet_class = "Singlet",
        pK_selected = NA_real_,
        stringsAsFactors = FALSE
      )
      next
    }
    sub_cnt <- counts_sparse[, idx, drop = FALSE]
    srt <- Seurat::CreateSeuratObject(counts = sub_cnt, project = sam, min.cells = 1, min.features = 1)
    srt <- Seurat::NormalizeData(srt, verbose = FALSE)
    n_var <- min(200L, nrow(srt))
    srt <- Seurat::FindVariableFeatures(srt, selection.method = "vst", nfeatures = n_var, verbose = FALSE)
    srt <- Seurat::ScaleData(srt, verbose = FALSE)
    npcs_use <- min(as.integer(n_pcs), ncol(srt) - 2L, nrow(srt) - 2L)
    srt <- Seurat::RunPCA(srt, npcs = npcs_use, verbose = FALSE)
    pcs_seq <- seq_len(min(npcs_use, 8L))
    srt <- Seurat::FindNeighbors(srt, dims = pcs_seq, verbose = FALSE)
    srt <- Seurat::FindClusters(srt, resolution = 0.4, verbose = FALSE)

    sweep_res <- DoubletFinder::paramSweep(srt, PCs = pcs_seq, sct = FALSE)
    sweep_stats <- DoubletFinder::summarizeSweep(sweep_res, GT = FALSE)
    bcmvn <- DoubletFinder::find.pK(sweep_stats)
    best_pk <- as.numeric(as.character(bcmvn$pK[which.max(bcmvn$BCmetric)]))
    if (!is.finite(best_pk) || length(best_pk) == 0L) best_pk <- 0.09

    homotypic_prop <- DoubletFinder::modelHomotypic(srt$seurat_clusters)
    n_exp <- max(1L, round(doublet_rate * ncol(srt)))
    n_exp_adj <- max(1L, round(n_exp * (1 - homotypic_prop)))

    srt <- DoubletFinder::doubletFinder(
      srt, PCs = pcs_seq, pN = pN, pK = best_pk,
      nExp = n_exp_adj, reuse.pANN = NULL, sct = FALSE
    )
    pann_col <- grep("^pANN_", colnames(srt@meta.data), value = TRUE)[1]
    cls_col  <- grep("^DF\\.classifications_", colnames(srt@meta.data), value = TRUE)[1]

    out_list[[sam]] <- data.frame(
      cell_id = colnames(srt),
      sample = sam,
      pANN = as.numeric(srt@meta.data[[pann_col]]),
      doublet_class = as.character(srt@meta.data[[cls_col]]),
      pK_selected = best_pk,
      stringsAsFactors = FALSE
    )
  }

  do.call(rbind, out_list)
}
