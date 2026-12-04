# Native mistyR multi-view spatial dependency modeling (Intraview + Paraview).
# Adapted from Li et al., JTM 2026 (PMC13508459, Fig 3A/E & Fig S4).
# Tier-2 upgrade: production cv_folds = 10L default, exposed coord_cols / family /
# bypass_intra / spot_id_col, strict spot-key alignment, temp-path scrubbing,
# canonical C-radix ordering, and structured params_used audit receipt.

.extract_misty_keys <- function(df, spot_id_col, label) {
  if (!is.data.frame(df) || nrow(df) < 1L) {
    stop(sprintf("%s must be a non-empty data.frame", label))
  }
  rn <- rownames(df)
  has_explicit_rn <- !is.null(rn) &&
    !identical(rn, as.character(seq_len(nrow(df)))) &&
    !all(grepl("^[0-9]+$", rn))
  key_col <- NULL
  if (!is.null(spot_id_col)) {
    if (!is.character(spot_id_col) || length(spot_id_col) != 1L || !nzchar(spot_id_col)) {
      stop("spot_id_col must be NULL or a non-empty character scalar")
    }
    if (spot_id_col %in% colnames(df)) {
      key_col <- spot_id_col
    } else if (label == "coords_df") {
      stop(sprintf("Declared spot_id_col '%s' not found in coords_df", spot_id_col))
    }
  } else if ("barcode" %in% colnames(df)) {
    key_col <- "barcode"
  } else if ("spot_id" %in% colnames(df)) {
    key_col <- "spot_id"
  }

  if (!is.null(key_col)) {
    ids <- as.character(df[[key_col]])
    if (any(is.na(ids)) || any(!nzchar(ids)) || anyDuplicated(ids) > 0L) {
      stop(sprintf("%s[['%s']] must contain unique non-empty spot IDs", label, key_col))
    }
    if (has_explicit_rn && !identical(rn, ids)) {
      stop(sprintf("Conflicting spot IDs between rownames(%s) and %s[['%s']]", label, label, key_col))
    }
    return(list(ids = ids, key_col = key_col, mode = paste0("column:", key_col)))
  }
  if (has_explicit_rn) {
    if (any(is.na(rn)) || any(!nzchar(rn)) || anyDuplicated(rn) > 0L) {
      stop(sprintf("rownames(%s) must contain unique non-empty spot IDs", label))
    }
    return(list(ids = rn, key_col = NULL, mode = "rownames"))
  }
  list(ids = NULL, key_col = NULL, mode = "positional")
}

.scrub_misty_sample_col <- function(df) {
  if ("sample" %in% colnames(df)) {
    df$sample <- rep("sample_1", nrow(df))
  }
  df
}

run_misty_multiview <- function(prop_df, coords_df, paraview_scale = 2.0, cv_folds = 10L, seed = 42L,
                                coord_cols = c("x", "y"), family = "gaussian",
                                bypass_intra = FALSE, spot_id_col = NULL) {
  if (!requireNamespace("mistyR", quietly = TRUE)) stop("Missing required R package: mistyR")

  if (!is.numeric(paraview_scale) || length(paraview_scale) != 1L || !is.finite(paraview_scale) || paraview_scale <= 0) {
    stop("paraview_scale must be a finite positive number")
  }
  if (!is.numeric(cv_folds) || length(cv_folds) != 1L || !is.finite(cv_folds) || cv_folds < 2 || abs(cv_folds - round(cv_folds)) > 1e-8) {
    stop("cv_folds must be an integer >= 2")
  }
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed)) {
    stop("seed must be a finite integer")
  }
  if (!is.character(coord_cols) || length(coord_cols) != 2L || any(is.na(coord_cols)) || any(!nzchar(coord_cols))) {
    stop("coord_cols must be a length-2 character vector")
  }
  if (!is.character(family) || length(family) != 1L || !(family %in% c("gaussian", "exponential", "constant"))) {
    stop("family must be one of 'gaussian', 'exponential', 'constant'")
  }
  if (!is.logical(bypass_intra) || length(bypass_intra) != 1L || is.na(bypass_intra)) {
    stop("bypass_intra must be a non-NA logical scalar")
  }
  if (!is.data.frame(coords_df) || !all(coord_cols %in% colnames(coords_df))) {
    stop("coords_df must be a data.frame containing coord_cols")
  }

  prop_keys <- .extract_misty_keys(prop_df, spot_id_col, "prop_df")
  coord_keys <- .extract_misty_keys(coords_df, spot_id_col, "coords_df")

  prop_mat_df <- prop_df
  if (!is.null(prop_keys$key_col)) {
    prop_mat_df <- prop_mat_df[, setdiff(colnames(prop_mat_df), prop_keys$key_col), drop = FALSE]
  }
  if (ncol(prop_mat_df) < 2L) {
    stop("prop_df must have at least 2 numeric feature columns")
  }

  if (!is.null(prop_keys$ids) && !is.null(coord_keys$ids)) {
    idx <- match(prop_keys$ids, coord_keys$ids)
    if (any(is.na(idx))) {
      stop("coords_df is missing spot IDs present in prop_df")
    }
    coords_aligned <- coords_df[idx, coord_cols, drop = FALSE]
    alignment_mode <- paste0(prop_keys$mode, "->", coord_keys$mode)
  } else if (is.null(prop_keys$ids) && is.null(coord_keys$ids)) {
    if (nrow(prop_df) != nrow(coords_df)) {
      stop("Unkeyed prop_df and coords_df must have equal row counts")
    }
    coords_aligned <- coords_df[, coord_cols, drop = FALSE]
    alignment_mode <- "positional"
  } else {
    stop("Spot ID mismatch: one of prop_df / coords_df carries explicit spot IDs while the other does not")
  }

  if (nrow(prop_mat_df) < as.integer(cv_folds)) {
    stop(sprintf("Number of spots (%d) must be >= cv_folds (%d)", nrow(prop_mat_df), as.integer(cv_folds)))
  }

  # Validate finite numeric features and coordinates
  for (cn in colnames(prop_mat_df)) {
    v <- prop_mat_df[[cn]]
    if (!is.numeric(v) || any(!is.finite(v))) {
      stop(sprintf("prop_df column '%s' must contain finite numeric values", cn))
    }
  }
  coords_num <- data.frame(
    x = suppressWarnings(as.numeric(coords_aligned[[coord_cols[1L]]])),
    y = suppressWarnings(as.numeric(coords_aligned[[coord_cols[2L]]]))
  )
  if (any(!is.finite(coords_num$x)) || any(!is.finite(coords_num$y))) {
    stop("coords_df coordinate columns must contain finite numeric values")
  }

  dmat <- as.matrix(stats::dist(coords_num))
  diag(dmat) <- Inf
  nn1 <- apply(dmat, 1L, min)
  l_rad <- (mean(nn1) + stats::sd(nn1)) * as.numeric(paraview_scale)
  if (!is.finite(l_rad) || l_rad <= 0) {
    stop("Computed paraview radius l_rad must be finite and > 0")
  }

  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(as.integer(seed))

  tmp_dir <- tempfile("misty_run_")
  on.exit(unlink(tmp_dir, recursive = TRUE), add = TRUE)
  views <- mistyR::add_paraview(
    mistyR::create_initial_view(prop_mat_df),
    coords_num,
    l = l_rad,
    family = family
  )
  suppressMessages(mistyR::run_misty(
    views,
    results.folder = tmp_dir,
    bypass.intra = bypass_intra,
    cv.folds = as.integer(cv_folds),
    seed = as.integer(seed),
    verbose = FALSE
  ))
  res <- suppressMessages(mistyR::collect_results(tmp_dir))
  imp_df <- .scrub_misty_sample_col(as.data.frame(res$importances, stringsAsFactors = FALSE))
  impr_df <- .scrub_misty_sample_col(as.data.frame(res$improvements, stringsAsFactors = FALSE))

  if (all(c("view", "Predictor", "Target") %in% colnames(imp_df))) {
    imp_df <- imp_df[order(imp_df$view, imp_df$Target, imp_df$Predictor, method = "radix"), , drop = FALSE]
  }
  if (all(c("target", "measure") %in% colnames(impr_df))) {
    impr_df <- impr_df[order(impr_df$target, impr_df$measure, method = "radix"), , drop = FALSE]
  }
  rownames(imp_df) <- NULL
  rownames(impr_df) <- NULL

  params_used <- list(
    paraview_scale = as.numeric(paraview_scale),
    l_rad = as.numeric(l_rad),
    cv_folds = as.integer(cv_folds),
    seed = as.integer(seed),
    coord_cols = as.character(coord_cols),
    family = family,
    bypass_intra = bypass_intra,
    spot_id_col = spot_id_col,
    alignment = alignment_mode,
    n_spots = as.integer(nrow(prop_mat_df)),
    n_features = as.integer(ncol(prop_mat_df)),
    mistyr_version = as.character(utils::packageVersion("mistyR")),
    estimator = sprintf("mistyR_multiview (family=%s, bypass_intra=%s)", family, tolower(as.character(bypass_intra)))
  )
  list(importances = imp_df, improvements = impr_df, params_used = params_used)
}
