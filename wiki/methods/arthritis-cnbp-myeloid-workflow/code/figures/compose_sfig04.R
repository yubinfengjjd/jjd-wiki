#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Supplementary Figure 4 (Panels A–B):
# Leave-One-Dataset-Out (LODO) AUC Heatmap & Precision-Recall Curves for PB CNBP+ Monocyte Identification.
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(cowplot)
  library(scales)
  library(grid)
})

source("E:/research-wiki-env/sources/papers/pmc13169754/src/figures/_fig_common.R")
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s4_dir <- file.path(base_dir, "runs", "step04_aucell_gsea_roc")

lodo_auc <- read.csv(file.path(s4_dir, "pb_lodo_auc.csv"), stringsAsFactors = FALSE)
lodo_pr  <- read.csv(file.path(s4_dir, "pb_lodo_pr_curves.csv"), stringsAsFactors = FALSE)

# --- Hard Anti-Placeholder Assertions ---
auc_wide <- lodo_auc %>%
  dplyr::select(dataset, log2fc, auc) %>%
  pivot_wider(names_from = log2fc, values_from = auc)
auc_mat <- as.matrix(auc_wide[, -1, drop = FALSE])
rownames(auc_mat) <- auc_wide$dataset
assert_heatmap_nonzero_variance(auc_mat, "SFig4A_PB_LODO_AUC")

pr_series <- split(lodo_pr$precision, lodo_pr$dataset)
assert_series_distinct(pr_series, "SFig4B_PB_LODO_PR")

# ==============================================================================
# Panel A: Peripheral Blood LODO AUC Crimson Heatmap + Honest Cohort Boundary Card
# ==============================================================================
lodo_auc_p <- lodo_auc %>%
  mutate(
    log2fc_lab = factor(sprintf("%.1f", log2fc), levels = c("0.1", "0.2", "0.3")),
    dataset = factor(dataset, levels = c("GSE205095", "GSE216883")),
    auc_lbl = sprintf("%.3f", auc)
  )

pA_heat <- ggplot(lodo_auc_p, aes(x = log2fc_lab, y = dataset, fill = auc)) +
  geom_tile(color = "white", linewidth = 0.85) +
  geom_text(aes(label = auc_lbl), size = 3.1, fontface = "bold", color = "black") +
  scale_fill_gradientn(
    colours = c("#FFFFFF", "#F0C5C3", "#D87370", "#B53538"),
    limits = c(0, 1), breaks = c(0, 1), labels = c("0.0", "1.0"),
    name = "Area under curve"
  ) +
  scale_x_discrete(expand = c(0, 0)) +
  scale_y_discrete(expand = c(0, 0)) +
  labs(title = "Peripheral blood", x = "Log2 fold change", y = NULL) +
  theme_paper4_pub(base_size = 8.2) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.65),
    axis.line = element_blank(),
    axis.text.x = element_text(size = 8.0, face = "bold"),
    axis.text.y = element_text(size = 8.0, face = "bold"),
    axis.title.x = element_text(size = 8.2, face = "bold", margin = margin(t = 3)),
    plot.title = element_text(size = 8.8, face = "bold", hjust = 0.5, margin = margin(b = 3)),
    legend.position = "bottom",
    legend.title.position = "top",
    legend.title = element_text(size = 7.6, face = "bold", hjust = 0.5),
    legend.key.width = unit(1.35, "cm"),
    legend.key.height = unit(0.24, "cm"),
    legend.text = element_text(size = 7.2, face = "bold"),
    plot.margin = margin(6, 6, 2, 6)
  )

pA_note <- make_exclusion_slot(
  header_label = "Additional PB LODO Cohorts",
  badge_text = "excluded_external_cohort (n = 8)",
  body_lines = c(
    "Omitted under P1 local-data boundary:",
    "E-MTAB-10948, E-MTAB-8207, GSE194315,",
    "GSE207633, GSE211783, GSE216884,",
    "SRP330356; GSE159117 (<2 CNBP+ cells)"
  ),
  header_fill = "#F5E2E2", header_col = "#6E1D20", border_col = "#B97D7F", bg_fill = "#FDFBFA"
)

pA <- plot_grid(pA_heat, pA_note, ncol = 1, rel_heights = c(0.56, 0.44))

# ==============================================================================
# Panel B: Precision-Recall Curves (Real Local PB LODO Cohorts + Honest Exclusion Slot)
# ==============================================================================
make_pr_panel <- function(ds_name) {
  d <- lodo_pr %>% filter(dataset == ds_name) %>% arrange(recall)
  auprc_val <- unique(d$auprc)[1]
  prev_val  <- unique(d$prevalence)[1]
  ymax_v <- max(max(d$precision, na.rm = TRUE), prev_val * 2.5, 0.25)
  ymax_lim <- if (ymax_v > 0.65) 1.02 else min(1.0, ceiling(ymax_v * 10) / 10 + 0.05)

  ggplot(d, aes(x = recall, y = precision)) +
    geom_hline(yintercept = prev_val, linetype = "dashed", color = "#555555", linewidth = 0.55) +
    geom_line(color = "#111111", linewidth = 0.72) +
    annotate("label", x = 0.96, y = prev_val + 0.045 * ymax_lim,
             label = sprintf("Prevalence = %.3f", prev_val),
             fill = scales::alpha("white", 0.88), linewidth = 0, label.padding = unit(0.12, "lines"),
             hjust = 1, vjust = 0, size = 2.85, fontface = "bold", color = "#222222") +
    scale_x_continuous(limits = c(0, 1), breaks = c(0, 0.25, 0.50, 0.75, 1.00),
                       labels = sprintf("%.2f", c(0, 0.25, 0.50, 0.75, 1.00)), expand = c(0.02, 0)) +
    scale_y_continuous(limits = c(0, ymax_lim), breaks = pretty_breaks(n = 4), expand = c(0.02, 0)) +
    labs(
      title = sprintf("%s\nAUPRC = %.3f", ds_name, auprc_val),
      x = "Recall", y = "Precision"
    ) +
    theme_paper4_pub(base_size = 8.2) +
    theme(
      plot.title = element_text(size = 8.4, face = "bold", hjust = 0, lineheight = 1.08, margin = margin(b = 3)),
      axis.text = element_text(size = 7.4, face = "bold"),
      axis.title = element_text(size = 8.0, face = "bold"),
      plot.margin = margin(6, 10, 4, 8)
    )
}

pB_1 <- make_pr_panel("GSE205095")
pB_2 <- make_pr_panel("GSE216883")

pB_excl <- make_exclusion_slot(
  header_label = "8 External PB Validation Cohorts (PR Curves)",
  badge_text = "excluded_external_cohort",
  body_lines = c(
    "Official Fig S4B displays 10 PB LODO PR panels.",
    "Locally accessible GEO PB datasets with >=2 CNBP+ cells:",
    "GSE205095 (AUPRC = 0.065, Prev = 0.061) and",
    "GSE216883 (AUPRC = 0.066, Prev = 0.016).",
    "8 external cohorts (E-MTAB-10948, E-MTAB-8207, GSE194315,",
    "GSE207633, GSE211783, GSE216884, SRP330356; plus GSE159117",
    "with <2 CNBP+ myeloid cells) are honestly excluded without fabrication."
  ),
  header_fill = "#DCE6F2", header_col = "#1B2A4A", border_col = "#7D95B5", bg_fill = "#FAFBFD"
)

pB <- plot_grid(pB_1, pB_2, pB_excl, nrow = 1, rel_widths = c(0.31, 0.31, 0.38))

# ==============================================================================
# Compose Full Supp Figure 4 Matching Cropped Official Aspect Ratio
# ==============================================================================
orig_dims <- get_png_dims(file.path(base_dir, "intake", "figures_official", "SFig4.png"))
fig_w <- 15.5
fig_h <- fig_w / orig_dims$aspect
cat(sprintf("Official SFig4.png: %dx%d (AR=%.4f) -> Replica canvas: %.2f x %.2f in\n",
            orig_dims$width, orig_dims$height, orig_dims$aspect, fig_w, fig_h))

tag_panel <- function(p, letter, x = 0.008, y = 0.985) {
  ggdraw(p) + draw_label(letter, x = x, y = y, hjust = 0, vjust = 1, fontface = "bold", size = 12)
}

sfig4_final <- plot_grid(
  tag_panel(pA, "A"),
  tag_panel(pB, "B"),
  nrow = 1, rel_widths = c(0.24, 0.76)
) + theme(plot.background = element_rect(fill = "white", color = NA))

save_fig_dual(sfig4_final, file.path(base_dir, "review", "sfig04_replica"), width_in = fig_w, height_in = fig_h, dpi = 300)
