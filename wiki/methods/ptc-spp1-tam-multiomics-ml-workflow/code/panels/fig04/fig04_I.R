#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 4 Panel I (Atomic Panel Script)
# 2-Row Open-Axis Spatial NN Distance KDE (Exact Step 07 Common-BW Unit-Area KDE)
# Physical Size : 3.65 x 5.95 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) {
  dirname(dirname(dirname(normalizePath(.this_script))))
} else {
  "src"
}
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig04", "fig04_helpers.R"))

suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
  library(ggplot2)
  library(grid)
})

nn_dist  <- data.table::fread(file.path(DATA_DIR, "fig04", "fig04_spatial_nn_distances.tsv"), data.table = FALSE)
nn_ovlp  <- data.table::fread(file.path(DATA_DIR, "fig04", "fig04_spatial_nn_overlap.tsv"), data.table = FALSE)
coenr    <- data.table::fread(file.path(DATA_DIR, "fig04", "fig04_spatial_coenrichment_summary.tsv"), data.table = FALSE)
phenoptr <- data.table::fread(file.path(DATA_DIR, "fig04", "fig04_phenoptr_nn_reconciliation.tsv"), data.table = FALSE)

# Verify phenoptr exact reconciliation
stopifnot(all(phenoptr$exact_match_1e9 == TRUE | phenoptr$exact_match_1e9 == "TRUE"))

nn_cs <- nn_dist %>%
  dplyr::filter(distance_mode == "cross_spot_exclude_self", is.finite(dist_um))

min_sym <- intToUtf8(0x2212L)
mu_sym  <- intToUtf8(0x03BCL)

kde_rows <- list()
rib_rows <- list()
for (st in c("PTC(LN-)", "PTC(LN+)")) {
  d_mal <- nn_cs$dist_um[nn_cs$ln_status == st & nn_cs$query_type == "TM4SF1Malig_to_SPP1TAM"]
  d_tam <- nn_cs$dist_um[nn_cs$ln_status == st & nn_cs$query_type == "SPP1TAM_to_SPP1TAM"]
  all_d <- c(d_mal, d_tam)
  bw <- max(1.06 * stats::sd(all_d) * (length(all_d)^(-0.2)), 10)
  lo <- 0; hi <- max(all_d) + 3 * bw; n_grid <- 1024L
  k_mal <- stats::density(d_mal, bw = bw, from = lo, to = hi, n = n_grid)
  k_tam <- stats::density(d_tam, bw = bw, from = lo, to = hi, n = n_grid)
  dx <- (hi - lo) / (n_grid - 1)
  f_mal <- k_mal$y / (sum(k_mal$y) * dx)
  f_tam <- k_tam$y / (sum(k_tam$y) * dx)
  ov_calc <- sum(pmin(f_mal, f_tam)) * dx
  ov_ref  <- nn_ovlp$kde_overlap_area[nn_ovlp$distance_mode == "cross_spot_exclude_self" & nn_ovlp$ln_status == st][1]
  stopifnot(abs(ov_calc - ov_ref) < 1e-3)
  cat(sprintf("[VERIFY fig04_I] %s common-BW KDE overlap=%.4f vs frozen=%.4f\n", st, ov_calc, ov_ref))

  ln_lbl <- ifelse(st == "PTC(LN-)", paste0("PTC (LN", min_sym, ")"), "PTC (LN+)")
  kde_rows[[paste0(st, "_tam")]] <- data.frame(x = k_tam$x, y = f_tam, q_lbl = "SPP1+TAM", ln_lbl = ln_lbl)
  kde_rows[[paste0(st, "_mal")]] <- data.frame(x = k_mal$x, y = f_mal, q_lbl = "TM4SF1+Malig", ln_lbl = ln_lbl)
  rib_rows[[st]] <- data.frame(x = k_tam$x, ymin = 0, ymax = pmin(f_tam, f_mal), ln_lbl = ln_lbl)
}

ln_lvls <- c(paste0("PTC (LN", min_sym, ")"), "PTC (LN+)")
kde_df <- dplyr::bind_rows(kde_rows) %>%
  dplyr::mutate(
    q_lbl  = factor(q_lbl, levels = c("SPP1+TAM", "TM4SF1+Malig")),
    ln_lbl = factor(ln_lbl, levels = ln_lvls)
  )
rib_df <- dplyr::bind_rows(rib_rows) %>%
  dplyr::mutate(ln_lbl = factor(ln_lbl, levels = ln_lvls))

ov_cs <- nn_ovlp %>%
  dplyr::filter(distance_mode == "cross_spot_exclude_self") %>%
  dplyr::left_join(
    coenr %>% dplyr::filter(grepl("^POOLED_", sample_id)) %>%
      dplyr::select(ln_status, pct_malig_coenriched_same_spot),
    by = "ln_status"
  ) %>%
  dplyr::mutate(
    ln_lbl = factor(ifelse(ln_status == "PTC(LN-)", paste0("PTC (LN", min_sym, ")"), "PTC (LN+)"), levels = ln_lvls),
    hdr    = as.character(ln_lbl),
    annot  = sprintf("Cross-spot Overlap: %.3f\nSame-spot co-enrich: %.1f%%",
                     kde_overlap_area, pct_malig_coenriched_same_spot * 100)
  )

leg_expr <- parse(text = c('paste("SPP1"^"+"*"TAM")', 'paste("TM4SF1"^"+"*"Malig")'))
xlab_expr <- parse(text = paste0('paste("Distance to SPP1"^"+"*"TAM (", "', mu_sym, 'm)")'))

p_I <- ggplot2::ggplot(kde_df, ggplot2::aes(x = x, y = y, colour = q_lbl, fill = q_lbl, linetype = q_lbl)) +
  ggplot2::geom_ribbon(data = rib_df, ggplot2::aes(x = x, ymin = ymin, ymax = ymax),
                       inherit.aes = FALSE, fill = "#DCE1E8", alpha = 0.60) +
  ggplot2::geom_area(alpha = 0.14, position = "identity", colour = NA) +
  ggplot2::geom_line(linewidth = 0.85) +
  ggplot2::geom_text(data = ov_cs, ggplot2::aes(x = 415, y = Inf, label = hdr),
                     inherit.aes = FALSE, hjust = 1, vjust = 1.4, size = 2.8, fontface = "bold", colour = TOKEN_INK_PRIMARY) +
  ggplot2::geom_text(data = ov_cs, ggplot2::aes(x = 415, y = Inf, label = annot),
                     inherit.aes = FALSE, hjust = 1, vjust = 2.0, size = 2.25, colour = "#222222", lineheight = 1.05) +
  ggplot2::facet_wrap(~ln_lbl, ncol = 1, scales = "free_y") +
  ggplot2::scale_colour_manual(values = c("SPP1+TAM" = "#9E2B38", "TM4SF1+Malig" = "#3D4652"), labels = leg_expr, name = NULL) +
  ggplot2::scale_fill_manual(values = c("SPP1+TAM" = "#9E2B38", "TM4SF1+Malig" = "#3D4652"), labels = leg_expr, name = NULL) +
  ggplot2::scale_linetype_manual(values = c("SPP1+TAM" = "solid", "TM4SF1+Malig" = "dashed"), labels = leg_expr, name = NULL) +
  ggplot2::coord_cartesian(xlim = c(0, 420)) +
  ggplot2::scale_x_continuous(breaks = c(0, 100, 200, 300, 400), expand = c(0.01, 0)) +
  ggplot2::scale_y_continuous(expand = ggplot2::expansion(mult = c(0, 0.16))) +
  ggplot2::labs(
    x = xlab_expr,
    y = "Probability Density"
  ) +
  theme_npj_panel(base_size = 8.0, framed = FALSE) +
  ggplot2::theme(
    strip.background = ggplot2::element_blank(),
    strip.text       = ggplot2::element_blank(),
    legend.position  = "top",
    legend.key.width = grid::unit(14, "pt"),
    legend.text      = ggplot2::element_text(size = 7.4, colour = TOKEN_INK_PRIMARY),
    legend.margin    = ggplot2::margin(2, 0, 0, 0),
    panel.spacing    = grid::unit(12, "pt"),
    axis.title       = ggplot2::element_text(size = 8.0, colour = TOKEN_INK_PRIMARY),
    axis.text        = ggplot2::element_text(size = 7.0, colour = TOKEN_INK_PRIMARY),
    plot.margin      = ggplot2::margin(14, 8, 6, 8)
  )

export_panel_ggplot(p_I, "fig04", "I", width_in = 3.65, height_in = 5.95, dpi = 300L)
rm(list = ls()); gc()
