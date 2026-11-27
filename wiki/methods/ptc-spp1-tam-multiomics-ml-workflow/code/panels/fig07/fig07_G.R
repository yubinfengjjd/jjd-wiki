#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 7 Panel G (Iron Law 7 Pure Canvas · 1.5x Optical Scale)
# Top-5 ML Models Calibration Curves on Independent TCGA Testing Set (n = 137)
# Physical Size : 3.20 x 3.10 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) {
  dirname(dirname(dirname(normalizePath(.this_script))))
} else {
  "src"
}
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig07", "fig07_helpers.R"))

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(data.table)
})

t5 <- w3b_load_top5_test()
cal_t5 <- t5$test %>%
  filter(curve == "CAL", is.finite(x), is.finite(y)) %>%
  mutate(model = factor(model, levels = t5$models)) %>%
  arrange(model, x)
stopifnot(nrow(cal_t5) > 0, length(unique(cal_t5$model)) == 5L)

p_G <- ggplot(cal_t5, aes(x = x, y = y, color = model)) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed", colour = "#888888", linewidth = 0.65) +
  geom_line(linewidth = 1.00) +
  geom_point(size = 1.90) +
  scale_color_manual(values = t5$pal, labels = w3b_short_model, name = NULL) +
  scale_x_continuous(limits = c(0, 1), breaks = seq(0, 1, 0.2), labels = sprintf("%.1f", seq(0, 1, 0.2)), expand = c(0.02, 0.02)) +
  scale_y_continuous(limits = c(0, 1), breaks = seq(0, 1, 0.2), labels = sprintf("%.1f", seq(0, 1, 0.2)), expand = c(0.02, 0.02)) +
  coord_equal() +
  labs(x = "Predicted Probability", y = "Observed Risk") +
  f7_theme(framed = TRUE) +
  theme(
    panel.grid.major     = element_line(colour = "#E6E6E6", linewidth = 0.45),
    legend.position      = c(0.025, 0.975),
    legend.justification = c(0, 1),
    legend.key.width     = unit(7.5, "pt"),
    legend.key.height    = unit(7.2, "pt"),
    legend.text          = element_text(size = 5.9, face = "bold", colour = "#111111"),
    legend.background    = element_rect(fill = scales::alpha("white", 0.96), colour = "#111111", linewidth = 0.45),
    legend.margin        = margin(2, 3.5, 2, 2.5),
    axis.text            = element_text(size = 9.6, colour = "#111111"),
    axis.title           = element_text(size = 11.4, face = "bold", colour = "#111111"),
    plot.margin          = margin(14, 6, 4, 6)
  )

export_panel_ggplot(p_G, "fig07", "G", width_in = 3.20, height_in = 3.10, dpi = 300L)
rm(list = ls()); gc()
