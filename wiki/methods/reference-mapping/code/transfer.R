# Explicit Seurat anchor label-transfer branch of SCP RunSeuratMap.
# Source mapping: methods/scp-local-source/code/SCP-local/R/SCP-projection.R
#   FindTransferAnchors + TransferData. This branch returns labels and scores;
#   it does not project cells into the reference UMAP, which is a separate
#   RunKNNMap/UMAP-model branch and is not claimed here.
# Three-layer governance compliant: production default dims=1:30 (tests override explicitly),
# strict Seurat/label/dims validation, separate k_weight_requested vs k_weight_effective receipt,
# deterministic seeding, and complete params_used.

run_reference_label_transfer <- function(query, reference, ref_group_col,
                                         dims = 1:30, k_anchor = 5L,
                                         k_score = 30L, k_weight = 50L, seed = 11L) {
  if (!requireNamespace("Seurat", quietly = TRUE)) stop("Missing required R package: Seurat")
  if (!requireNamespace("SeuratObject", quietly = TRUE)) stop("Missing required R package: SeuratObject")
  if (!inherits(query, "Seurat") || !inherits(reference, "Seurat")) {
    stop("query and reference must be Seurat objects")
  }
  if (!is.character(ref_group_col) || length(ref_group_col) != 1L || is.na(ref_group_col) ||
      !(ref_group_col %in% colnames(reference[[]]))) {
    stop("ref_group_col must name one reference metadata column")
  }
  if (!is.numeric(dims) || length(dims) < 1L || any(!is.finite(dims)) || any(dims < 1) || any(dims != floor(dims)) || anyDuplicated(dims) > 0L) {
    stop("dims must be a non-empty vector of distinct positive integers")
  }
  dims <- as.integer(dims)
  for (nm in c("k_anchor", "k_score", "k_weight")) {
    val <- get(nm)
    if (!is.numeric(val) || length(val) != 1L || !is.finite(val) || val < 1 || val != floor(val)) {
      stop(nm, " must be a positive integer")
    }
  }
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed)) {
    stop("seed must be a finite integer")
  }

  labels <- as.character(reference[[ref_group_col]][, 1])
  if (anyNA(labels) || any(!nzchar(trimws(labels)))) stop("reference labels contain NA or blank values")
  n_ref_classes <- length(unique(labels))
  if (n_ref_classes < 2L) stop("reference labels must contain at least 2 distinct classes")

  shared_genes <- intersect(rownames(query), rownames(reference))
  if (length(shared_genes) < 10L) {
    stop(sprintf("Too few shared genes between query and reference (%d < 10)", length(shared_genes)))
  }

  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(as.integer(seed))
  if (!"pca" %in% SeuratObject::Reductions(reference)) {
    reference <- Seurat::NormalizeData(reference, verbose = FALSE)
    reference <- Seurat::FindVariableFeatures(reference, verbose = FALSE)
    reference <- Seurat::ScaleData(reference, verbose = FALSE)
    npcs_calc <- min(max(dims), ncol(reference) - 1L, nrow(reference) - 1L)
    if (npcs_calc < max(dims)) {
      stop(sprintf("Requested max(dims)=%d exceeds maximum computable reference PCs (%d)", max(dims), npcs_calc))
    }
    reference <- Seurat::RunPCA(reference, npcs = max(dims), verbose = FALSE)
  }
  avail_pcs <- ncol(SeuratObject::Embeddings(reference, "pca"))
  if (max(dims) > avail_pcs) {
    stop(sprintf("Requested max(dims)=%d exceeds available reference PCs (%d); refusing silent truncation", max(dims), avail_pcs))
  }

  set.seed(as.integer(seed))
  anchors <- Seurat::FindTransferAnchors(
    reference = reference,
    query = query,
    dims = dims,
    reference.reduction = "pca",
    reduction = "pcaproject",
    k.anchor = as.integer(k_anchor),
    k.score = as.integer(k_score),
    verbose = FALSE
  )
  n_anchors <- as.integer(nrow(anchors@anchors))
  if (n_anchors < 1L) stop("Seurat::FindTransferAnchors found 0 transfer anchors")

  k_weight_requested <- as.integer(k_weight)
  k_weight_effective <- as.integer(min(k_weight_requested, ncol(query), n_anchors))

  set.seed(as.integer(seed))
  predictions <- Seurat::TransferData(
    anchorset = anchors,
    refdata = labels,
    dims = dims,
    k.weight = k_weight_effective,
    verbose = FALSE
  )
  score_cols <- sort(setdiff(grep("^prediction\\.score\\.", colnames(predictions), value = TRUE), "prediction.score.max"))
  if (length(score_cols) == 0L) {
    score_cols <- sort(grep("^prediction\\.score\\.", colnames(predictions), value = TRUE))
  }
  scores <- as.matrix(predictions[, score_cols, drop = FALSE])
  top <- apply(scores, 1, max)
  second <- if (ncol(scores) > 1L) {
    apply(scores, 1, function(x) sort(x, decreasing = TRUE)[2L])
  } else {
    rep(NA_real_, nrow(scores))
  }

  tab <- data.frame(
    cell_id = rownames(predictions),
    predicted_id = as.character(predictions$predicted.id),
    max_score = as.numeric(top),
    margin = as.numeric(top - second),
    stringsAsFactors = FALSE
  )
  scores_df <- data.frame(
    cell_id = rownames(predictions),
    scores,
    check.names = FALSE,
    row.names = NULL,
    stringsAsFactors = FALSE
  )

  params_used <- list(
    ref_group_col = ref_group_col,
    dims = dims,
    n_dims = length(dims),
    k_anchor = as.integer(k_anchor),
    k_score = as.integer(k_score),
    k_weight_requested = k_weight_requested,
    k_weight_effective = k_weight_effective,
    k_weight_clamped = isTRUE(k_weight_effective < k_weight_requested),
    seed = as.integer(seed),
    n_query = ncol(query),
    n_ref = ncol(reference),
    n_ref_classes = as.integer(n_ref_classes),
    n_shared_genes = as.integer(length(shared_genes)),
    n_anchors = n_anchors,
    seurat_version = as.character(utils::packageVersion("Seurat")),
    seuratobject_version = as.character(utils::packageVersion("SeuratObject")),
    estimator = "Seurat::FindTransferAnchors(pcaproject) + TransferData"
  )

  list(
    table = tab,
    scores = scores_df,
    anchors = n_anchors,
    params_used = params_used
  )
}
