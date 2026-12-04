# Visium spot spatial signature weighting, co-enrichment zoning, and multichannel LR colocalization.
# Adapted from Cai et al., npj Precision Oncology 2026 (03_spatial_scores_deconv.R).
# Three-layer governance compliant: collision-safe weight_prefix='weight_' naming, hard stop() if
# declared zone_pair or lr_pairs columns are absent from spots_df, finite numeric score validation,
# C-radix ordering, and complete params_used receipt.

run_visium_signature_spatial <- function(
  spots_df,
  score_cols,
  zone_pair = NULL,
  lr_pairs = list(),
  quantile_shift = 0.05,
  high_quantile = 0.75,
  weight_prefix = "weight_"
) {
  if (!is.data.frame(spots_df) || nrow(spots_df) == 0L) {
    stop("spots_df must be a non-empty data.frame")
  }
  if (!is.character(score_cols) || length(score_cols) < 1L || anyNA(score_cols) || any(!nzchar(trimws(score_cols)))) {
    stop("score_cols must be a non-empty character vector")
  }
  if (!is.numeric(quantile_shift) || length(quantile_shift) != 1L || !is.finite(quantile_shift) || quantile_shift < 0 || quantile_shift >= 1) {
    stop("quantile_shift must be a finite numeric value in [0, 1)")
  }
  if (!is.numeric(high_quantile) || length(high_quantile) != 1L || !is.finite(high_quantile) || high_quantile <= 0 || high_quantile >= 1) {
    stop("high_quantile must be a finite numeric value in (0, 1)")
  }
  if (!is.character(weight_prefix) || length(weight_prefix) != 1L || is.na(weight_prefix) || !nzchar(trimws(weight_prefix))) {
    stop("weight_prefix must be a non-empty character string")
  }

  score_cols <- unique(as.character(score_cols))
  missing_scores <- setdiff(score_cols, colnames(spots_df))
  if (length(missing_scores) > 0L) {
    stop("Missing score columns: ", paste(missing_scores, collapse = ", "))
  }

  for (sc in score_cols) {
    if (!is.numeric(spots_df[[sc]])) stop("Score column must be numeric: ", sc)
    if (any(!is.finite(spots_df[[sc]]))) stop("Score column contains NA/NaN/Inf: ", sc)
  }

  score_mat <- as.matrix(spots_df[, score_cols, drop = FALSE])
  storage.mode(score_mat) <- "double"

  # Safe weight_prefix naming that NEVER collides with score_cols or existing spots_df columns
  base_names <- sub("^score_", "", score_cols)
  weight_cols <- paste0(weight_prefix, base_names)
  if (anyDuplicated(weight_cols) > 0L) {
    stop("Generated weight_cols contain duplicate names: ", paste(weight_cols, collapse = ", "))
  }
  colliding <- intersect(weight_cols, colnames(spots_df))
  if (length(colliding) > 0L) {
    stop(sprintf(
      "Generated weight column name(s) collide with existing spots_df columns (%s); supply a non-colliding weight_prefix",
      paste(colliding, collapse = ", ")
    ))
  }
  score_to_weight <- stats::setNames(weight_cols, score_cols)

  # Strict pre-validation of declared zone_pair and lr_pairs BEFORE computing
  if (!is.null(zone_pair)) {
    if (!is.character(zone_pair) || length(zone_pair) != 2L || anyNA(zone_pair)) {
      stop("zone_pair must be NULL or a character vector of length 2")
    }
    miss_zp <- setdiff(zone_pair, score_cols)
    if (length(miss_zp) > 0L) {
      stop("Declared zone_pair column(s) absent from score_cols: ", paste(miss_zp, collapse = ", "))
    }
  }
  if (!is.list(lr_pairs)) stop("lr_pairs must be a list of length-2 character vectors")
  for (pair in lr_pairs) {
    if (!is.character(pair) || length(pair) != 2L || anyNA(pair) || any(!nzchar(trimws(pair)))) {
      stop("Each entry in lr_pairs must be a non-empty length-2 character vector")
    }
    miss_lr <- setdiff(pair, colnames(spots_df))
    if (length(miss_lr) > 0L) {
      stop("Declared lr_pairs gene column(s) absent from spots_df: ", paste(miss_lr, collapse = ", "))
    }
    for (g in pair) {
      if (!is.numeric(spots_df[[g]]) || any(!is.finite(spots_df[[g]]))) {
        stop("LR gene column must be finite numeric: ", g)
      }
    }
  }

  # Shift each signature by its lower quantile, clip at 0, and L1-normalize per spot
  nn_mat <- apply(score_mat, 2, function(v) {
    q_lo <- as.numeric(stats::quantile(v, probs = quantile_shift))
    pmax(v - q_lo, 0)
  })
  if (is.null(dim(nn_mat))) nn_mat <- matrix(nn_mat, nrow = nrow(score_mat), ncol = ncol(score_mat))
  row_sums <- rowSums(nn_mat)
  row_sums[row_sums <= 0] <- 1e-9
  weight_mat <- sweep(nn_mat, 1, row_sums, "/")
  colnames(weight_mat) <- weight_cols

  out <- cbind(spots_df, as.data.frame(weight_mat, check.names = FALSE))

  # Optional two-signature high/low spatial co-enrichment zoning
  zone_summary <- data.frame(spatial_zone = character(0), n_spots = integer(0), proportion = numeric(0), stringsAsFactors = FALSE)
  if (!is.null(zone_pair)) {
    w1 <- score_to_weight[[zone_pair[1]]]
    w2 <- score_to_weight[[zone_pair[2]]]
    q1 <- as.numeric(stats::quantile(out[[w1]], probs = high_quantile))
    q2 <- as.numeric(stats::quantile(out[[w2]], probs = high_quantile))
    h1 <- out[[w1]] >= q1
    h2 <- out[[w2]] >= q2
    out$spatial_zone <- ifelse(
      h1 & h2, "Joint_High",
      ifelse(h1 & !h2, "Feature1_High_Only",
             ifelse(!h1 & h2, "Feature2_High_Only", "Other_Low"))
    )
    tab <- table(out$spatial_zone)
    z_names <- names(tab)[order(names(tab), method = "radix")]
    zone_summary <- data.frame(
      spatial_zone = z_names,
      n_spots = as.integer(tab[z_names]),
      proportion = round(as.numeric(tab[z_names]) / nrow(out), 5),
      stringsAsFactors = FALSE
    )
    rownames(zone_summary) <- NULL
  }

  # Multichannel ligand-receptor geometric-mean co-localization
  lr_computed <- character(0)
  for (pair in lr_pairs) {
    nm <- paste0("LR_", pair[1], "_", pair[2])
    v1 <- pmax(as.numeric(out[[pair[1]]]), 0)
    v2 <- pmax(as.numeric(out[[pair[2]]]), 0)
    out[[nm]] <- round(sqrt(v1 * v2), 5)
    lr_computed <- c(lr_computed, nm)
  }

  params_used <- list(
    n_spots = nrow(spots_df),
    score_cols = score_cols,
    weight_prefix = weight_prefix,
    weight_cols = weight_cols,
    quantile_shift = as.numeric(quantile_shift),
    high_quantile = as.numeric(high_quantile),
    zone_pair = if (is.null(zone_pair)) NULL else as.character(zone_pair),
    lr_pairs_computed = lr_computed,
    stats_version = as.character(utils::packageVersion("stats")),
    estimator = "visium_quantile_shifted_l1_weights_and_lr_geom_mean"
  )

  list(
    spots = out,
    zone_summary = zone_summary,
    weight_cols = weight_cols,
    params_used = params_used
  )
}
