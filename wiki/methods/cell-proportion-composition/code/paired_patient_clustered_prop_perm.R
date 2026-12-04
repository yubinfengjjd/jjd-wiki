# Zero-filled patient x tissue cell-type proportions + patient-clustered permutation KW
# + patient-clustered pairwise permutation & paired Wilcoxon signed-rank test (BH-FDR).
# Adapted from Cai et al., npj Precision Oncology 2026 (2026-cai-brca-stromal, SFig 2A/4A/5A).
# Three-layer governance compliant: strict donor/cell_id validation, true-paired donor guard,
# Cartesian-product true-zero grid, production n_perm=1000L default, and complete params_used receipt.

run_paired_patient_clustered_prop_perm <- function(cell_df, patient_col = "patient_id",
                                                   tissue_col = "Tissue", subcluster_col = "subcluster",
                                                   cell_id_col = NULL,
                                                   all_subclusters = NULL,
                                                   require_paired = FALSE,
                                                   pairing_mode = NULL,
                                                   min_paired_patients = 3L,
                                                   n_perm = 1000L, seed = 42L) {
  if (!requireNamespace("data.table", quietly = TRUE)) stop("Missing required R package: data.table")
  if (!is.data.frame(cell_df) || nrow(cell_df) == 0L) stop("cell_df must be a non-empty data.frame")
  missing_cols <- setdiff(c(patient_col, tissue_col, subcluster_col), colnames(cell_df))
  if (length(missing_cols) > 0L) stop("Missing required column(s): ", paste(missing_cols, collapse = ", "))
  if (!is.numeric(n_perm) || length(n_perm) != 1L || !is.finite(n_perm) || n_perm < 10 || n_perm != floor(n_perm)) {
    stop("n_perm must be an integer >= 10")
  }
  if (!is.logical(require_paired) || length(require_paired) != 1L || is.na(require_paired)) {
    stop("require_paired must be TRUE or FALSE")
  }
  allowed_pairing_modes <- c("paired_only", "strict_reject_unpaired", "mixed_all_donors")
  if (is.null(pairing_mode)) {
    pairing_mode_eff <- if (isTRUE(require_paired)) "paired_only" else "mixed_all_donors"
  } else {
    if (!is.character(pairing_mode) || length(pairing_mode) != 1L || !(pairing_mode %in% allowed_pairing_modes)) {
      stop("pairing_mode must be one of: ", paste(allowed_pairing_modes, collapse = ", "))
    }
    pairing_mode_eff <- pairing_mode
  }
  if (!is.numeric(min_paired_patients) || length(min_paired_patients) != 1L || !is.finite(min_paired_patients) || min_paired_patients < 1) {
    stop("min_paired_patients must be a positive integer")
  }
  if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed)) stop("seed must be a finite numeric value")

  # Duplicate cell_id check if declared or present
  cid_use <- if (!is.null(cell_id_col)) {
    if (!(cell_id_col %in% colnames(cell_df))) stop("Declared cell_id_col absent from cell_df: ", cell_id_col)
    cell_id_col
  } else if ("cell_id" %in% colnames(cell_df)) {
    "cell_id"
  } else {
    NULL
  }
  if (!is.null(cid_use)) {
    cids <- as.character(cell_df[[cid_use]])
    if (anyNA(cids) || any(!nzchar(trimws(cids))) || anyDuplicated(cids) > 0L) {
      stop("Duplicate or missing cell IDs detected in ", cid_use)
    }
  }

  p_raw <- as.character(cell_df[[patient_col]])
  t_raw <- as.character(cell_df[[tissue_col]])
  s_raw <- as.character(cell_df[[subcluster_col]])
  if (anyNA(p_raw) || any(!nzchar(trimws(p_raw)))) stop("patient_col contains NA or empty values (refusing silent row drop)")
  if (anyNA(t_raw) || any(!nzchar(trimws(t_raw)))) stop("tissue_col contains NA or empty values (refusing silent row drop)")
  if (anyNA(s_raw) || any(!nzchar(trimws(s_raw)))) stop("subcluster_col contains NA or empty values (refusing silent row drop)")

  dt <- data.table::data.table(patient_id = p_raw, Tissue = t_raw, subcluster = s_raw)
  pt_tissues <- unique(dt[, .(patient_id, Tissue)])
  tissues <- sort(unique(pt_tissues$Tissue))
  if (length(tissues) < 2L) stop("At least 2 distinct tissues/groups are required")

  # Verify duplicate donor-tissue sample mapping if a sample_id column is present
  if ("sample_id" %in% colnames(cell_df)) {
    dt_sam <- unique(data.table::data.table(patient_id = p_raw, Tissue = t_raw, sample_id = as.character(cell_df[["sample_id"]])))
    dup_pt <- dt_sam[, .N, by = .(patient_id, Tissue)][N > 1L]
    if (nrow(dup_pt) > 0L) {
      stop(sprintf("Duplicate donor-tissue sample entries detected (%d patient x tissue pairs have >1 sample_id); aggregate or deduplicate repeat samples before paired inference", nrow(dup_pt)))
    }
  }

  if (is.null(all_subclusters)) {
    all_subs <- sort(unique(dt$subcluster))
  } else {
    if (!is.character(all_subclusters) || length(all_subclusters) < 1L || anyNA(all_subclusters) || any(!nzchar(all_subclusters))) {
      stop("all_subclusters must be a non-empty character vector")
    }
    miss_s <- setdiff(unique(dt$subcluster), all_subclusters)
    if (length(miss_s) > 0L) stop("cell_df contains subclusters absent from all_subclusters: ", paste(miss_s, collapse = ", "))
    all_subs <- unique(all_subclusters)
  }

  # Strict paired-donor & pairing_mode enforcement
  pairs <- utils::combn(tissues, 2L, simplify = FALSE)
  donor_tissue_n <- pt_tissues[, .N, by = patient_id]
  n_complete_all_tissues <- as.integer(sum(donor_tissue_n$N == length(tissues)))
  n_partial_donors <- as.integer(sum(donor_tissue_n$N > 1L & donor_tissue_n$N < length(tissues)))
  n_single_tissue_donors <- as.integer(sum(donor_tissue_n$N == 1L))
  n_incomplete_all_tissues <- as.integer(n_partial_donors + n_single_tissue_donors)

  for (pr in pairs) {
    pts_g1 <- pt_tissues[Tissue == pr[1], patient_id]
    pts_g2 <- pt_tissues[Tissue == pr[2], patient_id]
    p_ids <- intersect(pts_g1, pts_g2)
    unp_ids <- setdiff(union(pts_g1, pts_g2), p_ids)
    if (identical(pairing_mode_eff, "strict_reject_unpaired") && length(unp_ids) > 0L) {
      stop(sprintf(
        "Unpaired donor(s) detected for %s vs %s (%d unpaired, %d paired) under pairing_mode='strict_reject_unpaired'",
        pr[1], pr[2], length(unp_ids), length(p_ids)
      ))
    }
    if (isTRUE(require_paired) || pairing_mode_eff %in% c("paired_only", "strict_reject_unpaired")) {
      if (length(p_ids) < as.integer(min_paired_patients)) {
        stop(sprintf(
          "Insufficient truly paired donors for %s vs %s: found %d < min_paired_patients=%d (require_paired=%s, pairing_mode='%s')",
          pr[1], pr[2], length(p_ids), as.integer(min_paired_patients), as.character(require_paired), pairing_mode_eff
        ))
      }
    }
  }
  if (length(tissues) >= 3L && identical(pairing_mode_eff, "paired_only") && n_complete_all_tissues < 2L) {
    stop(sprintf(
      "Insufficient donors observed across all %d tissues for omnibus paired_only KW (found %d < 2)",
      length(tissues), n_complete_all_tissues
    ))
  }

  # Cartesian-product true-zero completion across (patient_id, Tissue) x all_subclusters
  grid <- pt_tissues[, .(subcluster = all_subs), by = .(patient_id, Tissue)]
  cnts <- dt[, .(count = .N), by = .(patient_id, Tissue, subcluster)]
  tots <- dt[, .(total_n = .N), by = .(patient_id, Tissue)]
  prop_dt <- merge(grid, cnts, by = c("patient_id", "Tissue", "subcluster"), all.x = TRUE)
  prop_dt[is.na(count), count := 0L]
  prop_dt <- merge(prop_dt, tots, by = c("patient_id", "Tissue"), all.x = TRUE)
  prop_dt[, proportion := count / total_n]
  prop_dt[, is_true_zero := (count == 0L)]

  perm_kw <- function(y, g, pt, B, s) {
    set.seed(s)
    obs <- suppressWarnings(stats::kruskal.test(y ~ factor(g))$statistic)
    if (!is.finite(obs)) return(list(stat = NA_real_, p = NA_real_))
    pt_idx <- split(seq_along(y), pt)
    multi <- pt_idx[lengths(pt_idx) > 1L]
    single <- unlist(pt_idx[lengths(pt_idx) == 1L], use.names = FALSE)
    ge <- 0L
    for (b in seq_len(B)) {
      gp <- g
      for (ii in multi) gp[ii] <- sample(gp[ii], length(ii), replace = FALSE)
      if (length(single) > 1L) gp[single] <- sample(gp[single], length(single), replace = FALSE)
      st <- suppressWarnings(stats::kruskal.test(y ~ factor(gp))$statistic)
      if (is.finite(st) && st >= obs - 1e-12) ge <- ge + 1L
    }
    list(stat = unname(obs), p = (ge + 1L) / (B + 1L))
  }

  perm_pair <- function(d12, g1, g2, B, s) {
    set.seed(s)
    d1 <- d12[Tissue == g1]; d2 <- d12[Tissue == g2]
    p_ids <- intersect(d1$patient_id, d2$patient_id)
    obs <- mean(d2$proportion, na.rm = TRUE) - mean(d1$proportion, na.rm = TRUE)
    if (!is.finite(obs)) return(NA_real_)
    px1 <- d1[match(p_ids, patient_id), proportion]; px2 <- d2[match(p_ids, patient_id), proportion]
    u1 <- d1[!(patient_id %in% p_ids), proportion]; u2 <- d2[!(patient_id %in% p_ids), proportion]
    u_all <- c(u1, u2); n_u1 <- length(u1); n_u <- length(u_all); n_p <- length(p_ids)
    ge <- 0L
    for (b in seq_len(B)) {
      if (n_p > 0L) { fl <- sample(c(TRUE, FALSE), n_p, replace = TRUE); a1 <- ifelse(fl, px2, px1); a2 <- ifelse(fl, px1, px2) } else { a1 <- numeric(0); a2 <- numeric(0) }
      if (n_u > 0L) { pu <- sample(u_all, n_u, replace = FALSE); b1 <- if (n_u1 > 0L) pu[seq_len(n_u1)] else numeric(0); b2 <- if (n_u1 < n_u) pu[(n_u1 + 1L):n_u] else numeric(0) } else { b1 <- numeric(0); b2 <- numeric(0) }
      md <- mean(c(a2, b2), na.rm = TRUE) - mean(c(a1, b1), na.rm = TRUE)
      if (is.finite(md) && abs(md) >= abs(obs) - 1e-12) ge <- ge + 1L
    }
    (ge + 1L) / (B + 1L)
  }

  rows <- list()
  for (sc in all_subs) {
    dsub <- prop_dt[subcluster == sc]
    if (length(tissues) >= 3L) {
      if (pairing_mode_eff %in% c("paired_only", "strict_reject_unpaired")) {
        complete_pts <- donor_tissue_n[N == length(tissues), patient_id]
        dsub_kw <- dsub[patient_id %in% complete_pts]
        kw_unp_excl <- n_incomplete_all_tissues
      } else {
        dsub_kw <- dsub
        kw_unp_excl <- 0L
      }
      kw <- perm_kw(dsub_kw$proportion, dsub_kw$Tissue, dsub_kw$patient_id, as.integer(n_perm), as.integer(seed))
      n_kw_used <- data.table::uniqueN(dsub_kw$patient_id)
      rows[[length(rows) + 1L]] <- data.frame(
        subcluster = sc, test = "patient_clustered_perm_KW", comparison = paste(tissues, collapse = "_vs_"),
        statistic = kw$stat, p_value = kw$p, n_patients_g1 = n_kw_used,
        n_patients_g2 = NA_integer_,
        n_paired_patients = n_complete_all_tissues,
        n_paired_donors = n_complete_all_tissues,
        n_unpaired_donors = n_incomplete_all_tissues,
        n_partial_donors = n_partial_donors,
        n_single_tissue_donors = n_single_tissue_donors,
        n_unpaired_donors_excluded = kw_unp_excl,
        n_donors_used_in_test = as.integer(n_kw_used),
        pairing_mode = pairing_mode_eff,
        paired_wilcox_p = NA_real_, paired_wilcox_status = "not_applicable_omnibus_kw",
        stringsAsFactors = FALSE
      )
    }
    for (pr in pairs) {
      g1 <- pr[1]; g2 <- pr[2]; d12 <- dsub[Tissue %in% c(g1, g2)]
      pts_g1 <- d12[Tissue == g1, patient_id]
      pts_g2 <- d12[Tissue == g2, patient_id]
      p_ids <- intersect(pts_g1, pts_g2)
      unp_ids <- setdiff(union(pts_g1, pts_g2), p_ids)
      n_p <- length(p_ids)
      n_unp <- length(unp_ids)
      if (pairing_mode_eff %in% c("paired_only", "strict_reject_unpaired")) {
        d12_test <- d12[patient_id %in% p_ids]
        n_unp_excl <- as.integer(n_unp)
      } else {
        d12_test <- d12
        n_unp_excl <- 0L
      }
      n_used <- data.table::uniqueN(d12_test$patient_id)
      p_perm <- perm_pair(d12_test, g1, g2, as.integer(n_perm), as.integer(seed))
      pw_p <- NA_real_
      pw_status <- "insufficient_paired_patients"
      if (n_p >= as.integer(min_paired_patients)) {
        x1 <- d12_test[Tissue == g1][match(p_ids, patient_id), proportion]
        x2 <- d12_test[Tissue == g2][match(p_ids, patient_id), proportion]
        if (all(abs(x2 - x1) < 1e-12)) {
          pw_status <- "zero_paired_difference"
        } else {
          wt <- tryCatch(
            suppressWarnings(stats::wilcox.test(x2, x1, paired = TRUE)),
            error = function(e) e
          )
          if (inherits(wt, "error")) {
            pw_status <- paste0("error:", conditionMessage(wt))
          } else {
            pw_p <- wt$p.value
            pw_status <- "tested"
          }
        }
      }
      rows[[length(rows) + 1L]] <- data.frame(
        subcluster = sc,
        test = if (n_p >= as.integer(min_paired_patients)) "patient_clustered_perm_plus_paired_wilcoxon" else "patient_clustered_perm",
        comparison = paste0(g1, "_vs_", g2),
        statistic = mean(d12_test[Tissue == g2, proportion], na.rm = TRUE) - mean(d12_test[Tissue == g1, proportion], na.rm = TRUE),
        p_value = p_perm, n_patients_g1 = nrow(d12_test[Tissue == g1]), n_patients_g2 = nrow(d12_test[Tissue == g2]),
        n_paired_patients = as.integer(n_p),
        n_paired_donors = as.integer(n_p),
        n_unpaired_donors = as.integer(n_unp),
        n_partial_donors = 0L,
        n_single_tissue_donors = as.integer(n_unp),
        n_unpaired_donors_excluded = n_unp_excl,
        n_donors_used_in_test = as.integer(n_used),
        pairing_mode = pairing_mode_eff,
        paired_wilcox_p = pw_p, paired_wilcox_status = pw_status,
        stringsAsFactors = FALSE
      )
    }
  }
  stats_dt <- data.table::rbindlist(rows)
  stats_dt[, p_adj_BH := stats::p.adjust(p_value, method = "BH"), by = comparison]
  stats_dt[, paired_wilcox_p_adj_BH := ifelse(!is.na(paired_wilcox_p), stats::p.adjust(paired_wilcox_p, method = "BH"), NA_real_), by = comparison]

  # Top-level donor accounting aligned to exact pairwise/omnibus denominator
  n_total_donors <- data.table::uniqueN(dt$patient_id)
  if (length(tissues) == 2L) {
    pair_ref <- stats_dt[1L]
    top_n_paired <- as.integer(pair_ref$n_paired_donors)
    top_n_unpaired <- as.integer(pair_ref$n_unpaired_donors)
    top_n_excluded <- as.integer(pair_ref$n_unpaired_donors_excluded)
    top_n_used <- as.integer(pair_ref$n_donors_used_in_test)
  } else {
    top_n_paired <- n_complete_all_tissues
    top_n_unpaired <- n_incomplete_all_tissues
    top_n_excluded <- if (pairing_mode_eff %in% c("paired_only", "strict_reject_unpaired")) n_incomplete_all_tissues else 0L
    top_n_used <- as.integer(n_total_donors - top_n_excluded)
  }

  params_used <- list(
    patient_col = patient_col,
    tissue_col = tissue_col,
    subcluster_col = subcluster_col,
    cell_id_col = cid_use,
    require_paired = require_paired,
    pairing_mode = pairing_mode_eff,
    estimator_scope = pairing_mode_eff,
    min_paired_patients = as.integer(min_paired_patients),
    n_perm = as.integer(n_perm),
    seed = as.integer(seed),
    n_cells = nrow(dt),
    n_patients = n_total_donors,
    n_complete_all_tissues = n_complete_all_tissues,
    n_partial_donors = n_partial_donors,
    n_single_tissue_donors = n_single_tissue_donors,
    n_incomplete_all_tissues = n_incomplete_all_tissues,
    n_paired_donors = top_n_paired,
    n_unpaired_donors = top_n_unpaired,
    n_unpaired_donors_excluded = top_n_excluded,
    n_donors_used_in_test = top_n_used,
    n_tissues = length(tissues),
    n_subclusters = length(all_subs),
    n_patient_tissue_units = nrow(pt_tissues),
    n_cartesian_proportion_rows = nrow(prop_dt),
    n_true_zero_rows = sum(prop_dt$is_true_zero),
    inference_unit = "patient_level_clustered",
    data_table_version = as.character(utils::packageVersion("data.table")),
    stats_version = as.character(utils::packageVersion("stats")),
    estimator = sprintf("patient-clustered permutation KW + pairwise permutation + paired Wilcoxon (BH-FDR; scope=%s)", pairing_mode_eff)
  )

  list(proportions = as.data.frame(prop_dt), stats = as.data.frame(stats_dt), params_used = params_used)
}
