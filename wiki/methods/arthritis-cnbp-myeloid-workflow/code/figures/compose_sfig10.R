#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Supplementary Figure 10 (Panels A–N, 14 Panels):
# Cross-Cohort & Cross-Species Validation of CNBP+ Macrophage Signatures:
# Real GSE243917 (E–F) & Real Mouse K/BxN GSE134420 (G–J) + Honest Exclusions (E-MTAB-8322 A–D, GSE211584 K–N).
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(Seurat)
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
s2_dir <- file.path(base_dir, "runs", "step02_clustering_annotation")
s4_dir <- file.path(base_dir, "runs", "step04_aucell_gsea_roc")
s9_dir <- file.path(base_dir, "runs", "step09_bulk_clinical_glm")

g24_umap <- read.csv(file.path(s9_dir, "gse243917_myeloid_validation.csv"), stringsAsFactors = FALSE)
g24_dot  <- read.csv(file.path(s9_dir, "gse243917_dotplot_markers.csv"), stringsAsFactors = FALSE)
ms_umap  <- read.csv(file.path(s2_dir, "mouse_ra_umap.csv"), stringsAsFactors = FALSE)
ms_deg   <- read.csv(file.path(s2_dir, "mouse_ra_deg.csv"), stringsAsFactors = FALSE)
ms_auc   <- read.csv(file.path(s4_dir, "mouse_ra_aucell_scores.csv"), stringsAsFactors = FALSE)
ms_rds   <- readRDS(file.path(s2_dir, "mouse_ra_clustered.rds"))

# --- Hard Anti-Placeholder Assertions ---
assert_no_flat_violin(g24_umap, "donor", "UMAP_1", "SFig10E_GSE243917_UMAP", min_nonzero_groups = 8L)
assert_no_flat_violin(ms_auc, "condition", "CNBP_macrophage_sig", "SFig10H_GSE134420_CNBP", min_nonzero_groups = 4L)
assert_no_flat_violin(ms_auc, "cluster", "Acute_inflam_antigen", "SFig10J_GSE134420_Acute", min_nonzero_groups = 5L)

g24_mat <- g24_dot %>% dplyr::select(cluster, gene, z_score) %>% pivot_wider(names_from = gene, values_from = z_score, values_fill = 0)
g24_m <- as.matrix(g24_mat[, -1, drop = FALSE]); rownames(g24_m) <- g24_mat$cluster
assert_heatmap_nonzero_variance(g24_m, "SFig10F_GSE243917_DotPlot")

# ==============================================================================
# Row 1 (Panels A–D): Honest Exclusion Cards for ArrayExpress E-MTAB-8322
# ==============================================================================
pA <- make_exclusion_slot("E-MTAB-8322 (Condition UMAP)", "excluded_external_cohort",
                          c("ArrayExpress E-MTAB-8322 RA/UA/Normal", "omitted under P1 local-data boundary."))
pB <- make_exclusion_slot("E-MTAB-8322 (Cluster Marker DotPlot)", "excluded_external_cohort",
                          c("ArrayExpress E-MTAB-8322 omitted under P1 boundary.", "No fabrication or external duplication."))
pC <- make_exclusion_slot("E-MTAB-8322 (CNBP+ Score)", "excluded_external_cohort",
                          c("RA vs Normal vs UA", "omitted under P1 boundary."))
pD <- make_exclusion_slot("E-MTAB-8322 (Acute Inflam)", "excluded_external_cohort",
                          c("Cluster 0-12 violins", "omitted under P1 boundary."))

# ==============================================================================
# Panel E: Real GSE243917 Human RA/OA Myeloid snRNA Donor UMAP (11 BRI Donors)
# ==============================================================================
donor_lvls <- sort(unique(g24_umap$donor))
donor_cols <- setNames(
  c("#E6B0AA", "#C39BD3", "#F5CBA7", "#A9DFBF", "#76D7C4", "#AED6F1",
    "#E67E22", "#85C1E9", "#D7BDE2", "#5DADE2", "#A3E4D7")[seq_along(donor_lvls)],
  donor_lvls
)
g24_umap$donor <- factor(g24_umap$donor, levels = donor_lvls)

pE_base <- ggplot(g24_umap, aes(x = UMAP_1, y = UMAP_2, color = donor)) +
  geom_point(size = 1.25, alpha = 0.85, stroke = 0) +
  scale_color_manual(values = donor_cols, name = NULL) +
  labs(title = "GSE243917") +
  guides(color = guide_legend(ncol = 1, override.aes = list(size = 2.6, alpha = 1)))

pE <- add_umap_l_axes(pE_base, g24_umap$UMAP_1, g24_umap$UMAP_2, frac = 0.25, text_size = 2.2, tight = TRUE) +
  theme(
    plot.title = element_text(size = 7.8, face = "bold", hjust = 0.5, margin = margin(b = 1)),
    legend.position = "right",
    legend.text = element_text(size = 5.6, face = "bold"),
    legend.key.height = unit(0.22, "cm"),
    plot.margin = margin(2, 2, 2, 2)
  )

# ==============================================================================
# Panel F: Real GSE243917 Cluster Marker DotPlot (#D3D3D3 -> #104E8B)
# ==============================================================================
g24_dot_p <- g24_dot %>%
  mutate(
    cluster = factor(as.character(cluster), levels = as.character(sort(unique(cluster)))),
    gene = factor(gene, levels = unique(g24_dot$gene)),
    expr_disp = pmax(pmin(mean_expr, 2.5), 0)
  )
vlines_f <- seq(3.5, length(unique(g24_dot$gene)) - 0.5, by = 3)

pF <- ggplot(g24_dot_p, aes(x = gene, y = cluster, size = pct_expr, color = expr_disp)) +
  geom_vline(xintercept = vlines_f, linetype = "dashed", color = "#777777", linewidth = 0.28) +
  geom_point(alpha = 0.92) +
  scale_color_gradient(low = "#D3D3D3", high = "#104E8B", name = "Average expression") +
  scale_size_continuous(range = c(1.0, 4.2), breaks = c(25, 50, 75), name = "Percent expressed") +
  labs(title = "GSE243917", x = NULL, y = NULL) +
  theme_paper4_pub(base_size = 7.0) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.50),
    axis.line = element_blank(),
    plot.title = element_text(size = 7.8, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.text.x = element_text(angle = 50, hjust = 1, size = 5.8, face = "bold"),
    axis.text.y = element_text(size = 6.6, face = "bold"),
    legend.position = "bottom",
    legend.box = "horizontal",
    legend.key.height = unit(0.20, "cm"),
    legend.key.width = unit(0.40, "cm"),
    legend.title = element_text(size = 6.0, face = "bold"),
    legend.text = element_text(size = 5.6),
    plot.margin = margin(2, 4, 2, 4)
  )

# ==============================================================================
# Panel G: Real GSE134420 Mouse K/BxN Condition UMAP + Smooth Density Contours
# ==============================================================================
sia_lvls <- c("SIA_5", "SIA_2", "SIA_1", "SIA_0")
sia_cols <- c("SIA_5" = "#73A2C6", "SIA_2" = "#E5A5B4", "SIA_1" = "#A6D68E", "SIA_0" = "#F2D974")
ms_umap$condition <- factor(ms_umap$condition, levels = sia_lvls)
lims_g <- tight_umap_limits(ms_umap$UMAP_1, ms_umap$UMAP_2)
cont_g <- build_cluster_kde_contours(ms_umap, "condition", lims_g$xlim, lims_g$ylim, level_frac = 0.25)

pG_base <- ggplot(ms_umap, aes(x = UMAP_1, y = UMAP_2, color = condition)) +
  geom_point(size = 1.15, alpha = 0.65, stroke = 0) +
  geom_path(data = cont_g, aes(x = UMAP_1, y = UMAP_2, group = contour_id, color = condition),
            linewidth = 0.55, alpha = 0.90, inherit.aes = FALSE) +
  scale_color_manual(values = sia_cols, name = NULL) +
  labs(title = "GSE134420") +
  guides(color = guide_legend(ncol = 1, override.aes = list(size = 2.6, alpha = 1)))

pG <- add_umap_l_axes(pG_base, ms_umap$UMAP_1, ms_umap$UMAP_2, frac = 0.25, text_size = 2.2, tight = TRUE) +
  theme(
    plot.title = element_text(size = 7.8, face = "bold", hjust = 0.5, margin = margin(b = 1)),
    legend.position = "right",
    legend.text = element_text(size = 6.2, face = "bold"),
    legend.key.height = unit(0.28, "cm"),
    plot.margin = margin(2, 2, 2, 2)
  )

# ==============================================================================
# Panel H: Real GSE134420 CNBP+ Macrophage AUCell Score Raincloud (SIA_5..SIA_0)
# ==============================================================================
ms_h <- ms_auc %>%
  filter(condition %in% sia_lvls, is.finite(CNBP_macrophage_sig)) %>%
  mutate(condition = factor(condition, levels = sia_lvls))
p52 <- suppressWarnings(wilcox.test(CNBP_macrophage_sig ~ condition, data = filter(ms_h, condition %in% c("SIA_5", "SIA_2")))$p.value)
p21 <- suppressWarnings(wilcox.test(CNBP_macrophage_sig ~ condition, data = filter(ms_h, condition %in% c("SIA_2", "SIA_1")))$p.value)
p10 <- suppressWarnings(wilcox.test(CNBP_macrophage_sig ~ condition, data = filter(ms_h, condition %in% c("SIA_1", "SIA_0")))$p.value)
ymax_h <- max(ms_h$CNBP_macrophage_sig, na.rm = TRUE); ymin_h <- min(ms_h$CNBP_macrophage_sig, na.rm = TRUE)
dy_h <- max(ymax_h - ymin_h, 0.02)
med_sia5 <- median(ms_h$CNBP_macrophage_sig[ms_h$condition == "SIA_5"], na.rm = TRUE)

pH <- ggplot(ms_h, aes(x = condition, y = CNBP_macrophage_sig, fill = condition)) +
  geom_hline(yintercept = med_sia5, linetype = "dashed", color = "#C43C2E", linewidth = 0.40) +
  gghalves::geom_half_violin(side = "r", alpha = 0.72, color = "#444444", linewidth = 0.25, width = 0.65, nudge = 0.05, trim = TRUE) +
  geom_boxplot(width = 0.22, color = "#222222", linewidth = 0.35, outlier.shape = NA, position = position_nudge(x = -0.10)) +
  scale_fill_manual(values = sia_cols, guide = "none") +
  annotate("segment", x = 1, xend = 2, y = ymax_h + 0.16 * dy_h, yend = ymax_h + 0.16 * dy_h, linewidth = 0.35) +
  annotate("text", x = 1.5, y = ymax_h + 0.22 * dy_h, label = fmt_p_pub(p52), size = 2.0, fontface = "bold") +
  annotate("segment", x = 2, xend = 3, y = ymax_h + 0.08 * dy_h, yend = ymax_h + 0.08 * dy_h, linewidth = 0.35) +
  annotate("text", x = 2.5, y = ymax_h + 0.13 * dy_h, label = fmt_p_pub(p21), size = 2.0, fontface = "bold") +
  annotate("segment", x = 3, xend = 4, y = ymax_h + 0.02 * dy_h, yend = ymax_h + 0.02 * dy_h, linewidth = 0.35) +
  annotate("text", x = 3.5, y = ymax_h + 0.06 * dy_h, label = fmt_p_pub(p10), size = 2.0, fontface = "bold") +
  scale_y_continuous(limits = c(ymin_h - 0.02 * dy_h, ymax_h + 0.30 * dy_h), breaks = pretty_breaks(n = 4)) +
  labs(title = "GSE134420", x = NULL, y = "CNBP+ macrophage") +
  theme_paper4_pub(base_size = 7.0) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.48),
    axis.line = element_blank(),
    plot.title = element_text(size = 7.8, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.text.x = element_text(angle = 45, hjust = 1, size = 6.2, face = "bold"),
    plot.margin = margin(2, 4, 2, 4)
  )

# ==============================================================================
# Panel I: Real GSE134420 Mouse Cluster Marker DotPlot (#D3D3D3 -> #104E8B)
# ==============================================================================
ex_ms <- GetAssayData(ms_rds, assay = "RNA", layer = "data")
cl_lvls_ms <- sort(unique(as.character(ms_rds$cluster)))
picked_i <- character(0); block_ends_i <- numeric(0)
for (cl in cl_lvls_ms) {
  top_g <- ms_deg %>%
    filter(cluster == cl, gene %in% rownames(ex_ms), !(gene %in% picked_i)) %>%
    arrange(desc(avg_log2FC)) %>% pull(gene)
  sel <- head(top_g, 3)
  picked_i <- c(picked_i, sel)
  block_ends_i <- c(block_ends_i, length(picked_i))
}
cl_vec_ms <- as.character(ms_rds$cluster)
dot_df_i <- bind_rows(lapply(picked_i, function(g) {
  v <- as.numeric(ex_ms[g, ])
  df_g <- data.frame(cluster = cl_vec_ms, val = v) %>%
    group_by(cluster) %>%
    summarise(mean_expr = mean(val), pct_expr = 100 * mean(val > 0), .groups = "drop")
  sv <- sd(df_g$mean_expr)
  df_g$scaled_expr <- if (is.finite(sv) && sv > 1e-8) (df_g$mean_expr - mean(df_g$mean_expr)) / sv else 0
  df_g$gene <- g
  df_g
})) %>%
  mutate(cluster = factor(cluster, levels = cl_lvls_ms), gene = factor(gene, levels = picked_i),
         expr_disp = pmax(pmin(scaled_expr, 2.2), -1.0))

dot_w_i <- dot_df_i %>% dplyr::select(cluster, gene, scaled_expr) %>% pivot_wider(names_from = gene, values_from = scaled_expr, values_fill = 0)
dot_m_i <- as.matrix(dot_w_i[, -1, drop = FALSE]); rownames(dot_m_i) <- dot_w_i$cluster
assert_heatmap_nonzero_variance(dot_m_i, "SFig10I_GSE134420_DotPlot")

pI <- ggplot(dot_df_i, aes(x = gene, y = cluster, size = pct_expr, color = expr_disp)) +
  geom_vline(xintercept = block_ends_i[-length(block_ends_i)] + 0.5, linetype = "dashed", color = "#777777", linewidth = 0.28) +
  geom_point(alpha = 0.92) +
  scale_color_gradient(low = "#D3D3D3", high = "#104E8B", name = "Average expression") +
  scale_size_continuous(range = c(1.0, 4.2), breaks = c(25, 50, 75), name = "Percent expressed") +
  labs(title = "GSE134420", x = NULL, y = NULL) +
  theme_paper4_pub(base_size = 7.0) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.50),
    axis.line = element_blank(),
    plot.title = element_text(size = 7.8, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.text.x = element_text(angle = 50, hjust = 1, size = 5.8, face = "bold"),
    axis.text.y = element_text(size = 6.6, face = "bold"),
    legend.position = "bottom", legend.box = "horizontal",
    legend.key.height = unit(0.20, "cm"), legend.key.width = unit(0.40, "cm"),
    legend.title = element_text(size = 6.0, face = "bold"), legend.text = element_text(size = 5.6),
    plot.margin = margin(2, 4, 2, 4)
  )

# ==============================================================================
# Panel J: Real GSE134420 Acute_inflam_antigen Violin + Boxplot + Dashed Median Trend
# ==============================================================================
ms_j <- ms_auc %>% filter(is.finite(Acute_inflam_antigen)) %>% mutate(cluster = factor(cluster, levels = cl_lvls_ms))
kw_j <- stats::kruskal.test(Acute_inflam_antigen ~ cluster, data = ms_j)$p.value
med_j <- ms_j %>% group_by(cluster) %>% summarise(med = median(Acute_inflam_antigen, na.rm = TRUE), .groups = "drop")
ms_cl_cols <- setNames(c("#DAE59E", "#A2D79A", "#5FB665", "#F6D682", "#F3A683", "#8CCCE2")[seq_along(cl_lvls_ms)], cl_lvls_ms)
ymax_j <- max(ms_j$Acute_inflam_antigen, na.rm = TRUE)

pJ <- ggplot(ms_j, aes(x = cluster, y = Acute_inflam_antigen, fill = cluster, color = cluster)) +
  geom_violin(alpha = 0.55, linewidth = 0.30, trim = TRUE, scale = "width") +
  geom_boxplot(width = 0.20, fill = "white", color = "#222222", linewidth = 0.34, outlier.shape = NA) +
  geom_line(data = med_j, aes(x = as.numeric(cluster), y = med), inherit.aes = FALSE,
            linetype = "dashed", color = "#333333", linewidth = 0.45) +
  scale_fill_manual(values = ms_cl_cols, guide = "none") +
  scale_color_manual(values = ms_cl_cols, guide = "none") +
  annotate("text", x = (length(cl_lvls_ms) + 1) / 2, y = ymax_j * 1.07, label = fmt_p_pub(kw_j), size = 2.45, fontface = "bold") +
  scale_y_continuous(limits = c(min(ms_j$Acute_inflam_antigen, 0), ymax_j * 1.15), breaks = pretty_breaks(n = 4)) +
  labs(title = "GSE134420", x = NULL, y = "Regulation of acute inflammatory\nresponse to antigenic stimulus") +
  theme_paper4_pub(base_size = 7.0) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.48),
    axis.line = element_blank(),
    plot.title = element_text(size = 7.8, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.text = element_text(size = 6.2, face = "bold"),
    axis.title.y = element_text(size = 6.6, face = "bold"),
    plot.margin = margin(2, 4, 2, 4)
  )

# ==============================================================================
# Panels K, L, M, N: Honest Exclusion Cards for Mouse ACLR OA GSE211584
# (Using visually verified final panel letter N!)
# ==============================================================================
pK <- make_exclusion_slot("GSE211584 (Sample UMAP)", "excluded_external_cohort",
                          c("Mouse ACLR OA dataset GSE211584", "omitted under P1 boundary."))
pL <- make_exclusion_slot("GSE211584 (Cell Subtypes UMAP)", "excluded_external_cohort",
                          c("Mouse ACLR OA dataset GSE211584", "omitted under P1 boundary."))
pM <- make_exclusion_slot("GSE211584 (CNBP+ Macrophage Score)", "excluded_external_cohort",
                          c("ACLR_7d vs ACLR_28d vs Sham", "omitted under P1 boundary."))
pN <- make_exclusion_slot("GSE211584 (Cell-Type Marker DotPlot)", "excluded_external_cohort",
                          c("Official Fig S10N marker DotPlot for GSE211584",
                            "omitted honestly under P1 boundary without fabrication."))

# ==============================================================================
# Compose Full Supp Figure 10 Matching Cropped Official Aspect Ratio (Panels A–N)
# ==============================================================================
orig_dims <- get_png_dims(file.path(base_dir, "intake", "figures_official", "SFig10.png"))
fig_w <- 15.0
fig_h <- fig_w / orig_dims$aspect
cat(sprintf("Official SFig10.png: %dx%d (AR=%.4f) -> Replica canvas: %.2f x %.2f in\n",
            orig_dims$width, orig_dims$height, orig_dims$aspect, fig_w, fig_h))

tag_panel <- function(p, letter, x = 0.010, y = 0.988) {
  ggdraw(p) + draw_label(letter, x = x, y = y, hjust = 0, vjust = 1, fontface = "bold", size = 11)
}

row1 <- plot_grid(tag_panel(pA, "A"), tag_panel(pB, "B"), tag_panel(pC, "C"), tag_panel(pD, "D"),
                  nrow = 1, rel_widths = c(0.18, 0.44, 0.16, 0.22))
row2 <- plot_grid(tag_panel(pE, "E"), tag_panel(pF, "F"), tag_panel(pG, "G"), tag_panel(pH, "H"),
                  nrow = 1, rel_widths = c(0.24, 0.34, 0.22, 0.20))
row3 <- plot_grid(tag_panel(pI, "I"), tag_panel(pJ, "J"), tag_panel(pK, "K"), tag_panel(pL, "L"),
                  nrow = 1, rel_widths = c(0.32, 0.24, 0.22, 0.22))
row4 <- plot_grid(tag_panel(pM, "M"), tag_panel(pN, "N"),
                  nrow = 1, rel_widths = c(0.25, 0.75))

sfig10_final <- plot_grid(row1, row2, row3, row4, ncol = 1, rel_heights = c(0.24, 0.28, 0.28, 0.20)) +
  theme(plot.background = element_rect(fill = "white", color = NA))

save_fig_dual(sfig10_final, file.path(base_dir, "review", "sfig10_replica"), width_in = fig_w, height_in = fig_h, dpi = 300)
