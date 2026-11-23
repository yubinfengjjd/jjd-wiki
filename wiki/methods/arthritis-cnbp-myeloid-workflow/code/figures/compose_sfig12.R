#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Supplementary Figure 12 (Panels A–K, 11 Panels):
# Transcriptional Diversity of Synovial T/NK & NK Cells + Bulk Validation of CD56+CD16- NK
# Across GSE82107, GSE55235, GSE225731 (TJC28 & VASM Spearman Scatters), and GSE46750 OA.
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(Seurat)
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(ggridges)
  library(cowplot)
  library(scales)
  library(grid)
})

source("E:/research-wiki-env/sources/papers/pmc13169754/src/figures/_fig_common.R")
pal <- load_paper4_palette()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s2_dir <- file.path(base_dir, "runs", "step02_clustering_annotation")
s3_dir <- file.path(base_dir, "runs", "step03_proportion_roe")
s9_dir <- file.path(base_dir, "runs", "step09_bulk_clinical_glm")

sy_tnk_umap <- read.csv(file.path(s2_dir, "synovium_tnk_umap.csv"), stringsAsFactors = FALSE)
sy_tnk_deg  <- read.csv(file.path(s2_dir, "synovium_tnk_deg.csv"), stringsAsFactors = FALSE)
sy_tnk_rds  <- readRDS(file.path(s2_dir, "synovium_tnk.rds"))
sy_tnk_roe  <- read.csv(file.path(s3_dir, "synovium_tnk_roe.csv"), stringsAsFactors = FALSE)

sy_nk_umap  <- read.csv(file.path(s2_dir, "synovium_nk_umap.csv"), stringsAsFactors = FALSE)
sy_nk_rds   <- readRDS(file.path(s2_dir, "synovium_nk.rds"))

g82107 <- read.csv(file.path(s9_dir, "bulk_GSE82107_scores.csv"), stringsAsFactors = FALSE)
g55235 <- read.csv(file.path(s9_dir, "bulk_GSE55235_scores.csv"), stringsAsFactors = FALSE)
g225731 <- read.csv(file.path(s9_dir, "bulk_GSE225731_clinical.csv"), stringsAsFactors = FALSE)
g46750 <- read.csv(file.path(s9_dir, "bulk_GSE46750_scores.csv"), stringsAsFactors = FALSE)

cond_cols <- unlist(pal$conditions)
sy_tnk_lvls <- c("IL7R+ T", "PIK3R1+ T", "JUN+ T", "RGS10+ T", "NK", "IRF4+ T")
nk_lvls <- c("CD56-CD16- NK", "CD56-CD16+ NK", "CD56+CD16- NK")
nk_cols <- unlist(pal$nk_subtypes)

ex_sytnk <- GetAssayData(sy_tnk_rds, assay = "RNA", layer = "data")
ex_synk  <- GetAssayData(sy_nk_rds,  assay = "RNA", layer = "data")

# --- Hard Anti-Placeholder Assertions ---
assert_no_flat_violin(sy_tnk_umap, "condition", "UMAP_1", "SFig12A_Synovium_TNK_UMAP", min_nonzero_groups = 4L)
assert_no_flat_violin(g82107, "group", "CD56pos_NK", "SFig12G_GSE82107", min_nonzero_groups = 2L)
assert_no_flat_violin(g55235, "group", "CD56pos_NK", "SFig12H_GSE55235", min_nonzero_groups = 3L)
assert_no_flat_violin(g46750, "group", "CD56pos_NK", "SFig12K_GSE46750", min_nonzero_groups = 2L)

# ==============================================================================
# Panel A: Synovium T/NK Condition UMAP
# ==============================================================================
sy_conds <- intersect(c("AS", "PsA", "RA", "OA"), unique(sy_tnk_umap$condition))
sy_tnk_umap$condition <- factor(sy_tnk_umap$condition, levels = sy_conds)

pA_base <- ggplot(sy_tnk_umap, aes(x = UMAP_1, y = UMAP_2, color = condition)) +
  geom_point(size = 2.25, alpha = 0.90, stroke = 0) +
  scale_color_manual(values = cond_cols[sy_conds], name = NULL) +
  guides(color = guide_legend(ncol = 1, override.aes = list(size = 3.1, alpha = 1)))

pA <- add_umap_l_axes(pA_base, sy_tnk_umap$UMAP_1, sy_tnk_umap$UMAP_2, frac = 0.26, text_size = 2.6, tight = TRUE) +
  theme(legend.position = "right", legend.text = element_text(size = 7.2, face = "bold", family = "serif"),
        legend.key.height = unit(0.32, "cm"), plot.margin = margin(2, 2, 2, 4))

# ==============================================================================
# Panel B: Synovium T/NK 3-Gene Feature UMAPs (CD8A, NCAM1, CD4)
# ==============================================================================
for (g in c("CD8A", "NCAM1", "CD4")) sy_tnk_umap[[g]] <- as.numeric(ex_sytnk[g, sy_tnk_umap$cell_id])
red_grad <- c("#F2EEEE", "#E0A4A4", "#C65A5A", "#9E1F24")

make_s12b_feat <- function(gcol, show_axes = FALSE, show_leg = FALSE) {
  d <- sy_tnk_umap %>% arrange(.data[[gcol]])
  p <- ggplot(d, aes(x = UMAP_1, y = UMAP_2, color = .data[[gcol]])) +
    geom_point(size = 1.95, alpha = 0.90, stroke = 0) +
    scale_color_gradientn(colours = red_grad, name = NULL) +
    labs(title = gcol)
  if (show_axes) {
    p <- add_umap_l_axes(p, d$UMAP_1, d$UMAP_2, frac = 0.28, text_size = 2.4, tight = TRUE)
  } else {
    lims <- tight_umap_limits(d$UMAP_1, d$UMAP_2)
    p <- p + coord_fixed(ratio = diff(lims$xlim) / diff(lims$ylim), xlim = lims$xlim, ylim = lims$ylim) + theme_void(base_family = "serif")
  }
  p + theme(plot.title = element_text(size = 7.8, face = "bold", family = "serif", hjust = 0.5),
            legend.position = if (show_leg) "right" else "none",
            legend.key.height = unit(0.55, "cm"), legend.key.width = unit(0.20, "cm"),
            legend.text = element_text(size = 6.2, face = "bold", family = "serif"), plot.margin = margin(2, 2, 2, 2))
}
pB <- plot_grid(make_s12b_feat("CD8A", TRUE, FALSE), make_s12b_feat("NCAM1", FALSE, TRUE), make_s12b_feat("CD4", FALSE, FALSE),
                nrow = 1, rel_widths = c(1, 1.15, 1))

# ==============================================================================
# Panel C: Synovium T/NK Marker DotPlot (#D3D3D3 -> #104E8B)
# ==============================================================================
def_sytnk <- c("IL7R", "PIK3R1", "JUN", "RGS10", "PRF1", "IRF4")
names(def_sytnk) <- sy_tnk_lvls
picked_c <- character(0)
for (st in sy_tnk_lvls) {
  dg <- def_sytnk[[st]]
  top_g <- sy_tnk_deg %>%
    filter(cluster == st, gene %in% rownames(ex_sytnk), pct.1 >= 0.25, !(gene %in% picked_c)) %>%
    arrange(desc(avg_log2FC)) %>% pull(gene)
  cand <- unique(c(if (dg %in% rownames(ex_sytnk) && !(dg %in% picked_c)) dg else character(0), top_g))
  picked_c <- c(picked_c, head(cand, 4))
}
st_vec_c <- as.character(sy_tnk_rds$subtype)
dot_df_c <- bind_rows(lapply(picked_c, function(g) {
  v <- as.numeric(ex_sytnk[g, ])
  df_g <- data.frame(subtype = st_vec_c, val = v) %>%
    group_by(subtype) %>% summarise(mean_expr = mean(val), pct_expr = 100 * mean(val > 0), .groups = "drop")
  sv <- sd(df_g$mean_expr)
  df_g$scaled_expr <- if (is.finite(sv) && sv > 1e-8) (df_g$mean_expr - mean(df_g$mean_expr)) / sv else 0
  df_g$gene <- g; df_g
})) %>%
  mutate(subtype = factor(subtype, levels = sy_tnk_lvls), gene = factor(gene, levels = picked_c),
         expr_disp = pmax(pmin(scaled_expr, 2.2), -1.0))

dot_w_c <- dot_df_c %>% dplyr::select(subtype, gene, scaled_expr) %>% pivot_wider(names_from = gene, values_from = scaled_expr, values_fill = 0)
dot_m_c <- as.matrix(dot_w_c[, -1, drop = FALSE]); rownames(dot_m_c) <- dot_w_c$subtype
assert_heatmap_nonzero_variance(dot_m_c, "SFig12C_Synovium_TNK_DotPlot")

pC <- ggplot(dot_df_c, aes(x = gene, y = subtype, size = pct_expr, color = expr_disp)) +
  geom_point(alpha = 0.94) +
  scale_color_gradientn(colours = c("#FAF5F5", "#EAA5A8", "#C4454D"), name = "Average expression") +
  scale_size_continuous(range = c(1.1, 4.4), breaks = c(25, 50, 75), name = "Percent expressed") +
  labs(x = NULL, y = NULL) +
  theme_paper4_pub(base_size = 7.4) +
  theme(panel.border = element_rect(color = "black", fill = NA, linewidth = 0.60), axis.line = element_blank(),
        axis.text.x = element_text(angle = 48, hjust = 1, size = 6.4, face = "bold", family = "serif"),
        axis.text.y = element_text(size = 7.0, face = "bold", family = "serif"),
        legend.position = "bottom", legend.box = "horizontal",
        legend.key.height = unit(0.22, "cm"), legend.key.width = unit(0.45, "cm"),
        legend.title = element_text(size = 6.6, face = "bold", family = "serif"), legend.text = element_text(size = 6.2, family = "serif"),
        plot.margin = margin(2, 6, 2, 4))

# ==============================================================================
# Panel D: Synovium T/NK Condition Ro/e Dot Plot
# ==============================================================================
sy_roe_p <- sy_tnk_roe %>%
  mutate(subtype = factor(subtype, levels = sy_tnk_lvls),
         condition = factor(condition, levels = sy_conds))

pD <- ggplot(sy_roe_p, aes(x = Ro_e, y = subtype, color = condition)) +
  geom_vline(xintercept = 1, linetype = "dashed", color = "#B8282B", linewidth = 0.58) +
  geom_point(size = 3.0, alpha = 0.92) +
  scale_color_manual(values = cond_cols[sy_conds], name = NULL) +
  labs(x = "R(o/e)", y = NULL) +
  theme_paper4_pub(base_size = 7.4) +
  theme(panel.border = element_rect(color = "black", fill = NA, linewidth = 0.60), axis.line = element_blank(),
        axis.text = element_text(size = 6.8, face = "bold", family = "serif"),
        legend.position = "bottom", legend.direction = "horizontal",
        legend.text = element_text(size = 6.8, face = "bold", family = "serif"), legend.key.size = unit(0.30, "cm"),
        plot.margin = margin(2, 6, 2, 4))

# ==============================================================================
# Panel E: Synovium NK Condition UMAP (n = 67 cells -> larger crisp dots)
# ==============================================================================
sy_nk_umap$condition <- factor(sy_nk_umap$condition, levels = intersect(sy_conds, unique(sy_nk_umap$condition)))

pE_base <- ggplot(sy_nk_umap, aes(x = UMAP_1, y = UMAP_2, color = condition)) +
  geom_point(size = 3.2, alpha = 0.92, stroke = 0) +
  scale_color_manual(values = cond_cols[levels(sy_nk_umap$condition)], name = NULL) +
  guides(color = guide_legend(ncol = 1, override.aes = list(size = 3.2, alpha = 1)))

pE <- add_umap_l_axes(pE_base, sy_nk_umap$UMAP_1, sy_nk_umap$UMAP_2, frac = 0.26, text_size = 2.6, tight = TRUE) +
  theme(legend.position = "right", legend.text = element_text(size = 7.2, face = "bold", family = "serif"),
        legend.key.height = unit(0.32, "cm"), plot.margin = margin(2, 2, 2, 4))

# ==============================================================================
# Panel F: Synovium NK Violins (FCGR3A, NCAM1) + Cytotoxic Ridgelines (CTSW..PRF1)
# ==============================================================================
synk_expr <- data.frame(
  nk_subtype = factor(as.character(sy_nk_rds$nk_subtype), levels = nk_lvls),
  t(as.matrix(ex_synk[c("FCGR3A", "NCAM1", "CTSW", "GNLY", "GZMK", "GZMM", "PRF1"), ])),
  check.names = FALSE
)

df_f1 <- synk_expr %>% dplyr::select(nk_subtype, FCGR3A, NCAM1) %>%
  pivot_longer(-nk_subtype, names_to = "gene", values_to = "expr") %>%
  mutate(gene = factor(gene, levels = c("FCGR3A", "NCAM1")))

pF_top <- ggplot(df_f1, aes(x = expr, y = nk_subtype, fill = nk_subtype)) +
  geom_violin(scale = "width", alpha = 0.78, color = "#333333", linewidth = 0.28, trim = TRUE) +
  geom_boxplot(width = 0.16, fill = "white", color = "#222222", linewidth = 0.30, outlier.shape = NA) +
  scale_fill_manual(values = nk_cols[nk_lvls], guide = "none") +
  facet_wrap(~ gene, nrow = 1, scales = "free_x") +
  labs(x = "Expression", y = NULL) +
  theme_paper4_pub(base_size = 6.8) +
  theme(strip.background = element_blank(), strip.text = element_text(size = 6.8, face = "bold"),
        axis.text.y = element_text(size = 6.2, face = "bold"), plot.margin = margin(2, 4, 2, 2))

df_f2 <- synk_expr %>% dplyr::select(nk_subtype, CTSW, GNLY, GZMK, GZMM, PRF1) %>%
  pivot_longer(-nk_subtype, names_to = "gene", values_to = "expr") %>%
  mutate(gene = factor(gene, levels = c("CTSW", "GNLY", "GZMK", "GZMM", "PRF1")))

pF_bot <- ggplot(df_f2, aes(x = expr, y = nk_subtype, fill = nk_subtype)) +
  ggridges::geom_density_ridges(scale = 1.25, alpha = 0.80, color = "#333333", linewidth = 0.26) +
  scale_fill_manual(values = nk_cols[nk_lvls], guide = "none") +
  facet_wrap(~ gene, nrow = 1, scales = "free_x") +
  scale_x_continuous(breaks = pretty_breaks(n = 2)) +
  labs(x = "Expression", y = NULL) +
  theme_paper4_pub(base_size = 6.8) +
  theme(strip.background = element_blank(), strip.text = element_text(size = 6.4, face = "bold"),
        axis.text.y = element_text(size = 6.2, face = "bold"), panel.spacing.x = unit(0.10, "cm"),
        plot.margin = margin(2, 4, 2, 2))

pF <- plot_grid(pF_top, pF_bot, ncol = 1, rel_heights = c(0.46, 0.54))

# ==============================================================================
# Panel G: Bulk GSE82107 CD56+CD16- NK Boxplot (Healthy vs OA)
# ==============================================================================
g82107$group <- factor(g82107$group, levels = c("Healthy", "OA"))
pv_g <- suppressWarnings(wilcox.test(CD56pos_NK ~ group, data = g82107)$p.value)
ymax_g <- max(g82107$CD56pos_NK, na.rm = TRUE); ymin_g <- min(g82107$CD56pos_NK, na.rm = TRUE)
dy_g <- max(ymax_g - ymin_g, 0.2)

set.seed(42)
pG <- ggplot(g82107, aes(x = group, y = CD56pos_NK, fill = group, color = group)) +
  geom_boxplot(width = 0.55, alpha = 0.55, color = "#222222", linewidth = 0.45, outlier.shape = NA) +
  geom_jitter(width = 0.14, size = 1.65, alpha = 0.85) +
  scale_fill_manual(values = c("Healthy" = "#D7E6F4", "OA" = "#8BA8CC"), guide = "none") +
  scale_color_manual(values = c("Healthy" = "#88AED2", "OA" = "#3D6296"), guide = "none") +
  annotate("segment", x = 1, xend = 2, y = ymax_g + 0.08 * dy_g, yend = ymax_g + 0.08 * dy_g, linewidth = 0.40) +
  annotate("segment", x = 1, xend = 1, y = ymax_g + 0.03 * dy_g, yend = ymax_g + 0.08 * dy_g, linewidth = 0.40) +
  annotate("segment", x = 2, xend = 2, y = ymax_g + 0.03 * dy_g, yend = ymax_g + 0.08 * dy_g, linewidth = 0.40) +
  annotate("text", x = 1.5, y = ymax_g + 0.16 * dy_g, label = fmt_p_pub(pv_g), size = 2.6, fontface = "bold") +
  scale_y_continuous(limits = c(ymin_g - 0.05 * dy_g, ymax_g + 0.24 * dy_g), breaks = pretty_breaks(n = 4)) +
  labs(title = "GSE82107", x = NULL, y = "CD56+CD16- NK") +
  theme_paper4_pub(base_size = 7.4) +
  theme(panel.border = element_rect(color = "black", fill = NA, linewidth = 0.50), axis.line = element_blank(),
        plot.title = element_text(size = 7.8, face = "bold", hjust = 0.5), plot.margin = margin(4, 6, 2, 4))

# ==============================================================================
# Panel H: Bulk GSE55235 CD56+CD16- NK Boxplot (Healthy vs OA vs RA)
# ==============================================================================
g55235$group <- factor(g55235$group, levels = c("Healthy", "OA", "RA"))
p_ho <- suppressWarnings(wilcox.test(CD56pos_NK ~ group, data = filter(g55235, group %in% c("Healthy", "OA")))$p.value)
p_or <- suppressWarnings(wilcox.test(CD56pos_NK ~ group, data = filter(g55235, group %in% c("OA", "RA")))$p.value)
p_hr <- suppressWarnings(wilcox.test(CD56pos_NK ~ group, data = filter(g55235, group %in% c("Healthy", "RA")))$p.value)
ymax_h <- max(g55235$CD56pos_NK, na.rm = TRUE); ymin_h <- min(g55235$CD56pos_NK, na.rm = TRUE)
dy_h <- max(ymax_h - ymin_h, 0.2)

set.seed(42)
pH <- ggplot(g55235, aes(x = group, y = CD56pos_NK, fill = group, color = group)) +
  geom_boxplot(width = 0.56, alpha = 0.55, color = "#222222", linewidth = 0.45, outlier.shape = NA) +
  geom_jitter(width = 0.14, size = 1.55, alpha = 0.85) +
  scale_fill_manual(values = c("Healthy" = "#D7E6F4", "OA" = "#8BA8CC", "RA" = "#A2CE9F"), guide = "none") +
  scale_color_manual(values = c("Healthy" = "#88AED2", "OA" = "#3D6296", "RA" = "#3E8B42"), guide = "none") +
  annotate("segment", x = 1, xend = 2, y = ymax_h + 0.05 * dy_h, yend = ymax_h + 0.05 * dy_h, linewidth = 0.38) +
  annotate("text", x = 1.5, y = ymax_h + 0.11 * dy_h, label = fmt_p_pub(p_ho), size = 2.3, fontface = "bold") +
  annotate("segment", x = 2, xend = 3, y = ymax_h + 0.17 * dy_h, yend = ymax_h + 0.17 * dy_h, linewidth = 0.38) +
  annotate("text", x = 2.5, y = ymax_h + 0.23 * dy_h, label = fmt_p_pub(p_or), size = 2.3, fontface = "bold") +
  annotate("segment", x = 1, xend = 3, y = ymax_h + 0.30 * dy_h, yend = ymax_h + 0.30 * dy_h, linewidth = 0.38) +
  annotate("text", x = 2.0, y = ymax_h + 0.36 * dy_h, label = fmt_p_pub(p_hr), size = 2.3, fontface = "bold") +
  scale_y_continuous(limits = c(ymin_h - 0.05 * dy_h, ymax_h + 0.44 * dy_h), breaks = pretty_breaks(n = 4)) +
  labs(title = "GSE55235", x = NULL, y = "CD56+CD16- NK") +
  theme_paper4_pub(base_size = 7.4) +
  theme(panel.border = element_rect(color = "black", fill = NA, linewidth = 0.50), axis.line = element_blank(),
        plot.title = element_text(size = 7.8, face = "bold", hjust = 0), plot.margin = margin(4, 4, 2, 4))

# ==============================================================================
# Panels I & J: Bulk GSE225731 Spearman Scatters (CD56+CD16- NK vs TJC28 & VASM)
# ==============================================================================
make_nk_scatter <- function(ycol) {
  d <- g225731 %>% filter(is.finite(CD56pos_NK), is.finite(.data[[ycol]]))
  ct <- suppressWarnings(cor.test(d$CD56pos_NK, d[[ycol]], method = "spearman"))
  lbl <- sprintf("R = %.2f, %s", unname(ct$estimate), fmt_p_pub(ct$p.value))
  ggplot(d, aes(x = CD56pos_NK, y = .data[[ycol]])) +
    geom_point(color = "#6C97BC", size = 2.4, alpha = 0.72) +
    geom_smooth(method = "lm", formula = y ~ x, se = TRUE, color = "#555555", fill = "#CCCCCC", linewidth = 0.80) +
    annotate("text", x = min(d$CD56pos_NK) + 0.04 * diff(range(d$CD56pos_NK)),
             y = max(d[[ycol]]) * 0.96, label = lbl, hjust = 0, size = 2.75, fontface = "bold.italic", family = "serif") +
    labs(title = "GSE225731", x = "CD56+CD16- NK", y = ycol) +
    theme_paper4_pub(base_size = 7.6) +
    theme(panel.border = element_rect(color = "black", fill = NA, linewidth = 0.60), axis.line = element_blank(),
          plot.title = element_text(size = 8.0, face = "bold", family = "serif", hjust = 0), plot.margin = margin(4, 6, 2, 4))
}
pI <- make_nk_scatter("TJC28")
pJ <- make_nk_scatter("VASM")

# ==============================================================================
# Panel K: Bulk GSE46750 OA CD56+CD16- NK Violin + Boxplot (Normal/reactive vs Inflammatory)
# ==============================================================================
g46750$group <- factor(g46750$group, levels = c("Normal/reactive", "Inflammatory"))
pv_k <- suppressWarnings(wilcox.test(CD56pos_NK ~ group, data = g46750)$p.value)
ymax_k <- max(g46750$CD56pos_NK, na.rm = TRUE); ymin_k <- min(g46750$CD56pos_NK, na.rm = TRUE)
dy_k <- max(ymax_k - ymin_k, 0.2)

pK <- ggplot(g46750, aes(x = group, y = CD56pos_NK, fill = group)) +
  geom_violin(alpha = 0.72, color = NA, trim = FALSE, width = 0.85) +
  geom_boxplot(width = 0.22, color = "#222222", linewidth = 0.45, outlier.shape = NA) +
  scale_fill_manual(values = c("Normal/reactive" = "#E2D5E7", "Inflammatory" = "#C8A6CE"), name = NULL) +
  annotate("text", x = 1.5, y = ymax_k + 0.14 * dy_k, label = fmt_p_pub(pv_k), size = 2.65, fontface = "bold") +
  scale_y_continuous(limits = c(ymin_k - 0.10 * dy_k, ymax_k + 0.24 * dy_k), breaks = pretty_breaks(n = 4)) +
  labs(title = "GSE46750 OA", x = NULL, y = "CD56+CD16- NK") +
  theme_paper4_pub(base_size = 7.4) +
  theme(panel.border = element_rect(color = "black", fill = NA, linewidth = 0.50), axis.line = element_blank(),
        axis.text.x = element_blank(), axis.ticks.x = element_blank(),
        plot.title = element_text(size = 7.8, face = "bold", hjust = 0.5),
        legend.position = "bottom", legend.direction = "vertical",
        legend.text = element_text(size = 6.2, face = "bold"),
        legend.key.height = unit(0.32, "cm"), legend.key.width = unit(0.32, "cm"),
        legend.spacing.y = unit(0.08, "cm"),
        plot.margin = margin(4, 6, 2, 4))

# ==============================================================================
# Compose Full Supp Figure 12 Matching Cropped Official Aspect Ratio (Panels A–K)
# ==============================================================================
orig_dims <- get_png_dims(file.path(base_dir, "intake", "figures_official", "SFig12.png"))
fig_w <- 14.0
fig_h <- fig_w / orig_dims$aspect
cat(sprintf("Official SFig12.png: %dx%d (AR=%.4f) -> Replica canvas: %.2f x %.2f in\n",
            orig_dims$width, orig_dims$height, orig_dims$aspect, fig_w, fig_h))

tag_panel <- function(p, letter, x = 0.008, y = 0.988) {
  ggdraw(p) + draw_label(letter, x = x, y = y, hjust = 0, vjust = 1, fontface = "bold", fontfamily = "serif", size = 12.5)
}

row1 <- plot_grid(tag_panel(pA, "A"), tag_panel(pB, "B"), nrow = 1, rel_widths = c(0.38, 0.62))
row2 <- plot_grid(tag_panel(pC, "C"), tag_panel(pD, "D"), nrow = 1, rel_widths = c(0.68, 0.32))
row3 <- plot_grid(tag_panel(pE, "E"), tag_panel(pF, "F"), tag_panel(pG, "G"), nrow = 1, rel_widths = c(0.38, 0.39, 0.23))
row4 <- plot_grid(tag_panel(pH, "H"), tag_panel(pI, "I"), tag_panel(pJ, "J"), tag_panel(pK, "K"),
                  nrow = 1, rel_widths = c(0.24, 0.27, 0.27, 0.22))

sfig12_final <- plot_grid(row1, row2, row3, row4, ncol = 1, rel_heights = c(0.24, 0.21, 0.29, 0.26)) +
  theme(plot.background = element_rect(fill = "white", color = NA))

save_fig_dual(sfig12_final, file.path(base_dir, "review", "sfig12_replica"), width_in = fig_w, height_in = fig_h, dpi = 300)
