#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 3 Panel G (Atomic Panel Script)
# Dual-Scale M1/M2 + 14 CancerSEA Heatmap + Tissue/Sample/Count Framed Tracks
# Physical Size : 11.15 x 3.15 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.tokens_path <- if (!is.na(.this_script) && nzchar(.this_script)) {
  file.path(dirname(dirname(dirname(normalizePath(.this_script)))), "figures", "theme_tokens.R")
} else {
  file.path("src", "figures", "theme_tokens.R")
}
source(.tokens_path)

suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
  library(ggplot2)
  library(patchwork)
  library(scales)
  library(grid)
})

mhm_df <- data.table::fread(file.path(DATA_DIR, "fig03", "fig03_macro_heatmap_summary.tsv"), data.table = FALSE)
pol_df <- data.table::fread(file.path(DATA_DIR, "fig03", "fig03_macro_m1_m2_hypoxia.tsv"), data.table = FALSE)

mac_y_ord <- c("APOC1+ TAM", "C1Q+ TAM", "Cycling Mye", "SPP1+ TAM")
y_expr <- make_subtype_expr(mac_y_ord, bold_target = "SPP1+ TAM")
y_cols <- ifelse(mac_y_ord == "SPP1+ TAM", TOKEN_CRIMSON_HI, TOKEN_INK_PRIMARY)

g_m12 <- mhm_df %>%
  dplyr::filter(category == "M1M2") %>%
  dplyr::mutate(
    subtype = factor(subtype, levels = mac_y_ord),
    sig_lbl = ifelse(signature == "M1_Signature", "M1 Sig.", "M2 Sig.")
  )

p_G1 <- ggplot2::ggplot(g_m12, ggplot2::aes(x = sig_lbl, y = subtype, fill = mean)) +
  ggplot2::geom_tile(colour = "white", linewidth = 1.0) +
  ggplot2::geom_text(ggplot2::aes(label = sprintf("%.3f", mean)), size = 2.4, colour = "white", fontface = "bold") +
  ggplot2::scale_fill_gradientn(
    colors = c("#4A9981", "#A3C875", "#E4DB5A", "#DF7A47", "#B82E28"),
    name = "M1/M2", breaks = scales::pretty_breaks(n = 3)
  ) +
  ggplot2::scale_x_discrete(expand = c(0, 0)) +
  ggplot2::scale_y_discrete(labels = y_expr, expand = c(0, 0)) +
  ggplot2::guides(fill = ggplot2::guide_colorbar(
    barwidth = grid::unit(1.4, "cm"), barheight = grid::unit(0.22, "cm"),
    title.position = "top", title.hjust = 0.5,
    frame.colour = TOKEN_BORDER_BLACK, frame.linewidth = 0.5
  )) +
  theme_npj_panel(base_size = 7.6, framed = TRUE) +
  ggplot2::theme(
    panel.border    = ggplot2::element_rect(fill = NA, colour = TOKEN_BORDER_BLACK, linewidth = 0.85),
    axis.ticks      = ggplot2::element_blank(), axis.title = ggplot2::element_blank(),
    axis.text.y     = ggplot2::element_text(size = 8.2, colour = y_cols),
    axis.text.x     = ggplot2::element_text(angle = 40, hjust = 1, size = 7.2),
    legend.position = "top", legend.title = ggplot2::element_text(size = 6.8, face = "bold"),
    legend.text     = ggplot2::element_text(size = 6.0), legend.margin = ggplot2::margin(0, 0, -2, 0),
    plot.margin     = ggplot2::margin(4, 2, 2, 4)
  )

g_csea <- mhm_df %>%
  dplyr::filter(category == "CancerSEA") %>%
  dplyr::mutate(subtype = factor(subtype, levels = mac_y_ord))

p_G2 <- ggplot2::ggplot(g_csea, ggplot2::aes(x = signature, y = subtype, fill = mean)) +
  ggplot2::geom_tile(colour = "white", linewidth = 1.0) +
  ggplot2::geom_text(ggplot2::aes(label = sprintf("%.3f", mean)), size = 2.15, colour = "white", fontface = "bold") +
  ggplot2::scale_fill_gradientn(
    colors = c("#F4E186", "#F0AE39", "#E27D44", "#B83B64", "#4E052A"),
    name = "CancerSEA UCell", breaks = scales::pretty_breaks(n = 4)
  ) +
  ggplot2::scale_x_discrete(expand = c(0, 0)) +
  ggplot2::scale_y_discrete(expand = c(0, 0)) +
  ggplot2::guides(fill = ggplot2::guide_colorbar(
    barwidth = grid::unit(3.6, "cm"), barheight = grid::unit(0.22, "cm"),
    title.position = "left", title.vjust = 0.8,
    frame.colour = TOKEN_BORDER_BLACK, frame.linewidth = 0.5
  )) +
  theme_npj_panel(base_size = 7.6, framed = TRUE) +
  ggplot2::theme(
    panel.border    = ggplot2::element_rect(fill = NA, colour = TOKEN_BORDER_BLACK, linewidth = 0.85),
    axis.ticks      = ggplot2::element_blank(), axis.title = ggplot2::element_blank(),
    axis.text.y     = ggplot2::element_blank(),
    axis.text.x     = ggplot2::element_text(angle = 42, hjust = 1, size = 6.9),
    legend.position = "top", legend.title = ggplot2::element_text(size = 7.0, face = "bold"),
    legend.text     = ggplot2::element_text(size = 6.0), legend.margin = ggplot2::margin(0, 0, -2, 0),
    plot.margin     = ggplot2::margin(4, 4, 2, 2)
  )

g_tiss <- pol_df %>%
  dplyr::count(mye_subtype, tissue_group) %>%
  dplyr::group_by(mye_subtype) %>%
  dplyr::mutate(prop = n / sum(n),
                mye_subtype = factor(mye_subtype, levels = mac_y_ord),
                tissue_group = factor(tissue_group, levels = c("ANT", "Tumor(LN-)", "Tumor(LN+)")))

p_G3 <- ggplot2::ggplot(g_tiss, ggplot2::aes(x = prop, y = mye_subtype, fill = tissue_group)) +
  ggplot2::geom_col(width = 0.72, position = "fill", colour = "white", linewidth = 0.35) +
  ggplot2::scale_fill_manual(values = TOKEN_PAL_TISSUE3) +
  ggplot2::scale_x_continuous(breaks = c(0, 0.5, 1), labels = c("0", ".5", "1"), expand = c(0.03, 0.03)) +
  ggplot2::labs(x = "Tissue", y = NULL) +
  theme_npj_panel(base_size = 7.4, framed = TRUE) +
  ggplot2::theme(
    panel.border = ggplot2::element_rect(fill = NA, colour = TOKEN_BORDER_BLACK, linewidth = 0.80),
    axis.text.y = ggplot2::element_blank(), axis.ticks.y = ggplot2::element_blank(),
    axis.text.x = ggplot2::element_text(size = 6.5),
    legend.position = "none", plot.margin = ggplot2::margin(22, 5, 2, 4)
  )

g_samp <- pol_df %>%
  dplyr::count(mye_subtype, sample_id) %>%
  dplyr::group_by(mye_subtype) %>%
  dplyr::mutate(prop = n / sum(n), mye_subtype = factor(mye_subtype, levels = mac_y_ord))

p_G4 <- ggplot2::ggplot(g_samp, ggplot2::aes(x = prop, y = mye_subtype, fill = sample_id)) +
  ggplot2::geom_col(width = 0.72, position = "fill", colour = "white", linewidth = 0.35) +
  ggplot2::scale_fill_manual(values = TOKEN_PAL_SAMPLES5) +
  ggplot2::scale_x_continuous(breaks = c(0, 0.5, 1), labels = c("0", ".5", "1"), expand = c(0.03, 0.03)) +
  ggplot2::labs(x = "Sample", y = NULL) +
  theme_npj_panel(base_size = 7.4, framed = TRUE) +
  ggplot2::theme(
    panel.border = ggplot2::element_rect(fill = NA, colour = TOKEN_BORDER_BLACK, linewidth = 0.80),
    axis.text.y = ggplot2::element_blank(), axis.ticks.y = ggplot2::element_blank(),
    axis.text.x = ggplot2::element_text(size = 6.5),
    legend.position = "none", plot.margin = ggplot2::margin(22, 5, 2, 4)
  )

g_cnt <- pol_df %>%
  dplyr::count(mye_subtype, name = "cnt") %>%
  dplyr::mutate(mye_subtype = factor(mye_subtype, levels = mac_y_ord))

p_G5 <- ggplot2::ggplot(g_cnt, ggplot2::aes(x = cnt, y = mye_subtype)) +
  ggplot2::geom_col(width = 0.72, fill = "#A9D37E", colour = "#222222", linewidth = 0.40) +
  ggplot2::geom_text(ggplot2::aes(label = cnt), hjust = -0.18, size = 2.4, colour = TOKEN_INK_PRIMARY) +
  ggplot2::scale_x_continuous(breaks = c(0, 300, 600), expand = ggplot2::expansion(mult = c(0.02, 0.32))) +
  ggplot2::labs(x = "Count", y = NULL) +
  theme_npj_panel(base_size = 7.4, framed = TRUE) +
  ggplot2::theme(
    panel.border = ggplot2::element_rect(fill = NA, colour = TOKEN_BORDER_BLACK, linewidth = 0.80),
    axis.text.y = ggplot2::element_blank(), axis.ticks.y = ggplot2::element_blank(),
    axis.text.x = ggplot2::element_text(size = 6.5),
    plot.margin = ggplot2::margin(22, 4, 2, 4)
  )

key_df <- data.frame(
  y = c(10.3, 9.2, 8.2, 7.2, 5.8, 4.7, 3.7, 2.7, 1.7, 0.7),
  lbl = c("Tissue", "ANT", paste0("Tumor(LN", intToUtf8(0x2212L), ")"), "Tumor(LN+)",
          "Sample", "P01 ANT", paste0("P01 T(LN", intToUtf8(0x2212L), ")"), "P02 T(LN+)", "P03 ANT", paste0("P03 T(LN", intToUtf8(0x2212L), ")")),
  col = c(NA, unname(TOKEN_PAL_TISSUE3), NA, unname(TOKEN_PAL_SAMPLES5)),
  is_hdr = c(TRUE, FALSE, FALSE, FALSE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE),
  stringsAsFactors = FALSE
)
p_G_key <- ggplot2::ggplot(key_df, ggplot2::aes(y = y)) +
  ggplot2::geom_tile(data = dplyr::filter(key_df, !is_hdr), ggplot2::aes(x = 0.14, fill = I(col)),
                     width = 0.20, height = 0.68, colour = "#333333", linewidth = 0.30) +
  ggplot2::geom_text(data = dplyr::filter(key_df, is_hdr), ggplot2::aes(x = 0.04, label = lbl),
                     hjust = 0, size = 2.4, fontface = "bold", colour = TOKEN_INK_PRIMARY) +
  ggplot2::geom_text(data = dplyr::filter(key_df, !is_hdr), ggplot2::aes(x = 0.30, label = lbl),
                     hjust = 0, size = 2.15, colour = TOKEN_INK_PRIMARY) +
  ggplot2::scale_x_continuous(limits = c(0, 1.25), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = c(0, 11.1), expand = c(0, 0)) +
  ggplot2::theme_void() + ggplot2::theme(plot.margin = ggplot2::margin(6, 2, 6, 0))

p_G <- (p_G1 | p_G2 | p_G3 | p_G4 | p_G5 | p_G_key) +
  patchwork::plot_layout(widths = c(0.13, 0.45, 0.10, 0.10, 0.10, 0.12))

export_panel_ggplot(p_G, "fig03", "G", width_in = 11.15, height_in = 3.15, dpi = 300L)
rm(list = ls()); gc()
