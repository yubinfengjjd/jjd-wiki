# Consensus clustering (ConsensusClusterPlus) with PAC stability, PCoA ordination,
# and descriptive distance-based R^2 (strictly descriptive-only variant: NO
# circular PERMANOVA p-value on self-generated clusters and NO external_groups
# inferential PERMANOVA path).
# Hardened general variant inspired by the asthma lactylation workflow
# (6.一致性聚类/consensus.R); NOT a numeric/algorithmic replay of the original
# single-cell ssGSEA + global min-max script.

.cc_canonical_order <- function(x) {
  order(as.character(x), method = "radix")
}

.cc_validate_strict_int <- function(val, name, min_val = NULL, max_val = NULL) {
  if (!is.numeric(val) || is.logical(val) || length(val) != 1L || !is.finite(val) || val != floor(val)) {
    stop(sprintf("%s must be a single finite integer value (received non-integer or invalid type).", name))
  }
  iv <- as.integer(val)
  if (!is.null(min_val) && iv < min_val) {
    stop(sprintf("%s must be >= %d (received %d).", name, as.integer(min_val), iv))
  }
  if (!is.null(max_val) && iv > max_val) {
    stop(sprintf("%s must be <= %d (received %d).", name, as.integer(max_val), iv))
  }
  iv
}

.cc_validate_strict_bool <- function(val, name) {
  if (!is.logical(val) || length(val) != 1L || is.na(val)) {
    stop(sprintf("%s must be a single non-NA logical TRUE/FALSE value.", name))
  }
  val
}

.cc_validate_names <- function(nms, label) {
  if (is.null(nms) || !is.character(nms) || length(nms) == 0L) {
    stop(sprintf("%s must be a non-empty character vector.", label))
  }
  if (any(is.na(nms))) {
    stop(sprintf("%s contains NA values.", label))
  }
  if (any(!nzchar(trimws(nms)))) {
    stop(sprintf("%s contains empty or whitespace-only values.", label))
  }
  if (any(nms != trimws(nms))) {
    stop(sprintf("%s contains leading or trailing whitespace; strip whitespace explicitly before calling.", label))
  }
  if (anyDuplicated(nms) > 0L) {
    stop(sprintf("%s must contain unique values (duplicates detected).", label))
  }
  nms
}

.cc_compute_pac <- function(consensus_mat, low = 0.1, high = 0.9) {
  ut <- consensus_mat[upper.tri(consensus_mat, diag = FALSE)]
  if (length(ut) == 0L) return(NA_real_)
  mean(ut > low & ut < high)
}

.cc_canonicalize_labels <- function(raw_labels, entity_ids) {
  uniq_raw <- unique(as.character(raw_labels))
  info <- lapply(uniq_raw, function(lbl) {
    members <- entity_ids[as.character(raw_labels) == lbl]
    ord <- .cc_canonical_order(members)
    list(raw = lbl, size = length(members), first_id = members[ord[1L]])
  })
  sizes <- vapply(info, `[[`, integer(1L), "size")
  first_ids <- vapply(info, `[[`, character(1L), "first_id")
  raw_names <- vapply(info, `[[`, character(1L), "raw")
  ord_idx <- order(-sizes, first_ids, method = "radix")
  mapping <- stats::setNames(seq_along(ord_idx), raw_names[ord_idx])
  unname(as.integer(mapping[as.character(raw_labels)]))
}

.cc_descriptive_dist_r2 <- function(dist_obj, group_factor) {
  dmat <- as.matrix(dist_obj)
  n <- nrow(dmat)
  sq <- dmat * dmat
  ss_total <- sum(sq[upper.tri(sq, diag = FALSE)]) / n
  ss_within <- 0.0
  lvls <- levels(group_factor)
  for (lv in lvls) {
    idx <- which(group_factor == lv)
    ng <- length(idx)
    if (ng >= 2L) {
      sub_sq <- sq[idx, idx, drop = FALSE]
      ss_within <- ss_within + sum(sub_sq[upper.tri(sub_sq, diag = FALSE)]) / ng
    }
  }
  ss_between <- max(0.0, ss_total - ss_within)
  r2 <- if (ss_total > 0) ss_between / ss_total else NA_real_
  list(
    df_model = length(lvls) - 1L,
    df_residual = n - length(lvls),
    sum_of_sqs_between = ss_between,
    sum_of_sqs_total = ss_total,
    descriptive_r2 = r2
  )
}

.cc_run_consensus_no_rplots <- function(...) {
  # Isolate any graphics calls inside ConsensusClusterPlus to a null PDF device
  # so no stray Rplots.pdf is ever created in the working directory.
  grDevices::pdf(file = NULL)
  on.exit(grDevices::dev.off(), add = TRUE)
  suppressMessages(suppressWarnings(
    ConsensusClusterPlus::ConsensusClusterPlus(...)
  ))
}

run_consensus_cluster_pcoa_permanova <- function(
  feature_mat,
  max_k = 6L,
  k_select = 2L,
  reps = 1000L,
  p_item = 0.8,
  p_feature = 1.0,
  cluster_alg = c("pam", "hc", "km"),
  distance = c("euclidean", "pearson", "spearman", "binary", "maximum", "canberra", "minkowski"),
  scale_rows = TRUE,
  pcoa_distance = c("euclidean", "bray"),
  pac_bounds = c(0.1, 0.9),
  analysis_unit = c("sample", "cell"),
  seed = 123456L,
  min_feature_sd = 0
) {
  if (!requireNamespace("ConsensusClusterPlus", quietly = TRUE)) {
    stop("Package 'ConsensusClusterPlus' is required.")
  }
  if (!requireNamespace("vegan", quietly = TRUE)) {
    stop("Package 'vegan' is required.")
  }

  cluster_alg <- match.arg(cluster_alg)
  distance_requested <- match.arg(distance)
  pcoa_distance <- match.arg(pcoa_distance)
  analysis_unit <- match.arg(analysis_unit)

  # Enforce ConsensusClusterPlus native constraint explicitly (no silent coercion to euclidean)
  if (identical(cluster_alg, "km") && !identical(distance_requested, "euclidean")) {
    stop(sprintf(
      "cluster_alg='km' only supports distance='euclidean' in ConsensusClusterPlus (received distance='%s'); refusing silent distance coercion.",
      distance_requested
    ))
  }
  distance_effective <- distance_requested

  if (!is.matrix(feature_mat) && !is.data.frame(feature_mat)) {
    stop("feature_mat must be a numeric matrix or data.frame (features x entities).")
  }
  mat <- as.matrix(feature_mat)
  if (!is.numeric(mat) || is.logical(mat)) {
    stop("feature_mat must contain strictly numeric values.")
  }
  .cc_validate_names(rownames(mat), "feature_mat rownames (feature IDs)")
  .cc_validate_names(colnames(mat), "feature_mat colnames (entity IDs)")
  if (any(!is.finite(mat))) {
    stop("feature_mat contains NA, NaN, or Inf values; impute or filter explicitly before calling.")
  }

  n_feat_in <- nrow(mat)
  n_ent_in <- ncol(mat)
  if (n_feat_in < 2L || n_ent_in < 4L) {
    stop("feature_mat must have at least 2 features and 4 entities.")
  }

  max_k <- .cc_validate_strict_int(max_k, "max_k", min_val = 2L, max_val = n_ent_in - 1L)
  k_select <- .cc_validate_strict_int(k_select, "k_select", min_val = 2L, max_val = max_k)
  reps <- .cc_validate_strict_int(reps, "reps", min_val = 10L)
  seed <- .cc_validate_strict_int(seed, "seed")
  scale_rows <- .cc_validate_strict_bool(scale_rows, "scale_rows")

  if (!is.numeric(p_item) || is.logical(p_item) || length(p_item) != 1L || !is.finite(p_item) || p_item <= 0 || p_item > 1) {
    stop("p_item must be a single finite numeric value in (0, 1].")
  }
  if (!is.numeric(p_feature) || is.logical(p_feature) || length(p_feature) != 1L || !is.finite(p_feature) || p_feature <= 0 || p_feature > 1) {
    stop("p_feature must be a single finite numeric value in (0, 1].")
  }
  if (!is.numeric(pac_bounds) || is.logical(pac_bounds) || length(pac_bounds) != 2L ||
      any(!is.finite(pac_bounds)) || pac_bounds[1L] <= 0 ||
      pac_bounds[1L] >= pac_bounds[2L] || pac_bounds[2L] >= 1) {
    stop("pac_bounds must be numeric length-2 vector with 0 < low < high < 1.")
  }
  if (!is.numeric(min_feature_sd) || is.logical(min_feature_sd) || length(min_feature_sd) != 1L || !is.finite(min_feature_sd) || min_feature_sd < 0) {
    stop("min_feature_sd must be a single non-negative finite scalar.")
  }

  # Canonical locale-independent ordering for strict key-shuffle & cross-locale determinism
  row_ord <- .cc_canonical_order(rownames(mat))
  col_ord <- .cc_canonical_order(colnames(mat))
  mat_canon <- mat[row_ord, col_ord, drop = FALSE]
  ent_ids <- colnames(mat_canon)

  # Filter zero/low-variance features explicitly
  row_sds <- apply(mat_canon, 1L, stats::sd)
  keep_feat <- is.finite(row_sds) & (row_sds > min_feature_sd)
  n_feat_eff <- sum(keep_feat)
  if (n_feat_eff < 2L) {
    stop(sprintf(
      "Fewer than 2 variable features remain after variance filter (n_features_input=%d, n_features_effective=%d).",
      n_feat_in, n_feat_eff
    ))
  }
  mat_eff <- mat_canon[keep_feat, , drop = FALSE]

  if (scale_rows) {
    mat_cc <- t(scale(t(mat_eff)))
    if (any(!is.finite(mat_cc))) {
      stop("Row scaling produced non-finite values.")
    }
  } else {
    mat_cc <- mat_eff
  }

  # Run native ConsensusClusterPlus inside null PDF device (no Rplots.pdf leak)
  set.seed(seed)
  cc_res <- .cc_run_consensus_no_rplots(
    d = mat_cc,
    maxK = max_k,
    reps = reps,
    pItem = p_item,
    pFeature = p_feature,
    clusterAlg = cluster_alg,
    distance = distance_effective,
    seed = seed,
    plot = NULL,
    writeTable = FALSE,
    verbose = FALSE
  )

  pac_rows <- vector("list", max_k - 1L)
  for (k in 2L:max_k) {
    cm <- cc_res[[k]]$consensusMatrix
    cl_raw <- cc_res[[k]]$consensusClass
    cl_canon <- .cc_canonicalize_labels(cl_raw, ent_ids)
    pac_val <- .cc_compute_pac(cm, low = pac_bounds[1L], high = pac_bounds[2L])
    intra_vals <- c()
    for (g in sort(unique(cl_canon))) {
      idx <- which(cl_canon == g)
      if (length(idx) >= 2L) {
        sub_m <- cm[idx, idx, drop = FALSE]
        intra_vals <- c(intra_vals, sub_m[upper.tri(sub_m, diag = FALSE)])
      }
    }
    tab_k <- as.integer(table(cl_canon))
    pac_rows[[k - 1L]] <- data.frame(
      k = k,
      pac = pac_val,
      mean_intra_consensus = if (length(intra_vals) > 0L) mean(intra_vals) else NA_real_,
      min_cluster_size = min(tab_k),
      max_cluster_size = max(tab_k),
      stringsAsFactors = FALSE
    )
  }
  pac_summary <- do.call(rbind, pac_rows)

  cm_sel <- cc_res[[k_select]]$consensusMatrix
  rownames(cm_sel) <- ent_ids
  colnames(cm_sel) <- ent_ids
  cl_sel <- .cc_canonicalize_labels(cc_res[[k_select]]$consensusClass, ent_ids)
  subtype_labels <- paste0("C", cl_sel)
  subtype_factor <- factor(subtype_labels, levels = paste0("C", seq_len(k_select)))

  # PCoA ordination on distance matrix (strict non-negativity guard for Bray-Curtis)
  if (identical(pcoa_distance, "bray")) {
    pcoa_mat <- t(mat_eff)
    if (min(pcoa_mat) < 0) {
      stop("pcoa_distance='bray' requires strictly non-negative feature_mat values; use pcoa_distance='euclidean' for signed/scaled matrices.")
    }
    if (any(rowSums(pcoa_mat) <= 0)) {
      stop("pcoa_distance='bray' requires strictly positive entity row sums.")
    }
  } else {
    pcoa_mat <- t(mat_cc)
  }

  dist_obj <- vegan::vegdist(pcoa_mat, method = pcoa_distance)
  pcoa_fit <- stats::cmdscale(dist_obj, k = 2L, eig = TRUE)
  pts <- as.matrix(pcoa_fit$points)
  for (ax in seq_len(ncol(pts))) {
    nz <- which(abs(pts[, ax]) > 1e-12)
    if (length(nz) > 0L && pts[nz[1L], ax] < 0) {
      pts[, ax] <- -pts[, ax]
    }
  }
  pos_eigs <- pcoa_fit$eig[pcoa_fit$eig > 0]
  eig_denom <- if (length(pos_eigs) > 0L) sum(pos_eigs) else sum(abs(pcoa_fit$eig))
  var_pct <- if (eig_denom > 0) (pcoa_fit$eig[1:2] / eig_denom) * 100 else c(NA_real_, NA_real_)

  # Self-generated clusters: descriptive distance-based R^2 ONLY (NO circular PERMANOVA p-value!)
  desc_r2 <- .cc_descriptive_dist_r2(dist_obj, subtype_factor)
  pseudorep_warn <- identical(analysis_unit, "cell")
  descriptive_separation <- data.frame(
    distance = pcoa_distance,
    df_model = as.integer(desc_r2$df_model),
    df_residual = as.integer(desc_r2$df_residual),
    sum_of_sqs_between = as.numeric(desc_r2$sum_of_sqs_between),
    sum_of_sqs_total = as.numeric(desc_r2$sum_of_sqs_total),
    descriptive_r2 = as.numeric(desc_r2$descriptive_r2),
    f_stat = NA_real_,
    p_value = NA_real_,
    valid_p_value = FALSE,
    inference_allowed = FALSE,
    inference_status = "descriptive_only_circular_clustering",
    p_value_omitted_reason = "Self-generated clusters derived from the same feature matrix; permutation p-values are invalid due to circular post-selection testing.",
    analysis_unit = analysis_unit,
    pseudoreplication_warning = pseudorep_warn,
    stringsAsFactors = FALSE
  )

  assignments <- data.frame(
    entity_id = ent_ids,
    subtype = subtype_labels,
    consensus_cluster = cl_sel,
    pcoa_dim1 = as.numeric(pts[, 1L]),
    pcoa_dim2 = as.numeric(pts[, 2L]),
    stringsAsFactors = FALSE
  )

  pcoa_variance <- data.frame(
    axis = c("PCoA1", "PCoA2"),
    eigenvalue = as.numeric(pcoa_fit$eig[1:2]),
    variance_explained_pct = as.numeric(var_pct),
    stringsAsFactors = FALSE
  )

  params_used <- list(
    version = "1.2.0",
    estimator = "ConsensusClusterPlus_PAC_PCoA_DescriptiveR2",
    n_features_input = n_feat_in,
    n_features_effective = n_feat_eff,
    n_entities_input = n_ent_in,
    n_entities_effective = ncol(mat_cc),
    min_feature_sd = min_feature_sd,
    max_k = max_k,
    k_select = k_select,
    reps = reps,
    p_item = p_item,
    p_feature = p_feature,
    cluster_alg = cluster_alg,
    distance_requested = distance_requested,
    distance_effective = distance_effective,
    scale_rows = scale_rows,
    pcoa_distance = pcoa_distance,
    pac_low = pac_bounds[1L],
    pac_high = pac_bounds[2L],
    analysis_unit = analysis_unit,
    pseudoreplication_warning = pseudorep_warn,
    self_cluster_p_value_suppressed = TRUE,
    inferential_permanova_supported = FALSE,
    seed = seed,
    consensusclusterplus_version = as.character(utils::packageVersion("ConsensusClusterPlus")),
    vegan_version = as.character(utils::packageVersion("vegan")),
    r_version = R.version.string
  )

  list(
    assignments = assignments,
    pac_summary = pac_summary,
    pcoa_variance = pcoa_variance,
    descriptive_separation = descriptive_separation,
    consensus_matrix = cm_sel,
    params_used = params_used
  )
}
