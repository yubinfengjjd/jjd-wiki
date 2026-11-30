# Zero-filled patient x tissue cell-type proportions + patient-clustered permutation KW
# + patient-clustered pairwise permutation & paired Wilcoxon signed-rank test (BH-FDR).
# Adapted from Cai et al., npj Precision Oncology 2026 (2026-cai-brca-stromal, SFig 2A/4A/5A).
# Output contract aligns with cell-proportion-stats.

run_paired_patient_clustered_prop_perm <- function(cell_df, patient_col = "patient_id",
                                                   tissue_col = "Tissue", subcluster_col = "subcluster",
                                                   n_perm = 1000L, seed = 42L) {
  stopifnot(all(c(patient_col, tissue_col, subcluster_col) %in% colnames(cell_df)))
  dt <- data.table::data.table(
    patient_id = as.character(cell_df[[patient_col]]),
    Tissue = as.character(cell_df[[tissue_col]]),
    subcluster = as.character(cell_df[[subcluster_col]])
  )
  dt <- dt[!is.na(patient_id) & nzchar(patient_id) & !is.na(Tissue) & nzchar(Tissue) & !is.na(subcluster) & nzchar(subcluster)]
  pt_tissues <- unique(dt[, .(patient_id, Tissue)])
  all_subs <- sort(unique(dt$subcluster))
  grid <- pt_tissues[, .(subcluster = all_subs), by = .(patient_id, Tissue)]
  cnts <- dt[, .(count = .N), by = .(patient_id, Tissue, subcluster)]
  tots <- dt[, .(total_n = .N), by = .(patient_id, Tissue)]
  prop_dt <- merge(grid, cnts, by = c("patient_id", "Tissue", "subcluster"), all.x = TRUE)
  prop_dt[is.na(count), count := 0L]
  prop_dt <- merge(prop_dt, tots, by = c("patient_id", "Tissue"), all.x = TRUE)
  prop_dt[, proportion := count / total_n]

  tissues <- sort(unique(pt_tissues$Tissue))
  pairs <- utils::combn(tissues, 2L, simplify = FALSE)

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
      kw <- perm_kw(dsub$proportion, dsub$Tissue, dsub$patient_id, as.integer(n_perm), as.integer(seed))
      rows[[length(rows) + 1L]] <- data.frame(
        subcluster = sc, test = "patient_clustered_perm_KW", comparison = paste(tissues, collapse = "_vs_"),
        statistic = kw$stat, p_value = kw$p, n_patients_g1 = data.table::uniqueN(dsub$patient_id),
        n_patients_g2 = NA_integer_, n_paired_patients = sum(table(pt_tissues$patient_id) > 1L),
        paired_wilcox_p = NA_real_, stringsAsFactors = FALSE)
    }
    for (pr in pairs) {
      g1 <- pr[1]; g2 <- pr[2]; d12 <- dsub[Tissue %in% c(g1, g2)]
      p_ids <- intersect(d12[Tissue == g1, patient_id], d12[Tissue == g2, patient_id])
      n_p <- length(p_ids)
      p_perm <- perm_pair(d12, g1, g2, as.integer(n_perm), as.integer(seed))
      pw_p <- NA_real_
      if (n_p >= 3L) {
        x1 <- d12[Tissue == g1][match(p_ids, patient_id), proportion]
        x2 <- d12[Tissue == g2][match(p_ids, patient_id), proportion]
        wt <- suppressWarnings(tryCatch(stats::wilcox.test(x2, x1, paired = TRUE), error = function(e) NULL))
        if (!is.null(wt)) pw_p <- wt$p.value
      }
      rows[[length(rows) + 1L]] <- data.frame(
        subcluster = sc,
        test = if (n_p >= 3L) "patient_clustered_perm_plus_paired_wilcoxon" else "patient_clustered_perm",
        comparison = paste0(g1, "_vs_", g2),
        statistic = mean(d12[Tissue == g2, proportion], na.rm = TRUE) - mean(d12[Tissue == g1, proportion], na.rm = TRUE),
        p_value = p_perm, n_patients_g1 = nrow(d12[Tissue == g1]), n_patients_g2 = nrow(d12[Tissue == g2]),
        n_paired_patients = n_p, paired_wilcox_p = pw_p, stringsAsFactors = FALSE)
    }
  }
  stats_dt <- data.table::rbindlist(rows)
  stats_dt[, p_adj_BH := stats::p.adjust(p_value, method = "BH"), by = comparison]
  stats_dt[, paired_wilcox_p_adj_BH := ifelse(!is.na(paired_wilcox_p), stats::p.adjust(paired_wilcox_p, method = "BH"), NA_real_), by = comparison]
  list(proportions = as.data.frame(prop_dt), stats = as.data.frame(stats_dt))
}
