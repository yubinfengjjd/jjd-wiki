#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 3 Panel M (Atomic Panel Script · Iron Law 6 1:1 Topology)
# SPP1+ TAM Ranked DEG Dense Ribbon (Silver-Grey -> Teal -> Navy + theme_bw Grid)
# Physical Size : 3.05 x 4.60 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(ggrepel)
  library(grid)
})

rk <- data.table::fread(file.path(DATA_DIR, "fig03", "fig03_spp1_deg_rank.tsv"), data.table = FALSE)
stopifnot(nrow(rk) > 1000, all(is.finite(rk$logFC)), all(is.finite(rk$rank)))

rk <- rk %>%
  dplyr::arrange(rank) %>%
  dplyr::mutate(neglog_p = pmin(-log10(pmax(padj, 1e-100)), 100))

# Keep dense continuous ribbon (top/bottom 900 full + every 4th in flat middle)
n_tot <- nrow(rk)
keep_idx <- sort(unique(c(seq_len(900), seq(901, n_tot - 900, by = 4), seq(n_tot - 899, n_tot))))
rk_plot <- rk[keep_idx, , drop = FALSE]

key_pos <- c("CCL2", "CCL20", "TIMP1", "VCAN", "IL1B", "PHLDA1", "FCN1", "CXCL8", "EREG", "PPBP", "SPP1")
key_neg <- c("A2M", "HLA-DQA1", "CXCL9", "HLA-DPA1", "FOLR2", "HLA-DPB1", "C1QC", "C1QB", "CXCL10")

lab_pos <- rk %>% dplyr::filter(feature %in% key_pos & logFC > 0) %>% head(9)
lab_neg <- rk %>% dplyr::filter(feature %in% key_neg & logFC < 0) %>% head(9)
if (nrow(lab_pos) < 5) lab_pos <- head(rk, 8)
if (nrow(lab_neg) < 5) lab_neg <- tail(rk, 8)

# True superscript title matching ORIG Fig 3M: "TAM cells —\nmost DEGs in SPP1+TAM"
em_dash <- intToUtf8(0x2014L)
title_expr <- parse(text = paste0('bold(atop("TAM cells ', em_dash, '", "most DEGs in " * SPP1^"+" * TAM))'))

p_M <- ggplot2::ggplot(rk_plot, ggplot2::aes(x = rank, y = logFC, colour = neglog_p)) +
  ggplot2::geom_point(size = 1.85, shape = 16, stroke = 0, alpha = 0.96) +
  ggrepel::geom_text_repel(
    data = lab_pos, ggplot2::aes(x = rank, y = logFC, label = feature),
    inherit.aes = FALSE,
    size = 2.35, fontface = "plain", colour = "#111111", family = TOKEN_FONT_FAMILY,
    nudge_x = 4600, direction = "y", hjust = 0,
    box.padding = 0.14, point.padding = 0.08,
    min.segment.length = 0, segment.size = 0.38, segment.colour = "#222222",
    max.overlaps = 50, seed = 42
  ) +
  ggrepel::geom_text_repel(
    data = lab_neg, ggplot2::aes(x = rank, y = logFC, label = feature),
    inherit.aes = FALSE,
    size = 2.35, fontface = "plain", colour = "#111111", family = TOKEN_FONT_FAMILY,
    nudge_x = -5200, direction = "y", hjust = 1,
    box.padding = 0.14, point.padding = 0.08,
    min.segment.length = 0, segment.size = 0.38, segment.colour = "#222222",
    max.overlaps = 50, seed = 42
  ) +
  # Eyedropper-locked ORIG Fig 3M silver-grey -> pale-teal -> lake-blue -> deep-navy ramp
  ggplot2::scale_colour_gradientn(
    colors = c("#E6EAEF", "#C6DDD9", "#8BC2C0", "#5388A8", "#224A72"),
    values = scales::rescale(c(0, 15, 35, 65, 100)),
    limits = c(0, 100),
    breaks = c(0, 20, 40, 60, 80),
    name   = paste0(intToUtf8(0x2212L), "log10\n(padj)")
  ) +
  ggplot2::scale_x_continuous(
    breaks = c(0, 5000, 10000, 15000),
    expand = ggplot2::expansion(mult = c(0.05, 0.06))
  ) +
  ggplot2::scale_y_continuous(expand = ggplot2::expansion(mult = c(0.06, 0.06))) +
  ggplot2::guides(colour = ggplot2::guide_colorbar(
    barwidth = grid::unit(0.32, "cm"), barheight = grid::unit(1.55, "cm"),
    frame.colour = "#111111", frame.linewidth = 0.40, ticks.colour = "#111111"
  )) +
  ggplot2::labs(title = title_expr, x = "Genes", y = "avg_logFC") +
  ggplot2::theme_bw(base_size = 8.4, base_family = TOKEN_FONT_FAMILY) +
  ggplot2::theme(
    panel.grid.major  = ggplot2::element_line(colour = "#E6E8EC", linewidth = 0.35),
    panel.grid.minor  = ggplot2::element_blank(),
    panel.border      = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 0.78),
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    plot.title        = ggplot2::element_text(size = 8.6, hjust = 0.5, colour = "#111111", lineheight = 1.02, margin = ggplot2::margin(b = 3)),
    axis.text         = ggplot2::element_text(colour = "#111111", size = 7.4),
    axis.title        = ggplot2::element_text(colour = "#111111", size = 8.2),
    axis.ticks        = ggplot2::element_line(colour = "#111111", linewidth = 0.45),
    legend.position   = c(0.76, 0.77),
    legend.background = ggplot2::element_rect(fill = "white", colour = "#111111", linewidth = 0.45),
    legend.title      = ggplot2::element_text(size = 6.6, face = "plain", colour = "#111111", lineheight = 0.95),
    legend.text       = ggplot2::element_text(size = 6.4, colour = "#111111"),
    legend.margin     = ggplot2::margin(3, 5, 3, 5),
    plot.margin       = ggplot2::margin(8, 5, 6, 6)
  )

export_panel_ggplot(p_M, "fig03", "M", width_in = 3.05, height_in = 4.60, dpi = 300L)
rm(list = ls()); gc()
