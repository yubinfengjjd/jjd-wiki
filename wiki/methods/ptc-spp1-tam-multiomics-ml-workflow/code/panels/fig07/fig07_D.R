#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 7 Panel D (Iron Law 7 Pure Canvas · 1.5x Optical Scale)
# Top-5 ML Models Precision-Recall Curves on Independent TCGA Testing Set (n = 137)
# Physical Size : 2.85 x 3.30 in (exact 1:1 vector PDF + 300-DPI PNG)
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

t5    <- w3b_load_top5_test()
pr_t5 <- t5$test %>% filter(curve == "PR", curve_type == "model") %>% arrange(model, x)
stopifnot(nrow(pr_t5) > 0, length(unique(pr_t5$model)) == 5L)

pr_auc <- pr_t5 %>%
  group_by(model) %>%
  summarise(auprc = sum(diff(x) * (head(y, -1) + tail(y, -1)) / 2), .groups = "drop") %>%
  mutate(model = factor(model, levels = t5$models)) %>%
  arrange(model)

pr_t5$model <- factor(pr_t5$model, levels = t5$models)

# High-contrast colored AUPRC text rows in open bottom-center-left region (0 curve collision!)
leg_df <- data.frame(
  model = as.character(pr_auc$model),
  col   = unname(t5$pal[as.character(pr_auc$model)]),
  y_pos = seq(0.610, 0.470, length.out = 5L),
  lbl   = sprintf("%s = %.3f", w3b_short_model(as.character(pr_auc$model)), pr_auc$auprc),
  stringsAsFactors = FALSE
)

p_D <- ggplot(pr_t5, aes(x = x, y = y, color = model)) +
  geom_line(linewidth = 1.05) +
  geom_text(data = leg_df, aes(x = 0.095, y = y_pos, label = lbl),
            colour = leg_df$col, inherit.aes = FALSE, hjust = 0, vjust = 0.5,
            size = f7_pt2mm(7.4), fontface = "bold") +
  scale_color_manual(values = t5$pal) +
  scale_x_continuous(breaks = seq(0, 1, 0.25), labels = sprintf("%.2f", seq(0, 1, 0.25)), expand = c(0.02, 0.02)) +
  scale_y_continuous(breaks = seq(0.5, 1.0, 0.1), labels = sprintf("%.1f", seq(0.5, 1.0, 0.1)), expand = c(0.02, 0.02)) +
  coord_cartesian(xlim = c(0, 1), ylim = c(0.45, 1.02)) +
  labs(x = "Recall", y = "Precision") +
  f7_theme(framed = TRUE) +
  theme(
    legend.position  = "none",
    panel.grid.major = element_line(colour = "#E6E6E6", linewidth = 0.45),
    axis.text        = element_text(size = 9.6, colour = "#111111"),
    axis.title       = element_text(size = 11.4, face = "bold", colour = "#111111"),
    plot.margin      = margin(14, 6, 4, 8)
  )

export_panel_ggplot(p_D, "fig07", "D", width_in = 2.85, height_in = 3.30, dpi = 300L)
rm(list = ls()); gc()
