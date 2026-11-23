#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Supplementary Figure 13 (Panels A–C):
# Spatial IL7R+ T & RGS10+ T Cell Abundance Maps, SpottedPy Hotspot Distances
# (CD56+CD16- NK & ANXA1_FPR3), and Exact 1,000-Permutation ANXA1-FPR3 Histograms.
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(gghalves)
  library(cowplot)
  library(scales)
  library(grid)
})

source("E:/research-wiki-env/sources/papers/pmc13169754/src/figures/_fig_common.R")
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s8_dir <- file.path(base_dir, "runs", "step08_spatial_spottedpy")

sp_57     <- read.csv(file.path(s8_dir, "GSM7146857_spatial_enriched.csv"), stringsAsFactors = FALSE, check.names = FALSE)
sp_58     <- read.csv(file.path(s8_dir, "GSM7146858_spatial_enriched.csv"), stringsAsFactors = FALSE, check.names = FALSE)
spot_dist <- read.csv(file.path(s8_dir, "all_slides_spottedpy_distances.csv"), stringsAsFactors = FALSE)
perm_df   <- read.csv(file.path(s8_dir, "anxa1_fpr3_permutation_1000.csv"), stringsAsFactors = FALSE)

# --- Hard Anti-Placeholder Assertions ---
assert_series_distinct(
  list(IL7R_57 = sp_57[["IL7R+ T"]], RGS10_57 = sp_57[["RGS10+ T"]],
       IL7R_58 = sp_58[["IL7R+ T"]], RGS10_58 = sp_58[["RGS10+ T"]]),
  label = "SFig13A_Spatial_T_Abundance"
)
assert_series_distinct(
  split(perm_df$perm_diff, perm_df$sample),
  label = "SFig13C_Permutation_Null"
)

# ==============================================================================
# Panel A: Spatial IL7R+ T & RGS10+ T Cell Abundance Maps (GSM7146857 & GSM7146858 + SDY2213 Exclusion)
# ==============================================================================
make_sp_abund <- function(df, col_name, lbl_title) {
  d <- df %>% mutate(val = as.numeric(.data[[col_name]]))
  q99 <- as.numeric(quantile(d$val, 0.995, na.rm = TRUE))
  if (!is.finite(q99) || q99 <= 0) q99 <- max(d$val, 1)
  d$val_disp <- pmin(d$val, q99)

  ggplot(d, aes(x = image_col, y = -image_row, color = val_disp)) +
    geom_point(size = 1.15, alpha = 0.95, stroke = 0) +
    scale_color_gradientn(
      colours = c("#EEF0DA", "#F5D28E", "#E58B4F", "#C43C2E", "#8F1420"),
      name = lbl_title,
      breaks = pretty_breaks(n = 3)
    ) +
    coord_fixed(expand = TRUE) +
    theme_void() +
    theme(
      legend.position = "right",
      legend.title = element_text(size = 6.6, face = "bold"),
      legend.text = element_text(size = 5.8, face = "bold"),
      legend.key.height = unit(0.50, "cm"),
      legend.key.width = unit(0.18, "cm"),
      plot.margin = margin(1, 2, 1, 2)
    )
}

make_slide_pair <- function(df, slide_name) {
  hdr <- ggplot() +
    annotate("segment", x = 0.04, xend = 0.36, y = 0.5, yend = 0.5, linewidth = 0.45, color = "#333333") +
    annotate("segment", x = 0.64, xend = 0.96, y = 0.5, yend = 0.5, linewidth = 0.45, color = "#333333") +
    annotate("text", x = 0.50, y = 0.5, label = slide_name, size = 2.8, fontface = "bold") +
    coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
    theme_void()
  pair <- plot_grid(
    make_sp_abund(df, "IL7R+ T", "IL7R+ T"),
    make_sp_abund(df, "RGS10+ T", "RGS10+ T"),
    nrow = 1
  )
  plot_grid(hdr, pair, ncol = 1, rel_heights = c(0.12, 0.88))
}

pA_excl_top <- make_exclusion_slot(
  header_label = "RA Visium Slides: RA3A & RA3B (IL7R+ T / RGS10+ T)",
  badge_text = "excluded_external_cohort (ImmPort SDY2213)",
  body_lines = c(
    "Login-gated ImmPort SDY2213 RA Visium slides omitted under P1 boundary.",
    "Open GEO PsA slides (GSM7146857, GSM7146858) shown right."
  )
)
pA_excl_bot <- make_exclusion_slot(
  header_label = "RA Visium Slides: RA6A & RA6B (IL7R+ T / RGS10+ T)",
  badge_text = "excluded_external_cohort (ImmPort SDY2213)",
  body_lines = c(
    "Login-gated ImmPort SDY2213 RA Visium slides omitted under P1 boundary.",
    "Cell abundance maps rendered from real RCTD outputs (Step 08)."
  )
)

pA_row1 <- plot_grid(pA_excl_top, make_slide_pair(sp_57, "GSM7146857"), nrow = 1, rel_widths = c(0.50, 0.50))
pA_row2 <- plot_grid(pA_excl_bot, make_slide_pair(sp_58, "GSM7146858"), nrow = 1, rel_widths = c(0.50, 0.50))
pA <- plot_grid(pA_row1, pA_row2, ncol = 1, rel_heights = c(1, 1))

# ==============================================================================
# Panel B: SpottedPy Hotspot Distance Half-Violins (CD56+CD16- NK & ANXA1_FPR3)
# ==============================================================================
sp_b <- spot_dist %>%
  filter(
    primary_variable %in% c("CNBP_macrophage_hot", "CNBP_macrophage_cold"),
    comparison_variable %in% c("CD56pos_NK_hot", "ANXA1_FPR3_hot"),
    is.finite(min_distance)
  ) %>%
  mutate(
    spot_grp = factor(
      ifelse(primary_variable == "CNBP_macrophage_hot", "CNBP+ macrophage hotspots", "CNBP+ macrophage coldspots"),
      levels = c("CNBP+ macrophage hotspots", "CNBP+ macrophage coldspots")
    ),
    target_lbl = factor(
      ifelse(comparison_variable == "CD56pos_NK_hot", "CD56+CD16- hotspots", "ANXA1_FPR3 hotspots"),
      levels = c("CD56+CD16- hotspots", "ANXA1_FPR3 hotspots")
    )
  )
assert_no_flat_violin(sp_b, "spot_grp", "min_distance", "SFig13B_SpottedPy", min_nonzero_groups = 1L)

spot_cols <- c("CNBP+ macrophage hotspots" = "#F4C76E", "CNBP+ macrophage coldspots" = "#8FD0B9")

make_s13b_slide <- function(slide_id) {
  d <- filter(sp_b, sample == slide_id)
  pvals <- d %>%
    group_by(target_lbl) %>%
    summarise(pv = suppressWarnings(wilcox.test(min_distance ~ spot_grp)$p.value), .groups = "drop")
  sum_df <- d %>%
    group_by(target_lbl, spot_grp) %>%
    summarise(
      med = median(min_distance, na.rm = TRUE),
      q25 = quantile(min_distance, 0.25, na.rm = TRUE),
      q75 = quantile(min_distance, 0.75, na.rm = TRUE),
      .groups = "drop"
    )
  ymax_all <- max(d$min_distance, na.rm = TRUE)

  ggplot(d, aes(x = target_lbl, y = min_distance, fill = spot_grp)) +
    gghalves::geom_half_violin(side = "r", alpha = 0.78, color = NA, width = 0.76,
                               position = position_dodge(width = 0.36), trim = TRUE) +
    geom_linerange(data = sum_df, aes(x = target_lbl, ymin = q25, ymax = q75, group = spot_grp),
                   inherit.aes = FALSE, position = position_dodge(width = 0.36), color = "#111111", linewidth = 0.65) +
    geom_point(data = sum_df, aes(x = target_lbl, y = med, group = spot_grp),
               inherit.aes = FALSE, position = position_dodge(width = 0.36), color = "#111111", size = 1.45) +
    geom_text(data = pvals, aes(x = target_lbl, y = ymax_all * 1.09, label = fmt_p_pub(pv)),
              inherit.aes = FALSE, size = 2.45, fontface = "bold") +
    scale_fill_manual(values = spot_cols, guide = "none") +
    scale_y_continuous(limits = c(0, ymax_all * 1.20), breaks = pretty_breaks(n = 4)) +
    labs(title = slide_id, x = NULL, y = "distance") +
    theme_paper4_pub(base_size = 7.4) +
    theme(
      panel.border = element_rect(color = "black", fill = NA, linewidth = 0.50),
      axis.line = element_blank(),
      plot.title = element_text(size = 8.0, face = "bold", hjust = 0.5, margin = margin(b = 2)),
      axis.text.x = element_text(angle = 32, hjust = 1, size = 6.5, face = "bold"),
      axis.text.y = element_text(size = 6.6, face = "bold"),
      axis.title.y = element_text(size = 7.4, face = "bold"),
      plot.margin = margin(3, 6, 2, 6)
    )
}

pB_excl <- make_exclusion_slot(
  header_label = "RA Slides (RA3A, RA3B, RA6A, RA6B)",
  badge_text = "excluded_external_cohort (SDY2213)",
  body_lines = c(
    "ImmPort SDY2213 RA slides omitted under P1 boundary.",
    "Real SpottedPy distances shown for GSM7146857 & GSM7146858."
  )
)

pB_leg <- ggplot() +
  annotate("rect", xmin = 0.04, xmax = 0.14, ymin = 0.58, ymax = 0.68, fill = spot_cols["CNBP+ macrophage hotspots"], color = NA) +
  annotate("text", x = 0.18, y = 0.63, label = "CNBP+ macrophage hotspots", hjust = 0, size = 2.65, fontface = "bold") +
  annotate("rect", xmin = 0.04, xmax = 0.14, ymin = 0.36, ymax = 0.46, fill = spot_cols["CNBP+ macrophage coldspots"], color = NA) +
  annotate("text", x = 0.18, y = 0.41, label = "CNBP+ macrophage coldspots", hjust = 0, size = 2.65, fontface = "bold") +
  coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
  theme_void()

pB <- plot_grid(pB_excl, make_s13b_slide("GSM7146857"), make_s13b_slide("GSM7146858"), pB_leg,
                nrow = 1, rel_widths = c(0.32, 0.25, 0.25, 0.18))

# ==============================================================================
# Panel C: Exact 1,000-Permutation ANXA1-FPR3 Specificity Histograms
# Exact Author Style (###Cell2location.r lines 377-378)
# ==============================================================================
make_perm_hist <- function(slide_id) {
  d <- filter(perm_df, sample == slide_id)
  obs_val <- unique(d$observed_diff)[1]
  p_val   <- unique(d$perm_p)[1]
  x_rng <- range(c(d$perm_diff, obs_val), na.rm = TRUE)
  x_span <- max(diff(x_rng), 0.1)

  h <- hist(d$perm_diff, breaks = 30, plot = FALSE)
  ymax_h <- max(h$counts)

  ggplot(d, aes(x = perm_diff)) +
    geom_histogram(bins = 30, fill = "#555555", color = "white", linewidth = 0.20) +
    geom_vline(xintercept = obs_val, color = "#C4262E", linetype = "dashed", linewidth = 0.72) +
    annotate("text", x = obs_val + 0.03 * x_span, y = ymax_h * 0.82,
             label = sprintf("Diff = %.3f\nP = %.3f", obs_val, p_val),
             hjust = 0, vjust = 0.5, size = 2.50, fontface = "bold", color = "#111111") +
    scale_x_continuous(limits = c(x_rng[1] - 0.04 * x_span, obs_val + 0.42 * x_span), breaks = pretty_breaks(n = 4)) +
    scale_y_continuous(expand = expansion(mult = c(0, 0.14)), breaks = pretty_breaks(n = 4)) +
    labs(title = slide_id, x = "Permutation difference", y = "Frequency") +
    theme_paper4_pub(base_size = 7.4) +
    theme(
      plot.title = element_text(size = 8.0, face = "bold", hjust = 0, margin = margin(b = 2)),
      axis.text = element_text(size = 6.6, face = "bold"),
      axis.title = element_text(size = 7.3, face = "bold"),
      plot.margin = margin(3, 8, 2, 6)
    )
}

pC_excl <- make_exclusion_slot(
  header_label = "RA Slides 1,000-Permutation Null (RA3A/B, RA6A/B)",
  badge_text = "excluded_external_cohort (SDY2213)",
  body_lines = c(
    "Login-gated RA Visium slides omitted under P1 boundary.",
    "Exact 1,000-permutation null histograms shown for GSM7146857 & GSM7146858."
  )
)

pC <- plot_grid(pC_excl, make_perm_hist("GSM7146857"), make_perm_hist("GSM7146858"),
                nrow = 1, rel_widths = c(0.40, 0.30, 0.30))

# ==============================================================================
# Compose Full Supp Figure 13 Matching Cropped Official Aspect Ratio
# ==============================================================================
orig_dims <- get_png_dims(file.path(base_dir, "intake", "figures_official", "SFig13.png"))
fig_w <- 15.0
fig_h <- fig_w / orig_dims$aspect
cat(sprintf("Official SFig13.png: %dx%d (AR=%.4f) -> Replica canvas: %.2f x %.2f in\n",
            orig_dims$width, orig_dims$height, orig_dims$aspect, fig_w, fig_h))

tag_panel <- function(p, letter, x = 0.008, y = 0.985) {
  ggdraw(p) + draw_label(letter, x = x, y = y, hjust = 0, vjust = 1, fontface = "bold", size = 12)
}

sfig13_final <- plot_grid(
  tag_panel(pA, "A"),
  tag_panel(pB, "B"),
  tag_panel(pC, "C"),
  ncol = 1, rel_heights = c(0.48, 0.30, 0.22)
) + theme(plot.background = element_rect(fill = "white", color = NA))

save_fig_dual(sfig13_final, file.path(base_dir, "review", "sfig13_replica"), width_in = fig_w, height_in = fig_h, dpi = 300)
