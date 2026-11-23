#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Supplementary Figure 11 (Panels A–O, 15 Panels):
# Transcriptional Diversity of PB T/NK & PB NK Cells, ggh4x Grouped Receptor Heatmap,
# Synovial CD86/CD28 Axis & RGS10+ T Spatial Hotspot Distances.
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(Seurat)
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(ggridges)
  library(ggh4x)
  library(cowplot)
  library(scales)
  library(grid)
})

source("E:/research-wiki-env/sources/papers/pmc13169754/src/figures/_fig_common.R")
pal <- load_paper4_palette()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s2_dir <- file.path(base_dir, "runs", "step02_clustering_annotation")
s3_dir <- file.path(base_dir, "runs", "step03_proportion_roe")
s4_dir <- file.path(base_dir, "runs", "step04_aucell_gsea_roc")
s8_dir <- file.path(base_dir, "runs", "step08_spatial_spottedpy")

pb_tnk_umap <- read.csv(file.path(s2_dir, "pb_tnk_umap.csv"), stringsAsFactors = FALSE)
pb_tnk_deg  <- read.csv(file.path(s2_dir, "pb_tnk_deg.csv"), stringsAsFactors = FALSE)
pb_tnk_rds  <- readRDS(file.path(s2_dir, "pb_tnk.rds"))
pb_tnk_prop <- read.csv(file.path(s3_dir, "pb_tnk_proportions.csv"), stringsAsFactors = FALSE)
pb_tnk_roe  <- read.csv(file.path(s3_dir, "pb_tnk_roe.csv"), stringsAsFactors = FALSE)

pb_nk_umap  <- read.csv(file.path(s2_dir, "pb_nk_umap.csv"), stringsAsFactors = FALSE)
pb_nk_rds   <- readRDS(file.path(s2_dir, "pb_nk.rds"))
pb_nk_rec   <- read.csv(file.path(s4_dir, "pb_nk_receptor_heatmap.csv"), stringsAsFactors = FALSE)
pb_nk_roe   <- read.csv(file.path(s3_dir, "pb_nk_roe.csv"), stringsAsFactors = FALSE)

sy_mye_umap <- read.csv(file.path(s2_dir, "synovium_myeloid_umap.csv"), stringsAsFactors = FALSE)
sy_mye_auc  <- read.csv(file.path(s4_dir, "synovium_myeloid_aucell_scores.csv"), stringsAsFactors = FALSE)
sy_tnk_umap <- read.csv(file.path(s2_dir, "synovium_tnk_umap.csv"), stringsAsFactors = FALSE)
sy_tnk_auc  <- read.csv(file.path(s4_dir, "synovium_tnk_aucell_scores.csv"), stringsAsFactors = FALSE)
spot_dist   <- read.csv(file.path(s8_dir, "all_slides_spottedpy_distances.csv"), stringsAsFactors = FALSE)

cond_cols <- unlist(pal$conditions)
nk_cols   <- unlist(pal$nk_subtypes)
nk_lvls   <- c("CD56-CD16- NK", "CD56-CD16+ NK", "CD56+CD16- NK")
pb_tnk_lvls <- c("CCR7+ T", "IL7R+RGS10+ T", "PIK3R1+ T", "NK", "PPBP+ T", "EEF1G+ T", "SMC4+ T")
pb_tnk_cols <- c(
  "CCR7+ T" = "#D1BBD7", "IL7R+RGS10+ T" = "#F2A6A2", "PIK3R1+ T" = "#F6E79B",
  "NK" = "#9EC4E2", "PPBP+ T" = "#7CC47F", "EEF1G+ T" = "#3D7EA6", "SMC4+ T" = "#F08C3A"
)

ex_pbtnk <- GetAssayData(pb_tnk_rds, assay = "RNA", layer = "data")
ex_pbnk  <- GetAssayData(pb_nk_rds,  assay = "RNA", layer = "data")

# --- Hard Anti-Placeholder Assertions ---
assert_no_flat_violin(pb_tnk_umap, "subtype", "UMAP_1", "SFig11A_PB_TNK_UMAP", min_nonzero_groups = 6L)
assert_no_flat_violin(pb_nk_umap, "nk_subtype", "UMAP_1", "SFig11H_PB_NK_UMAP", min_nonzero_groups = 3L)

rec_w <- pb_nk_rec %>% dplyr::select(nk_subtype, gene, category, z_score) %>%
  mutate(gc = paste0(category, "_", gene)) %>%
  dplyr::select(nk_subtype, gc, z_score) %>%
  pivot_wider(names_from = gc, values_from = z_score, values_fill = 0)
rec_m <- as.matrix(rec_w[, -1, drop = FALSE]); rownames(rec_m) <- rec_w$nk_subtype
assert_heatmap_nonzero_variance(rec_m, "SFig11K_PB_NK_Receptor_Heatmap")

# ==============================================================================
# Panel A & B: PB T/NK Subtype & Condition UMAPs
# ==============================================================================
pb_tnk_umap$subtype <- factor(pb_tnk_umap$subtype, levels = pb_tnk_lvls)
pb_tnk_lbls <- setNames(paste0(pb_tnk_lvls, ": ", 0:6), pb_tnk_lvls)
cent_a <- pb_tnk_umap %>% group_by(subtype) %>%
  summarise(x = median(UMAP_1), y = median(UMAP_2), id = as.integer(first(subtype)) - 1L, .groups = "drop")

pA_base <- ggplot(pb_tnk_umap, aes(x = UMAP_1, y = UMAP_2, color = subtype)) +
  geom_point(size = 1.15, alpha = 0.85, stroke = 0) +
  geom_text(data = cent_a, aes(x = x, y = y, label = id), inherit.aes = FALSE, size = 2.6, fontface = "bold", color = "black") +
  scale_color_manual(values = pb_tnk_cols, labels = pb_tnk_lbls, name = NULL) +
  guides(color = guide_legend(ncol = 1, override.aes = list(size = 2.6, alpha = 1)))

pA <- add_umap_l_axes(pA_base, pb_tnk_umap$UMAP_1, pb_tnk_umap$UMAP_2, frac = 0.25, text_size = 2.2, tight = TRUE) +
  theme(legend.position = "right", legend.text = element_text(size = 5.8, face = "bold"),
        legend.key.height = unit(0.24, "cm"), plot.margin = margin(2, 2, 2, 2))

pb_conds <- intersect(c("Healthy", "AS", "JIA", "JIA+TNF", "RA", "TNF"), unique(pb_tnk_umap$condition))
pb_tnk_umap$condition <- factor(pb_tnk_umap$condition, levels = pb_conds)

pB_base <- ggplot(pb_tnk_umap, aes(x = UMAP_1, y = UMAP_2, color = condition)) +
  geom_point(size = 1.15, alpha = 0.82, stroke = 0) +
  scale_color_manual(values = cond_cols[pb_conds], name = NULL) +
  labs(title = "PB NK/T") +
  guides(color = guide_legend(ncol = 1, override.aes = list(size = 2.6, alpha = 1)))

pB <- add_umap_l_axes(pB_base, pb_tnk_umap$UMAP_1, pb_tnk_umap$UMAP_2, frac = 0.25, text_size = 2.2, tight = TRUE) +
  theme(plot.title = element_text(size = 7.6, face = "bold", hjust = 0.5),
        legend.position = "right", legend.text = element_text(size = 5.8, face = "bold"),
        legend.key.height = unit(0.24, "cm"), plot.margin = margin(2, 2, 2, 2))

# ==============================================================================
# Panel C: PB T/NK Marker DotPlot (#D3D3D3 -> #104E8B)
# ==============================================================================
picked_c <- character(0)
for (st in pb_tnk_lvls) {
  top_g <- pb_tnk_deg %>% filter(cluster == st, gene %in% rownames(ex_pbtnk), !(gene %in% picked_c)) %>%
    arrange(desc(avg_log2FC)) %>% pull(gene)
  picked_c <- c(picked_c, head(top_g, 4))
}
st_vec_c <- as.character(pb_tnk_rds$subtype)
dot_df_c <- bind_rows(lapply(picked_c, function(g) {
  v <- as.numeric(ex_pbtnk[g, ])
  df_g <- data.frame(subtype = st_vec_c, val = v) %>%
    group_by(subtype) %>% summarise(mean_expr = mean(val), pct_expr = 100 * mean(val > 0), .groups = "drop")
  sv <- sd(df_g$mean_expr)
  df_g$scaled_expr <- if (is.finite(sv) && sv > 1e-8) (df_g$mean_expr - mean(df_g$mean_expr)) / sv else 0
  df_g$gene <- g; df_g
})) %>%
  mutate(subtype = factor(subtype, levels = pb_tnk_lvls), gene = factor(gene, levels = picked_c),
         expr_disp = pmax(pmin(scaled_expr, 2.2), -1.0))

dot_w_c <- dot_df_c %>% dplyr::select(subtype, gene, scaled_expr) %>% pivot_wider(names_from = gene, values_from = scaled_expr, values_fill = 0)
dot_m_c <- as.matrix(dot_w_c[, -1, drop = FALSE]); rownames(dot_m_c) <- dot_w_c$subtype
assert_heatmap_nonzero_variance(dot_m_c, "SFig11C_PB_TNK_DotPlot")

pC <- ggplot(dot_df_c, aes(x = gene, y = subtype, size = pct_expr, color = expr_disp)) +
  geom_point(alpha = 0.92) +
  scale_color_gradient(low = "#D3D3D3", high = "#104E8B", name = "Average expression") +
  scale_size_continuous(range = c(0.8, 3.6), breaks = c(25, 50, 75), name = "Percent expressed") +
  labs(x = NULL, y = NULL) +
  theme_paper4_pub(base_size = 6.8) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.45), axis.line = element_blank(),
    axis.text.x = element_text(angle = 50, hjust = 1, size = 5.4, face = "bold"),
    axis.text.y = element_text(size = 6.0, face = "bold"),
    legend.position = "bottom", legend.box = "horizontal",
    legend.key.height = unit(0.18, "cm"), legend.key.width = unit(0.38, "cm"),
    legend.title = element_text(size = 5.8, face = "bold"), legend.text = element_text(size = 5.4),
    plot.margin = margin(2, 4, 1, 2)
  )

# ==============================================================================
# Panel D: PB T/NK 3-Gene Feature UMAPs (CD8B, CD4, NCAM1)
# ==============================================================================
for (g in c("CD8B", "CD4", "NCAM1")) pb_tnk_umap[[g]] <- as.numeric(ex_pbtnk[g, pb_tnk_umap$cell_id])
rust_grad <- c("#F3EFEA", "#E5B49A", "#CE744A", "#9E3B1C")
make_s11d_feat <- function(gcol, show_axes = FALSE) {
  d <- pb_tnk_umap %>% arrange(.data[[gcol]])
  p <- ggplot(d, aes(x = UMAP_1, y = UMAP_2, color = .data[[gcol]])) +
    geom_point(size = 1.0, alpha = 0.90, stroke = 0) +
    scale_color_gradientn(colours = rust_grad, name = NULL) +
    labs(title = gcol)
  if (show_axes) {
    p <- add_umap_l_axes(p, d$UMAP_1, d$UMAP_2, frac = 0.28, text_size = 2.0, tight = TRUE)
  } else {
    lims <- tight_umap_limits(d$UMAP_1, d$UMAP_2)
    p <- p + coord_cartesian(xlim = lims$xlim, ylim = lims$ylim) + theme_void()
  }
  p + theme(plot.title = element_text(size = 7.2, face = "bold", hjust = 0.5), legend.position = "none", plot.margin = margin(1, 1, 1, 1))
}
pD <- plot_grid(make_s11d_feat("CD8B", TRUE), make_s11d_feat("CD4", FALSE), make_s11d_feat("NCAM1", FALSE), nrow = 1)

# ==============================================================================
# Panel E: PB T/NK Stacked Condition Proportions (Area/Bar Flow)
# ==============================================================================
pb_tnk_prop_p <- pb_tnk_prop %>%
  mutate(subtype = factor(subtype, levels = pb_tnk_lvls),
         condition = factor(condition, levels = sort(unique(condition))))

pE <- ggplot(pb_tnk_prop_p, aes(x = condition, y = prop, fill = subtype)) +
  geom_col(width = 0.78, color = "white", linewidth = 0.25) +
  scale_fill_manual(values = pb_tnk_cols, name = NULL) +
  scale_y_continuous(position = "right", breaks = seq(0, 1, by = 0.25), labels = sprintf("%.2f", seq(0, 1, by = 0.25)), expand = c(0, 0)) +
  labs(x = NULL, y = NULL) +
  theme_paper4_pub(base_size = 6.8) +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1, size = 6.0, face = "bold"),
    axis.text.y.right = element_text(size = 6.0, face = "bold"),
    legend.position = "right", legend.text = element_text(size = 5.6, face = "bold"),
    legend.key.size = unit(0.24, "cm"), plot.margin = margin(2, 2, 2, 4)
  )

# ==============================================================================
# Panel F: PB T/NK Condition Ro/e Dot Plot
# ==============================================================================
pb_tnk_roe_p <- pb_tnk_roe %>%
  mutate(subtype = factor(subtype, levels = pb_tnk_lvls),
         condition = factor(condition, levels = pb_conds))

pF <- ggplot(pb_tnk_roe_p, aes(x = Ro_e, y = subtype, color = condition)) +
  geom_vline(xintercept = 1, linetype = "dashed", color = "#B8282B", linewidth = 0.50) +
  geom_point(size = 2.5, alpha = 0.90) +
  scale_color_manual(values = cond_cols[pb_conds], name = NULL) +
  labs(x = "R(o/e)", y = NULL) +
  theme_paper4_pub(base_size = 6.8) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.48), axis.line = element_blank(),
    axis.text = element_text(size = 6.0, face = "bold"),
    legend.position = "right", legend.text = element_text(size = 5.6, face = "bold"),
    legend.key.height = unit(0.24, "cm"), plot.margin = margin(2, 4, 2, 4)
  )

# ==============================================================================
# Panels G & H: PB NK Condition & Subtype UMAPs
# ==============================================================================
pb_nk_umap$condition  <- factor(pb_nk_umap$condition, levels = intersect(pb_conds, unique(pb_nk_umap$condition)))
pb_nk_umap$nk_subtype <- factor(pb_nk_umap$nk_subtype, levels = nk_lvls)

pG_base <- ggplot(pb_nk_umap, aes(x = UMAP_1, y = UMAP_2, color = condition)) +
  geom_point(size = 1.9, alpha = 0.88, stroke = 0) +
  scale_color_manual(values = cond_cols[levels(pb_nk_umap$condition)], name = NULL) +
  guides(color = guide_legend(ncol = 1, override.aes = list(size = 2.6, alpha = 1)))
pG <- add_umap_l_axes(pG_base, pb_nk_umap$UMAP_1, pb_nk_umap$UMAP_2, frac = 0.26, text_size = 2.1, tight = TRUE) +
  theme(legend.position = "right", legend.text = element_text(size = 5.6, face = "bold"),
        legend.key.height = unit(0.22, "cm"), plot.margin = margin(2, 2, 2, 2))

pH_base <- ggplot(pb_nk_umap, aes(x = UMAP_1, y = UMAP_2, color = nk_subtype)) +
  geom_point(size = 1.9, alpha = 0.88, stroke = 0) +
  scale_color_manual(values = nk_cols[nk_lvls], name = NULL) +
  guides(color = guide_legend(ncol = 1, override.aes = list(size = 2.6, alpha = 1)))
pH <- add_umap_l_axes(pH_base, pb_nk_umap$UMAP_1, pb_nk_umap$UMAP_2, frac = 0.26, text_size = 2.1, tight = TRUE) +
  theme(legend.position = "right", legend.text = element_text(size = 5.6, face = "bold"),
        legend.key.height = unit(0.24, "cm"), plot.margin = margin(2, 2, 2, 2))

# ==============================================================================
# Panel I & J: PB NK FCGR3A/NCAM1 Violins & Cytotoxic Effector Ridgelines
# ==============================================================================
nk_expr_df <- data.frame(
  nk_subtype = factor(as.character(pb_nk_rds$nk_subtype), levels = nk_lvls),
  t(as.matrix(ex_pbnk[c("FCGR3A", "NCAM1", "CTSW", "GNLY", "GZMA", "GZMB", "GZMH", "GZMK", "GZMM", "PRF1"), ])),
  check.names = FALSE
)

df_i <- nk_expr_df %>% dplyr::select(nk_subtype, FCGR3A, NCAM1) %>%
  pivot_longer(-nk_subtype, names_to = "gene", values_to = "expr") %>%
  mutate(gene = factor(gene, levels = c("FCGR3A", "NCAM1")))

pI <- ggplot(df_i, aes(x = expr, y = nk_subtype, fill = nk_subtype)) +
  geom_violin(scale = "width", alpha = 0.78, color = "#333333", linewidth = 0.25, trim = TRUE) +
  geom_boxplot(width = 0.16, fill = "white", color = "#222222", linewidth = 0.28, outlier.shape = NA) +
  scale_fill_manual(values = nk_cols[nk_lvls], guide = "none") +
  facet_wrap(~ gene, nrow = 1, scales = "free_x") +
  labs(x = "Expression", y = NULL) +
  theme_paper4_pub(base_size = 6.6) +
  theme(strip.background = element_blank(), strip.text = element_text(size = 6.6, face = "bold"),
        axis.text.y = element_text(size = 5.8, face = "bold"), axis.text.x = element_text(size = 5.6),
        plot.margin = margin(2, 3, 2, 2))

eff_genes <- c("CTSW", "GNLY", "GZMA", "GZMB", "GZMH", "GZMK", "GZMM", "PRF1")
df_j <- nk_expr_df %>% dplyr::select(nk_subtype, all_of(eff_genes)) %>%
  pivot_longer(-nk_subtype, names_to = "gene", values_to = "expr") %>%
  mutate(gene = factor(gene, levels = eff_genes))

pJ <- ggplot(df_j, aes(x = expr, y = nk_subtype, fill = nk_subtype)) +
  ggridges::geom_density_ridges(scale = 1.25, alpha = 0.80, color = "#333333", linewidth = 0.25) +
  scale_fill_manual(values = nk_cols[nk_lvls], guide = "none") +
  facet_wrap(~ gene, nrow = 1, scales = "free_x") +
  scale_x_continuous(breaks = pretty_breaks(n = 2)) +
  labs(x = "Expression", y = NULL) +
  theme_paper4_pub(base_size = 6.4) +
  theme(strip.background = element_blank(), strip.text = element_text(size = 6.0, face = "bold"),
        axis.text.y = element_text(size = 5.6, face = "bold"), axis.text.x = element_text(size = 5.2),
        panel.spacing.x = unit(0.08, "cm"), plot.margin = margin(2, 3, 2, 2))

# ==============================================================================
# Panel K: Native ggh4x::facet_grid2() Grouped PB NK Receptor Heatmap
# ==============================================================================
cat_lvls <- c("Immature", "Mature", "Activating", "Coreceptor", "Inhibitory_HLA", "Inhibitory_nonHLA")
cat_lbls <- c("Immature", "Mature", "Activating\nreceptor", "Coreceptor", "Inhibitory\n(HLA dep.)", "Inhibitory\n(HLA indep.)")
cat_strip_cols <- c("#B7D99C", "#F6D59B", "#F2B58F", "#9CC5E8", "#A5C77A", "#D9B8DC")

rec_p <- pb_nk_rec %>%
  mutate(
    nk_subtype = factor(nk_subtype, levels = nk_lvls),
    category = factor(category, levels = cat_lvls, labels = cat_lbls),
    z_disp = pmax(pmin(z_score, 1.2), -1.2)
  )

pK <- ggplot(rec_p, aes(x = gene, y = nk_subtype, fill = z_disp)) +
  geom_tile(color = "white", linewidth = 0.65) +
  scale_fill_gradientn(
    colours = pal$continuous_scales$nk_receptor_zscore,
    limits = c(-1.2, 1.2), breaks = c(-1, 0, 1), name = "Scale expression"
  ) +
  scale_y_discrete(position = "right") +
  ggh4x::facet_grid2(
    . ~ category, scales = "free_x", space = "free_x",
    strip = ggh4x::strip_themed(
      background_x = ggh4x::elem_list_rect(fill = cat_strip_cols, color = NA),
      text_x = ggh4x::elem_list_text(face = "bold", size = 6.2, color = "black")
    )
  ) +
  labs(x = NULL, y = NULL) +
  theme_paper4_pub(base_size = 6.8) +
  theme(
    axis.line = element_blank(), axis.ticks = element_blank(),
    axis.text.x = element_text(angle = 90, hjust = 1, vjust = 0.5, size = 5.8, face = "bold"),
    axis.text.y.right = element_text(size = 6.2, face = "bold"),
    panel.spacing.x = unit(0.14, "cm"),
    legend.position = "right",
    legend.key.height = unit(0.32, "cm"), legend.key.width = unit(0.18, "cm"),
    legend.title = element_text(size = 6.0, face = "bold"), legend.text = element_text(size = 5.6),
    plot.margin = margin(2, 4, 2, 4)
  )

# ==============================================================================
# Panel L: PB NK Condition Ro/e Line + Shape Plot
# ==============================================================================
nk_roe_p <- pb_nk_roe %>%
  mutate(subtype = factor(subtype, levels = nk_lvls),
         condition = factor(condition, levels = sort(unique(condition))))
chisq_l <- unique(nk_roe_p$global_chisq_p)[1]

pL <- ggplot(nk_roe_p, aes(x = condition, y = Ro_e, color = subtype, shape = subtype, group = subtype)) +
  geom_line(linewidth = 0.55) +
  geom_point(size = 2.4) +
  scale_color_manual(values = nk_cols[nk_lvls], guide = "none") +
  scale_shape_manual(values = c(15, 16, 17), guide = "none") +
  annotate("text", x = (length(levels(nk_roe_p$condition)) + 1) / 2, y = max(nk_roe_p$Ro_e, na.rm = TRUE) * 1.07,
           label = fmt_p_pub(chisq_l), size = 2.4, fontface = "bold") +
  scale_y_continuous(limits = c(0, max(nk_roe_p$Ro_e, na.rm = TRUE) * 1.15), breaks = pretty_breaks(n = 4)) +
  labs(x = NULL, y = "Roe") +
  theme_paper4_pub(base_size = 6.8) +
  theme(panel.border = element_rect(color = "black", fill = NA, linewidth = 0.48), axis.line = element_blank(),
        axis.text.x = element_text(angle = 45, hjust = 1, size = 6.0, face = "bold"), plot.margin = margin(2, 4, 2, 4))

# ==============================================================================
# Panels M & N: Synovial CD86 (Myeloid) & CD28 (T/NK) Feature UMAPs & DotPlots
# ==============================================================================
m_cd86 <- sy_mye_umap %>% inner_join(sy_mye_auc %>% dplyr::select(cell_id, CD86), by = "cell_id") %>% arrange(CD86)
m_cd28 <- sy_tnk_umap %>% inner_join(sy_tnk_auc %>% dplyr::select(cell_id, CD28), by = "cell_id") %>% arrange(CD28)

make_cd_umap <- function(df, gcol) {
  p <- ggplot(df, aes(x = UMAP_1, y = UMAP_2, color = .data[[gcol]])) +
    geom_point(size = 1.65, alpha = 0.90, stroke = 0) +
    scale_color_gradientn(colours = c("#A5C4D4", "#DCE7EE", "#F09B8C", "#C82D26"), name = NULL) +
    labs(title = gcol)
  add_umap_l_axes(p, df$UMAP_1, df$UMAP_2, frac = 0.26, text_size = 2.1, tight = TRUE, q_low = 0.02, q_high = 0.985) +
    theme(plot.title = element_text(size = 7.4, face = "bold", hjust = 0.5),
          legend.position = "right", legend.key.height = unit(0.55, "cm"), legend.key.width = unit(0.18, "cm"),
          legend.text = element_text(size = 5.6), plot.margin = margin(2, 2, 2, 2))
}
pM <- plot_grid(make_cd_umap(m_cd86, "CD86"), make_cd_umap(m_cd28, "CD28"), nrow = 1)

make_single_dot <- function(df, st_lvls, gcol) {
  d_sum <- df %>%
    filter(subtype %in% st_lvls) %>%
    group_by(subtype) %>%
    summarise(mean_expr = mean(.data[[gcol]], na.rm = TRUE), pct_expr = 100 * mean(.data[[gcol]] > 0, na.rm = TRUE), .groups = "drop") %>%
    mutate(subtype = factor(subtype, levels = st_lvls), gene = gcol)
  ggplot(d_sum, aes(x = gene, y = subtype, size = pct_expr, fill = mean_expr)) +
    geom_point(shape = 21, color = "#222222", stroke = 0.45) +
    scale_fill_gradient(low = "#F0F9FF", high = "#6C8CC3", name = "Average expression") +
    scale_size_continuous(range = c(1.5, 4.8), breaks = pretty_breaks(n = 3), name = "Percent expressed") +
    labs(x = NULL, y = NULL) +
    theme_paper4_pub(base_size = 6.6) +
    theme(axis.text.y = element_text(size = 5.8, face = "bold"), axis.text.x = element_text(angle = 45, hjust = 1, size = 6.4, face = "bold"),
          legend.position = "right", legend.key.height = unit(0.24, "cm"), legend.key.width = unit(0.20, "cm"),
          legend.title = element_text(size = 5.6, face = "bold"), legend.text = element_text(size = 5.4),
          plot.margin = margin(2, 2, 2, 2))
}
pN <- plot_grid(
  make_single_dot(sy_mye_auc, names(pal$synovium_myeloid_subtypes), "CD86"),
  make_single_dot(sy_tnk_auc, names(pal$synovium_tnk_subtypes), "CD28"),
  nrow = 1, rel_widths = c(1.15, 0.85)
)

# ==============================================================================
# Panel O: RGS10+ T SpottedPy Hotspot Distance Boxplots + SDY2213 Exclusion
# ==============================================================================
sp_rgs <- spot_dist %>%
  filter(primary_variable %in% c("CNBP_macrophage_hot", "CNBP_macrophage_cold"),
         comparison_variable == "RGS10_T_hot", is.finite(min_distance)) %>%
  mutate(spot_grp = factor(ifelse(primary_variable == "CNBP_macrophage_hot", "CNBP+ macrophage hotspots", "CNBP+ macrophage coldspots"),
                           levels = c("CNBP+ macrophage hotspots", "CNBP+ macrophage coldspots")))
assert_no_flat_violin(sp_rgs, "spot_grp", "min_distance", "SFig11O_RGS10_Dist", min_nonzero_groups = 1L)
spot_hc_cols <- c("CNBP+ macrophage hotspots" = "#F4C76E", "CNBP+ macrophage coldspots" = "#8FD0B9")

make_rgs_box <- function(slide_id, show_ylab = FALSE) {
  d <- filter(sp_rgs, sample == slide_id)
  pv <- suppressWarnings(wilcox.test(min_distance ~ spot_grp, data = d)$p.value)
  ymax_v <- max(d$min_distance, na.rm = TRUE)
  ggplot(d, aes(x = spot_grp, y = min_distance, fill = spot_grp)) +
    geom_boxplot(width = 0.56, color = "#222222", linewidth = 0.36, outlier.shape = NA) +
    scale_fill_manual(values = spot_hc_cols, guide = "none") +
    annotate("text", x = 1.5, y = ymax_v * 1.09, label = fmt_p_pub(pv), size = 2.3, fontface = "bold") +
    scale_y_continuous(limits = c(0, ymax_v * 1.20), breaks = pretty_breaks(n = 3)) +
    labs(title = slide_id, x = NULL, y = if (show_ylab) "Distance" else NULL) +
    theme_paper4_pub(base_size = 6.8) +
    theme(panel.border = element_rect(color = "black", fill = NA, linewidth = 0.45), axis.line = element_blank(),
          axis.text.x = element_blank(), axis.ticks.x = element_blank(),
          plot.title = element_text(size = 7.2, face = "bold", hjust = 0.5, margin = margin(b = 1)),
          plot.margin = margin(2, 4, 2, 4))
}

pO_excl <- make_exclusion_slot("RA3A, RA3B, RA6A, RA6B (RGS10+ T Distance)", "excluded_external_cohort (SDY2213)",
                               c("ImmPort SDY2213 RA slides omitted under P1 boundary.", "Real SpottedPy distances shown left for GSM7146857 & GSM7146858."))
pO_leg <- ggplot() +
  annotate("rect", xmin = 0.04, xmax = 0.14, ymin = 0.58, ymax = 0.72, fill = spot_hc_cols["CNBP+ macrophage hotspots"], color = NA) +
  annotate("text", x = 0.18, y = 0.65, label = "CNBP+ macrophage hotspots", hjust = 0, size = 2.4, fontface = "bold") +
  annotate("rect", xmin = 0.04, xmax = 0.14, ymin = 0.30, ymax = 0.44, fill = spot_hc_cols["CNBP+ macrophage coldspots"], color = NA) +
  annotate("text", x = 0.18, y = 0.37, label = "CNBP+ macrophage coldspots", hjust = 0, size = 2.4, fontface = "bold") +
  coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) + theme_void()

pO <- plot_grid(make_rgs_box("GSM7146857", TRUE), make_rgs_box("GSM7146858", FALSE), pO_excl, pO_leg,
                nrow = 1, rel_widths = c(0.18, 0.17, 0.43, 0.22))

# ==============================================================================
# Compose Full Supp Figure 11 Matching Cropped Official Aspect Ratio (Panels A–O)
# ==============================================================================
orig_dims <- get_png_dims(file.path(base_dir, "intake", "figures_official", "SFig11.png"))
fig_w <- 14.5
fig_h <- fig_w / orig_dims$aspect
cat(sprintf("Official SFig11.png: %dx%d (AR=%.4f) -> Replica canvas: %.2f x %.2f in\n",
            orig_dims$width, orig_dims$height, orig_dims$aspect, fig_w, fig_h))

tag_panel <- function(p, letter, x = 0.008, y = 0.988) {
  ggdraw(p) + draw_label(letter, x = x, y = y, hjust = 0, vjust = 1, fontface = "bold", size = 11)
}

row1 <- plot_grid(tag_panel(pA, "A"), tag_panel(pB, "B"), tag_panel(pC, "C"), nrow = 1, rel_widths = c(0.26, 0.24, 0.50))
row2 <- plot_grid(tag_panel(pD, "D"), tag_panel(pE, "E"), tag_panel(pF, "F"), nrow = 1, rel_widths = c(0.32, 0.30, 0.38))
row3 <- plot_grid(tag_panel(pG, "G"), tag_panel(pH, "H"), tag_panel(pI, "I"), tag_panel(pJ, "J"), nrow = 1, rel_widths = c(0.22, 0.22, 0.22, 0.34))
row4 <- tag_panel(pK, "K")
row5 <- plot_grid(tag_panel(pL, "L"), tag_panel(pM, "M"), tag_panel(pN, "N"), nrow = 1, rel_widths = c(0.24, 0.34, 0.42))
row6 <- tag_panel(pO, "O")

sfig11_final <- plot_grid(row1, row2, row3, row4, row5, row6, ncol = 1,
                          rel_heights = c(0.18, 0.16, 0.19, 0.15, 0.20, 0.12)) +
  theme(plot.background = element_rect(fill = "white", color = NA))

save_fig_dual(sfig11_final, file.path(base_dir, "review", "sfig11_replica"), width_in = fig_w, height_in = fig_h, dpi = 300)
