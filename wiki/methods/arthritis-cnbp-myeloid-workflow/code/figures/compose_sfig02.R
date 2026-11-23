#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Supplementary Figure 2 (Panels A–H):
# Single-Cell Atlas of Peripheral Blood and Synovial Tissue in Arthritis.
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(Seurat)
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(patchwork)
  library(cowplot)
  library(ggrepel)
  library(ape)
  library(scales)
  library(grid)
})

source("E:/research-wiki-env/sources/papers/pmc13169754/src/figures/_fig_common.R")
pal <- load_paper4_palette()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s1_dir <- file.path(base_dir, "runs", "step01_qc_harmony")
s2_dir <- file.path(base_dir, "runs", "step02_clustering_annotation")

pb_df <- read.csv(file.path(s1_dir, "pb_atlas_umap.csv"), stringsAsFactors = FALSE)
syno_df <- read.csv(file.path(s1_dir, "synovium_atlas_umap.csv"), stringsAsFactors = FALSE)
pb_deg <- read.csv(file.path(s2_dir, "pb_major_deg.csv"), stringsAsFactors = FALSE)
pb_mye_umap <- read.csv(file.path(s2_dir, "pb_myeloid_umap.csv"), stringsAsFactors = FALSE)
pb_mye_deg <- read.csv(file.path(s2_dir, "pb_myeloid_deg.csv"), stringsAsFactors = FALSE)
pb_sim <- read.csv(file.path(s2_dir, "pb_myeloid_similarity_dist.csv"), row.names = 1, check.names = FALSE)
pb_mye_rds <- readRDS(file.path(s2_dir, "pb_myeloid.rds"))

cond_cols <- unlist(pal$conditions)
lin_cols <- unlist(pal$major_lineages)
pb_st_levels <- names(pal$pb_myeloid_subtypes)
pb_st_cols <- unlist(pal$pb_myeloid_subtypes)

# --- Hard Anti-Placeholder Assertions ---
assert_no_flat_violin(pb_df, "condition", "UMAP_1", "SFig2A_PB_UMAP", min_nonzero_groups = 5L)
assert_no_flat_violin(pb_mye_umap, "subtype", "UMAP_1", "SFig2E_PB_Myeloid_UMAP", min_nonzero_groups = 8L)

# ==============================================================================
# Panel A: PB Condition UMAP (Tight Framing + L-Arrows)
# ==============================================================================
pb_conds <- intersect(c("Healthy", "AS", "JIA", "JIA+TNF", "RA", "TNF"), unique(pb_df$condition))
pb_df$condition <- factor(pb_df$condition, levels = pb_conds)

pA_base <- ggplot(pb_df, aes(x = UMAP_1, y = UMAP_2, color = condition)) +
  geom_point(size = 1.35, alpha = 0.85, stroke = 0) +
  scale_color_manual(values = cond_cols[pb_conds], name = NULL) +
  labs(title = "PB") +
  guides(color = guide_legend(ncol = 1, override.aes = list(size = 3.0, alpha = 1)))

pA <- add_umap_l_axes(pA_base, pb_df$UMAP_1, pb_df$UMAP_2, frac = 0.24, text_size = 2.6, tight = TRUE) +
  theme(
    plot.title = element_text(size = 8.6, face = "bold", hjust = 0.5),
    legend.position = "right",
    legend.text = element_text(size = 7.0, face = "bold"),
    legend.key.height = unit(0.32, "cm"),
    plot.margin = margin(2, 2, 2, 4)
  )

# ==============================================================================
# Panel B: PB 2x2 Canonical Lineage Marker Feature UMAPs (CD3D, CD27, CD79A, CD14)
# ==============================================================================
make_feat_mini <- function(df, gene_col, cols_grad, pt_sz = 1.15, show_axes = FALSE, show_leg = FALSE, leg_title = NULL) {
  d <- df %>% arrange(.data[[gene_col]])
  p <- ggplot(d, aes(x = UMAP_1, y = UMAP_2, color = .data[[gene_col]])) +
    geom_point(size = pt_sz, alpha = 0.90, stroke = 0) +
    scale_color_gradientn(colours = cols_grad, name = leg_title) +
    labs(title = gene_col)
  if (show_axes) {
    p <- add_umap_l_axes(p, d$UMAP_1, d$UMAP_2, frac = 0.28, text_size = 2.2, tight = TRUE)
  } else {
    lims <- tight_umap_limits(d$UMAP_1, d$UMAP_2)
    p <- p + coord_cartesian(xlim = lims$xlim, ylim = lims$ylim) + theme_void()
  }
  p + theme(
    plot.title = element_text(size = 7.4, face = "bold", hjust = 0.5, margin = margin(b = 1)),
    legend.position = if (show_leg) "right" else "none",
    legend.key.height = unit(0.45, "cm"),
    legend.key.width = unit(0.18, "cm"),
    legend.title = element_text(size = 6.2, face = "bold"),
    legend.text = element_text(size = 5.8),
    plot.margin = margin(1, 2, 1, 2)
  )
}

pb_green <- c("#EAECE6", "#C2DFAA", "#78B85C", "#3D7A2E")
pB_grid <- plot_grid(
  make_feat_mini(pb_df, "CD3D", pb_green, 1.15, FALSE, FALSE),
  make_feat_mini(pb_df, "CD27", pb_green, 1.15, FALSE, TRUE),
  make_feat_mini(pb_df, "CD79A", pb_green, 1.15, TRUE, FALSE),
  make_feat_mini(pb_df, "CD14", pb_green, 1.15, FALSE, FALSE),
  nrow = 2, ncol = 2
)
pB <- plot_grid(ggdraw() + draw_label("PB", fontface = "bold", size = 8.6), pB_grid, ncol = 1, rel_heights = c(0.08, 0.92))

# ==============================================================================
# Panel C: PB Multi-Cluster DEG Manhattan Scatter (jjVolcano style)
# ==============================================================================
deg_ord_c <- intersect(c("T/NK", "Myeloid", "B", "Other"), unique(pb_deg$cluster))
deg_c <- pb_deg %>%
  filter(cluster %in% deg_ord_c, avg_log2FC > 0.1) %>%
  mutate(cluster = factor(cluster, levels = deg_ord_c)) %>%
  group_by(cluster) %>%
  arrange(desc(avg_log2FC), .by_group = TRUE) %>%
  mutate(rank_cl = row_number(), is_top5 = ifelse(rank_cl <= 5, "Top5", "No top"), x_base = as.numeric(cluster)) %>%
  ungroup()

set.seed(42)
fc_cap_c <- as.numeric(quantile(deg_c$avg_log2FC, 0.992, na.rm = TRUE))
deg_c_bg <- deg_c %>% filter(is_top5 == "No top") %>% group_by(cluster) %>% slice_sample(n = 600, replace = FALSE) %>% ungroup()
deg_c_top <- deg_c %>% filter(is_top5 == "Top5")
deg_c_plot <- bind_rows(deg_c_bg, deg_c_top) %>%
  mutate(fc_disp = pmin(avg_log2FC, fc_cap_c), x_jit = x_base + runif(n(), -0.35, 0.35))
deg_c_top_pts <- filter(deg_c_plot, is_top5 == "Top5")
ymax_c <- max(deg_c_plot$fc_disp, na.rm = TRUE)
tile_c <- data.frame(cluster = factor(deg_ord_c, levels = deg_ord_c), x = seq_along(deg_ord_c))

pC <- ggplot(deg_c_plot, aes(x = x_jit, y = fc_disp)) +
  geom_point(data = filter(deg_c_plot, is_top5 == "No top"), aes(color = "No top"), size = 0.85, alpha = 0.48) +
  geom_point(data = deg_c_top_pts, aes(color = "Top5"), size = 1.85, alpha = 0.96) +
  geom_text_repel(
    data = deg_c_top_pts, aes(label = gene),
    size = 2.15, fontface = "bold", color = "black",
    ylim = c(ymax_c * 0.20, ymax_c * 1.15),
    max.overlaps = Inf, box.padding = 0.28, point.padding = 0.14, force = 4.5, force_pull = 0.4,
    segment.color = "#555555", segment.size = 0.25, seed = 42
  ) +
  geom_tile(data = tile_c, aes(x = x, y = -ymax_c * 0.06, fill = cluster),
            width = 0.92, height = ymax_c * 0.09, color = "#333333", linewidth = 0.25, inherit.aes = FALSE, show.legend = FALSE) +
  geom_text(data = tile_c, aes(x = x, y = -ymax_c * 0.06, label = cluster),
            size = 2.5, fontface = "bold", color = "black", inherit.aes = FALSE) +
  scale_color_manual(values = c("No top" = "#6B95CC", "Top5" = "#A63A4B"), name = NULL) +
  scale_fill_manual(values = lin_cols[deg_ord_c]) +
  scale_y_continuous(limits = c(-ymax_c * 0.12, ymax_c * 1.16), breaks = pretty_breaks(n = 4), expand = c(0, 0)) +
  scale_x_continuous(limits = c(0.45, length(deg_ord_c) + 0.55), expand = c(0, 0)) +
  labs(title = "PB", x = NULL, y = "Average log2 (fold change)") +
  theme_paper4_pub(base_size = 7.8) +
  theme(
    axis.text.x = element_blank(), axis.ticks.x = element_blank(), axis.line.x = element_blank(),
    legend.position = c(0.75, 0.95), legend.direction = "horizontal",
    legend.text = element_text(size = 7.2, face = "bold"),
    plot.margin = margin(2, 4, 2, 4)
  ) +
  guides(color = guide_legend(override.aes = list(shape = 1, size = 3.0, stroke = 1.15, alpha = 1)))

# ==============================================================================
# Panel D: Synovium 2x3 Canonical Lineage Marker Feature UMAPs (Red Gradient)
# ==============================================================================
syno_red <- c("#EFEBEB", "#E0A49E", "#C45B54", "#8F1D22")
pD_grid <- plot_grid(
  make_feat_mini(syno_df, "IL7R", syno_red, 1.10, FALSE, TRUE, "Expression") + theme(legend.position = "left"),
  make_feat_mini(syno_df, "CD14", syno_red, 1.10, FALSE, FALSE),
  make_feat_mini(syno_df, "MCAM", syno_red, 1.10, FALSE, FALSE),
  make_feat_mini(syno_df, "CD79A", syno_red, 1.10, TRUE, FALSE),
  make_feat_mini(syno_df, "FLT1", syno_red, 1.10, FALSE, FALSE),
  make_feat_mini(syno_df, "PDGFRA", syno_red, 1.10, FALSE, FALSE),
  nrow = 2, ncol = 3, rel_widths = c(1.22, 1, 1)
)
pD <- plot_grid(ggdraw() + draw_label("Synovium", fontface = "bold", size = 8.6), pD_grid, ncol = 1, rel_heights = c(0.08, 0.92))

# ==============================================================================
# Panel E: PB Myeloid Condition UMAP (Tight Framing + Larger Dots)
# ==============================================================================
pb_mye_conds <- intersect(c("Healthy", "AS", "JIA", "JIA+TNF", "RA", "TNF"), unique(pb_mye_umap$condition))
pb_mye_umap$condition <- factor(pb_mye_umap$condition, levels = pb_mye_conds)

pE_base <- ggplot(pb_mye_umap, aes(x = UMAP_1, y = UMAP_2, color = condition)) +
  geom_point(size = 2.0, alpha = 0.88, stroke = 0) +
  scale_color_manual(values = cond_cols[pb_mye_conds], name = NULL) +
  labs(title = "PB myeloid") +
  guides(color = guide_legend(ncol = 1, override.aes = list(size = 3.0, alpha = 1)))

pE <- add_umap_l_axes(pE_base, pb_mye_umap$UMAP_1, pb_mye_umap$UMAP_2, frac = 0.25, text_size = 2.5, tight = TRUE) +
  theme(
    plot.title = element_text(size = 8.6, face = "bold", hjust = 0.5),
    legend.position = "right",
    legend.text = element_text(size = 7.0, face = "bold"),
    legend.key.height = unit(0.32, "cm"),
    plot.margin = margin(2, 2, 2, 2)
  )

# ==============================================================================
# Panel F: PB Myeloid S100A8 & BATF3 Feature UMAPs (Blue Gradient)
# ==============================================================================
ex_pbm <- GetAssayData(pb_mye_rds, assay = "RNA", layer = "data")
pb_mye_umap$S100A8 <- as.numeric(ex_pbm["S100A8", pb_mye_umap$cell_id])
pb_mye_umap$BATF3  <- as.numeric(ex_pbm["BATF3",  pb_mye_umap$cell_id])
pb_blue <- c("#EDF2F7", "#A9C8E4", "#5F92C4", "#2B5B94")

pF_top <- make_feat_mini(pb_mye_umap, "S100A8", pb_blue, 1.85, FALSE, TRUE, "Expression")
pF_bot <- make_feat_mini(pb_mye_umap, "BATF3",  pb_blue, 1.85, TRUE,  TRUE, "Expression")
pF <- plot_grid(pF_top, pF_bot, ncol = 1, rel_heights = c(1, 1))

# ==============================================================================
# Panel G: PB Myeloid Unrooted Radial Hierarchical Similarity Tree
# ==============================================================================
hc_g <- stats::hclust(stats::as.dist(as.matrix(pb_sim)), method = "average")
phylo_g <- ape::as.phylo(hc_g)
tmp_pdf <- file.path("E:/research-wiki-env/tmp", "tmp_s2g_tree.pdf")
grDevices::pdf(tmp_pdf)
ape::plot.phylo(phylo_g, type = "unrooted", show.tip.label = FALSE)
lp <- get("last_plot.phylo", envir = ape::.PlotPhyloEnv)
grDevices::dev.off()
unlink(tmp_pdf)

nodes_g <- data.frame(
  node = seq_along(lp$xx), x = lp$xx, y = lp$yy,
  is_tip = seq_along(lp$xx) <= length(phylo_g$tip.label),
  label = c(phylo_g$tip.label, rep(NA_character_, length(lp$xx) - length(phylo_g$tip.label))),
  stringsAsFactors = FALSE
) %>%
  mutate(
    clade = case_when(
      grepl("dendritic", label, ignore.case = TRUE) ~ "DC",
      grepl("FCGR3A", label, ignore.case = TRUE) ~ "Non-classical monocyte",
      !is.na(label) ~ "Classical monocyte",
      TRUE ~ "Internal"
    )
  )
edges_g <- data.frame(
  x = lp$xx[phylo_g$edge[, 1]], y = lp$yy[phylo_g$edge[, 1]],
  xend = lp$xx[phylo_g$edge[, 2]], yend = lp$yy[phylo_g$edge[, 2]]
)
tip_g <- filter(nodes_g, is_tip)
clade_cols_g <- c("DC" = "#F0A5B2", "Classical monocyte" = "#8EC1E8", "Non-classical monocyte" = "#7DA63B")
xr_g <- range(nodes_g$x); yr_g <- range(nodes_g$y)

pG <- ggplot() +
  geom_segment(data = edges_g, aes(x = x, y = y, xend = xend, yend = yend), color = "#222222", linewidth = 0.7) +
  geom_point(data = tip_g, aes(x = x, y = y, color = clade), size = 3.5) +
  geom_text_repel(
    data = tip_g, aes(x = x, y = y, label = label, color = clade),
    size = 2.25, fontface = "bold", show.legend = FALSE,
    box.padding = 0.48, point.padding = 0.25, force = 4.0, max.overlaps = Inf,
    segment.color = "#888888", segment.size = 0.25, seed = 42
  ) +
  scale_color_manual(values = clade_cols_g, name = NULL) +
  coord_cartesian(xlim = c(xr_g[1] - 0.70 * diff(xr_g), xr_g[2] + 0.70 * diff(xr_g)),
                  ylim = c(yr_g[1] - 0.55 * diff(yr_g), yr_g[2] + 0.45 * diff(yr_g)), clip = "off") +
  theme_void() +
  theme(
    legend.position = c(0.24, 0.10),
    legend.text = element_text(size = 6.8, face = "bold"),
    legend.key.height = unit(0.28, "cm"),
    plot.margin = margin(4, 4, 4, 4)
  )

# ==============================================================================
# Panel H: PB Myeloid Marker DotPlot (Seurat::DotPlot #D3D3D3 -> #104E8B + Dividers)
# ==============================================================================
# Select 3 top real markers per PB myeloid subtype (guaranteeing subtype defining genes when expressed)
def_genes_pb <- c("OAZ1", "S100A10", "FCGR3A", "CNBP", "RNASEK", "CXCR2", "ALDH2", "S100P", "CCDC50", "BANK1")
names(def_genes_pb) <- pb_st_levels
picked_genes_h <- character(0)
block_ends_h <- numeric(0)

for (st in pb_st_levels) {
  dg <- def_genes_pb[[st]]
  top_st <- pb_mye_deg %>%
    filter(cluster == st, gene %in% rownames(ex_pbm), !(gene %in% picked_genes_h)) %>%
    arrange(desc(avg_log2FC)) %>%
    pull(gene)
  cand <- unique(c(if (dg %in% rownames(ex_pbm) && !(dg %in% picked_genes_h)) dg else character(0), top_st))
  sel <- head(cand, 3)
  picked_genes_h <- c(picked_genes_h, sel)
  block_ends_h <- c(block_ends_h, length(picked_genes_h))
}

dot_rows_h <- list()
st_vec <- as.character(pb_mye_rds$subtype)
for (g in picked_genes_h) {
  v <- as.numeric(ex_pbm[g, ])
  df_g <- data.frame(subtype = st_vec, val = v) %>%
    group_by(subtype) %>%
    summarise(mean_expr = mean(val), pct_expr = 100 * mean(val > 0), .groups = "drop")
  sv <- sd(df_g$mean_expr)
  df_g$scaled_expr <- if (is.finite(sv) && sv > 1e-8) (df_g$mean_expr - mean(df_g$mean_expr)) / sv else 0
  df_g$gene <- g
  dot_rows_h[[g]] <- df_g
}
dot_df_h <- bind_rows(dot_rows_h) %>%
  mutate(
    subtype = factor(subtype, levels = pb_st_levels),
    gene = factor(gene, levels = picked_genes_h),
    expr_disp = pmax(pmin(scaled_expr, 2.2), -1.2)
  )

# Assert non-zero variance in DotPlot expression matrix
dot_wide_h <- dot_df_h %>% dplyr::select(subtype, gene, scaled_expr) %>% pivot_wider(names_from = gene, values_from = scaled_expr, values_fill = 0)
dot_mat_h <- as.matrix(dot_wide_h[, -1, drop = FALSE]); rownames(dot_mat_h) <- dot_wide_h$subtype
assert_heatmap_nonzero_variance(dot_mat_h, "SFig2H_PB_Myeloid_DotPlot")

vlines_h <- block_ends_h[-length(block_ends_h)] + 0.5

pH <- ggplot(dot_df_h, aes(x = gene, y = subtype, size = pct_expr, color = expr_disp)) +
  geom_vline(xintercept = vlines_h, linetype = "dashed", color = "#777777", linewidth = 0.30) +
  geom_point(alpha = 0.92) +
  scale_color_gradient(low = "#D3D3D3", high = "#104E8B", name = "Average expression") +
  scale_size_continuous(range = c(0.9, 4.2), breaks = c(25, 50, 75, 100), name = "Percent expressed") +
  labs(x = NULL, y = NULL) +
  theme_paper4_pub(base_size = 7.3) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.55),
    axis.line = element_blank(),
    axis.text.x = element_text(angle = 50, hjust = 1, size = 6.1, face = "bold"),
    axis.text.y = element_text(size = 6.8, face = "bold"),
    legend.position = "bottom",
    legend.box = "horizontal",
    legend.key.height = unit(0.24, "cm"),
    legend.key.width = unit(0.45, "cm"),
    legend.title = element_text(size = 6.4, face = "bold"),
    legend.text = element_text(size = 6.0),
    plot.margin = margin(4, 4, 2, 4)
  )

# ==============================================================================
# Compose Full Supp Figure 2 Matching Cropped Official Aspect Ratio
# ==============================================================================
orig_dims <- get_png_dims(file.path(base_dir, "intake", "figures_official", "SFig2.png"))
fig_w <- 14.5
fig_h <- fig_w / orig_dims$aspect
cat(sprintf("Official SFig2.png: %dx%d (AR=%.4f) -> Replica canvas: %.2f x %.2f in\n",
            orig_dims$width, orig_dims$height, orig_dims$aspect, fig_w, fig_h))

tag_panel <- function(p, letter, x = 0.010, y = 0.988) {
  ggdraw(p) + draw_label(letter, x = x, y = y, hjust = 0, vjust = 1, fontface = "bold", size = 11.5)
}

row1 <- plot_grid(tag_panel(pA, "A"), tag_panel(pB, "B"), tag_panel(pC, "C"), nrow = 1, rel_widths = c(0.36, 0.34, 0.30))
row2 <- plot_grid(tag_panel(pD, "D"), tag_panel(pE, "E"), tag_panel(pF, "F"), nrow = 1, rel_widths = c(0.40, 0.36, 0.24))
row3 <- plot_grid(tag_panel(pG, "G"), tag_panel(pH, "H"), nrow = 1, rel_widths = c(0.28, 0.72))

sfig2_final <- plot_grid(row1, row2, row3, ncol = 1, rel_heights = c(0.34, 0.35, 0.31)) +
  theme(plot.background = element_rect(fill = "white", color = NA))

save_fig_dual(sfig2_final, file.path(base_dir, "review", "sfig02_replica"), width_in = fig_w, height_in = fig_h, dpi = 300)
