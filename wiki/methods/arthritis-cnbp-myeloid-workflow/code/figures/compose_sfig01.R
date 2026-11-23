#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Supplementary Figure 1 (Panels A–B):
# Batch Correction Evaluation Using Local Inverse Simpson's Index (LISI) & GSE152805 PCA vs Harmony UMAP.
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(patchwork)
  library(cowplot)
  library(scales)
  library(grid)
})

source("E:/research-wiki-env/sources/papers/pmc13169754/src/figures/_fig_common.R")
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s1_dir <- file.path(base_dir, "runs", "step01_qc_harmony")

pb_lisi <- read.csv(file.path(s1_dir, "pb_lisi.csv"), stringsAsFactors = FALSE)
sy_lisi <- read.csv(file.path(s1_dir, "synovium_lisi.csv"), stringsAsFactors = FALSE)
g152 <- read.csv(file.path(s1_dir, "gse152805_lisi_umap.csv"), stringsAsFactors = FALSE)

# Combine real LISI tables with unique cohort labels (distinguishing GSE216883 PB vs Synovium)
lisi_all <- bind_rows(
  pb_lisi %>% mutate(cohort = ifelse(dataset == "GSE216883", "GSE216883_PB", dataset)),
  sy_lisi %>% mutate(cohort = ifelse(dataset == "GSE216883", "GSE216883_Synovium", dataset))
) %>%
  mutate(stage = factor(stage, levels = c("PCA", "Harmony")))

# --- Hard Anti-Placeholder Assertions ---
assert_no_flat_violin(lisi_all, "stage", "lisi_sample", "SFig1A_LISI_Sample", min_nonzero_groups = 2L)
assert_no_flat_violin(g152, "sample", "UMAP_HAR_1", "SFig1B_GSE152805_UMAP", min_nonzero_groups = 3L)
assert_series_distinct(
  list(LISI_PCA = g152$LISI_PCA, LISI_HAR = g152$LISI_HAR),
  label = "SFig1B_GSE152805_LISI"
)

# ==============================================================================
# Panel A: Paired PCA vs Harmony LISI Boxplots Across All 7 Real GEO Cohorts + Exclusion Summary
# ==============================================================================
stage_cols <- c("PCA" = "#1F77B4", "Harmony" = "#E6B800")
cohort_ord <- c("GSE205095", "GSE152805", "GSE161500", "GSE181082",
                "GSE159117", "GSE216883_PB", "GSE216883_Synovium")

make_lisi_box <- function(coh_name) {
  d <- filter(lisi_all, cohort == coh_name)
  pv <- suppressWarnings(wilcox.test(lisi_sample ~ stage, data = d)$p.value)
  ymax <- max(d$lisi_sample, na.rm = TRUE)
  ymin <- min(d$lisi_sample, na.rm = TRUE)
  dy <- max(ymax - ymin, 0.5)
  ggplot(d, aes(x = stage, y = lisi_sample, color = stage)) +
    geom_boxplot(width = 0.52, fill = "white", linewidth = 0.55, outlier.size = 0.75, outlier.alpha = 0.75) +
    scale_color_manual(values = stage_cols, guide = "none") +
    annotate("segment", x = 1, xend = 2, y = ymax + 0.06 * dy, yend = ymax + 0.06 * dy, color = "black", linewidth = 0.4) +
    annotate("segment", x = 1, xend = 1, y = ymax + 0.02 * dy, yend = ymax + 0.06 * dy, color = "black", linewidth = 0.4) +
    annotate("segment", x = 2, xend = 2, y = ymax + 0.02 * dy, yend = ymax + 0.06 * dy, color = "black", linewidth = 0.4) +
    annotate("text", x = 1.5, y = ymax + 0.14 * dy, label = fmt_p_pub(pv), size = 2.35, fontface = "bold") +
    scale_y_continuous(limits = c(max(0.8, ymin - 0.04 * dy), ymax + 0.24 * dy), breaks = pretty_breaks(n = 4)) +
    labs(title = coh_name, x = NULL, y = NULL) +
    theme_paper4_pub(base_size = 7.6) +
    theme(
      axis.text.x = element_blank(),
      plot.title = element_text(size = 7.8, face = "bold", hjust = 0.5, margin = margin(b = 2)),
      plot.margin = margin(4, 4, 4, 4)
    )
}

box_list <- lapply(cohort_ord, make_lisi_box)

# Compact legend + honest external cohort summary in slot 8 (matching S1A 2x4 grid cleanly)
pA_leg_box <- ggplot() +
  # Blue PCA mini boxplot icon
  annotate("rect", xmin = 0.12, xmax = 0.24, ymin = 0.72, ymax = 0.84, fill = "white", color = stage_cols["PCA"], linewidth = 0.6) +
  annotate("segment", x = 0.12, xend = 0.24, y = 0.78, yend = 0.78, color = stage_cols["PCA"], linewidth = 0.7) +
  annotate("segment", x = 0.18, xend = 0.18, y = 0.84, yend = 0.89, color = stage_cols["PCA"], linewidth = 0.5) +
  annotate("segment", x = 0.18, xend = 0.18, y = 0.67, yend = 0.72, color = stage_cols["PCA"], linewidth = 0.5) +
  annotate("text", x = 0.30, y = 0.78, label = "PCA", hjust = 0, size = 3.0, fontface = "bold") +
  # Gold Harmony mini boxplot icon
  annotate("rect", xmin = 0.12, xmax = 0.24, ymin = 0.48, ymax = 0.60, fill = "white", color = stage_cols["Harmony"], linewidth = 0.6) +
  annotate("segment", x = 0.12, xend = 0.24, y = 0.54, yend = 0.54, color = stage_cols["Harmony"], linewidth = 0.7) +
  annotate("segment", x = 0.18, xend = 0.18, y = 0.60, yend = 0.65, color = stage_cols["Harmony"], linewidth = 0.5) +
  annotate("segment", x = 0.18, xend = 0.18, y = 0.43, yend = 0.48, color = stage_cols["Harmony"], linewidth = 0.5) +
  annotate("text", x = 0.30, y = 0.54, label = "Harmony", hjust = 0, size = 3.0, fontface = "bold") +
  # Honest note on remaining external cohorts
  annotate("rect", xmin = 0.04, xmax = 0.96, ymin = 0.03, ymax = 0.38, fill = "#F7F9FC", color = "#8FA3BF", linewidth = 0.5) +
  annotate("text", x = 0.50, y = 0.30, label = "excluded_external_cohort", size = 2.65, fontface = "bold", color = "#334E68") +
  annotate("text", x = 0.50, y = 0.14,
           label = "10 additional external cohorts\n(SCP469, E-MTAB, SRP330356, etc.)\nomitted under P1 boundary",
           size = 2.25, color = "#4A5A6C", lineheight = 1.15) +
  coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
  theme_void()

grid_a_inner <- plot_grid(plotlist = c(box_list, list(pA_leg_box)), nrow = 2, ncol = 4)
ylab_a <- ggdraw() + draw_label("Local Inverse Simpson's Index", angle = 90, fontface = "bold", size = 9.5)
pA <- plot_grid(ylab_a, grid_a_inner, nrow = 1, rel_widths = c(0.04, 0.96))

# ==============================================================================
# Panel B: GSE152805 PCA (Top) vs Harmony (Bottom) UMAP Colored by Donor Sample
# ==============================================================================
sam_cols <- c("GSM4626763" = "#E5A5B4", "GSM4626764" = "#B9D6F2", "GSM4626765" = "#9ED08E")
g152$sample <- factor(g152$sample, levels = names(sam_cols))

make_152_umap <- function(xcol, ycol, ttl) {
  base_p <- ggplot(g152, aes(x = .data[[xcol]], y = .data[[ycol]], color = sample)) +
    geom_point(size = 2.15, alpha = 0.90, stroke = 0) +
    scale_color_manual(values = sam_cols, name = NULL) +
    labs(title = ttl) +
    guides(color = guide_legend(ncol = 1, override.aes = list(size = 3.0, alpha = 1)))
  add_umap_l_axes(base_p, g152[[xcol]], g152[[ycol]], frac = 0.26, text_size = 2.6, tight = TRUE) +
    theme(
      plot.title = element_text(size = 8.4, face = "bold", hjust = 0.5, margin = margin(b = 2)),
      legend.position = c(0.78, 0.20),
      legend.text = element_text(size = 6.8, face = "bold"),
      legend.key.height = unit(0.28, "cm"),
      plot.margin = margin(4, 4, 4, 4)
    )
}

pB_top <- make_152_umap("UMAP_PCA_1", "UMAP_PCA_2", "GSE152805 PCA")
pB_bot <- make_152_umap("UMAP_HAR_1", "UMAP_HAR_2", "GSE152805 harmony")
pB <- plot_grid(pB_top, pB_bot, ncol = 1, rel_heights = c(1, 1))

# ==============================================================================
# Compose Full Supp Figure 1 Matching Cropped Official Aspect Ratio
# ==============================================================================
orig_dims <- get_png_dims(file.path(base_dir, "intake", "figures_official", "SFig1.png"))
fig_w <- 14.5
fig_h <- fig_w / orig_dims$aspect
cat(sprintf("Official SFig1.png: %dx%d (AR=%.4f) -> Replica canvas: %.2f x %.2f in\n",
            orig_dims$width, orig_dims$height, orig_dims$aspect, fig_w, fig_h))

tag_panel <- function(p, letter, x = 0.008, y = 0.985) {
  ggdraw(p) + draw_label(letter, x = x, y = y, hjust = 0, vjust = 1, fontface = "bold", size = 12)
}

sfig1_final <- plot_grid(
  tag_panel(pA, "A"),
  tag_panel(pB, "B"),
  nrow = 1, rel_widths = c(0.74, 0.26)
) + theme(plot.background = element_rect(fill = "white", color = NA))

save_fig_dual(sfig1_final, file.path(base_dir, "review", "sfig01_replica"), width_in = fig_w, height_in = fig_h, dpi = 300)
