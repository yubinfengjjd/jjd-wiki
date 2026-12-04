# Explicit Seurat clustering branch used by SCP Standard_SCP/Seurat_integrate.
# Source mapping: methods/scp-local-source/code/SCP-local/R/SCP-workflow.R
#   FindNeighbors + FindClusters (e.g. lines 1509-1510).
# The caller supplies an already embedded object; this function never
# normalizes, scales, integrates, or chooses a resolution.
# Three-layer governance compliant: production defaults (dims=1:30, k_param=20L, resolution=0.8),
# strict algorithm/dims/k_param validation, and complete params_used receipt.

run_seurat_clustering <- function(object, reduction = "pca", dims = 1:30,
                                  resolution = 0.8, algorithm = 1L,
                                  k_param = 20L, seed = 11L) {
  if (!requireNamespace("Seurat", quietly = TRUE)) stop("Missing required R package: Seurat")
  if (!requireNamespace("SeuratObject", quietly = TRUE)) stop("Missing required R package: SeuratObject")
  if (!inherits(object, "Seurat")) stop("object must be a Seurat object")
  if (!is.character(reduction) || length(reduction) != 1L || !nzchar(trimws(reduction))) {
    stop("reduction must be one non-empty reduction name")
  }
  if (!reduction %in% SeuratObject::Reductions(object)) {
    stop("reduction not found: ", reduction)
  }
  embedding <- SeuratObject::Embeddings(object, reduction)
  if (any(!is.finite(embedding))) stop("reduction embedding contains non-finite values")
  if (!is.numeric(dims) || length(dims) < 1L || any(!is.finite(dims)) || any(dims < 1) || any(dims != floor(dims)) || anyDuplicated(dims) > 0L) {
    stop("dims must be a non-empty vector of distinct positive integers")
  }
  dims <- as.integer(dims)
  if (max(dims) > ncol(embedding)) {
    stop(sprintf(
      "Requested max(dims)=%d exceeds available columns (%d) in reduction '%s'; refusing silent truncation",
      max(dims), ncol(embedding), reduction
    ))
  }
  if (!is.numeric(resolution) || length(resolution) != 1L || !is.finite(resolution) || resolution <= 0) {
    stop("resolution must be one positive finite number")
  }
  if (!is.numeric(algorithm) || length(algorithm) != 1L || !is.finite(algorithm) || algorithm != floor(algorithm) || !(as.integer(algorithm) %in% 1:4)) {
    stop("algorithm must be an integer in 1..4 (1=Louvain, 2=Louvain multilevel, 3=SLM, 4=Leiden)")
  }
  algorithm <- as.integer(algorithm)
  if (!is.numeric(k_param) || length(k_param) != 1L || !is.finite(k_param) || k_param < 2 || k_param != floor(k_param)) {
    stop("k_param must be an integer >= 2")
  }
  k_param <- as.integer(k_param)
  if (k_param >= ncol(object)) {
    stop(sprintf("k_param (%d) must be strictly less than ncol(object) (%d)", k_param, ncol(object)))
  }
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed)) {
    stop("seed must be a finite numeric value")
  }
  seed <- as.integer(seed)

  set.seed(seed)
  object <- Seurat::FindNeighbors(object, reduction = reduction, dims = dims, k.param = k_param, verbose = FALSE)
  object <- Seurat::FindClusters(object, resolution = resolution, algorithm = algorithm, random.seed = seed, verbose = FALSE)
  cl_vec <- as.character(SeuratObject::Idents(object))
  algo_names <- c("1" = "Louvain", "2" = "Louvain_multilevel", "3" = "SLM", "4" = "Leiden")
  out <- data.frame(
    cell_id = colnames(object),
    cluster = cl_vec,
    reduction = reduction,
    resolution = as.numeric(resolution),
    stringsAsFactors = FALSE
  )
  attr(out, "params_used") <- list(
    reduction = reduction,
    dims = dims,
    n_dims = length(dims),
    resolution = as.numeric(resolution),
    algorithm = algorithm,
    algorithm_name = unname(algo_names[[as.character(algorithm)]]),
    k_param = k_param,
    seed = seed,
    n_cells = ncol(object),
    n_clusters = length(unique(cl_vec)),
    seurat_version = as.character(utils::packageVersion("Seurat")),
    seuratobject_version = as.character(utils::packageVersion("SeuratObject")),
    estimator = sprintf("Seurat::FindNeighbors(k=%d) + FindClusters(%s, res=%g)", k_param, algo_names[[as.character(algorithm)]], resolution)
  )
  out
}
