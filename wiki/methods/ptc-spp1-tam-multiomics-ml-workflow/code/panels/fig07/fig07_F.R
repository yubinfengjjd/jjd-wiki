#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 7 Panel F (Iron Law 7 Pure Canvas · 1.5x Optical Scale)
# 4-Facet Threshold Trade-Off Curves (Sensitivity / Specificity / PPV / NPV)
# Physical Size : 5.65 x 3.10 in (exact 1:1 vector PDF + 300-DPI PNG)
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
thr_t5 <- t5$test %>%
  filter(curve == "THR", is.finite(x), is.finite(y)) %>%
  mutate(
    metric_lbl = factor(metric, levels = c("sens", "spec", "ppv", "npv"),
                        labels = c("Sensitivity", "Specificity", "PPV", "NPV")),
    perf_pct   = y * 100,
    model      = factor(model, levels = t5$models)
  )
stopifnot(nrow(thr_t5) > 0, length(unique(thr_t5$metric_lbl)) == 4L)

p_F <- ggplot(thr_t5, aes(x = perf_pct, y = x, color = model)) +
  geom_path(linewidth = 0.95) +
  facet_wrap(~metric_lbl, nrow = 1) +
  scale_color_manual(values = t5$pal) +
  scale_x_reverse(limits = c(100, 0), breaks = c(100, 75, 50, 25, 0), expand = c(0.03, 0.03)) +
  scale_y_continuous(limits = c(0, 1), breaks = seq(0, 1, 0.25), labels = sprintf("%.2f", seq(0, 1, 0.25)), expand = c(0.02, 0.02)) +
  labs(x = "Performance (%)", y = "Threshold") +
  f7_theme(framed = TRUE) +
  theme(
    legend.position  = "none",
    panel.grid.major = element_line(colour = "#E6E6E6", linewidth = 0.45),
    strip.background = element_rect(fill = "white", colour = "#111111", linewidth = 0.90),
    strip.text       = element_text(size = 11.2, face = "bold.italic", colour = "#111111", margin = margin(t = 3.5, b = 3.5)),
    panel.spacing    = unit(8.5, "pt"),
    axis.text.x      = element_text(size = 7.4, colour = "#111111"),
    axis.text.y      = element_text(size = 9.4, colour = "#111111"),
    axis.title       = element_text(size = 11.4, face = "bold", colour = "#111111"),
    plot.margin      = margin(14, 6, 4, 8)
  )

export_panel_ggplot(p_F, "fig07", "F", width_in = 5.65, height_in = 3.10, dpi = 300L)
rm(list = ls()); gc()
