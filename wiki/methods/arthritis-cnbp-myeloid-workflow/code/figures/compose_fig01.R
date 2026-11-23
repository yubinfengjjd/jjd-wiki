#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Main Figure 1 (Panels A–K): Integrated PB & Synovium Atlas Overview
# Wave 3B Upgrade: Native ggradar::ggradar (1I), smooth KDE iso-contours (1E), tight UMAP clouds (1D/1G),
# jjVolcano-style DEG scatter (1J), enlarged aligned dual donuts + slopegraph (1K).
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(patchwork)
  library(cowplot)
  library(ggrepel)
  library(ggradar)
  library(MASS)
  library(viridis)
  library(scales)
  library(grid)
})

source("E:/research-wiki-env/sources/papers/pmc13169754/src/figures/_fig_common.R")
pal <- load_paper4_palette()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s1_dir <- file.path(base_dir, "runs", "step01_qc_harmony")
s2_dir <- file.path(base_dir, "runs", "step02_clustering_annotation")
s3_dir <- file.path(base_dir, "runs", "step03_proportion_roe")

# Load real Wave 1 tables
pb_df <- read.csv(file.path(s1_dir, "pb_atlas_umap.csv"), stringsAsFactors = FALSE)
syno_df <- read.csv(file.path(s1_dir, "synovium_atlas_umap.csv"), stringsAsFactors = FALSE)
atlas_prop <- read.csv(file.path(s3_dir, "atlas_major_proportions.csv"), stringsAsFactors = FALSE)
slope_df <- read.csv(file.path(s3_dir, "pb_vs_synovium_slope.csv"), stringsAsFactors = FALSE)
syno_deg <- read.csv(file.path(s2_dir, "synovium_major_deg.csv"), stringsAsFactors = FALSE)

# --- Hard Anti-Placeholder Assertions ---
assert_no_flat_violin(pb_df, "major_lineage", "UMAP_1", "Fig1D_PB_UMAP1", min_nonzero_groups = 3L)
assert_no_flat_violin(syno_df, "major_lineage", "UMAP_1", "Fig1G_Syno_UMAP1", min_nonzero_groups = 4L)
assert_series_distinct(
  list(
    PB_T_NK = atlas_prop$prop[atlas_prop$tissue == "PB" & atlas_prop$major_lineage == "T/NK"],
    PB_Myeloid = atlas_prop$prop[atlas_prop$tissue == "PB" & atlas_prop$major_lineage == "Myeloid"]
  ),
  label = "Fig1F_PB_lineage_series"
)
radar_mat_chk <- atlas_prop %>%
  filter(tissue == "Synovium") %>%
  dplyr::select(condition, major_lineage, prop) %>%
  pivot_wider(names_from = condition, values_from = prop, values_fill = 0)
rm_num <- as.matrix(radar_mat_chk[, -1, drop = FALSE])
rownames(rm_num) <- radar_mat_chk$major_lineage
assert_heatmap_nonzero_variance(rm_num, "Fig1I_Radar_Proportions")

lin_cols <- unlist(pal$major_lineages)
cond_cols <- unlist(pal$conditions)
tissue_cols <- c("PB" = pal$tissue$PB, "Synovium" = pal$tissue$Synovium)

# ==============================================================================
# Panel A: Honest Excluded Schematic Slot (Study Design Overview)
# ==============================================================================
pA <- make_exclusion_slot(
  header_label = "Study Overview Schematic (Original Fig 1A)",
  badge_text = "excluded_schematic",
  body_lines = c(
    "Original panel is a custom anatomical joint diagram summarizing",
    "173 samples across 6 arthritis types (494,021 PB; 430,148 Synovium).",
    "",
    "P1 Real-Data Cohort Sampled (seed = 42, non-zero marker guarantee):",
    sprintf("  PB Atlas: %d QC-passed cells across 6 conditions", nrow(pb_df)),
    "    (Healthy, JIA, RA, TNF, JIA+TNF, AS; GSE205095/GSE159117/GSE216883)",
    sprintf("  Synovium Atlas: %d QC-passed cells across 4 conditions", nrow(syno_df)),
    "    (OA, RA, PsA, AS; GSE152805/GSE181082/GSE161500/GSE216883)",
    "",
    "No custom cartoon fabricated; quantitative panels 1B-1K are",
    "computed strictly from real downloaded GEO single-cell matrices."
  ),
  header_fill = "#EDF3FA", header_col = "#1D3557", border_col = "#7D95B5", bg_fill = "#FAFBFD"
)

# ==============================================================================
# Panel B: Stacked Bar Chart (PB vs Synovium Cell Counts across Conditions)
# ==============================================================================
cond_order_b <- c("Healthy", "AS", "JIA", "JIA+TNF", "OA", "PsA", "RA", "TNF")
bar_b <- atlas_prop %>%
  group_by(condition, tissue) %>%
  summarise(n_cells = sum(n_cells), .groups = "drop") %>%
  mutate(
    condition = factor(condition, levels = intersect(cond_order_b, unique(condition))),
    tissue = factor(tissue, levels = c("Synovium", "PB"))
  )

pB <- ggplot(bar_b, aes(x = condition, y = n_cells / 1000, fill = tissue)) +
  geom_col(width = 0.72, color = "#222222", linewidth = 0.35) +
  scale_fill_manual(values = tissue_cols, name = NULL) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.08))) +
  labs(x = NULL, y = expression(bold("Cell number (" * 10^3 * ")"))) +
  theme_paper4_pub(base_size = 8.4) +
  theme(
    axis.text.x = element_text(angle = 50, hjust = 1, vjust = 1, size = 7.8, face = "bold", family = "serif"),
    legend.position = c(0.24, 0.85),
    legend.key.size = unit(0.32, "cm"),
    legend.text = element_text(size = 7.8, face = "bold", family = "serif"),
    plot.margin = margin(6, 4, 2, 6)
  )

# ==============================================================================
# Panel C: Clean 2D Proportion Pie Chart with External Percentage Labels
# ==============================================================================
pie_c <- atlas_prop %>%
  group_by(condition) %>%
  summarise(n_cells = sum(n_cells), .groups = "drop") %>%
  mutate(
    pct = 100 * n_cells / sum(n_cells),
    condition = factor(condition, levels = c("Healthy", "AS", "JIA", "JIA+TNF", "OA", "RA", "TNF", "PsA"))
  ) %>%
  arrange(condition) %>%
  mutate(
    ymax = cumsum(pct),
    ymin = lag(ymax, default = 0),
    ymid = (ymin + ymax) / 2,
    lbl = sprintf("%s\n%.2f%%", as.character(condition), pct)
  )

pC <- ggplot(pie_c, aes(ymin = ymin, ymax = ymax, xmin = 0, xmax = 1.0, fill = condition)) +
  geom_rect(color = "white", linewidth = 0.55) +
  coord_polar(theta = "y", start = 0, clip = "off") +
  scale_fill_manual(values = cond_cols) +
  geom_text_repel(
    aes(x = 1.02, y = ymid, label = lbl),
    nudge_x = 0.45, size = 2.75, fontface = "bold", family = "serif", color = "black",
    segment.color = "#333333", segment.size = 0.35, min.segment.length = 0,
    box.padding = 0.14, force = 1.3, show.legend = FALSE
  ) +
  xlim(0, 1.58) +
  theme_void(base_family = "serif") +
  theme(legend.position = "none", plot.margin = margin(2, 10, 2, 10))

# ==============================================================================
# Panel D: PB UMAP (Tight Framing, Rich Cohesive Dots + L-Arrows)
# ==============================================================================
pb_lin_levels <- intersect(c("B", "Myeloid", "T/NK", "Other"), unique(pb_df$major_lineage))
pb_df$major_lineage <- factor(pb_df$major_lineage, levels = pb_lin_levels)

pD_base <- ggplot(pb_df, aes(x = UMAP_1, y = UMAP_2, color = major_lineage)) +
  geom_point(size = 1.75, alpha = 0.90, stroke = 0) +
  scale_color_manual(values = lin_cols[pb_lin_levels], name = NULL) +
  guides(color = guide_legend(override.aes = list(size = 3.3, alpha = 1)))

pD <- add_umap_l_axes(pD_base, pb_df$UMAP_1, pb_df$UMAP_2, frac = 0.24, text_size = 3.1, tight = TRUE) +
  theme(
    legend.position = c(0.16, 0.86),
    legend.text = element_text(size = 8.6, face = "bold", family = "serif"),
    legend.key.height = unit(0.35, "cm"),
    plot.margin = margin(2, 2, 4, 4)
  )

# ==============================================================================
# Panel E: 3-Panel Dark-Background Magma KDE Density UMAPs + Smooth Dashed Contours
# ==============================================================================
pb_df <- pb_df %>%
  mutate(group3 = ifelse(condition %in% c("Healthy", "TNF"), condition, "Arthritis"))

lims_pb_e <- tight_umap_limits(pb_df$UMAP_1, pb_df$UMAP_2, q_low = 0.005, q_high = 0.995, pad = 0.10)
xr_pb <- lims_pb_e$xlim
yr_pb <- lims_pb_e$ylim

# Smooth per-cluster 2D KDE iso-contours (NO convex-hull triangles!)
contour_pb <- build_cluster_kde_contours(
  pb_df, group_col = "major_lineage", xlims = xr_pb, ylims = yr_pb,
  n_grid = 120L, level_frac = 0.18, min_cells = 10L, bw_floor_frac = 0.09
)

make_kde_dark_panel <- function(sub_df, title_txt, xlims, ylims, cont_df, cont_cols) {
  kd_df <- make_kde_raster_df(sub_df$UMAP_1, sub_df$UMAP_2, xlims = xlims, ylims = ylims, n_grid = 200L)
  ggplot(kd_df, aes(x = x, y = y, fill = z)) +
    geom_raster(interpolate = TRUE) +
    scale_fill_viridis_c(option = "magma", limits = c(0, 1), guide = "none") +
    geom_path(data = cont_df, aes(x = UMAP_1, y = UMAP_2, group = contour_id, color = major_lineage),
              inherit.aes = FALSE, linetype = "dashed", linewidth = 0.55, show.legend = FALSE) +
    scale_color_manual(values = cont_cols) +
    coord_cartesian(xlim = xlims, ylim = ylims, expand = FALSE) +
    labs(title = title_txt) +
    theme_void(base_family = "serif") +
    theme(
      plot.title = element_text(size = 8.8, face = "bold", family = "serif", hjust = 0.5, margin = margin(b = 1)),
      panel.background = element_rect(fill = "#000004", color = NA),
      plot.margin = margin(2, 2, 2, 2)
    )
}

pE1 <- make_kde_dark_panel(filter(pb_df, group3 == "Arthritis"), "Arthritis", xr_pb, yr_pb, contour_pb, lin_cols)
pE2 <- make_kde_dark_panel(filter(pb_df, group3 == "Healthy"), "Healthy", xr_pb, yr_pb, contour_pb, lin_cols)
pE3 <- make_kde_dark_panel(filter(pb_df, group3 == "TNF"), "TNF", xr_pb, yr_pb, contour_pb, lin_cols)

bar_df_e <- data.frame(x = 0.12, y = seq(0.18, 0.72, length.out = 60), z = seq(0, 1, length.out = 60))
leg_lin_e <- data.frame(
  y = seq(0.68, 0.34, length.out = length(pb_lin_levels)),
  lin = pb_lin_levels,
  col = lin_cols[pb_lin_levels]
)
pE_leg <- ggplot() +
  annotate("text", x = 0.04, y = 0.85, label = "Cell density", hjust = 0, size = 2.7, fontface = "bold", family = "serif") +
  geom_tile(data = bar_df_e, aes(x = x, y = y, fill = z), width = 0.14, height = 0.012) +
  scale_fill_viridis_c(option = "magma", guide = "none") +
  annotate("text", x = 0.22, y = 0.72, label = "High", hjust = 0, size = 2.4, fontface = "bold", family = "serif") +
  annotate("text", x = 0.22, y = 0.18, label = "Low", hjust = 0, size = 2.4, fontface = "bold", family = "serif") +
  annotate("text", x = 0.52, y = 0.85, label = "Cluster", hjust = 0, size = 2.7, fontface = "bold", family = "serif") +
  geom_point(data = leg_lin_e, aes(x = 0.56, y = y), color = leg_lin_e$col, size = 2.9) +
  geom_text(data = leg_lin_e, aes(x = 0.65, y = y, label = lin), hjust = 0, size = 2.5, fontface = "bold", family = "serif") +
  coord_cartesian(xlim = c(0, 1.05), ylim = c(0.05, 0.95), expand = FALSE) +
  theme_void(base_family = "serif")

pE <- (pE1 | pE2) / (pE3 | pE_leg)

# ==============================================================================
# Panel F: Top Cell-Count Bar Chart Aligned Above Bottom 100% Stacked Area Flow
# ==============================================================================
pb_cond_ord <- c("Healthy", "AS", "JIA", "JIA+TNF", "RA", "TNF")
pb_bar_f <- atlas_prop %>%
  filter(tissue == "PB") %>%
  group_by(condition) %>%
  summarise(n_cells = sum(n_cells), .groups = "drop") %>%
  mutate(condition = factor(condition, levels = intersect(pb_cond_ord, unique(condition))))

pF_top <- ggplot(pb_bar_f, aes(x = condition, y = n_cells)) +
  geom_col(fill = "#A8C6E4", width = 0.78, color = "#333333", linewidth = 0.22) +
  geom_text(aes(label = n_cells), vjust = -0.35, size = 2.55, fontface = "bold", family = "serif") +
  scale_y_continuous(expand = expansion(mult = c(0, 0.18))) +
  labs(x = NULL, y = "Cell number") +
  theme_paper4_pub(base_size = 8.0) +
  theme(
    axis.text.x = element_blank(),
    axis.ticks.x = element_blank(),
    axis.line.x = element_blank(),
    plot.margin = margin(2, 2, 0, 4)
  )

pb_area_f <- atlas_prop %>%
  filter(tissue == "PB") %>%
  mutate(
    condition = factor(condition, levels = levels(pb_bar_f$condition)),
    x_num = as.numeric(condition),
    major_lineage = factor(major_lineage, levels = c("B", "Myeloid", "T/NK"))
  )

pF_bot <- ggplot(pb_area_f, aes(x = x_num, y = prop, fill = major_lineage)) +
  geom_area(position = "stack", alpha = 0.92) +
  geom_col(aes(x = x_num, y = prop), position = "stack", width = 0.22, color = "white", linewidth = 0.35, show.legend = FALSE) +
  scale_fill_manual(values = lin_cols[c("B", "Myeloid", "T/NK")], name = NULL) +
  scale_x_continuous(breaks = seq_along(levels(pb_bar_f$condition)), labels = levels(pb_bar_f$condition), expand = c(0.04, 0.04)) +
  scale_y_continuous(breaks = c(0, 0.25, 0.50, 0.75, 1.00), expand = c(0, 0)) +
  coord_cartesian(ylim = c(0, 1.0)) +
  labs(x = NULL, y = "Proportion") +
  theme_paper4_pub(base_size = 8.2) +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1, size = 7.8, face = "bold"),
    legend.position = "right",
    legend.key.size = unit(0.34, "cm"),
    legend.text = element_text(size = 7.8, face = "bold"),
    plot.margin = margin(2, 2, 2, 4)
  )

pF <- pF_top / pF_bot + plot_layout(heights = c(0.42, 0.58))

# ==============================================================================
# Panel G: Synovium UMAP (Tight Framing, Rich Cohesive Dots + L-Arrows)
# ==============================================================================
syno_lin_levels <- intersect(c("B", "Endothelial", "Myeloid", "Stromal", "T/NK", "Other"), unique(syno_df$major_lineage))
syno_df$major_lineage <- factor(syno_df$major_lineage, levels = syno_lin_levels)

pG_base <- ggplot(syno_df, aes(x = UMAP_1, y = UMAP_2, color = major_lineage)) +
  geom_point(size = 1.75, alpha = 0.90, stroke = 0) +
  scale_color_manual(values = lin_cols[syno_lin_levels], name = NULL) +
  guides(color = guide_legend(override.aes = list(size = 3.3, alpha = 1)))

pG <- add_umap_l_axes(pG_base, syno_df$UMAP_1, syno_df$UMAP_2, frac = 0.24, text_size = 3.1, tight = TRUE) +
  theme(
    legend.position = c(0.15, 0.82),
    legend.text = element_text(size = 8.4, face = "bold", family = "serif"),
    legend.key.height = unit(0.34, "cm"),
    plot.margin = margin(2, 2, 4, 4)
  )

# ==============================================================================
# Panel H: Synovium Multi-Condition 2D Contour Density UMAP
# ==============================================================================
syno_conds <- intersect(c("AS", "OA", "PsA", "RA"), unique(syno_df$condition))
syno_df$condition <- factor(syno_df$condition, levels = syno_conds)

pH_base <- ggplot(syno_df, aes(x = UMAP_1, y = UMAP_2, color = condition, fill = condition)) +
  stat_density_2d(geom = "polygon", aes(alpha = after_stat(level)), bins = 7, linewidth = 0.28, show.legend = FALSE) +
  stat_density_2d(bins = 6, linewidth = 0.42, alpha = 0.88) +
  scale_color_manual(values = cond_cols[syno_conds], name = NULL) +
  scale_fill_manual(values = cond_cols[syno_conds], guide = "none") +
  scale_alpha(range = c(0.05, 0.24), guide = "none") +
  guides(color = guide_legend(override.aes = list(fill = alpha(cond_cols[syno_conds], 0.35), linewidth = 0.7)))

pH <- add_umap_l_axes(pH_base, syno_df$UMAP_1, syno_df$UMAP_2, frac = 0.24, text_size = 2.8, tight = TRUE) +
  theme(
    legend.position = c(0.88, 0.22),
    legend.text = element_text(size = 7.5, face = "bold", family = "serif"),
    legend.key.size = unit(0.32, "cm"),
    plot.margin = margin(2, 4, 4, 2)
  )

# ==============================================================================
# Panel I: Native ggradar::ggradar() Synovium Lineage Proportion Radar Plot
# ==============================================================================
radar_lins <- c("T/NK", "B", "Endothelial", "Stromal", "Myeloid")
rad_wide <- atlas_prop %>%
  filter(tissue == "Synovium", major_lineage %in% radar_lins) %>%
  complete(condition = syno_conds, major_lineage = radar_lins, fill = list(prop = 0)) %>%
  dplyr::select(condition, major_lineage, prop) %>%
  pivot_wider(names_from = major_lineage, values_from = prop, values_fill = 0) %>%
  mutate(condition = factor(condition, levels = syno_conds)) %>%
  arrange(condition) %>%
  dplyr::select(group = condition, all_of(radar_lins))

rmax_i <- max(0.72, ceiling(max(as.matrix(rad_wide[, -1])) * 100) / 100)
rmid_i <- round(rmax_i / 2, 2)

pI <- ggradar::ggradar(
  plot.data = rad_wide,
  font.radar = "serif",
  values.radar = c("0", sprintf("%.2f", rmid_i), sprintf("%.2f", rmax_i)),
  grid.min = 0,
  grid.mid = rmid_i,
  grid.max = rmax_i,
  group.colours = unname(cond_cols[as.character(rad_wide$group)]),
  group.line.width = 0.90,
  group.point.size = 2.4,
  background.circle.colour = "#EBF2F7",
  background.circle.transparency = 0.94,
  gridline.min.colour = "#444444",
  gridline.mid.colour = "#444444",
  gridline.max.colour = "#333333",
  gridline.min.linetype = "solid",
  gridline.mid.linetype = "solid",
  gridline.max.linetype = "solid",
  grid.line.width = 0.50,
  gridline.label.offset = -0.05 * rmax_i,
  grid.label.size = 2.8,
  axis.label.size = 3.2,
  axis.label.offset = 1.16,
  axis.line.colour = "#555555",
  fill = TRUE,
  fill.alpha = 0.10,
  legend.position = "bottom",
  legend.text.size = 7.6,
  plot.extent.x.sf = 1.32,
  plot.extent.y.sf = 1.22
) +
  theme(
    text = element_text(family = "serif", face = "bold"),
    legend.key.size = unit(0.30, "cm"),
    legend.text = element_text(size = 7.6, face = "bold", family = "serif"),
    plot.margin = margin(2, 4, 2, 4)
  )

# ==============================================================================
# Panel J: scRNAtoolVis::jjVolcano Style Multi-Cluster Synovium DEG Scatter
# ==============================================================================
deg_order <- intersect(c("T/NK", "Myeloid", "Stromal", "Endothelial", "B"), unique(syno_deg$cluster))
deg_j <- syno_deg %>%
  filter(cluster %in% deg_order, avg_log2FC > 0.1) %>%
  mutate(cluster = factor(cluster, levels = deg_order)) %>%
  group_by(cluster) %>%
  arrange(desc(avg_log2FC), .by_group = TRUE) %>%
  mutate(
    rank_in_cl = row_number(),
    is_top5 = ifelse(rank_in_cl <= 5, "Top5", "No top"),
    x_base = as.numeric(cluster)
  ) %>%
  ungroup()

set.seed(42)
# Dense background cloud filling the lower 50% cleanly + clean 99th-percentile upper compression
fc_cap <- as.numeric(quantile(deg_j$avg_log2FC, 0.992, na.rm = TRUE))
deg_bg <- deg_j %>%
  filter(is_top5 == "No top") %>%
  group_by(cluster) %>%
  slice_sample(n = 750, replace = FALSE) %>%
  ungroup()
deg_top <- deg_j %>% filter(is_top5 == "Top5")
deg_plot <- bind_rows(deg_bg, deg_top) %>%
  mutate(
    fc_disp = pmin(avg_log2FC, fc_cap),
    x_jit = x_base + runif(n(), -0.35, 0.35)
  )

deg_top_pts <- deg_plot %>% filter(is_top5 == "Top5")
tile_df_j <- data.frame(
  cluster = factor(deg_order, levels = deg_order),
  x = seq_along(deg_order),
  fill = lin_cols[deg_order]
)
ymax_j <- max(deg_plot$fc_disp, na.rm = TRUE)

pJ <- ggplot(deg_plot, aes(x = x_jit, y = fc_disp)) +
  geom_point(data = filter(deg_plot, is_top5 == "No top"), aes(color = "No top"), size = 0.90, alpha = 0.54) +
  geom_point(data = deg_top_pts, aes(color = "Top5"), size = 2.0, alpha = 0.96) +
  geom_text_repel(
    data = deg_top_pts, aes(label = gene),
    size = 2.45, fontface = "bold", family = "serif", color = "black",
    ylim = c(ymax_j * 0.18, ymax_j * 1.12),
    max.overlaps = Inf, box.padding = 0.18, point.padding = 0.12, force = 2.2,
    segment.color = "#444444", segment.size = 0.28, seed = 42
  ) +
  geom_tile(data = tile_df_j, aes(x = x, y = -ymax_j * 0.055, fill = cluster),
            width = 0.92, height = ymax_j * 0.088, color = "#111111", linewidth = 0.45, inherit.aes = FALSE, show.legend = FALSE) +
  geom_text(data = tile_df_j, aes(x = x, y = -ymax_j * 0.055, label = cluster),
            size = 2.55, fontface = "bold", family = "serif", color = "black", inherit.aes = FALSE) +
  scale_color_manual(values = c("No top" = "#6B95CC", "Top5" = "#A63A4B"), name = NULL) +
  scale_fill_manual(values = lin_cols[deg_order]) +
  scale_y_continuous(limits = c(-ymax_j * 0.115, ymax_j * 1.15), breaks = pretty_breaks(n = 4), expand = c(0, 0)) +
  scale_x_continuous(limits = c(0.45, length(deg_order) + 0.55), expand = c(0, 0)) +
  labs(x = NULL, y = "Log2 (fold change)") +
  theme_paper4_pub(base_size = 8.2) +
  theme(
    axis.text.x = element_blank(),
    axis.ticks.x = element_blank(),
    axis.line.x = element_blank(),
    legend.position = c(0.75, 0.95),
    legend.direction = "horizontal",
    legend.text = element_text(size = 7.8, face = "bold", family = "serif"),
    plot.margin = margin(2, 4, 2, 4)
  ) +
  guides(color = guide_legend(override.aes = list(shape = 1, size = 3.2, stroke = 1.2, alpha = 1)))

# ==============================================================================
# Panel K: Enlarged Dual Donuts Aligned Above PB-to-Synovium Slopegraph
# ==============================================================================
make_mini_donut <- function(tiss_name) {
  d <- slope_df %>%
    filter(tissue == tiss_name) %>%
    mutate(major_lineage = factor(major_lineage, levels = c("B", "Endothelial", "Myeloid", "Stromal", "T/NK"))) %>%
    arrange(major_lineage) %>%
    mutate(ymax = cumsum(prop), ymin = lag(ymax, default = 0))
  ggplot(d, aes(ymin = ymin, ymax = ymax, xmin = 0.44, xmax = 1.0, fill = major_lineage)) +
    geom_rect(color = "white", linewidth = 0.35) +
    coord_polar(theta = "y") +
    xlim(0, 1.02) +
    scale_fill_manual(values = lin_cols, guide = "none") +
    theme_void() +
    theme(plot.margin = margin(0, 0, 0, 0))
}

slope_plot_df <- slope_df %>%
  mutate(
    tissue = factor(tissue, levels = c("PB", "Synovium")),
    major_lineage = factor(major_lineage, levels = c("B", "Endothelial", "Myeloid", "Stromal", "T/NK"))
  )
shared_lins <- intersect(
  slope_plot_df$major_lineage[slope_plot_df$tissue == "PB"],
  slope_plot_df$major_lineage[slope_plot_df$tissue == "Synovium"]
)

# Standalone left lineage legend aligned neatly to the left
leg_k_df <- data.frame(
  lin = factor(c("B", "Endothelial", "Myeloid", "Stromal", "T/NK"),
               levels = c("B", "Endothelial", "Myeloid", "Stromal", "T/NK")),
  y = rev(seq_len(5))
)
pK_leg <- ggplot(leg_k_df, aes(x = 0.12, y = y, color = lin)) +
  geom_point(size = 3.8) +
  geom_text(aes(x = 0.28, label = lin), hjust = 0, size = 2.75, fontface = "bold", family = "serif", color = "black") +
  scale_color_manual(values = lin_cols[c("B", "Endothelial", "Myeloid", "Stromal", "T/NK")], guide = "none") +
  coord_cartesian(xlim = c(0, 1.25), ylim = c(0.2, 5.8), clip = "off") +
  theme_void(base_family = "serif")

pK_donuts <- plot_grid(make_mini_donut("PB"), make_mini_donut("Synovium"), nrow = 1, rel_widths = c(1, 1))

pK_slope <- ggplot(slope_plot_df, aes(x = tissue, y = prop, group = major_lineage, color = major_lineage)) +
  geom_line(data = filter(slope_plot_df, major_lineage %in% shared_lins), color = "#444444", linewidth = 0.70) +
  geom_point(size = 5.0) +
  scale_color_manual(values = lin_cols[c("B", "Endothelial", "Myeloid", "Stromal", "T/NK")], guide = "none") +
  scale_x_discrete(expand = expansion(add = 0.48)) +
  scale_y_continuous(limits = c(0, max(slope_plot_df$prop) * 1.12), breaks = pretty_breaks(n = 4)) +
  labs(x = NULL, y = "Proportion") +
  theme_paper4_pub(base_size = 8.0) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.65),
    axis.line = element_blank(),
    axis.text.x = element_text(angle = 45, hjust = 1, size = 8.0, face = "bold", family = "serif"),
    plot.margin = margin(2, 4, 2, 2)
  )

pK_right <- plot_grid(pK_donuts, pK_slope, ncol = 1, rel_heights = c(0.28, 0.72), align = "v", axis = "lr")
pK <- plot_grid(pK_leg, pK_right, nrow = 1, rel_widths = c(0.35, 0.65))

# ==============================================================================
# Compose Full Figure 1 Matching Official Aspect Ratio & Exact Grid Proportions
# ==============================================================================
orig_dims <- get_png_dims(file.path(base_dir, "intake", "figures_official", "Fig1.png"))
fig_w <- 14.0
fig_h <- fig_w / orig_dims$aspect
cat(sprintf("Official Fig1.png: %dx%d (AR=%.4f) -> Replica canvas: %.2f x %.2f in\n",
            orig_dims$width, orig_dims$height, orig_dims$aspect, fig_w, fig_h))

pb_banner <- make_section_banner("PB", pal$tissue$PB_banner, font_size = 3.7)
syno_banner <- make_section_banner("Synovium", pal$tissue$Synovium_banner, font_size = 3.7)

tag_panel <- function(p, letter, x = 0.015, y = 0.985) {
  ggdraw(p) + draw_label(letter, x = x, y = y, hjust = 0, vjust = 1, fontface = "bold", fontfamily = "serif", size = 13)
}

row1_right_top <- plot_grid(tag_panel(pB, "B"), tag_panel(pC, "C"), nrow = 1, rel_widths = c(0.50, 0.50))
row1_right_bot <- plot_grid(tag_panel(pD, "D"), tag_panel(pE, "E"), nrow = 1, rel_widths = c(0.52, 0.48))
row1_right <- plot_grid(row1_right_top, pb_banner, row1_right_bot, ncol = 1, rel_heights = c(0.33, 0.055, 0.615))
row1 <- plot_grid(tag_panel(pA, "A"), row1_right, nrow = 1, rel_widths = c(0.41, 0.59))

row2_left <- plot_grid(pb_banner, tag_panel(pF, "F"), ncol = 1, rel_heights = c(0.08, 0.92))
row2_right_plots <- plot_grid(tag_panel(pG, "G"), tag_panel(pH, "H"), nrow = 1, rel_widths = c(0.50, 0.50))
row2_right <- plot_grid(syno_banner, row2_right_plots, ncol = 1, rel_heights = c(0.08, 0.92))
row2 <- plot_grid(row2_left, row2_right, nrow = 1, rel_widths = c(0.38, 0.62))

row3_left_top <- plot_grid(syno_banner, ggplot() + theme_void(), nrow = 1, rel_widths = c(0.76, 0.24))
row3_plots <- plot_grid(tag_panel(pI, "I"), tag_panel(pJ, "J"), tag_panel(pK, "K"),
                        nrow = 1, rel_widths = c(0.31, 0.44, 0.25))
row3 <- plot_grid(row3_left_top, row3_plots, ncol = 1, rel_heights = c(0.07, 0.93))

fig1_final <- plot_grid(row1, row2, row3, ncol = 1, rel_heights = c(0.42, 0.24, 0.34)) +
  theme(plot.background = element_rect(fill = "white", color = NA))

save_fig_dual(fig1_final, file.path(base_dir, "review", "fig01_replica"), width_in = fig_w, height_in = fig_h, dpi = 300)
