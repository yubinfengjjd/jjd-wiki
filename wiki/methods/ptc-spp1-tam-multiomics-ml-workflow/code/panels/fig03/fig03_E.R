#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 3 Panel E (Atomic Panel Script)
# scDist Perturbation Distance + 95% CI (Outlined Saturated Dots + Bold Guides)
# Physical Size : 2.25 x 4.65 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(grid)
})

scd <- data.table::fread(file.path(DATA_DIR, "fig03", "fig03_myeloid_scdist.tsv"), data.table = FALSE)
stopifnot(nrow(scd) >= 5, all(is.finite(scd[["Dist."]])))

scd <- scd %>%
  dplyr::rename(dist = `Dist.`, ci_lo = `95% CI (low)`, ci_hi = `95% CI (upper)`) %>%
  dplyr::arrange(dist) %>%
  dplyr::mutate(
    subtype_f = factor(subtype, levels = subtype),
    p_lbl = ifelse(is.na(p.val), "ns",
                   ifelse(p.val < 0.001, "***",
                          ifelse(p.val < 0.01, "**",
                                 ifelse(p.val < 0.05, "*", "ns"))))
  )

y_expr <- make_subtype_expr(levels(scd$subtype_f), bold_target = "SPP1+ TAM")
y_cols <- ifelse(levels(scd$subtype_f) == "SPP1+ TAM", TOKEN_CRIMSON_HI, TOKEN_INK_PRIMARY)
xmax_v <- max(scd$ci_hi, na.rm = TRUE)

p_E <- ggplot2::ggplot(scd, ggplot2::aes(x = dist, y = subtype_f)) +
  ggplot2::geom_hline(yintercept = seq_len(nrow(scd)), colour = "#D5D9DF", linewidth = 0.40, linetype = "dashed") +
  ggplot2::geom_vline(xintercept = 0, colour = "#888888", linewidth = 0.45, linetype = "dotted") +
  ggplot2::geom_errorbar(
    ggplot2::aes(xmin = ci_lo, xmax = ci_hi),
    orientation = "y", width = 0.26, linewidth = 0.55, colour = "#222222"
  ) +
  ggplot2::geom_point(
    ggplot2::aes(fill = subtype),
    shape = 21, size = 3.2, colour = "#111111", stroke = 0.55
  ) +
  ggplot2::geom_text(
    ggplot2::aes(x = ci_hi, label = p_lbl),
    hjust = -0.32, size = 2.55, fontface = "italic", colour = TOKEN_INK_PRIMARY
  ) +
  ggplot2::scale_fill_manual(values = TOKEN_PAL_MYELOID11) +
  ggplot2::scale_y_discrete(labels = y_expr) +
  ggplot2::scale_x_continuous(
    limits = c(-0.8, xmax_v * 1.30),
    breaks = scales::pretty_breaks(n = 4),
    expand = c(0.03, 0)
  ) +
  ggplot2::labs(
    title = paste0("Tumor LN+ vs. LN", intToUtf8(0x2212L)),
    x = "Dist.", y = NULL
  ) +
  theme_npj_panel(base_size = 8.4, framed = TRUE) +
  ggplot2::theme(
    legend.position = "none",
    panel.border    = ggplot2::element_rect(fill = NA, colour = TOKEN_BORDER_BLACK, linewidth = 0.85),
    plot.title      = ggplot2::element_text(size = 8.6, face = "bold.italic"),
    axis.text.y     = ggplot2::element_text(size = 8.2, colour = y_cols),
    axis.text.x     = ggplot2::element_text(size = 7.6),
    axis.title.x    = ggplot2::element_text(size = 8.4),
    plot.margin     = ggplot2::margin(10, 5, 6, 2)
  )

export_panel_ggplot(p_E, "fig03", "E", width_in = 2.25, height_in = 4.65, dpi = 300L)
rm(list = ls()); gc()
