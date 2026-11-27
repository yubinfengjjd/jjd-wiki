#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 7 Panel C (Iron Law 7 Pure Canvas · 1.5x Optical Scale)
# Top-5 ML Models ROC Curves on Independent TCGA Testing Set (n = 137)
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

t5      <- w3b_load_top5_test()
m111_df <- data.table::fread(file.path(DATA_DIR, "fig07", "fig07_111_models_auc.tsv"), data.table = FALSE)
roc_t5  <- t5$test %>% filter(curve == "ROC", curve_type == "model") %>% arrange(model, x, y)
stopifnot(nrow(roc_t5) > 0, length(unique(roc_t5$model)) == 5L)

auc_t5 <- m111_df %>% filter(model %in% t5$models) %>%
  mutate(model = factor(model, levels = t5$models)) %>% arrange(model)
for (m in t5$models) {
  sub <- roc_t5[roc_t5$model == m, ]
  auc_trap <- sum(diff(sub$x) * (head(sub$y, -1) + tail(sub$y, -1)) / 2)
  auc_ref  <- auc_t5$auc_tcga_test[auc_t5$model == m]
  stopifnot(abs(auc_trap - auc_ref) < 1e-6)
}

roc_t5$model <- factor(roc_t5$model, levels = t5$models)

# High-contrast 8.5pt bold colored text rows ordered shortest-top -> longest-bottom
# so all 5 full names fit cleanly in the lower-right triangle below y=x (0 curve/diagonal hits, ~14px ink height!)
ord_tri <- c(
  "glmBoost+RF",
  "Stepglm[backward]+GBM",
  "Stepglm[both]+GBM",
  "Stepglm[backward]+XGBoost",
  "Stepglm[both]+XGBoost"
)
auc_tri <- auc_t5[match(ord_tri, as.character(auc_t5$model)), , drop = FALSE]
leg_df <- data.frame(
  model = as.character(auc_tri$model),
  col   = unname(t5$pal[as.character(auc_tri$model)]),
  y_pos = seq(0.285, 0.025, length.out = 5L),
  lbl   = sprintf("%s = %.3f", w3b_short_model(as.character(auc_tri$model)), auc_tri$auc_tcga_test),
  stringsAsFactors = FALSE
)

p_C <- ggplot(roc_t5, aes(x = x, y = y, color = model)) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed", colour = "#888888", linewidth = 0.65) +
  geom_line(linewidth = 1.05) +
  geom_text(data = leg_df, aes(x = 0.995, y = y_pos, label = lbl),
            colour = leg_df$col, inherit.aes = FALSE, hjust = 1, vjust = 0.5,
            size = f7_pt2mm(8.9), fontface = "bold") +
  scale_color_manual(values = t5$pal) +
  scale_x_continuous(limits = c(0, 1), breaks = seq(0, 1, 0.25), labels = sprintf("%.2f", seq(0, 1, 0.25)), expand = c(0.02, 0.02)) +
  scale_y_continuous(limits = c(0, 1), breaks = seq(0, 1, 0.25), labels = sprintf("%.2f", seq(0, 1, 0.25)), expand = c(0.02, 0.02)) +
  coord_equal() +
  labs(x = "1 - Specificity (FPR)", y = "Sensitivity (TPR)") +
  f7_theme(framed = TRUE) +
  theme(
    legend.position  = "none",
    panel.grid.major = element_line(colour = "#E6E6E6", linewidth = 0.45),
    axis.text        = element_text(size = 9.2, colour = "#111111"),
    axis.title       = element_text(size = 11.0, face = "bold", colour = "#111111"),
    plot.margin      = margin(6, 6, 2, 4)
  )

export_panel_ggplot(p_C, "fig07", "C", width_in = 2.85, height_in = 3.30, dpi = 300L)
rm(list = ls()); gc()
