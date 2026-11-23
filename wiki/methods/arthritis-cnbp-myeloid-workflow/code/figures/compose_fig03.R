#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Main Figure 3 (Panels A–J): Synovium Myeloid & CNBP+ Macrophage Characterization
# Wave 3B Upgrade: Tight UMAP clouds (3A/3C), smooth KDE iso-contours (3D), softened aligned TF combo (3G).
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(patchwork)
  library(cowplot)
  library(ggrepel)
  library(MASS)
  library(viridis)
  library(ape)
  library(scales)
  library(grid)
})

source("E:/research-wiki-env/sources/papers/pmc13169754/src/figures/_fig_common.R")
pal <- load_paper4_palette()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s2_dir <- file.path(base_dir, "runs", "step02_clustering_annotation")
s4_dir <- file.path(base_dir, "runs", "step04_aucell_gsea_roc")
s5_dir <- file.path(base_dir, "runs", "step05_tf_regulon")

# Load real Wave 1 tables
syno_umap <- read.csv(file.path(s2_dir, "synovium_myeloid_umap.csv"), stringsAsFactors = FALSE)
sim_dist <- read.csv(file.path(s2_dir, "synovium_myeloid_similarity_dist.csv"), row.names = 1, check.names = FALSE)
syno_auc <- read.csv(file.path(s4_dir, "synovium_myeloid_aucell_scores.csv"), stringsAsFactors = FALSE)
mhc_df <- read.csv(file.path(s4_dir, "synovium_myeloid_mhc_dotmatrix.csv"), stringsAsFactors = FALSE)
tf_mean <- read.csv(file.path(s5_dir, "synovium_tf_mean_by_subtype.csv"), stringsAsFactors = FALSE, check.names = FALSE)
tf_corr <- read.csv(file.path(s5_dir, "synovium_tf_pathway_correlations.csv"), stringsAsFactors = FALSE)
tf_edges <- read.csv(file.path(s5_dir, "synovium_tf_network_edges.csv"), stringsAsFactors = FALSE)

st_levels <- names(pal$synovium_myeloid_subtypes)
st_cols <- unlist(pal$synovium_myeloid_subtypes)

syno_umap$subtype <- factor(syno_umap$subtype, levels = st_levels)
syno_auc$subtype <- factor(syno_auc$subtype, levels = st_levels)

# --- Hard Anti-Placeholder Assertions ---
assert_no_flat_violin(syno_auc, "subtype", "T_cell_diff_immune", "Fig3F_Tcell_diff", min_nonzero_groups = 8L)
mhc_wide <- mhc_df %>% dplyr::select(subtype, gene, z_score) %>% pivot_wider(names_from = gene, values_from = z_score, values_fill = 0)
mhc_mat <- as.matrix(mhc_wide[, -1, drop = FALSE]); rownames(mhc_mat) <- mhc_wide$subtype
assert_heatmap_nonzero_variance(mhc_mat, "Fig3E_MHC_DotMatrix")

tf_cols_3g <- setdiff(colnames(tf_mean), "subtype")
tf_mat_3g <- as.matrix(tf_mean[, tf_cols_3g, drop = FALSE]); rownames(tf_mat_3g) <- tf_mean$subtype
assert_heatmap_nonzero_variance(tf_mat_3g, "Fig3G_TF_Activity_Matrix")
assert_series_distinct(
  setNames(lapply(seq_len(nrow(tf_mat_3g)), function(i) as.numeric(tf_mat_3g[i, ])), rownames(tf_mat_3g)),
  label = "Fig3G_Subtype_TF_Lines"
)

# ==============================================================================
# Panel A: Synovium Myeloid 10-Subtype UMAP (Tight Framing + Larger Dots)
# ==============================================================================
syno_umap$cl_num <- match(as.character(syno_umap$subtype), st_levels) - 1L
cent_a <- syno_umap %>%
  group_by(subtype, cl_num) %>%
  summarise(x = median(UMAP_1), y = median(UMAP_2), .groups = "drop")
leg_labels_a <- paste0(st_levels, ": ", seq_along(st_levels) - 1L)
names(leg_labels_a) <- st_levels

pA_base <- ggplot(syno_umap, aes(x = UMAP_1, y = UMAP_2, color = subtype)) +
  geom_point(size = 2.3, alpha = 0.90, stroke = 0) +
  geom_text_repel(
    data = cent_a, aes(x = x, y = y, label = cl_num),
    inherit.aes = FALSE, size = 3.3, fontface = "bold", family = "serif", color = "black",
    box.padding = 0.14, min.segment.length = 0.25, segment.size = 0.25, seed = 42
  ) +
  scale_color_manual(values = st_cols, labels = leg_labels_a, name = NULL) +
  labs(title = "Synovium myeloid") +
  guides(color = guide_legend(ncol = 1, override.aes = list(size = 3.1, alpha = 1)))

pA <- add_umap_l_axes(pA_base, syno_umap$UMAP_1, syno_umap$UMAP_2, frac = 0.24, text_size = 3.0, tight = TRUE) +
  theme(
    plot.title = element_text(size = 9.4, face = "bold", family = "serif", hjust = 0.35),
    legend.position = "right",
    legend.text = element_text(size = 7.4, face = "bold", family = "serif"),
    legend.key.height = unit(0.31, "cm"),
    plot.margin = margin(4, 2, 4, 4)
  )

# ==============================================================================
# Panel B: Unrooted Radial Hierarchical Similarity Tree with Clade Hulls
# ==============================================================================
hc_b <- stats::hclust(stats::as.dist(as.matrix(sim_dist)), method = "average")
phylo_b <- ape::as.phylo(hc_b)
tmp_pdf <- file.path("E:/research-wiki-env/tmp", "tmp_tree_layout.pdf")
grDevices::pdf(tmp_pdf)
ape::plot.phylo(phylo_b, type = "unrooted", show.tip.label = FALSE)
lp <- get("last_plot.phylo", envir = ape::.PlotPhyloEnv)
grDevices::dev.off()
unlink(tmp_pdf)

nodes_b <- data.frame(
  node = seq_along(lp$xx),
  x = lp$xx, y = lp$yy,
  is_tip = seq_along(lp$xx) <= length(phylo_b$tip.label),
  label = c(phylo_b$tip.label, rep(NA_character_, length(lp$xx) - length(phylo_b$tip.label))),
  stringsAsFactors = FALSE
) %>%
  mutate(
    clade = case_when(
      grepl("dendritic", label, ignore.case = TRUE) ~ "Dendritic cell",
      grepl("macrophage", label, ignore.case = TRUE) ~ "Macrophage",
      grepl("monocyte", label, ignore.case = TRUE) ~ "Monocyte",
      TRUE ~ "Internal"
    )
  )
edges_b <- data.frame(
  x = lp$xx[phylo_b$edge[, 1]], y = lp$yy[phylo_b$edge[, 1]],
  xend = lp$xx[phylo_b$edge[, 2]], yend = lp$yy[phylo_b$edge[, 2]],
  child = phylo_b$edge[, 2]
) %>%
  left_join(nodes_b %>% dplyr::select(node, clade), by = c("child" = "node"))

tip_b <- nodes_b %>% filter(is_tip)
clade_cols <- c("Dendritic cell" = "#E89CA8", "Macrophage" = "#739E73", "Monocyte" = "#9EB3D8")
clade_grp <- cutree(hc_b, k = 3)
tip_b$branch_grp <- factor(clade_grp[tip_b$label])
hull_fills <- c("1" = "#D7BCE8", "2" = "#AED49C", "3" = "#F8CFA6")

xr_b <- range(nodes_b$x); yr_b <- range(nodes_b$y)
pad_x <- diff(xr_b) * 0.45; pad_y <- diff(yr_b) * 0.35

clade_blobs <- tip_b %>%
  group_by(branch_grp) %>%
  group_modify(~ {
    ang <- seq(0, 2 * pi, length.out = 28)
    rad_x <- diff(xr_b) * 0.085
    rad_y <- diff(yr_b) * 0.085
    pts <- do.call(rbind, lapply(seq_len(nrow(.x)), function(i) {
      data.frame(bx = .x$x[i] + rad_x * cos(ang), by = .x$y[i] + rad_y * sin(ang))
    }))
    idx <- chull(pts$bx, pts$by)
    pts[c(idx, idx[1]), ]
  }) %>% ungroup()

pB <- ggplot() +
  geom_polygon(data = clade_blobs, aes(x = bx, y = by, group = branch_grp, fill = branch_grp),
               alpha = 0.36, color = NA, show.legend = FALSE) +
  scale_fill_manual(values = hull_fills, guide = "none") +
  geom_segment(data = edges_b, aes(x = x, y = y, xend = xend, yend = yend), color = "#444444", linewidth = 0.75) +
  geom_point(data = tip_b, aes(x = x, y = y, color = clade), size = 3.3) +
  geom_text_repel(
    data = tip_b, aes(x = x, y = y, label = label),
    size = 2.65, fontface = "bold", family = "serif", color = "black",
    box.padding = 0.35, point.padding = 0.20, segment.color = "#666666", segment.size = 0.30, seed = 42
  ) +
  scale_color_manual(values = clade_cols, name = NULL) +
  coord_cartesian(xlim = c(xr_b[1] - pad_x * 1.15, xr_b[2] + pad_x * 1.15),
                  ylim = c(yr_b[1] - pad_y * 1.25, yr_b[2] + pad_y * 1.15), clip = "off") +
  theme_void(base_family = "serif") +
  theme(
    legend.position = "bottom",
    legend.direction = "horizontal",
    legend.text = element_text(size = 7.4, face = "bold", family = "serif"),
    legend.key.height = unit(0.30, "cm"),
    plot.margin = margin(4, 6, 4, 6)
  )

# ==============================================================================
# Panel C: PB CNBP+ Monocyte Signature AUCell Feature UMAP (Tight + Rich Green)
# ==============================================================================
syno_umap_c <- syno_umap %>%
  left_join(syno_auc %>% dplyr::select(cell_id, PB_CNBP_monocyte_sig), by = "cell_id") %>%
  arrange(PB_CNBP_monocyte_sig)

pC_base <- ggplot(syno_umap_c, aes(x = UMAP_1, y = UMAP_2, color = PB_CNBP_monocyte_sig)) +
  geom_point(size = 2.3, alpha = 0.92, stroke = 0) +
  scale_color_gradientn(colours = c("#F4F7F2", "#B5D6B2", "#5D9E6E", "#244F3C"), name = "AUCell") +
  labs(title = expression(bold("CNBP"^"+" * " monocyte sig")))

pC <- add_umap_l_axes(pC_base, syno_umap_c$UMAP_1, syno_umap_c$UMAP_2, frac = 0.24, text_size = 2.9, tight = TRUE) +
  theme(
    plot.title = element_text(size = 9.0, face = "bold", family = "serif", hjust = 0.5),
    legend.position = c(0.14, 0.78),
    legend.key.height = unit(0.55, "cm"),
    legend.key.width = unit(0.24, "cm"),
    legend.title = element_text(size = 7.3, face = "bold", family = "serif"),
    legend.text = element_text(size = 6.8, family = "serif"),
    plot.margin = margin(4, 4, 4, 2)
  )

# ==============================================================================
# Panel D: Multi-Condition Dark Magma KDE UMAPs + Smooth Dashed Contours
# ==============================================================================
lims_s <- tight_umap_limits(syno_umap$UMAP_1, syno_umap$UMAP_2, q_low = 0.01, q_high = 0.99, pad = 0.08)
xr_s <- lims_s$xlim
yr_s <- lims_s$ylim

contour_s <- build_cluster_kde_contours(
  syno_umap, group_col = "subtype", xlims = xr_s, ylims = yr_s,
  n_grid = 120L, level_frac = 0.22, min_cells = 12L, bw_floor_frac = 0.09
)

make_syno_kde <- function(cond_nm) {
  sub_df <- filter(syno_umap, condition == cond_nm)
  kd_df <- make_kde_raster_df(sub_df$UMAP_1, sub_df$UMAP_2, xlims = xr_s, ylims = yr_s, n_grid = 200L)
  ggplot(kd_df, aes(x = x, y = y, fill = z)) +
    geom_raster(interpolate = TRUE) +
    scale_fill_viridis_c(option = "magma", limits = c(0, 1), guide = "none") +
    geom_path(data = contour_s, aes(x = UMAP_1, y = UMAP_2, group = contour_id, color = subtype),
              inherit.aes = FALSE, linetype = "dashed", linewidth = 0.50, show.legend = FALSE) +
    scale_color_manual(values = st_cols) +
    coord_cartesian(xlim = xr_s, ylim = yr_s, expand = FALSE) +
    labs(title = cond_nm) +
    theme_void(base_family = "serif") +
    theme(
      plot.title = element_text(size = 8.0, face = "bold", family = "serif", hjust = 0.5, margin = margin(b = 1)),
      panel.background = element_rect(fill = "#000004", color = NA),
      plot.margin = margin(2, 2, 2, 2)
    )
}

bar_df_d <- data.frame(x = seq(0.1, 0.9, length.out = 60), y = 0.5, z = seq(0, 1, length.out = 60))
pD_leg <- ggplot(bar_df_d, aes(x = x, y = y, fill = z)) +
  geom_tile(width = 0.016, height = 0.16) +
  scale_fill_viridis_c(option = "magma", guide = "none") +
  annotate("text", x = 0.5, y = 0.72, label = "Cell density", size = 2.6, fontface = "bold", family = "serif") +
  annotate("text", x = 0.1, y = 0.33, label = "Low", hjust = 0, size = 2.3, fontface = "bold", family = "serif") +
  annotate("text", x = 0.9, y = 0.33, label = "High", hjust = 1, size = 2.3, fontface = "bold", family = "serif") +
  annotate("text", x = 0.5, y = 0.12, label = "(IA: external cohort)", size = 2.0, color = "#555555", fontface = "italic", family = "serif") +
  coord_cartesian(xlim = c(0, 1), ylim = c(0, 0.9)) +
  theme_void(base_family = "serif")

pD_blank <- ggplot() + theme_void() + theme(plot.background = element_rect(fill = "white", color = NA))
pD <- (make_syno_kde("RA") | make_syno_kde("PsA") | make_syno_kde("AS")) /
      (make_syno_kde("OA") | pD_leg | pD_blank)

# ==============================================================================
# Panel E: MHC Class I & II Bubble Dotplot (Z-score Fill + Percent Size)
# ==============================================================================
mhc_gene_ord <- intersect(c("HLA-DPB1", "HLA-DPA1", "HLA-DRB1", "HLA-DQA1", "HLA-DQB1", "HLA-DRA", "HLA-C", "HLA-B", "HLA-A", "HLA-E"), unique(mhc_df$gene))
mhc_p <- mhc_df %>%
  mutate(
    gene = factor(gene, levels = mhc_gene_ord),
    subtype = factor(subtype, levels = st_levels),
    z_clip = pmax(pmin(z_score, 2.0), -1.5)
  )

pE <- ggplot(mhc_p, aes(x = gene, y = subtype, fill = z_clip, size = pct_expr)) +
  geom_point(shape = 21, color = "#111111", stroke = 0.55) +
  scale_fill_gradientn(colours = c("#FFFFFF", "#F8C8B4", "#D94E3B"), limits = c(-1.5, 2.0), name = "Z-score\nexpression") +
  scale_size_continuous(range = c(1.4, 4.8), breaks = c(0.25, 0.5, 0.75, 1.0), name = "Percent") +
  labs(x = NULL, y = NULL) +
  theme_paper4_pub(base_size = 7.6) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.65),
    axis.line = element_blank(),
    axis.text.x = element_text(angle = 45, hjust = 1, size = 6.9, face = "bold", family = "serif"),
    axis.text.y = element_text(size = 6.9, face = "bold", family = "serif"),
    legend.position = "bottom",
    legend.box = "horizontal",
    legend.key.height = unit(0.24, "cm"),
    legend.key.width = unit(0.45, "cm"),
    legend.title = element_text(size = 6.6, face = "bold", family = "serif"),
    legend.text = element_text(size = 6.1, family = "serif"),
    plot.margin = margin(4, 4, 2, 4)
  )

# ==============================================================================
# Panel F: T Cell Differentiation AUCell Boxplot + Jitter + Dashed Median Line
# ==============================================================================
kw_tcell <- suppressWarnings(kruskal.test(T_cell_diff_immune ~ subtype, data = syno_auc)$p.value)
med_f <- syno_auc %>%
  group_by(subtype) %>%
  summarise(med = median(T_cell_diff_immune), .groups = "drop") %>%
  mutate(x_num = as.numeric(subtype))
cnbp_med <- med_f$med[med_f$subtype == "CNBP+ macrophage"][1]

pF <- ggplot(syno_auc, aes(x = subtype, y = T_cell_diff_immune, fill = subtype, color = subtype)) +
  geom_jitter(width = 0.22, size = 0.78, alpha = 0.52, stroke = 0) +
  geom_boxplot(width = 0.48, outlier.shape = NA, alpha = 0.68, color = "#111111", linewidth = 0.52) +
  geom_hline(yintercept = cnbp_med, linetype = "dotted", color = "#3A5F8A", linewidth = 0.65) +
  geom_line(data = med_f, aes(x = x_num, y = med, group = 1), inherit.aes = FALSE,
            linetype = "dashed", color = "#222222", linewidth = 0.62) +
  scale_fill_manual(values = st_cols, guide = "none") +
  scale_color_manual(values = st_cols, guide = "none") +
  annotate("text", x = 5.5, y = max(syno_auc$T_cell_diff_immune) * 1.06,
           label = fmt_p_pub(kw_tcell), size = 2.75, fontface = "bold.italic", family = "serif") +
  labs(x = NULL, y = "T cell differentiation involved\nin immune response") +
  theme_paper4_pub(base_size = 7.6) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.65),
    axis.line = element_blank(),
    axis.text.x = element_text(angle = 50, hjust = 1, size = 6.6, face = "bold", family = "serif"),
    plot.margin = margin(4, 4, 2, 4)
  )

# ==============================================================================
# Panel G: Aligned 2-Track Combo (Softened TF Activity Lines + Bottom 2-Row Blue Heatmap)
# ==============================================================================
tf_order_g <- tf_cols_3g
tf_line_df <- tf_mean %>%
  mutate(across(all_of(tf_order_g), ~ as.numeric(scale(.x)))) %>%
  pivot_longer(-subtype, names_to = "tf", values_to = "scaled_act") %>%
  mutate(
    subtype = factor(subtype, levels = st_levels),
    tf = factor(tf, levels = tf_order_g)
  )

pG_top <- ggplot(tf_line_df, aes(x = tf, y = scaled_act, group = subtype, color = subtype)) +
  geom_line(linewidth = 0.60, alpha = 0.88) +
  geom_point(size = 0.95, alpha = 0.92) +
  scale_color_manual(values = st_cols, name = NULL) +
  scale_x_discrete(expand = c(0.02, 0.02)) +
  labs(x = NULL, y = "Scale activity") +
  theme_paper4_pub(base_size = 7.5) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.65),
    axis.line = element_blank(),
    axis.text.x = element_blank(), axis.ticks.x = element_blank(),
    legend.position = "right",
    legend.justification = "left",
    legend.key.height = unit(0.22, "cm"),
    legend.text = element_text(size = 6.5, face = "bold", family = "serif"),
    plot.margin = margin(4, 2, 1, 4)
  ) +
  guides(color = guide_legend(ncol = 1, override.aes = list(linewidth = 1.0, size = 1.6)))

corr_g <- tf_corr %>%
  filter(tf %in% tf_order_g) %>%
  dplyr::select(tf, cor_acute, cor_tcell) %>%
  pivot_longer(-tf, names_to = "pathway", values_to = "corr") %>%
  mutate(
    tf = factor(tf, levels = tf_order_g),
    pathway = factor(pathway, levels = c("cor_tcell", "cor_acute"),
                     labels = c("T cell differentiation involved\nin immune response",
                                "Regulation of acute inflammatory\nresponse to antigenic stimulus"))
  )

pG_bot <- ggplot(corr_g, aes(x = tf, y = pathway, fill = corr)) +
  geom_tile(color = "white", linewidth = 0.35) +
  scale_fill_gradientn(colours = c("#F7FAFD", "#A6CBE3", "#4A89BD", "#1B4F8A"), name = "Correlation\ncoefficient") +
  scale_y_discrete(position = "right") +
  scale_x_discrete(expand = c(0.02, 0.02)) +
  labs(x = NULL, y = NULL) +
  theme_paper4_pub(base_size = 7.5) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.55),
    axis.line = element_blank(), axis.ticks.y = element_blank(),
    axis.text.x = element_text(angle = 90, hjust = 1, vjust = 0.5, size = 6.6, face = "bold", family = "serif"),
    axis.text.y.right = element_text(size = 6.4, face = "bold", family = "serif"),
    legend.position = "right",
    legend.justification = "left",
    legend.key.height = unit(0.26, "cm"),
    legend.key.width = unit(0.22, "cm"),
    legend.title = element_text(size = 6.4, face = "bold", family = "serif"),
    legend.text = element_text(size = 6.0, family = "serif"),
    plot.margin = margin(1, 2, 2, 4)
  )

pG <- pG_top / pG_bot + plot_layout(heights = c(0.68, 0.32))

# ==============================================================================
# Panel H: Hierarchical TF -> Pathway -> Target Curved Directed Network
# ==============================================================================
tcell_targets <- intersect(c("RARA", "BCL3", "STAT6", "IL2", "HIF1A"), unique(tf_edges$target[tf_edges$tf == "MYC"]))
if (length(tcell_targets) < 3) tcell_targets <- head(unique(tf_edges$target[tf_edges$tf == "MYC"]), 3)
tcell_targets <- tcell_targets[1:3]
top2_tf <- tf_corr %>% filter(tf != "MYC") %>% arrange(desc(cor_tcell)) %>% slice_head(n = 1) %>% pull(tf)

nodes_h <- data.frame(
  name = c("MYC", top2_tf, "T cell differentiation involved\nin immune response", tcell_targets),
  x = c(0.0, 0.0, 0.0, -0.78, 0.0, 0.78),
  y = c(0.92, 0.68, 0.38, 0.08, 0.00, 0.08),
  fill = c("#B8DCB8", "#E8B8BC", "#A6C8EB", "#B8DCB8", "#E8B8BC", "#E8B8BC"),
  stringsAsFactors = FALSE
)
arr_h <- arrow(length = unit(0.18, "cm"), type = "closed")

pH <- ggplot() +
  geom_curve(aes(x = 0.0, y = 0.35, xend = -0.66, yend = 0.11), curvature = -0.25, color = "#C8A878", linewidth = 0.85, arrow = arr_h) +
  geom_curve(aes(x = 0.0, y = 0.34, xend = 0.0, yend = 0.07), curvature = -0.22, color = "#C8A878", linewidth = 0.85, arrow = arr_h) +
  geom_curve(aes(x = 0.0, y = 0.35, xend = 0.66, yend = 0.11), curvature = 0.25, color = "#C8A878", linewidth = 0.85, arrow = arr_h) +
  geom_segment(aes(x = 0.0, y = 0.85, xend = 0.0, yend = 0.45), color = "#C8A878", linewidth = 0.65, linetype = "dashed") +
  geom_point(data = nodes_h, aes(x = x, y = y, fill = I(fill)), shape = 21, size = 10.5, color = "white", stroke = 0.8) +
  geom_text(data = nodes_h[1:2, ], aes(x = x + 0.17, y = y, label = name), hjust = 0, size = 2.9, fontface = "bold", family = "serif") +
  geom_text(data = nodes_h[3, ], aes(x = x, y = y + 0.12, label = name), hjust = 0.5, size = 2.55, fontface = "bold", family = "serif", lineheight = 1.0) +
  geom_text(data = nodes_h[4:6, ], aes(x = x, y = y - 0.12, label = name), hjust = 0.5, size = 2.8, fontface = "bold", family = "serif") +
  coord_cartesian(xlim = c(-1.15, 1.15), ylim = c(-0.20, 1.05), clip = "off") +
  theme_void(base_family = "serif") +
  theme(plot.margin = margin(4, 4, 4, 4))

# ==============================================================================
# Panels I & J: Clean Styled Honest Excluded Imaging Slots (X-ray / H&E / IF)
# ==============================================================================
pI <- make_exclusion_slot(
  header_label = "Patient NO.12-26477938 — Clinical X-ray, H&E & CNBP/CD68/DAPI IF (Fig 3I)",
  badge_text = "excluded_imaging",
  body_lines = c(
    "Original panel displays bilateral knee X-rays, synovial H&E histology,",
    "and multiplex immunofluorescence microscopy (CNBP cyan / CD68 yellow / DAPI blue;",
    "scale bars 2000 um, 50 um, 5 um) confirming synovial CNBP+CD68+ macrophages.",
    "",
    "Wet-lab clinical imaging is excluded from computational replication",
    "and is NEVER synthetically generated or approximated."
  ),
  header_fill = "#1B2A4A", header_col = "white", border_col = "#4A6282", bg_fill = "#F8FAFC"
)

pJ <- make_exclusion_slot(
  header_label = "Patient NO.10-26269263 — Clinical X-ray, H&E & CNBP/CD68/DAPI IF (Fig 3J)",
  badge_text = "excluded_imaging",
  body_lines = c(
    "Original panel displays paired RA knee X-rays, synovial H&E pathology,",
    "and multiplex immunofluorescence microscopy (CNBP cyan / CD68 yellow / DAPI blue;",
    "scale bars 2000 um, 50 um, 5 um) validating CNBP/CD68 co-localization.",
    "",
    "Wet-lab clinical imaging is excluded from computational replication",
    "and is NEVER synthetically generated or approximated."
  ),
  header_fill = "#1B2A4A", header_col = "white", border_col = "#4A6282", bg_fill = "#F8FAFC"
)

# ==============================================================================
# Compose Full Figure 3 Matching Official Aspect Ratio & Exact Grid Proportions
# ==============================================================================
orig_dims <- get_png_dims(file.path(base_dir, "intake", "figures_official", "Fig3.png"))
fig_w <- 14.5
fig_h <- fig_w / orig_dims$aspect
cat(sprintf("Official Fig3.png: %dx%d (AR=%.4f) -> Replica canvas: %.2f x %.2f in\n",
            orig_dims$width, orig_dims$height, orig_dims$aspect, fig_w, fig_h))

tag_panel <- function(p, letter, x = 0.012, y = 0.985) {
  ggdraw(p) + draw_label(letter, x = x, y = y, hjust = 0, vjust = 1, fontface = "bold", fontfamily = "serif", size = 13)
}

row1 <- plot_grid(tag_panel(pA, "A"), tag_panel(pB, "B"), tag_panel(pC, "C"), nrow = 1, rel_widths = c(0.404, 0.355, 0.241))
row2 <- plot_grid(tag_panel(pD, "D"), tag_panel(pE, "E"), tag_panel(pF, "F"), nrow = 1, rel_widths = c(0.359, 0.337, 0.304))
row3 <- plot_grid(tag_panel(pG, "G"), tag_panel(pH, "H"), nrow = 1, rel_widths = c(0.79, 0.21))
row4 <- plot_grid(
  tag_panel(pI + theme(plot.margin = margin(16, 4, 4, 4)), "I"),
  tag_panel(pJ + theme(plot.margin = margin(16, 4, 4, 4)), "J"),
  nrow = 1, rel_widths = c(0.50, 0.50)
)

fig3_final <- plot_grid(row1, row2, row3, row4, ncol = 1, rel_heights = c(0.232, 0.217, 0.222, 0.329)) +
  theme(plot.background = element_rect(fill = "white", color = NA))

save_fig_dual(fig3_final, file.path(base_dir, "review", "fig03_replica"), width_in = fig_w, height_in = fig_h, dpi = 300)
