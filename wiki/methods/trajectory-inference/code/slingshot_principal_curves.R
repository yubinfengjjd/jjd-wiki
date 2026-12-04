# Native Slingshot MST + Simultaneous Principal Curves trajectory inference.
# Complementing Monocle3 / CytoTRACE2 inside methods/trajectory-inference.
# Persists native PseudotimeOrdering .rds object (Iron Rule 5) and emits params_used receipt.

run_slingshot_principal_curves <- function(embedding, cluster_labels, start_clus,
                                           embedding_name = "UMAP",
                                           root_rule = "explicit_start_clus",
                                           approx_points = 150L,
                                           stretch = 2,
                                           omega = FALSE,
                                           return_object = TRUE,
                                           out_rds_path = NULL) {
  if (!requireNamespace("slingshot", quietly = TRUE)) stop("Missing required R package: slingshot")
  if (!is.matrix(embedding) && !is.data.frame(embedding)) stop("embedding must be a numeric matrix/data.frame")
  embedding <- as.matrix(embedding)
  storage.mode(embedding) <- "numeric"
  cluster_labels <- as.character(cluster_labels)
  if (nrow(embedding) != length(cluster_labels)) stop("nrow(embedding) must equal length(cluster_labels)")
  if (length(unique(cluster_labels)) < 2L) stop("slingshot requires at least 2 clusters within a continuous lineage")
  if (!as.character(start_clus) %in% unique(cluster_labels)) {
    stop("start_clus must match one of unique(cluster_labels)")
  }
  if (!is.numeric(approx_points) || length(approx_points) != 1L || approx_points < 10) {
    stop("approx_points must be an integer >= 10")
  }
  if (is.null(rownames(embedding))) rownames(embedding) <- paste0("cell_", seq_len(nrow(embedding)))

  sds <- slingshot::slingshot(
    data = embedding,
    clusterLabels = cluster_labels,
    start.clus = as.character(start_clus),
    approx_points = as.integer(approx_points),
    stretch = as.numeric(stretch),
    omega = omega
  )

  pt_mat <- slingshot::slingPseudotime(sds)
  w_mat  <- slingshot::slingCurveWeights(sds)
  pt_df <- data.frame(
    cell_id = rownames(embedding),
    cluster = cluster_labels,
    as.data.frame(pt_mat, check.names = FALSE),
    check.names = FALSE,
    stringsAsFactors = FALSE
  )

  lin_names <- colnames(pt_mat)
  lin_summary <- do.call(rbind, lapply(lin_names, function(ln) {
    v <- as.numeric(pt_mat[, ln])
    data.frame(
      lineage = ln,
      n_finite = sum(is.finite(v)),
      root_cluster_mean_pt = mean(v[cluster_labels == as.character(start_clus)], na.rm = TRUE),
      max_pt = max(v, na.rm = TRUE),
      stringsAsFactors = FALSE
    )
  }))

  rds_saved <- FALSE
  if (!is.null(out_rds_path) && nzchar(out_rds_path)) {
    dir.create(dirname(out_rds_path), recursive = TRUE, showWarnings = FALSE)
    saveRDS(sds, out_rds_path)
    chk <- readRDS(out_rds_path)
    if (!inherits(chk, "PseudotimeOrdering")) stop("Saved Slingshot RDS is not a PseudotimeOrdering object")
    rds_saved <- TRUE
  }

  params_used <- list(
    embedding_name = embedding_name,
    n_dims = ncol(embedding),
    n_cells = nrow(embedding),
    n_clusters = length(unique(cluster_labels)),
    start_clus = as.character(start_clus),
    root_rule = root_rule,
    n_lineages = ncol(pt_mat),
    approx_points = as.integer(approx_points),
    stretch = as.numeric(stretch),
    omega = omega,
    rds_saved = rds_saved,
    object_class = paste(class(sds), collapse = ","),
    slingshot_version = as.character(utils::packageVersion("slingshot")),
    estimator = "slingshot::slingshot (MST + simultaneous principal curves)"
  )

  list(
    sds = if (isTRUE(return_object)) sds else NULL,
    pseudotime_df = pt_df,
    curve_weights = w_mat,
    lineage_summary = lin_summary,
    params_used = params_used
  )
}
