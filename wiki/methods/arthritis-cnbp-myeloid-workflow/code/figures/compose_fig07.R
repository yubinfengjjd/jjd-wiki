#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Main Figure 7 (Panels A–O): Synovium T/NK & CD56+CD16- NK Crosstalk
# Wave 3B Upgrade: Tight UMAP clouds + soft manifold halo (7A/7H), smooth KDE iso-contours + zero grey box (7C),
# native CellChat::netAnalysis_signalingRole_scatter + non-overlapping ggrepel (7D),
# ggh4x white-gap grouped heatmap (7J), quarter-circle radial arc bar tracks (7K),
# native CellChat::netVisual_bubble with grid + red LR/row highlights (7O).
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(patchwork)
  library(cowplot)
  library(ggrepel)
  library(ggh4x)
  library(ggtext)
  library(CellChat)
  library(MASS)
  library(viridis)
  library(scales)
  library(grid)
})

source("E:/research-wiki-env/sources/papers/pmc13169754/src/figures/_fig_common.R")
pal <- load_paper4_palette()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s2_dir <- file.path(base_dir, "runs", "step02_clustering_annotation")
s3_dir <- file.path(base_dir, "runs", "step03_proportion_roe")
s4_dir <- file.path(base_dir, "runs", "step04_aucell_gsea_roc")
s7_dir <- file.path(base_dir, "runs", "step07_cellchat")
s9_dir <- file.path(base_dir, "runs", "step09_bulk_clinical_glm")

# Load real Wave 1 tables & native CellChat RDS object
tnk_umap <- read.csv(file.path(s2_dir, "synovium_tnk_umap.csv"), stringsAsFactors = FALSE)
nk_umap <- read.csv(file.path(s2_dir, "synovium_nk_umap.csv"), stringsAsFactors = FALSE)
tnk_prop <- read.csv(file.path(s3_dir, "synovium_tnk_proportions.csv"), stringsAsFactors = FALSE)
tnk_roe <- read.csv(file.path(s3_dir, "synovium_tnk_roe.csv"), stringsAsFactors = FALSE)
nk_roe <- read.csv(file.path(s3_dir, "synovium_nk_roe.csv"), stringsAsFactors = FALSE)
corr_nk <- read.csv(file.path(s3_dir, "synovium_cnbp_nk_sample_corr.csv"), stringsAsFactors = FALSE)
syno_mye_auc <- read.csv(file.path(s4_dir, "synovium_myeloid_aucell_scores.csv"), stringsAsFactors = FALSE)
tnk_auc <- read.csv(file.path(s4_dir, "synovium_tnk_aucell_scores.csv"), stringsAsFactors = FALSE)
nk_rec <- read.csv(file.path(s4_dir, "synovium_nk_receptor_heatmap.csv"), stringsAsFactors = FALSE)
cc_all <- read.csv(file.path(s7_dir, "cellchat_all_communications.csv"), stringsAsFactors = FALSE)
cellchat <- readRDS(file.path(s7_dir, "synovium_cellchat.rds"))
df89 <- read.csv(file.path(s9_dir, "bulk_GSE89408_scores.csv"), stringsAsFactors = FALSE)
df225 <- read.csv(file.path(s9_dir, "bulk_GSE225731_clinical.csv"), stringsAsFactors = FALSE)
sp225 <- read.csv(file.path(s9_dir, "bulk_GSE225731_spearman.csv"), stringsAsFactors = FALSE)

tnk_levels <- names(pal$synovium_tnk_subtypes)
tnk_cols <- unlist(pal$synovium_tnk_subtypes)
nk_levels <- names(pal$nk_subtypes)
nk_cols <- unlist(pal$nk_subtypes)
mye_levels <- names(pal$synovium_myeloid_subtypes)
mye_cols <- unlist(pal$synovium_myeloid_subtypes)
cond_cols <- unlist(pal$conditions)

tnk_umap$subtype <- factor(tnk_umap$subtype, levels = tnk_levels)
nk_umap$nk_subtype <- factor(nk_umap$nk_subtype, levels = nk_levels)
tnk_auc$subtype <- factor(tnk_auc$subtype, levels = tnk_levels)
syno_mye_auc$subtype <- factor(syno_mye_auc$subtype, levels = mye_levels)

# --- Hard Anti-Placeholder Assertions ---
assert_no_flat_violin(syno_mye_auc, "subtype", "CD86", "Fig7E_CD86", min_nonzero_groups = 5L)
assert_no_flat_violin(filter(tnk_auc, subtype != "NK"), "subtype", "Interferon_stimulated_genes", "Fig7F_ISG", min_nonzero_groups = 4L)
rec_wide <- nk_rec %>%
  dplyr::select(nk_subtype, gene, z_score) %>%
  pivot_wider(names_from = gene, values_from = z_score, values_fn = mean, values_fill = 0)
rec_mat <- as.matrix(rec_wide[, -1, drop = FALSE]); rownames(rec_mat) <- rec_wide$nk_subtype
assert_heatmap_nonzero_variance(rec_mat, "Fig7J_NK_Receptor_Heatmap")
assert_series_distinct(
  list(CD56pos = corr_nk$cd56pos_prop, CD16pos = corr_nk$cd16pos_prop),
  label = "Fig7L_NK_Sample_Proportions"
)

# ==============================================================================
# Panel A: Synovium T/NK 6-Subtype UMAP (Tight Framing + Halo + Larger Dots)
# ==============================================================================
tnk_umap$cl_num <- match(as.character(tnk_umap$subtype), tnk_levels) - 1L
cent_a <- tnk_umap %>% group_by(subtype, cl_num) %>% summarise(x = median(UMAP_1), y = median(UMAP_2), .groups = "drop")
leg_a <- paste0(tnk_levels, ": ", seq_along(tnk_levels) - 1L); names(leg_a) <- tnk_levels

pA_base <- ggplot(tnk_umap, aes(x = UMAP_1, y = UMAP_2, color = subtype)) +
  geom_point(size = 5.8, alpha = 0.08, stroke = 0, show.legend = FALSE) +
  geom_point(size = 2.45, alpha = 0.90, stroke = 0) +
  geom_text_repel(data = cent_a, aes(x = x, y = y, label = cl_num), inherit.aes = FALSE,
                  size = 3.1, fontface = "bold", family = "serif", color = "black", box.padding = 0.14, seed = 42) +
  scale_color_manual(values = tnk_cols, labels = leg_a, name = NULL) +
  guides(color = guide_legend(ncol = 1, override.aes = list(size = 3.0, alpha = 1)))

pA <- add_umap_l_axes(pA_base, tnk_umap$UMAP_1, tnk_umap$UMAP_2, frac = 0.25, text_size = 2.7, tight = TRUE) +
  theme(legend.position = "right", legend.text = element_text(size = 7.0, face = "bold", family = "serif"), legend.key.height = unit(0.30, "cm"))

# ==============================================================================
# Panel B: Synovium T/NK Stacked Area Proportion Flow Plot across Conditions
# ==============================================================================
c_ord_7 <- intersect(c("AS", "OA", "PsA", "RA"), unique(tnk_prop$condition))
tnk_prop_p <- tnk_prop %>%
  mutate(condition = factor(condition, levels = c_ord_7), x_num = as.numeric(condition),
         subtype = factor(subtype, levels = tnk_levels))

pB <- ggplot(tnk_prop_p, aes(x = x_num, y = prop, fill = subtype)) +
  geom_area(position = "stack", alpha = 0.88) +
  geom_col(aes(x = x_num, y = prop), position = "stack", width = 0.22, color = "white", linewidth = 0.35, show.legend = FALSE) +
  scale_fill_manual(values = tnk_cols, name = NULL) +
  scale_x_continuous(breaks = seq_along(c_ord_7), labels = c_ord_7, expand = c(0.05, 0.05)) +
  scale_y_continuous(position = "right", breaks = c(0, 0.25, 0.5, 0.75, 1.0), expand = c(0, 0)) +
  coord_cartesian(ylim = c(0, 1.0)) +
  labs(x = NULL, y = "Proportion") +
  theme_paper4_pub(base_size = 7.3) +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1, size = 6.8, face = "bold"),
    legend.position = "right",
    legend.key.size = unit(0.28, "cm"),
    legend.text = element_text(size = 6.6, face = "bold"),
    plot.margin = margin(4, 2, 2, 4)
  )

# ==============================================================================
# Panel C: Split-Condition T/NK UMAPs + Dark Magma KDE with Smooth Contours (Zero Grey Box)
# ==============================================================================
lims_t <- tight_umap_limits(tnk_umap$UMAP_1, tnk_umap$UMAP_2, q_low = 0.01, q_high = 0.99, pad = 0.08)
xr_t <- lims_t$xlim
yr_t <- lims_t$ylim

contour_t <- build_cluster_kde_contours(
  tnk_umap, group_col = "subtype", xlims = xr_t, ylims = yr_t,
  n_grid = 120L, level_frac = 0.22, min_cells = 8L, bw_floor_frac = 0.10
)

c_top_list <- lapply(c_ord_7, function(cd) {
  ggplot(filter(tnk_umap, condition == cd), aes(x = UMAP_1, y = UMAP_2, color = subtype)) +
    geom_point(size = 1.25, alpha = 0.90, stroke = 0) +
    scale_color_manual(values = tnk_cols, guide = "none") +
    coord_cartesian(xlim = xr_t, ylim = yr_t) +
    labs(title = cd) +
    theme_void(base_family = "serif") +
    theme(plot.title = element_text(size = 7.8, face = "bold", family = "serif", hjust = 0.5))
})

c_bot_list <- lapply(c_ord_7, function(cd) {
  sub <- filter(tnk_umap, condition == cd)
  kd_df <- make_kde_raster_df(sub$UMAP_1, sub$UMAP_2, xlims = xr_t, ylims = yr_t, n_grid = 200L)
  ggplot(kd_df, aes(x = x, y = y, fill = z)) +
    geom_raster(interpolate = TRUE) +
    scale_fill_viridis_c(option = "magma", limits = c(0, 1), guide = "none") +
    geom_path(data = contour_t, aes(x = UMAP_1, y = UMAP_2, group = contour_id, color = subtype),
              inherit.aes = FALSE, linetype = "dashed", linewidth = 0.50, show.legend = FALSE) +
    scale_color_manual(values = tnk_cols) +
    coord_cartesian(xlim = xr_t, ylim = yr_t, expand = FALSE) +
    theme_void(base_family = "serif") +
    theme(panel.background = element_rect(fill = "#000004", color = NA), plot.margin = margin(1, 2, 2, 2))
})

bar_7c <- data.frame(x = 0.5, y = seq(0.15, 0.85, length.out = 50), z = seq(0, 1, length.out = 50))
pC_bar <- ggplot(bar_7c, aes(x = x, y = y, fill = z)) +
  geom_tile(width = 0.3, height = 0.016) + scale_fill_viridis_c(option = "magma", guide = "none") +
  annotate("text", x = 0.5, y = 0.95, label = "Cell density", size = 2.15, fontface = "bold", family = "serif") +
  annotate("text", x = 0.72, y = 0.85, label = "High", hjust = 0, size = 2.0, fontface = "bold", family = "serif") +
  annotate("text", x = 0.72, y = 0.15, label = "Low", hjust = 0, size = 2.0, fontface = "bold", family = "serif") +
  coord_cartesian(xlim = c(0, 1.3), ylim = c(0.05, 1.0)) + theme_void(base_family = "serif") +
  theme(plot.background = element_rect(fill = "white", color = NA))

pC_blank <- ggplot() + theme_void() + theme(plot.background = element_rect(fill = "white", color = NA))
pC <- plot_grid(
  plot_grid(pC_blank, plot_grid(plotlist = c_top_list, nrow = 1), nrow = 1, rel_widths = c(0.14, 0.86)),
  plot_grid(pC_bar, plot_grid(plotlist = c_bot_list, nrow = 1), nrow = 1, rel_widths = c(0.14, 0.86)),
  ncol = 1, rel_heights = c(0.46, 0.54)
)

# ==============================================================================
# Panel D: NATIVE CellChat::netAnalysis_signalingRole_scatter("CD86") + Non-Overlapping ggrepel
# ==============================================================================
all_ct_cols <- c(mye_cols, tnk_cols, nk_cols)
cc_idents <- levels(cellchat@idents)
cc_cols <- ifelse(cc_idents %in% names(all_ct_cols), all_ct_cols[cc_idents], "#888888")
names(cc_cols) <- cc_idents

pD_raw <- CellChat::netAnalysis_signalingRole_scatter(
  cellchat, signaling = c("CD86"), color.use = cc_cols,
  do.label = FALSE, dot.size = c(2.0, 5.2), dot.alpha = 0.88,
  font.size = 7.2, font.size.title = 7.8, show.legend = FALSE
)
# Ensure only active or key CD86 cells are labeled without any y=0 collisions
pD_df <- pD_raw$data %>%
  mutate(lbl_show = ifelse(x > 0 | y > 0, as.character(labels), ""))

pD <- pD_raw +
  ggrepel::geom_text_repel(
    data = pD_df, aes(x = x, y = y, label = lbl_show, color = labels),
    size = 1.95, fontface = "bold", family = "serif", show.legend = FALSE,
    box.padding = 0.55, point.padding = 0.28, force = 10.0, force_pull = 0.35, max.overlaps = Inf,
    segment.color = "#666666", segment.size = 0.28, min.segment.length = 0, seed = 42
  ) +
  scale_x_continuous(expand = expansion(mult = c(0.14, 0.22))) +
  scale_y_continuous(expand = expansion(mult = c(0.32, 0.16))) +
  coord_cartesian(clip = "off") +
  labs(title = "CD86 signaling", x = "Outgoing interaction strength", y = "Incoming interaction strength") +
  theme_paper4_pub(base_size = 7.4) +
  theme(legend.position = "none", plot.margin = margin(4, 10, 8, 4))

# ==============================================================================
# Panel E: Stacked CD86 (Synovium Myeloid) & CD28 (Synovium T/NK) Expression Violins
# ==============================================================================
pE_top <- ggplot(syno_mye_auc, aes(x = subtype, y = CD86, fill = subtype)) +
  geom_violin(trim = TRUE, scale = "width", alpha = 0.85, color = "#111111", linewidth = 0.45) +
  scale_fill_manual(values = mye_cols, guide = "none") +
  labs(title = "CD86", x = NULL, y = "Expression level") +
  theme_paper4_pub(base_size = 7.0) +
  theme(axis.text.x = element_text(angle = 48, hjust = 1, size = 5.6, face = "bold", family = "serif"), plot.margin = margin(2, 3, 1, 3))

pE_bot <- ggplot(tnk_auc, aes(x = subtype, y = CD28, fill = subtype)) +
  geom_violin(trim = TRUE, scale = "width", alpha = 0.85, color = "#111111", linewidth = 0.45) +
  scale_fill_manual(values = tnk_cols, guide = "none") +
  labs(title = "CD28", x = NULL, y = "Expression level") +
  theme_paper4_pub(base_size = 7.0) +
  theme(axis.text.x = element_text(angle = 48, hjust = 1, size = 6.0, face = "bold", family = "serif"), plot.margin = margin(1, 3, 2, 3))

pE <- pE_top / pE_bot

# ==============================================================================
# Panel F: Interferon-Stimulated Genes & Interferon Signaling Violins (T Subtypes)
# ==============================================================================
t_only <- filter(tnk_auc, subtype != "NK")
kw_isg <- suppressWarnings(kruskal.test(Interferon_stimulated_genes ~ subtype, data = t_only)$p.value)
kw_ifn <- suppressWarnings(kruskal.test(Interferon_signaling ~ subtype, data = t_only)$p.value)

pF_top <- ggplot(t_only, aes(x = subtype, y = Interferon_stimulated_genes, fill = subtype)) +
  geom_violin(trim = TRUE, scale = "width", alpha = 0.85, color = "#111111", linewidth = 0.45) +
  geom_boxplot(width = 0.24, fill = "white", outlier.shape = NA, color = "#111111", linewidth = 0.45) +
  scale_fill_manual(values = tnk_cols, guide = "none") +
  annotate("text", x = 3, y = max(t_only$Interferon_stimulated_genes) * 1.06, label = fmt_p_pub(kw_isg), size = 2.15, fontface = "bold.italic", family = "serif") +
  labs(x = NULL, y = "Interferon-stimulated\ngenes") +
  theme_paper4_pub(base_size = 7.0) +
  theme(axis.text.x = element_blank(), axis.ticks.x = element_blank(), plot.margin = margin(3, 3, 1, 3))

pF_bot <- ggplot(t_only, aes(x = subtype, y = Interferon_signaling, fill = subtype)) +
  geom_violin(trim = TRUE, scale = "width", alpha = 0.85, color = "#111111", linewidth = 0.45) +
  geom_boxplot(width = 0.24, fill = "white", outlier.shape = NA, color = "#111111", linewidth = 0.45) +
  scale_fill_manual(values = tnk_cols, guide = "none") +
  annotate("text", x = 3, y = max(t_only$Interferon_signaling) * 1.06, label = fmt_p_pub(kw_ifn), size = 2.15, fontface = "bold.italic", family = "serif") +
  labs(x = NULL, y = "Interferon signaling") +
  theme_paper4_pub(base_size = 7.0) +
  theme(axis.text.x = element_text(angle = 48, hjust = 1, size = 6.0, face = "bold", family = "serif"), plot.margin = margin(1, 3, 2, 3))

pF <- pF_top / pF_bot

# ==============================================================================
# Panel G: NK log2(R o/e) Lollipop Plot across Conditions
# ==============================================================================
nk_loli <- tnk_roe %>%
  filter(subtype == "NK") %>%
  mutate(
    condition = factor(condition, levels = intersect(c("RA", "PsA", "OA", "AS"), condition)),
    y_val = pmax(log2_Ro_e, -2.5)
  )

pG <- ggplot(nk_loli, aes(x = condition, y = y_val, color = condition)) +
  geom_hline(yintercept = 0, linetype = "dashed", color = "#222222", linewidth = 0.50) +
  geom_segment(aes(xend = condition, y = 0, yend = y_val), linewidth = 0.85) +
  geom_point(size = 3.6) +
  geom_text(aes(label = sprintf("Ro/e=%.2f", Ro_e), vjust = ifelse(y_val >= 0, -0.7, 1.5)),
            size = 2.0, fontface = "bold.italic", family = "serif", color = "black") +
  scale_color_manual(values = cond_cols, guide = "none") +
  scale_y_continuous(limits = c(min(nk_loli$y_val) - 0.6, max(nk_loli$y_val, 0.5) + 0.6)) +
  labs(title = "NK log2(R o/e)", x = NULL, y = NULL) +
  theme_paper4_pub(base_size = 7.2) +
  theme(axis.text.x = element_text(angle = 45, hjust = 1, size = 6.7, face = "bold", family = "serif"), plot.margin = margin(4, 3, 2, 3))

# ==============================================================================
# Panel H: Synovium NK 3-Subtype UMAP (Tight Framing + Halo + Larger Dots)
# ==============================================================================
pH_base <- ggplot(nk_umap, aes(x = UMAP_1, y = UMAP_2, color = nk_subtype)) +
  geom_point(size = 8.0, alpha = 0.10, stroke = 0, show.legend = FALSE) +
  geom_point(size = 3.5, alpha = 0.92, stroke = 0) +
  scale_color_manual(values = nk_cols, name = NULL) +
  guides(color = guide_legend(ncol = 1, override.aes = list(size = 3.1, alpha = 1)))

pH <- add_umap_l_axes(pH_base, nk_umap$UMAP_1, nk_umap$UMAP_2, frac = 0.25, text_size = 2.7, tight = TRUE) +
  theme(legend.position = c(0.75, 0.18), legend.text = element_text(size = 6.8, face = "bold", family = "serif"), legend.key.height = unit(0.28, "cm"))

# ==============================================================================
# Panel I: 3-NK-Subtype R(o/e) Multi-Line Plot across Conditions
# ==============================================================================
nk_roe_p <- nk_roe %>%
  mutate(
    condition = factor(condition, levels = intersect(c("AS", "OA", "PsA", "RA"), condition)),
    subtype = factor(subtype, levels = nk_levels)
  )

pI <- ggplot(nk_roe_p, aes(x = condition, y = Ro_e, group = subtype, color = subtype, shape = subtype)) +
  geom_line(linewidth = 0.90) +
  geom_point(size = 3.1) +
  scale_color_manual(values = nk_cols, name = NULL) +
  scale_shape_manual(values = c(15, 16, 17), name = NULL) +
  labs(title = "R(o/e)", x = NULL, y = NULL) +
  theme_paper4_pub(base_size = 7.5) +
  theme(
    legend.position = "right",
    legend.text = element_text(size = 6.7, face = "bold", family = "serif"),
    legend.key.height = unit(0.32, "cm"),
    plot.margin = margin(4, 4, 2, 4)
  )

# ==============================================================================
# Panel J: Grouped NK Receptor Heatmap with Explicit White Vertical Category Gaps
# ==============================================================================
cat_ord <- c("Immature", "Mature", "Activating", "Coreceptor", "Inhibitory_HLA", "Inhibitory_nonHLA")
cat_lbl <- c(
  "Immature" = "Immature", "Mature" = "Mature", "Activating" = "Activating\nreceptor",
  "Coreceptor" = "Coreceptor", "Inhibitory_HLA" = "Inhibitory\n(HLA dep.)",
  "Inhibitory_nonHLA" = "Inhibitory\n(non-HLA)"
)
cat_cols <- c("Immature" = "#B4D496", "Mature" = "#F4B06A", "Activating" = "#70A8D8",
              "Coreceptor" = "#4A7EB8", "Inhibitory_HLA" = "#94B864", "Inhibitory_nonHLA" = "#C8A6D4")

nk_rec_p <- nk_rec %>%
  filter(category %in% cat_ord) %>%
  mutate(
    cat_title = factor(cat_lbl[category], levels = unname(cat_lbl[cat_ord])),
    nk_subtype = factor(nk_subtype, levels = c("CD56-CD16- NK", "CD56+CD16- NK", "CD56-CD16+ NK")),
    z_clip = pmax(pmin(z_score, 1.5), -1.5)
  ) %>%
  arrange(cat_title, gene)

strip_theme_j <- ggh4x::strip_themed(
  background_x = ggh4x::elem_list_rect(fill = unname(cat_cols[cat_ord]), color = NA),
  text_x = ggh4x::elem_list_text(color = "black", face = "bold", family = "serif", size = 6.3)
)

pJ <- ggplot(nk_rec_p, aes(x = gene, y = nk_subtype, fill = z_clip)) +
  geom_tile(color = "white", linewidth = 0.70) +
  ggh4x::facet_grid2(~ cat_title, scales = "free_x", space = "free_x", strip = strip_theme_j) +
  scale_fill_gradientn(colours = c("#6B92C9", "#E8EAEE", "#D98C8E"), limits = c(-1.5, 1.5), name = "Scale expression") +
  labs(x = NULL, y = NULL) +
  theme_paper4_pub(base_size = 7.3) +
  theme(
    panel.spacing = unit(4.0, "pt"),
    axis.line = element_blank(), axis.ticks = element_blank(),
    axis.text.x = element_text(angle = 45, hjust = 1, size = 6.4, face = "bold", family = "serif"),
    axis.text.y = element_text(size = 6.9, face = "bold", family = "serif"),
    legend.position = "left",
    legend.key.height = unit(0.28, "cm"),
    legend.key.width = unit(0.32, "cm"),
    legend.title = element_text(size = 6.4, face = "bold", family = "serif"),
    legend.text = element_text(size = 6.0, family = "serif"),
    plot.margin = margin(4, 4, 2, 4)
  )

# ==============================================================================
# Panel K: Quarter-Circle (90 deg) Concentric Radial Arc Bar Track Plot (Fig 7K 1:1)
# ==============================================================================
cond_k <- corr_nk %>%
  group_by(condition) %>%
  summarise(
    `CNBP+ macrophage` = mean(cnbp_prop),
    `CD56+CD16- NK` = mean(cd56pos_prop),
    `CD56-CD16+ NK` = mean(cd16pos_prop),
    .groups = "drop"
  ) %>%
  mutate(condition = factor(condition, levels = intersect(c("AS", "OA", "PsA", "RA"), condition))) %>%
  arrange(condition)

n_ck <- nrow(cond_k)
# Map 4 conditions onto 90-degree quadrant [pi .. pi/2] with small gaps between condition wedges
th_edges <- seq(pi, pi / 2, length.out = n_ck + 1L)
make_sector_poly <- function(r0, r1, th0, th1, n_pts = 24L) {
  ths <- seq(th0, th1, length.out = n_pts)
  data.frame(
    x = c(r0 * cos(ths), r1 * cos(rev(ths))),
    y = c(r0 * sin(ths), r1 * sin(rev(ths)))
  )
}

tracks_k <- list(
  list(name = "CNBP+ macrophage", col = "#F4C76E", r0 = 1.44, r1 = 1.82, vals = cond_k$`CNBP+ macrophage`),
  list(name = "CD56+CD16- NK",    col = "#8BB3DE", r0 = 1.00, r1 = 1.38, vals = cond_k$`CD56+CD16- NK`),
  list(name = "CD56-CD16+ NK",    col = "#A6D68E", r0 = 0.56, r1 = 0.94, vals = cond_k$`CD56-CD16+ NK`)
)

bg_polys <- list(); bar_polys <- list()
pid_bg <- 0L; pid_bar <- 0L
for (tr in tracks_k) {
  vmax <- max(tr$vals, 1e-6)
  for (i in seq_len(n_ck)) {
    th_a <- th_edges[i] - 0.015
    th_b <- th_edges[i + 1L] + 0.015
    pid_bg <- pid_bg + 1L
    bg_polys[[pid_bg]] <- make_sector_poly(tr$r0, tr$r1, th_a, th_b) %>%
      mutate(id = paste0("bg_", pid_bg))
    frac_v <- max(0.10, tr$vals[i] / vmax)
    r_fill <- tr$r0 + (tr$r1 - tr$r0) * frac_v
    pid_bar <- pid_bar + 1L
    bar_polys[[pid_bar]] <- make_sector_poly(tr$r0, r_fill, th_a + 0.012, th_b - 0.012) %>%
      mutate(id = paste0("bar_", pid_bar), fill_col = tr$col)
  }
}
bg_df_k <- bind_rows(bg_polys)
bar_df_k <- bind_rows(bar_polys)

th_mids <- (th_edges[-length(th_edges)] + th_edges[-1]) / 2
lbl_k <- data.frame(
  cond = cond_k$condition,
  x = 1.98 * cos(th_mids),
  y = 1.98 * sin(th_mids),
  ang = (th_mids * 180 / pi) - 90
)

# Radial axis ticks along bottom edge y=0
tick_r <- c(0.56, 0.94, 1.00, 1.38, 1.44, 1.82)
tick_lbl <- c("0", sprintf("%.2f", max(cond_k$`CD56-CD16+ NK`)),
              "0", sprintf("%.2f", max(cond_k$`CD56+CD16- NK`)),
              "0", sprintf("%.2f", max(cond_k$`CNBP+ macrophage`)))
tick_df <- data.frame(x = -tick_r, lbl = tick_lbl)

pK <- ggplot() +
  geom_polygon(data = bg_df_k, aes(x = x, y = y, group = id), fill = "#F4F6F9", color = "#444444", linewidth = 0.42) +
  geom_polygon(data = bar_df_k, aes(x = x, y = y, group = id, fill = I(fill_col)), color = "#111111", linewidth = 0.42) +
  geom_text(data = lbl_k, aes(x = x, y = y, label = cond, angle = ang), size = 2.50, fontface = "bold", family = "serif") +
  geom_segment(data = tick_df, aes(x = x, xend = x, y = 0, yend = -0.045), linewidth = 0.45, color = "#222222") +
  geom_text(data = tick_df, aes(x = x, y = -0.10, label = lbl), size = 1.90, angle = 45, hjust = 1, fontface = "bold", family = "serif") +
  annotate("text", x = 0.08, y = 1.63, label = "CNBP+ macrophage", hjust = 0, size = 2.25, fontface = "bold", family = "serif") +
  annotate("text", x = 0.08, y = 1.19, label = "CD56+CD16- NK", hjust = 0, size = 2.25, fontface = "bold", family = "serif") +
  annotate("text", x = 0.08, y = 0.75, label = "CD56-CD16+ NK", hjust = 0, size = 2.25, fontface = "bold", family = "serif") +
  annotate("text", x = -1.18, y = -0.34, label = "Mean cell proportion", size = 2.25, fontface = "bold", family = "serif") +
  coord_fixed(xlim = c(-2.12, 1.12), ylim = c(-0.42, 2.12), clip = "off") +
  theme_void(base_family = "serif") +
  theme(plot.margin = margin(2, 2, 2, 2))

# ==============================================================================
# Panel L: Dual Sample-Level Spearman Scatter (CNBP+ Macrophage vs NK Subtypes)
# ==============================================================================
make_nk_corr <- function(ycol, ylab_txt) {
  ct <- suppressWarnings(cor.test(corr_nk$cnbp_prop, corr_nk[[ycol]], method = "spearman"))
  ann <- sprintf("R = %.2f, %s", as.numeric(ct$estimate), fmt_p_pub(ct$p.value))
  ggplot(corr_nk, aes(x = cnbp_prop, y = .data[[ycol]])) +
    geom_smooth(method = "lm", se = TRUE, color = "#555555", fill = "#D8D8D8", linewidth = 0.80, alpha = 0.55) +
    geom_point(size = 2.4, color = "#6C97BC", alpha = 0.72) +
    annotate("text", x = min(corr_nk$cnbp_prop), y = max(corr_nk[[ycol]]) * 1.06,
             label = ann, hjust = 0, size = 2.45, fontface = "bold.italic", family = "serif") +
    scale_y_continuous(limits = c(-0.002, max(corr_nk[[ycol]]) * 1.15)) +
    labs(x = expression(bold("CNBP"^"+" * " macrophage")), y = ylab_txt) +
    theme_paper4_pub(base_size = 7.5) +
    theme(plot.margin = margin(4, 4, 2, 4))
}

pL <- plot_grid(
  make_nk_corr("cd56pos_prop", expression(bold("CD56"^"+" * "CD16"^"-" * " NK"))),
  make_nk_corr("cd16pos_prop", expression(bold("CD56"^"-" * "CD16"^"+" * " NK"))),
  nrow = 1
)

# ==============================================================================
# Panel M: GSE89408 Bulk CD56+CD16- NK Horizontal Boxplot + Jitter
# ==============================================================================
df89$group <- factor(df89$group, levels = c("Healthy", "OA", "RA"))
p_m1 <- suppressWarnings(wilcox.test(CD56pos_NK ~ group, data = filter(df89, group %in% c("Healthy", "OA")))$p.value)
p_m2 <- suppressWarnings(wilcox.test(CD56pos_NK ~ group, data = filter(df89, group %in% c("OA", "RA")))$p.value)
xmax_m <- max(df89$CD56pos_NK); xmin_m <- min(df89$CD56pos_NK); dx_m <- xmax_m - xmin_m

pM <- ggplot(df89, aes(x = CD56pos_NK, y = group, color = group)) +
  geom_jitter(height = 0.22, size = 1.2, alpha = 0.74) +
  geom_boxplot(width = 0.48, outlier.shape = NA, fill = "white", alpha = 0.65, linewidth = 0.52, color = "#111111") +
  scale_color_manual(values = c("Healthy" = "#9EB3C8", "OA" = "#6C88B8", "RA" = "#4E9A51"), guide = "none") +
  annotate("segment", x = xmax_m + 0.05 * dx_m, xend = xmax_m + 0.09 * dx_m, y = 1, yend = 1, linewidth = 0.45) +
  annotate("segment", x = xmax_m + 0.05 * dx_m, xend = xmax_m + 0.09 * dx_m, y = 2, yend = 2, linewidth = 0.45) +
  annotate("segment", x = xmax_m + 0.09 * dx_m, xend = xmax_m + 0.09 * dx_m, y = 1, yend = 2, linewidth = 0.45) +
  annotate("text", x = xmax_m + 0.12 * dx_m, y = 1.5, label = fmt_p_pub(p_m1), hjust = 0, size = 2.25, fontface = "bold.italic", family = "serif") +
  annotate("segment", x = xmax_m + 0.35 * dx_m, xend = xmax_m + 0.39 * dx_m, y = 2, yend = 2, linewidth = 0.45) +
  annotate("segment", x = xmax_m + 0.35 * dx_m, xend = xmax_m + 0.39 * dx_m, y = 3, yend = 3, linewidth = 0.45) +
  annotate("segment", x = xmax_m + 0.39 * dx_m, xend = xmax_m + 0.39 * dx_m, y = 2, yend = 3, linewidth = 0.45) +
  annotate("text", x = xmax_m + 0.42 * dx_m, y = 2.5, label = fmt_p_pub(p_m2), hjust = 0, size = 2.25, fontface = "bold.italic", family = "serif") +
  scale_x_continuous(limits = c(xmin_m - 0.04 * dx_m, xmax_m + 0.72 * dx_m)) +
  labs(title = "GSE89408", x = expression(bold("CD56"^"+" * "CD16"^"-" * " NK")), y = NULL) +
  theme_paper4_pub(base_size = 7.5) +
  theme(plot.margin = margin(4, 4, 2, 4))

# ==============================================================================
# Panel N: GSE225731 CD56+CD16- NK Clinical Correlations (DAS28CRP & SJC28)
# ==============================================================================
make_nk_clin <- function(ind_name) {
  sub_d <- df225 %>% filter(is.finite(.data[[ind_name]]), is.finite(CD56pos_NK))
  row_s <- sp225 %>% filter(signature == "CD56+CD16- NK", indicator == ind_name)
  ann <- sprintf("R = %.2f, %s", row_s$rho[1], fmt_p_pub(row_s$p_value[1]))
  ggplot(sub_d, aes(x = CD56pos_NK, y = .data[[ind_name]])) +
    geom_point(size = 2.4, color = "#6C97BC", alpha = 0.72) +
    geom_smooth(method = "lm", se = TRUE, color = "#3B6EA5", fill = "#BDD7EE", linewidth = 0.90, alpha = 0.45) +
    annotate("text", x = min(sub_d$CD56pos_NK), y = max(sub_d[[ind_name]]) * 1.04,
             label = ann, hjust = 0, size = 2.35, fontface = "bold.italic", family = "serif") +
    labs(x = expression(bold("CD56"^"+" * "CD16"^"-" * " NK")), y = ind_name) +
    theme_paper4_pub(base_size = 7.4) +
    theme(plot.margin = margin(2, 4, 2, 4))
}

pN_hdr <- make_section_banner("GSE225731", "#FFFFFF", text_col = "black", font_size = 3.0)
pN <- plot_grid(pN_hdr, plot_grid(make_nk_clin("DAS28CRP"), make_nk_clin("SJC28"), nrow = 1), ncol = 1, rel_heights = c(0.11, 0.89))

# ==============================================================================
# Panel O: NATIVE CellChat::netVisual_bubble() with Gridlines & Red Highlighting
# ==============================================================================
tnk_sources <- c("CD56+CD16- NK", "CD56-CD16+ NK", "IL7R+ T", "PIK3R1+ T", "JUN+ T", "RGS10+ T")
cc_sub <- cc_all %>%
  filter(target == "CNBP+ macrophage", source %in% tnk_sources, pval <= 0.05)

must_keep <- cc_sub %>%
  filter(grepl("ANXA1|FPR3|TNFSF14|ICAM|HLA-|CD99|CD40LG|CCL|IL16|SEMA4D", interaction_name_2)) %>%
  group_by(interaction_name) %>% summarise(mp = max(prob), .groups = "drop") %>% arrange(desc(mp)) %>% pull(interaction_name)
top_all <- cc_sub %>%
  group_by(interaction_name) %>% summarise(mp = max(prob), .groups = "drop") %>% arrange(desc(mp)) %>% pull(interaction_name)
keep_lrs <- unique(c(head(must_keep, 15), head(top_all, 26)))[1:min(24, length(unique(c(must_keep, top_all))))]

pairLR_use <- data.frame(interaction_name = keep_lrs, stringsAsFactors = FALSE)
bub_res <- CellChat::netVisual_bubble(
  cellchat,
  sources.use = tnk_sources,
  targets.use = "CNBP+ macrophage",
  pairLR.use = pairLR_use,
  remove.isolate = FALSE,
  grid.on = TRUE,
  color.grid = "#D8D8D8",
  angle.x = 52,
  font.size = 6.2,
  dot.size.min = 1.6,
  dot.size.max = 3.4,
  return.data = TRUE
)

bub_df <- bub_res$communication %>%
  mutate(
    source_target = paste0(source, " -> CNBP+ macrophage"),
    source_target = factor(source_target, levels = paste0(tnk_sources, " -> CNBP+ macrophage")),
    lr_lbl = as.character(interaction_name_2),
    pval_bin = ifelse(pval <= 0.01, "p < 0.01", "0.01 < p < 0.05")
  )

# Highlight key LR pairs & key NK -> CNBP+ macrophage row in bold dark-red (matching Fig 7O)
lr_levels <- unique(bub_df$lr_lbl)
hi_lrs <- lr_levels[grepl("ANXA1 - FPR3|ANXA1 - FPR1|TNFSF14 - TNFRSF14|CD86 - CD28", lr_levels)]
lr_md <- setNames(
  ifelse(lr_levels %in% hi_lrs,
         paste0("<span style='color:#B2182B;'><b>", lr_levels, "</b></span>"),
         paste0("<span style='color:#000000;'><b>", lr_levels, "</b></span>")),
  lr_levels
)
row_levels <- levels(bub_df$source_target)
row_md <- setNames(
  ifelse(grepl("^CD56\\+CD16- NK", row_levels),
         paste0("<span style='color:#B2182B;'><b>", row_levels, "</b></span>"),
         paste0("<span style='color:#000000;'><b>", row_levels, "</b></span>")),
  row_levels
)

pO <- ggplot(bub_df, aes(x = lr_lbl, y = source_target, color = prob, size = pval_bin)) +
  geom_point(alpha = 0.94) +
  scale_color_gradientn(
    colours = c("#3B4CC0", "#67C2A5", "#FEE08B", "#D73027"),
    name = "Communication\nprobability"
  ) +
  scale_size_manual(values = c("0.01 < p < 0.05" = 2.2, "p < 0.01" = 3.8), name = "P value") +
  scale_x_discrete(limits = lr_levels, labels = lr_md) +
  scale_y_discrete(position = "right", labels = row_md) +
  labs(x = NULL, y = NULL) +
  theme_paper4_pub(base_size = 7.2) +
  theme(
    panel.grid.major = element_line(color = "#CCCCCC", linewidth = 0.42),
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.65),
    axis.line = element_blank(),
    axis.text.x = ggtext::element_markdown(angle = 52, hjust = 1, vjust = 1, family = "serif", size = 6.0),
    axis.text.y.right = ggtext::element_markdown(family = "serif", size = 6.5),
    legend.position = "right",
    legend.key.height = unit(0.26, "cm"),
    legend.key.width = unit(0.22, "cm"),
    legend.title = element_text(size = 6.2, face = "bold", family = "serif"),
    legend.text = element_text(size = 5.8, family = "serif"),
    plot.margin = margin(4, 4, 2, 4)
  )

# ==============================================================================
# Compose Full Figure 7 Matching Official Aspect Ratio & Exact 5-Row Architecture
# ==============================================================================
orig_dims <- get_png_dims(file.path(base_dir, "intake", "figures_official", "Fig7.png"))
fig_w <- 15.0
fig_h <- fig_w / orig_dims$aspect
cat(sprintf("Official Fig7.png: %dx%d (AR=%.4f) -> Replica canvas: %.2f x %.2f in\n",
            orig_dims$width, orig_dims$height, orig_dims$aspect, fig_w, fig_h))

tag_panel <- function(p, letter, x = 0.010, y = 0.988) {
  ggdraw(p) + draw_label(letter, x = x, y = y, hjust = 0, vjust = 1, fontface = "bold", fontfamily = "serif", size = 12.5)
}

row1 <- plot_grid(tag_panel(pA, "A"), tag_panel(pB, "B"), tag_panel(pC, "C"), nrow = 1, rel_widths = c(0.275, 0.205, 0.520))
row2 <- plot_grid(tag_panel(pD, "D"), tag_panel(pE, "E"), tag_panel(pF, "F"), tag_panel(pG, "G"), tag_panel(pH, "H"),
                  nrow = 1, rel_widths = c(0.22, 0.24, 0.14, 0.14, 0.26))
row3 <- plot_grid(tag_panel(pI, "I"), tag_panel(pJ, "J"), nrow = 1, rel_widths = c(0.23, 0.77))
row4 <- plot_grid(tag_panel(pK, "K"), tag_panel(pL, "L"), tag_panel(pM, "M"), nrow = 1, rel_widths = c(0.28, 0.42, 0.30))
row5 <- plot_grid(tag_panel(pN, "N"), tag_panel(pO, "O"), nrow = 1, rel_widths = c(0.37, 0.63))

fig7_final <- plot_grid(row1, row2, row3, row4, row5, ncol = 1, rel_heights = c(0.194, 0.256, 0.160, 0.196, 0.194)) +
  theme(plot.background = element_rect(fill = "white", color = NA))

save_fig_dual(fig7_final, file.path(base_dir, "review", "fig07_replica"), width_in = fig_w, height_in = fig_h, dpi = 300)
