#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Supplementary Figure 7 (Panels A–H):
# Spatial Acute Inflammation, Glucose Metabolism, LDHB/LDHA Expression,
# CytoTRACE2 & Slingshot Trajectory Pseudotime (PKM/LDHA) & SpottedPy Metabolic Distances.
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(gghalves)
  library(ggridges)
  library(cowplot)
  library(scales)
  library(grid)
})

source("E:/research-wiki-env/sources/papers/pmc13169754/src/figures/_fig_common.R")
pal <- load_paper4_palette()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s4_dir <- file.path(base_dir, "runs", "step04_aucell_gsea_roc")
s6_dir <- file.path(base_dir, "runs", "step06_trajectory")
s8_dir <- file.path(base_dir, "runs", "step08_spatial_spottedpy")

sy_aucell <- read.csv(file.path(s4_dir, "synovium_myeloid_aucell_scores.csv"), stringsAsFactors = FALSE)
traj_df   <- read.csv(file.path(s6_dir, "synovium_myeloid_trajectory.csv"), stringsAsFactors = FALSE)
curves_df <- read.csv(file.path(s6_dir, "synovium_slingshot_curves.csv"), stringsAsFactors = FALSE)
sp_57     <- read.csv(file.path(s8_dir, "GSM7146857_spatial_enriched.csv"), stringsAsFactors = FALSE)
sp_58     <- read.csv(file.path(s8_dir, "GSM7146858_spatial_enriched.csv"), stringsAsFactors = FALSE)
spot_dist <- read.csv(file.path(s8_dir, "all_slides_spottedpy_distances.csv"), stringsAsFactors = FALSE)

sp_all <- bind_rows(sp_57, sp_58)
sy_st_levels <- names(pal$synovium_myeloid_subtypes)
sy_st_cols   <- unlist(pal$synovium_myeloid_subtypes)

# --- Hard Anti-Placeholder Assertions ---
assert_no_flat_violin(filter(sp_all, mye_spot_class %in% c("CNBP+ macrophage", "Other myeloid")),
                      "mye_spot_class", "ssGSEA_Acute_inflam_antigen", "SFig7A_Spatial_Acute", min_nonzero_groups = 2L)
assert_no_flat_violin(sy_aucell, "subtype", "Glucose_metabolism", "SFig7B_Glucose", min_nonzero_groups = 8L)
assert_no_flat_violin(sy_aucell, "subtype", "LDHA", "SFig7D_LDHA", min_nonzero_groups = 8L)
assert_no_flat_violin(filter(traj_df, subtype %in% c("EML4+ monocyte", "IL1B+ monocyte", "S100A6+IL1B- monocyte")),
                      "subtype", "CytoTRACE2_Score", "SFig7E_CytoTRACE2", min_nonzero_groups = 3L)

# ==============================================================================
# Panel A: Spatial Acute Inflammatory Response Vertical Rainclouds + SDY2213 Exclusion
# ==============================================================================
mye_lvls <- c("CNBP+ macrophage", "Other myeloid")
mye_cols <- c("CNBP+ macrophage" = "#F6D682", "Other myeloid" = "#8FAADC")

make_s7a_rain <- function(slide_id, show_ylab = FALSE) {
  d <- sp_all %>%
    filter(sample == slide_id, mye_spot_class %in% mye_lvls, is.finite(ssGSEA_Acute_inflam_antigen)) %>%
    mutate(grp = factor(mye_spot_class, levels = mye_lvls))
  pv <- suppressWarnings(wilcox.test(ssGSEA_Acute_inflam_antigen ~ grp, data = d)$p.value)
  ymax_v <- max(d$ssGSEA_Acute_inflam_antigen, na.rm = TRUE)
  ymin_v <- min(d$ssGSEA_Acute_inflam_antigen, na.rm = TRUE)
  dy <- max(ymax_v - ymin_v, 0.1)

  set.seed(42)
  d$x_num <- as.numeric(d$grp)
  d$x_jit <- d$x_num - 0.16 + runif(nrow(d), -0.07, 0.07)
  ggplot(d, aes(x = x_num, y = ssGSEA_Acute_inflam_antigen, group = grp, fill = grp, color = grp)) +
    geom_point(aes(x = x_jit), size = 0.55, alpha = 0.42, stroke = 0) +
    gghalves::geom_half_violin(side = "r", alpha = 0.62, color = "#333333", linewidth = 0.30, width = 0.62, nudge = 0.06, trim = TRUE) +
    geom_boxplot(aes(x = x_num - 0.08), width = 0.18, color = "#222222", linewidth = 0.40, outlier.shape = NA) +
    scale_x_continuous(limits = c(0.45, 2.55), breaks = 1:2) +
    scale_fill_manual(values = mye_cols, guide = "none") +
    scale_color_manual(values = mye_cols, guide = "none") +
    annotate("segment", x = 1, xend = 2, y = ymax_v + 0.06 * dy, yend = ymax_v + 0.06 * dy, color = "black", linewidth = 0.42) +
    annotate("segment", x = 1, xend = 1, y = ymax_v + 0.02 * dy, yend = ymax_v + 0.06 * dy, color = "black", linewidth = 0.42) +
    annotate("segment", x = 2, xend = 2, y = ymax_v + 0.02 * dy, yend = ymax_v + 0.06 * dy, color = "black", linewidth = 0.42) +
    annotate("text", x = 1.5, y = ymax_v + 0.13 * dy, label = fmt_p_pub(pv), size = 2.65, fontface = "bold") +
    scale_y_continuous(limits = c(ymin_v - 0.03 * dy, ymax_v + 0.21 * dy), breaks = pretty_breaks(n = 4)) +
    labs(title = slide_id, x = NULL,
         y = if (show_ylab) "Regulation of acute inflammatory\nresponse to antigenic stimulus" else NULL) +
    theme_paper4_pub(base_size = 7.4) +
    theme(
      panel.border = element_rect(color = "black", fill = NA, linewidth = 0.50),
      axis.line = element_blank(),
      plot.title = element_text(size = 7.8, face = "bold", hjust = 0.5, margin = margin(b = 2)),
      axis.text.x = element_blank(), axis.ticks.x = element_blank(),
      axis.text.y = element_text(size = 6.6, face = "bold"),
      axis.title.y = element_text(size = 7.1, face = "bold"),
      plot.margin = margin(4, 4, 2, 4)
    )
}

pA_excl <- make_exclusion_slot(
  header_label = "RA Visium Slides (RA3A, RA3B, RA6A, RA6B)",
  badge_text = "excluded_external_cohort (ImmPort SDY2213)",
  body_lines = c(
    "Login-gated RA Visium slides omitted under P1 boundary.",
    "Open GEO PsA Visium slides GSM7146857 & GSM7146858",
    "displayed with exact spatial ssGSEA rainclouds."
  )
)
pA_leg_plot <- ggplot() +
  annotate("rect", xmin = 0.04, xmax = 0.14, ymin = 0.58, ymax = 0.67, fill = mye_cols["CNBP+ macrophage"], color = NA) +
  annotate("text", x = 0.18, y = 0.625, label = "CNBP+ macrophage", hjust = 0, size = 2.75, fontface = "bold") +
  annotate("rect", xmin = 0.04, xmax = 0.14, ymin = 0.36, ymax = 0.45, fill = mye_cols["Other myeloid"], color = NA) +
  annotate("text", x = 0.18, y = 0.405, label = "Other myeloid", hjust = 0, size = 2.75, fontface = "bold") +
  coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
  theme_void()

pA <- plot_grid(
  make_s7a_rain("GSM7146857", TRUE),
  make_s7a_rain("GSM7146858", FALSE),
  pA_excl,
  pA_leg_plot,
  nrow = 1, rel_widths = c(0.25, 0.22, 0.37, 0.16)
)

# ==============================================================================
# Panel B: Glucose Metabolism Vertical Raincloud Across 10 Synovial Myeloid Subtypes
# ==============================================================================
d_b <- sy_aucell %>% filter(subtype %in% sy_st_levels, is.finite(Glucose_metabolism))
ord_b <- d_b %>%
  group_by(subtype) %>%
  summarise(med = median(Glucose_metabolism, na.rm = TRUE), .groups = "drop") %>%
  arrange(desc(med)) %>% pull(subtype)
d_b$subtype <- factor(d_b$subtype, levels = ord_b)
kw_b <- stats::kruskal.test(Glucose_metabolism ~ subtype, data = d_b)$p.value
ymax_b <- max(d_b$Glucose_metabolism, na.rm = TRUE)
ymin_b <- min(d_b$Glucose_metabolism, na.rm = TRUE)
dy_b <- max(ymax_b - ymin_b, 0.01)

set.seed(42)
d_b$x_num <- as.numeric(d_b$subtype)
d_b$x_jit <- d_b$x_num - 0.16 + runif(nrow(d_b), -0.07, 0.07)
pB <- ggplot(d_b, aes(x = x_num, y = Glucose_metabolism, group = subtype, fill = subtype, color = subtype)) +
  geom_point(aes(x = x_jit), size = 0.45, alpha = 0.30, stroke = 0) +
  gghalves::geom_half_violin(side = "r", alpha = 0.72, color = "#444444", linewidth = 0.28, width = 0.70, nudge = 0.05, trim = TRUE) +
  geom_boxplot(aes(x = x_num - 0.08), width = 0.20, fill = "white", color = "#222222", linewidth = 0.36, outlier.shape = NA) +
  scale_x_continuous(breaks = seq_along(ord_b), labels = ord_b, limits = c(0.45, length(ord_b) + 0.55)) +
  scale_fill_manual(values = sy_st_cols, guide = "none") +
  scale_color_manual(values = sy_st_cols, guide = "none") +
  annotate("text", x = 5.5, y = ymax_b + 0.07 * dy_b, label = fmt_p_pub(kw_b), size = 2.75, fontface = "bold") +
  scale_y_continuous(limits = c(ymin_b - 0.02 * dy_b, ymax_b + 0.15 * dy_b), breaks = pretty_breaks(n = 4)) +
  labs(x = NULL, y = "Glucose metabolism") +
  theme_paper4_pub(base_size = 7.4) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.50),
    axis.line = element_blank(),
    axis.text.x = element_text(angle = 45, hjust = 1, size = 6.3, face = "bold"),
    axis.text.y = element_text(size = 6.6, face = "bold"),
    axis.title.y = element_text(size = 7.4, face = "bold"),
    plot.margin = margin(4, 4, 2, 4)
  )

# ==============================================================================
# Panel C: LDHB Feature UMAP (Green -> Yellow -> Brick-Red Gradient)
# ==============================================================================
d_c <- traj_df %>% arrange(LDHB)
pC_base <- ggplot(d_c, aes(x = UMAP_1, y = UMAP_2, color = LDHB)) +
  geom_point(size = 2.05, alpha = 0.90, stroke = 0) +
  scale_color_gradientn(
    colours = c("#8CC594", "#DCE787", "#F2C76E", "#C84B4B", "#9E2A2B"),
    name = NULL
  ) +
  labs(title = "LDHB")

pC <- add_umap_l_axes(pC_base, d_c$UMAP_1, d_c$UMAP_2, frac = 0.25, text_size = 2.5, tight = TRUE, q_low = 0.025, q_high = 0.985) +
  theme(
    plot.title = element_text(size = 8.6, face = "bold", hjust = 0.5, margin = margin(b = 1)),
    legend.position = c(0.14, 0.78),
    legend.key.height = unit(0.65, "cm"),
    legend.key.width = unit(0.22, "cm"),
    legend.text = element_text(size = 6.5, face = "bold"),
    plot.margin = margin(2, 4, 2, 4)
  )

# ==============================================================================
# Panel D: LDHA Expression Boxplot Across 10 Synovial Myeloid Subtypes (Visually Verified!)
# ==============================================================================
d_d <- sy_aucell %>%
  filter(subtype %in% sy_st_levels, is.finite(LDHA)) %>%
  mutate(subtype = factor(subtype, levels = sy_st_levels))
kw_d <- stats::kruskal.test(LDHA ~ subtype, data = d_d)$p.value
ymax_d <- max(d_d$LDHA, na.rm = TRUE)

pD <- ggplot(d_d, aes(x = subtype, y = LDHA, fill = subtype)) +
  geom_boxplot(width = 0.62, color = "#222222", linewidth = 0.40, outlier.shape = NA) +
  scale_fill_manual(values = sy_st_cols, guide = "none") +
  annotate("text", x = 2.6, y = ymax_d * 1.06, label = fmt_p_pub(kw_d), size = 2.75, fontface = "bold") +
  scale_y_continuous(limits = c(0, ymax_d * 1.13), breaks = pretty_breaks(n = 5)) +
  labs(x = NULL, y = "LDHA") +
  theme_paper4_pub(base_size = 7.4) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.50),
    axis.line = element_blank(),
    axis.text.x = element_text(angle = 45, hjust = 1, size = 6.3, face = "bold"),
    axis.text.y = element_text(size = 6.6, face = "bold"),
    axis.title.y = element_text(size = 7.8, face = "bold"),
    plot.margin = margin(4, 6, 2, 4)
  )

# ==============================================================================
# Panel E: CytoTRACE2 Score Raincloud Across 3 Synovial Monocyte Subtypes
# ==============================================================================
mono3 <- c("EML4+ monocyte", "IL1B+ monocyte", "S100A6+IL1B- monocyte")
d_e <- traj_df %>%
  filter(subtype %in% mono3, is.finite(CytoTRACE2_Score)) %>%
  mutate(subtype = factor(subtype, levels = mono3))
kw_e <- stats::kruskal.test(CytoTRACE2_Score ~ subtype, data = d_e)$p.value
ymax_e <- max(d_e$CytoTRACE2_Score, na.rm = TRUE)
ymin_e <- min(d_e$CytoTRACE2_Score, na.rm = TRUE)
dy_e <- max(ymax_e - ymin_e, 0.05)

set.seed(42)
d_e$x_num <- as.numeric(d_e$subtype)
d_e$x_jit <- d_e$x_num - 0.16 + runif(nrow(d_e), -0.07, 0.07)
pE <- ggplot(d_e, aes(x = x_num, y = CytoTRACE2_Score, group = subtype, fill = subtype, color = subtype)) +
  geom_point(aes(x = x_jit), size = 0.65, alpha = 0.48, stroke = 0) +
  gghalves::geom_half_violin(side = "r", alpha = 0.72, color = "#444444", linewidth = 0.30, width = 0.65, nudge = 0.05, trim = TRUE) +
  geom_boxplot(aes(x = x_num - 0.08), width = 0.20, fill = "white", color = "#222222", linewidth = 0.38, outlier.shape = NA) +
  scale_x_continuous(breaks = seq_along(mono3), labels = mono3, limits = c(0.45, 3.55)) +
  scale_fill_manual(values = sy_st_cols[mono3], guide = "none") +
  scale_color_manual(values = sy_st_cols[mono3], guide = "none") +
  annotate("text", x = 2.0, y = ymax_e + 0.08 * dy_e, label = fmt_p_pub(kw_e), size = 2.7, fontface = "bold") +
  scale_y_continuous(limits = c(max(0, ymin_e - 0.04 * dy_e), ymax_e + 0.16 * dy_e), breaks = pretty_breaks(n = 4)) +
  labs(x = NULL, y = "CytoTRACE2 score") +
  theme_paper4_pub(base_size = 7.4) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.50),
    axis.line = element_blank(),
    axis.text.x = element_text(angle = 45, hjust = 1, size = 6.5, face = "bold"),
    axis.text.y = element_text(size = 6.6, face = "bold"),
    axis.title.y = element_text(size = 7.5, face = "bold"),
    plot.margin = margin(4, 4, 2, 4)
  )

# ==============================================================================
# Panel F: Dual Slingshot + CytoTRACE2 Trajectory UMAPs
# ==============================================================================
pt_cols <- c(pal$upstream_explicit_hex$pseudotime_low,
             pal$upstream_explicit_hex$pseudotime_mid,
             pal$upstream_explicit_hex$pseudotime_high)
curves_ord <- curves_df %>% arrange(lineage, order_idx)
lin_names <- sort(unique(curves_ord$lineage))
lin_pal <- setNames(c("#C83E3B", "#2F669E", "#5A8F5C", "#9A62B5", "#D98A2B")[seq_along(lin_names)], lin_names)

pF_left_base <- ggplot(traj_df, aes(x = UMAP_1, y = UMAP_2)) +
  geom_point(aes(color = pseudotime), size = 1.95, alpha = 0.90, stroke = 0) +
  geom_path(data = curves_ord, aes(x = UMAP_1, y = UMAP_2, group = lineage),
            color = "#111111", linewidth = 0.70, alpha = 0.85, inherit.aes = FALSE) +
  scale_color_gradientn(colours = pt_cols, name = "Pseudotime") +
  guides(color = guide_colorbar(direction = "horizontal", title.position = "top",
                                barwidth = unit(1.4, "cm"), barheight = unit(0.20, "cm")))

pF_left <- add_umap_l_axes(pF_left_base, traj_df$UMAP_1, traj_df$UMAP_2, frac = 0.25, text_size = 2.4, tight = TRUE, q_low = 0.025, q_high = 0.985) +
  theme(
    legend.position = c(0.28, 0.90),
    legend.title = element_text(size = 7.0, face = "bold"),
    legend.text = element_text(size = 6.2, face = "bold"),
    plot.margin = margin(4, 2, 2, 4)
  )

traj_df$subtype <- factor(traj_df$subtype, levels = sy_st_levels)
pF_right_base <- ggplot(traj_df, aes(x = UMAP_1, y = UMAP_2)) +
  geom_point(aes(color = subtype), size = 1.95, alpha = 0.85, stroke = 0) +
  scale_color_manual(values = sy_st_cols, guide = "none") +
  geom_path(data = curves_ord, aes(x = UMAP_1, y = UMAP_2, group = lineage),
            color = "#2C3E50", linewidth = 0.85, alpha = 0.90, inherit.aes = FALSE) +
  labs(subtitle = "Slingshot + CytoTRACE2")

pF_right <- add_umap_l_axes(pF_right_base, traj_df$UMAP_1, traj_df$UMAP_2, frac = 0.25, text_size = 2.4, tight = TRUE, q_low = 0.025, q_high = 0.985) +
  theme(
    plot.subtitle = element_text(size = 6.8, face = "bold", hjust = 0.5, color = "#334E68", margin = margin(b = 1)),
    plot.margin = margin(4, 4, 2, 2)
  )

pF <- plot_grid(pF_left, pF_right, nrow = 1, rel_widths = c(1, 1))

# ==============================================================================
# Panel G: 3-Panel Aligned Pseudotime Stack (PKM LOESS, LDHA LOESS, Subtype Ridgelines)
# ==============================================================================
pt_xlim <- range(traj_df$pseudotime, na.rm = TRUE)

make_pt_loess <- function(gene_col) {
  ggplot(traj_df, aes(x = pseudotime, y = .data[[gene_col]], color = subtype, fill = subtype)) +
    geom_smooth(method = "loess", formula = y ~ x, se = TRUE, span = 0.85, linewidth = 0.55, alpha = 0.16) +
    scale_color_manual(values = sy_st_cols, guide = "none") +
    scale_fill_manual(values = sy_st_cols, guide = "none") +
    scale_x_continuous(limits = pt_xlim, expand = c(0.02, 0)) +
    labs(title = gene_col, x = NULL, y = "Expression") +
    theme_paper4_pub(base_size = 7.4) +
    theme(
      panel.border = element_rect(color = "black", fill = NA, linewidth = 0.55),
      axis.line = element_blank(),
      axis.text.x = element_blank(), axis.ticks.x = element_blank(),
      axis.text.y = element_text(size = 6.6, face = "bold"),
      axis.title.y = element_text(size = 7.4, face = "bold"),
      plot.title = element_text(size = 8.4, face = "bold", hjust = 0.5, margin = margin(b = 2)),
      plot.margin = margin(3, 6, 3, 4)
    )
}

pG_pkm  <- make_pt_loess("PKM")
pG_ldha <- make_pt_loess("LDHA")

pG_ridge <- ggplot(traj_df, aes(x = pseudotime, y = subtype, fill = subtype)) +
  ggridges::geom_density_ridges(scale = 1.45, rel_min_height = 0.01, alpha = 0.80, color = "#222222", linewidth = 0.35) +
  scale_fill_manual(values = sy_st_cols, guide = "none") +
  scale_x_continuous(limits = pt_xlim, expand = c(0.02, 0), breaks = pretty_breaks(n = 5)) +
  labs(x = "Pseudotime", y = NULL) +
  theme_paper4_pub(base_size = 7.4) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.55),
    axis.line = element_blank(),
    axis.text.y = element_text(size = 6.8, face = "bold"),
    axis.text.x = element_text(size = 6.8, face = "bold"),
    axis.title.x = element_text(size = 7.8, face = "bold"),
    plot.margin = margin(3, 6, 4, 4)
  )

pG <- plot_grid(pG_pkm, pG_ldha, pG_ridge, ncol = 1, align = "v", axis = "lr", rel_heights = c(0.24, 0.24, 0.52))

# ==============================================================================
# Panel H: SpottedPy Metabolic Hotspot vs Coldspot Distances + SDY2213 Exclusion
# ==============================================================================
sp_met <- spot_dist %>%
  filter(
    primary_variable %in% c("CNBP_macrophage_hot", "CNBP_macrophage_cold"),
    comparison_variable %in% c("Glucose_metabolism_hot", "Pyruvate_metabolism_hot"),
    is.finite(min_distance)
  ) %>%
  mutate(
    spot_grp = factor(
      ifelse(primary_variable == "CNBP_macrophage_hot", "CNBP+ macrophage hotspots", "CNBP+ macrophage coldspots"),
      levels = c("CNBP+ macrophage hotspots", "CNBP+ macrophage coldspots")
    ),
    target_lbl = factor(
      ifelse(comparison_variable == "Glucose_metabolism_hot", "Glucose metabolism hotspots", "Pyruvate metabolism hotspots"),
      levels = c("Glucose metabolism hotspots", "Pyruvate metabolism hotspots")
    )
  )

assert_no_flat_violin(sp_met, "spot_grp", "min_distance", "SFig7H_SpottedPy_Dist", min_nonzero_groups = 1L)

spot_cols <- c("CNBP+ macrophage hotspots" = "#F4C76E", "CNBP+ macrophage coldspots" = "#8FD0B9")

make_s7h_slide <- function(slide_id, show_xlab = TRUE) {
  d <- filter(sp_met, sample == slide_id)
  pvals <- d %>%
    group_by(target_lbl) %>%
    summarise(
      pv = suppressWarnings(wilcox.test(min_distance ~ spot_grp)$p.value),
      ymax = max(min_distance, na.rm = TRUE),
      .groups = "drop"
    )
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
    gghalves::geom_half_violin(side = "r", alpha = 0.78, color = NA, width = 0.78, position = position_dodge(width = 0.36), trim = TRUE) +
    geom_linerange(data = sum_df, aes(x = target_lbl, ymin = q25, ymax = q75, group = spot_grp),
                   inherit.aes = FALSE, position = position_dodge(width = 0.36), color = "#111111", linewidth = 0.65) +
    geom_point(data = sum_df, aes(x = target_lbl, y = med, group = spot_grp),
               inherit.aes = FALSE, position = position_dodge(width = 0.36), color = "#111111", size = 1.45) +
    geom_text(data = pvals, aes(x = target_lbl, y = ymax_all * 1.08, label = fmt_p_pub(pv)),
              inherit.aes = FALSE, size = 2.45, fontface = "bold") +
    scale_fill_manual(values = spot_cols, guide = "none") +
    scale_y_continuous(limits = c(0, ymax_all * 1.18), breaks = pretty_breaks(n = 4)) +
    labs(title = slide_id, x = NULL, y = "distance") +
    theme_paper4_pub(base_size = 7.2) +
    theme(
      panel.border = element_rect(color = "black", fill = NA, linewidth = 0.50),
      axis.line = element_blank(),
      plot.title = element_text(size = 7.8, face = "bold", hjust = 0.5, margin = margin(b = 2)),
      axis.text.x = if (show_xlab) element_text(angle = 35, hjust = 1, size = 6.2, face = "bold") else element_blank(),
      axis.text.y = element_text(size = 6.4, face = "bold"),
      axis.title.y = element_text(size = 7.2, face = "bold"),
      plot.margin = margin(3, 4, 2, 4)
    )
}

pH_excl <- make_exclusion_slot(
  header_label = "RA Visium Slides (RA3A, RA3B, RA6A, RA6B)",
  badge_text = "excluded_external_cohort (SDY2213)",
  body_lines = c(
    "ImmPort SDY2213 RA slides require login.",
    "Real SpottedPy distances shown for open",
    "PsA Visium slides GSM7146857 & GSM7146858."
  )
)

pH_leg_plot <- ggplot() +
  annotate("rect", xmin = 0.16, xmax = 0.19, ymin = 0.25, ymax = 0.75, fill = spot_cols["CNBP+ macrophage hotspots"], color = NA) +
  annotate("text", x = 0.205, y = 0.50, label = "CNBP+ macrophage hotspots", hjust = 0, size = 2.65, fontface = "bold") +
  annotate("rect", xmin = 0.54, xmax = 0.57, ymin = 0.25, ymax = 0.75, fill = spot_cols["CNBP+ macrophage coldspots"], color = NA) +
  annotate("text", x = 0.585, y = 0.50, label = "CNBP+ macrophage coldspots", hjust = 0, size = 2.65, fontface = "bold") +
  coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
  theme_void()

pH_grid <- plot_grid(
  pH_excl,
  make_s7h_slide("GSM7146857", TRUE),
  make_s7h_slide("GSM7146858", TRUE),
  nrow = 1, rel_widths = c(0.36, 0.32, 0.32)
)
pH <- plot_grid(pH_grid, pH_leg_plot, ncol = 1, rel_heights = c(0.88, 0.12))

# ==============================================================================
# Compose Full Supp Figure 7 Matching Cropped Official Aspect Ratio
# ==============================================================================
orig_dims <- get_png_dims(file.path(base_dir, "intake", "figures_official", "SFig7.png"))
fig_w <- 14.0
fig_h <- fig_w / orig_dims$aspect
cat(sprintf("Official SFig7.png: %dx%d (AR=%.4f) -> Replica canvas: %.2f x %.2f in\n",
            orig_dims$width, orig_dims$height, orig_dims$aspect, fig_w, fig_h))

tag_panel <- function(p, letter, x = 0.008, y = 0.988) {
  ggdraw(p) + draw_label(letter, x = x, y = y, hjust = 0, vjust = 1, fontface = "bold", size = 12)
}

row1 <- tag_panel(pA, "A")
row2 <- plot_grid(tag_panel(pB, "B"), tag_panel(pC, "C"), tag_panel(pD, "D"), nrow = 1, rel_widths = c(0.35, 0.30, 0.35))
left_bot <- plot_grid(
  plot_grid(tag_panel(pE, "E"), tag_panel(pF, "F"), nrow = 1, rel_widths = c(0.32, 0.68)),
  tag_panel(pH, "H"),
  ncol = 1, rel_heights = c(0.49, 0.51)
)
row3 <- plot_grid(left_bot, tag_panel(pG, "G"), nrow = 1, rel_widths = c(0.62, 0.38))

sfig7_final <- plot_grid(
  row1, row2, row3,
  ncol = 1, rel_heights = c(0.22, 0.25, 0.53)
) + theme(plot.background = element_rect(fill = "white", color = NA))

save_fig_dual(sfig7_final, file.path(base_dir, "review", "sfig07_replica"), width_in = fig_w, height_in = fig_h, dpi = 300)
