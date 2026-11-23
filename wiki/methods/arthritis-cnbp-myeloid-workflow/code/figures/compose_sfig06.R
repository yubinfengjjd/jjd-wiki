#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Supplementary Figure 6 (Panels A–I):
# Synovial Myeloid Atlas, Marker DotPlots, PB CNBP+ Signature Ridgeline,
# Synovium LODO AUC Heatmap & Spatial Validation (T/NK Negative Control & CNBP_CD68).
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
s4_dir <- file.path(base_dir, "runs", "step04_aucell_gsea_roc")
s8_dir <- file.path(base_dir, "runs", "step08_spatial_spottedpy")

sy_umap   <- read.csv(file.path(s2_dir, "synovium_myeloid_umap.csv"), stringsAsFactors = FALSE)
sy_deg    <- read.csv(file.path(s2_dir, "synovium_myeloid_deg.csv"), stringsAsFactors = FALSE)
sy_rds    <- readRDS(file.path(s2_dir, "synovium_myeloid.rds"))
sy_aucell <- read.csv(file.path(s4_dir, "synovium_myeloid_aucell_scores.csv"), stringsAsFactors = FALSE)
sy_lodo   <- read.csv(file.path(s4_dir, "synovium_lodo_auc.csv"), stringsAsFactors = FALSE)
sp_57     <- read.csv(file.path(s8_dir, "GSM7146857_spatial_enriched.csv"), stringsAsFactors = FALSE)
sp_58     <- read.csv(file.path(s8_dir, "GSM7146858_spatial_enriched.csv"), stringsAsFactors = FALSE)

cond_cols <- unlist(pal$conditions)
sy_st_levels <- names(pal$synovium_myeloid_subtypes)
sy_st_cols   <- unlist(pal$synovium_myeloid_subtypes)
ex_sy <- GetAssayData(sy_rds, assay = "RNA", layer = "data")

# --- Hard Anti-Placeholder Assertions ---
assert_no_flat_violin(sy_aucell, "subtype", "PB_CNBP_monocyte_sig", "SFig6D_PB_CNBP_Sig", min_nonzero_groups = 8L)
assert_no_flat_violin(sy_aucell, "subtype", "Acute_inflam_antigen", "SFig6F_Acute_Inflam", min_nonzero_groups = 8L)

lodo_wide <- sy_lodo %>%
  dplyr::select(dataset, log2fc, auc) %>%
  pivot_wider(names_from = dataset, values_from = auc)
lodo_mat <- as.matrix(lodo_wide[, -1, drop = FALSE])
rownames(lodo_mat) <- lodo_wide$log2fc
assert_heatmap_nonzero_variance(lodo_mat, "SFig6G_Synovium_LODO_AUC")

# ==============================================================================
# Panel A: Synovium Myeloid Condition UMAP
# ==============================================================================
sy_conds <- intersect(c("AS", "IA", "OA", "PsA", "RA"), unique(sy_umap$condition))
sy_umap$condition <- factor(sy_umap$condition, levels = sy_conds)

pA_base <- ggplot(sy_umap, aes(x = UMAP_1, y = UMAP_2, color = condition)) +
  geom_point(size = 2.25, alpha = 0.90, stroke = 0) +
  scale_color_manual(values = cond_cols[sy_conds], name = NULL) +
  guides(color = guide_legend(ncol = 1, override.aes = list(size = 3.2, alpha = 1)))

pA <- add_umap_l_axes(pA_base, sy_umap$UMAP_1, sy_umap$UMAP_2, frac = 0.25, text_size = 2.8, tight = TRUE, q_low = 0.025, q_high = 0.985) +
  theme(
    legend.position = "right",
    legend.text = element_text(size = 7.6, face = "bold", family = "serif"),
    legend.key.height = unit(0.36, "cm"),
    plot.margin = margin(4, 2, 4, 4)
  )

# ==============================================================================
# Panel B: 5-Gene Synovium Myeloid Feature UMAPs (CD14, FCGR3A, C1QB, S100B, BATF3)
# ==============================================================================
genes_b <- c("CD14", "FCGR3A", "C1QB", "S100B", "BATF3")
for (g in genes_b) {
  sy_umap[[g]] <- as.numeric(ex_sy[g, sy_umap$cell_id])
}
sy_green <- c("#EAECE6", "#C8E2B4", "#84BE54", "#4D9A2A")
gmax_b <- max(sapply(genes_b, function(g) quantile(sy_umap[[g]], 0.99, na.rm = TRUE)), 1.5)

make_s6b_feat <- function(gene_col, show_axes = FALSE) {
  d <- sy_umap %>% arrange(.data[[gene_col]]) %>% mutate(val = pmin(.data[[gene_col]], gmax_b))
  p <- ggplot(d, aes(x = UMAP_1, y = UMAP_2, color = val)) +
    geom_point(size = 1.85, alpha = 0.90, stroke = 0) +
    scale_color_gradientn(colours = sy_green, limits = c(0, gmax_b), name = "Expression") +
    labs(title = gene_col)
  if (show_axes) {
    p <- add_umap_l_axes(p, d$UMAP_1, d$UMAP_2, frac = 0.28, text_size = 2.4, tight = TRUE, q_low = 0.025, q_high = 0.985)
  } else {
    lims <- tight_umap_limits(d$UMAP_1, d$UMAP_2, q_low = 0.025, q_high = 0.985)
    p <- p + coord_fixed(ratio = diff(lims$xlim) / diff(lims$ylim), xlim = lims$xlim, ylim = lims$ylim) + theme_void(base_family = "serif")
  }
  p + theme(
    plot.title = element_text(size = 8.0, face = "bold", family = "serif", hjust = 0.5, margin = margin(b = 1)),
    legend.position = "none",
    plot.margin = margin(2, 2, 2, 2)
  )
}

# Standalone colorbar legend in bottom-right slot 6
pB_leg_src <- ggplot(data.frame(x = 1, y = 1, v = c(0, gmax_b)), aes(x, y, color = v)) +
  geom_point() +
  scale_color_gradientn(colours = sy_green, limits = c(0, gmax_b), name = "Expression", breaks = pretty_breaks(n = 4)) +
  theme_void(base_family = "serif") +
  theme(
    legend.title = element_text(size = 8.0, face = "bold", family = "serif"),
    legend.text = element_text(size = 7.2, face = "bold", family = "serif"),
    legend.key.height = unit(0.85, "cm"),
    legend.key.width = unit(0.28, "cm")
  )
pB_leg <- ggdraw() + draw_grob(cowplot::get_legend(pB_leg_src), x = 0.25, y = 0.10, width = 0.50, height = 0.80)

pB <- plot_grid(
  make_s6b_feat("CD14", FALSE),
  make_s6b_feat("FCGR3A", FALSE),
  make_s6b_feat("C1QB", FALSE),
  make_s6b_feat("S100B", TRUE),
  make_s6b_feat("BATF3", FALSE),
  pB_leg,
  nrow = 2, ncol = 3
)

# ==============================================================================
# Panel C: 10-Subtype Synovium Myeloid Marker DotPlot (#D3D3D3 -> #104E8B)
# ==============================================================================
def_genes_sy <- c("C1QC", "S100A6", "IL1B", "APOE", "INHBA", "CNBP", "EML4", "CD93", "CPNE3", "CSF3R")
names(def_genes_sy) <- sy_st_levels
picked_c <- character(0)
block_ends_c <- numeric(0)

for (st in sy_st_levels) {
  dg <- def_genes_sy[[st]]
  top_st <- sy_deg %>%
    filter(cluster == st, gene %in% rownames(ex_sy), !(gene %in% picked_c)) %>%
    arrange(desc(avg_log2FC)) %>%
    pull(gene)
  cand <- unique(c(if (dg %in% rownames(ex_sy) && !(dg %in% picked_c)) dg else character(0), top_st))
  sel <- head(cand, 4)
  picked_c <- c(picked_c, sel)
  block_ends_c <- c(block_ends_c, length(picked_c))
}

st_vec_sy <- as.character(sy_rds$subtype)
dot_rows_c <- lapply(picked_c, function(g) {
  v <- as.numeric(ex_sy[g, ])
  df_g <- data.frame(subtype = st_vec_sy, val = v) %>%
    group_by(subtype) %>%
    summarise(mean_expr = mean(val), pct_expr = 100 * mean(val > 0), .groups = "drop")
  sv <- sd(df_g$mean_expr)
  df_g$scaled_expr <- if (is.finite(sv) && sv > 1e-8) (df_g$mean_expr - mean(df_g$mean_expr)) / sv else 0
  df_g$gene <- g
  df_g
})
dot_df_c <- bind_rows(dot_rows_c) %>%
  mutate(
    subtype = factor(subtype, levels = sy_st_levels),
    gene = factor(gene, levels = picked_c),
    expr_disp = pmax(pmin(scaled_expr, 2.5), -1.0)
  )

dot_wide_c <- dot_df_c %>% dplyr::select(subtype, gene, scaled_expr) %>% pivot_wider(names_from = gene, values_from = scaled_expr, values_fill = 0)
dot_mat_c <- as.matrix(dot_wide_c[, -1, drop = FALSE]); rownames(dot_mat_c) <- dot_wide_c$subtype
assert_heatmap_nonzero_variance(dot_mat_c, "SFig6C_Synovium_Myeloid_DotPlot")

vlines_c <- block_ends_c[-length(block_ends_c)] + 0.5

pC <- ggplot(dot_df_c, aes(x = gene, y = subtype, size = pct_expr, color = expr_disp)) +
  geom_vline(xintercept = vlines_c, linetype = "dashed", color = "#666666", linewidth = 0.40) +
  geom_point(alpha = 0.94) +
  scale_color_gradientn(colours = c("#FAF5F5", "#EAA5A8", "#C4454D"), name = "Average expression") +
  scale_size_continuous(range = c(1.0, 4.4), breaks = c(25, 50, 75), name = "Percent expressed") +
  labs(x = NULL, y = NULL) +
  theme_paper4_pub(base_size = 7.8) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.65),
    axis.line = element_blank(),
    axis.text.x = element_text(angle = 48, hjust = 1, size = 6.5, face = "bold", family = "serif"),
    axis.text.y = element_text(size = 7.4, face = "bold", family = "serif"),
    legend.position = "bottom",
    legend.box = "horizontal",
    legend.key.height = unit(0.24, "cm"),
    legend.key.width = unit(0.55, "cm"),
    legend.title = element_text(size = 7.2, face = "bold", family = "serif"),
    legend.text = element_text(size = 6.8, face = "bold", family = "serif"),
    plot.margin = margin(4, 8, 2, 6)
  )

# ==============================================================================
# Panel D: PB_CNBP_monocyte_sig Spectral Density Ridgeline (ggridges)
# ==============================================================================
d_rid <- sy_aucell %>%
  filter(subtype %in% sy_st_levels, is.finite(PB_CNBP_monocyte_sig)) %>%
  mutate(subtype = factor(subtype, levels = sy_st_levels))
kw_d <- stats::kruskal.test(PB_CNBP_monocyte_sig ~ subtype, data = d_rid)$p.value
cnbp_med_d <- median(d_rid$PB_CNBP_monocyte_sig[d_rid$subtype == "CNBP+ macrophage"], na.rm = TRUE)

pD <- ggplot(d_rid, aes(x = PB_CNBP_monocyte_sig, y = subtype, fill = after_stat(density))) +
  ggridges::geom_density_ridges_gradient(scale = 1.65, rel_min_height = 0.01, color = "#222222", linewidth = 0.35) +
  geom_vline(xintercept = cnbp_med_d, linetype = "dashed", color = "#B01E22", linewidth = 0.55) +
  scale_fill_gradientn(
    colours = c("#3B528B", "#4EC3C7", "#AEE084", "#FDE725", "#F1705D", "#B62B3E"),
    name = "Cell density",
    breaks = range(c(0, 1)), labels = c("Low", "High")
  ) +
  annotate("text", x = median(range(d_rid$PB_CNBP_monocyte_sig)), y = length(sy_st_levels) + 1.65,
           label = fmt_p_pub(kw_d), size = 2.8, fontface = "bold") +
  labs(x = "AUCell score", y = NULL) +
  coord_cartesian(ylim = c(0.8, length(sy_st_levels) + 2.10), clip = "off") +
  theme_paper4_pub(base_size = 7.5) +
  theme(
    axis.text.y = element_text(size = 6.8, face = "bold"),
    axis.text.x = element_text(size = 6.8, face = "bold"),
    axis.title.x = element_text(size = 7.6, face = "bold"),
    legend.position = "bottom",
    legend.title = element_text(size = 7.0, face = "bold", hjust = 0.5),
    legend.key.height = unit(0.22, "cm"),
    legend.key.width = unit(0.85, "cm"),
    legend.text = element_text(size = 6.4, face = "bold"),
    plot.margin = margin(6, 6, 2, 4)
  ) +
  guides(fill = guide_colorbar(ticks = FALSE, label = TRUE, title.position = "top"))

# ==============================================================================
# Panel E: 4-Macrophage x 10-Gene DotPlot (#D3D3D3 -> #104E8B)
# ==============================================================================
mac4 <- c("C1QC+ macrophage", "APOE+ macrophage", "INHBA+ macrophage", "CNBP+ macrophage")
genes_e <- c("MERTK", "MRC1", "ID2", "ICAM1", "TREM2", "FOLR2", "CD48", "SPP1", "ISG15", "CLEC10A")
mac_idx <- which(st_vec_sy %in% mac4)
st_mac <- st_vec_sy[mac_idx]

dot_rows_e <- lapply(genes_e, function(g) {
  v <- as.numeric(ex_sy[g, mac_idx])
  df_g <- data.frame(subtype = st_mac, val = v) %>%
    group_by(subtype) %>%
    summarise(mean_expr = mean(val), pct_expr = 100 * mean(val > 0), .groups = "drop")
  df_g$gene <- g
  df_g
})
dot_df_e <- bind_rows(dot_rows_e) %>%
  mutate(
    subtype = factor(subtype, levels = mac4),
    gene = factor(gene, levels = rev(genes_e))
  )

dot_wide_e <- dot_df_e %>% dplyr::select(gene, subtype, mean_expr) %>% pivot_wider(names_from = subtype, values_from = mean_expr, values_fill = 0)
dot_mat_e <- as.matrix(dot_wide_e[, -1, drop = FALSE]); rownames(dot_mat_e) <- dot_wide_e$gene
assert_heatmap_nonzero_variance(dot_mat_e, "SFig6E_Macrophage_10Gene_DotPlot")

pE <- ggplot(dot_df_e, aes(x = subtype, y = gene, size = pct_expr, color = mean_expr)) +
  geom_point(alpha = 0.94) +
  scale_color_gradient(low = "#D3D3D3", high = "#104E8B", name = "Average expression") +
  scale_size_continuous(range = c(1.2, 5.2), breaks = c(20, 40, 60), name = "Percent expressed") +
  labs(x = NULL, y = NULL) +
  theme_paper4_pub(base_size = 7.4) +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1, size = 6.8, face = "bold"),
    axis.text.y = element_text(size = 7.0, face = "bold"),
    legend.position = "right",
    legend.title = element_text(size = 6.8, face = "bold"),
    legend.text = element_text(size = 6.4, face = "bold"),
    legend.key.height = unit(0.28, "cm"),
    legend.key.width = unit(0.32, "cm"),
    plot.margin = margin(6, 2, 2, 2)
  )

# ==============================================================================
# Panel F: Acute_inflam_antigen AUCell Violin + Boxplot + Dashed Median Line
# ==============================================================================
d_f <- sy_aucell %>%
  filter(subtype %in% sy_st_levels, is.finite(Acute_inflam_antigen)) %>%
  mutate(subtype = factor(subtype, levels = sy_st_levels))
kw_f <- stats::kruskal.test(Acute_inflam_antigen ~ subtype, data = d_f)$p.value
med_f <- d_f %>%
  group_by(subtype) %>%
  summarise(med = median(Acute_inflam_antigen, na.rm = TRUE), .groups = "drop")
cnbp_med_f <- med_f$med[med_f$subtype == "CNBP+ macrophage"]
ymax_f <- max(d_f$Acute_inflam_antigen, na.rm = TRUE)

pF <- ggplot(d_f, aes(x = subtype, y = Acute_inflam_antigen, fill = subtype, color = subtype)) +
  geom_hline(yintercept = cnbp_med_f, linetype = "dotted", color = "#3B6FA0", linewidth = 0.55) +
  geom_violin(alpha = 0.50, linewidth = 0.32, trim = TRUE, scale = "width") +
  geom_boxplot(width = 0.18, fill = "white", color = "#222222", linewidth = 0.35, outlier.shape = NA) +
  geom_line(data = med_f, aes(x = as.numeric(subtype), y = med), inherit.aes = FALSE,
            linetype = "dashed", color = "#333333", linewidth = 0.45) +
  scale_fill_manual(values = sy_st_cols, guide = "none") +
  scale_color_manual(values = sy_st_cols, guide = "none") +
  annotate("text", x = 5.5, y = ymax_f * 1.06, label = fmt_p_pub(kw_f), size = 2.75, fontface = "bold") +
  scale_y_continuous(limits = c(min(d_f$Acute_inflam_antigen, 0), ymax_f * 1.13), breaks = pretty_breaks(n = 4)) +
  labs(x = NULL, y = "Regulation of acute inflammatory\nresponse to antigenic stimulus") +
  theme_paper4_pub(base_size = 7.4) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.55),
    axis.line = element_blank(),
    axis.text.x = element_text(angle = 45, hjust = 1, size = 6.4, face = "bold"),
    axis.text.y = element_text(size = 6.6, face = "bold"),
    axis.title.y = element_text(size = 7.1, face = "bold"),
    plot.margin = margin(6, 6, 2, 4)
  )

# ==============================================================================
# Panel G: Synovium LODO AUC Steel-Blue Heatmap + Honest Boundary Note
# ==============================================================================
sy_lodo_p <- sy_lodo %>%
  mutate(
    log2fc_lab = factor(sprintf("%.1f", log2fc), levels = c("0.1", "0.2", "0.3")),
    dataset = factor(dataset, levels = c("GSE216883", "GSE181082", "GSE161500")),
    auc_lbl = sprintf("%.3f", auc)
  )

pG_heat <- ggplot(sy_lodo_p, aes(x = dataset, y = log2fc_lab, fill = auc)) +
  geom_tile(color = "white", linewidth = 0.85) +
  geom_text(aes(label = auc_lbl), size = 2.7, fontface = "bold", color = "black") +
  scale_fill_gradientn(
    colours = c("#F7FAFD", "#AEC7E6", "#5E8BC2", "#345E99"),
    limits = c(0, 1), breaks = c(0, 0.5, 1), labels = c("0.0", "0.5", "1.0"),
    name = "Area under curve"
  ) +
  scale_x_discrete(expand = c(0, 0)) +
  scale_y_discrete(position = "right", expand = c(0, 0)) +
  labs(title = "Synovium", x = NULL, y = "Log2 fold change") +
  theme_paper4_pub(base_size = 7.5) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.55),
    axis.line = element_blank(),
    axis.text.x = element_text(angle = 40, hjust = 1, size = 6.8, face = "bold"),
    axis.text.y.right = element_text(size = 7.0, face = "bold"),
    axis.title.y.right = element_text(size = 7.2, face = "bold", angle = 90),
    plot.title = element_text(size = 8.0, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    legend.position = "bottom",
    legend.title.position = "top",
    legend.title = element_text(size = 6.8, face = "bold", hjust = 0.5),
    legend.key.height = unit(0.20, "cm"),
    legend.key.width = unit(0.95, "cm"),
    legend.text = element_text(size = 6.2, face = "bold"),
    plot.margin = margin(4, 4, 1, 6)
  )

pG_note <- ggplot() +
  annotate("rect", xmin = 0, xmax = 1, ymin = 0, ymax = 1, fill = "#F5F8FC", color = "#8FA3BF", linewidth = 0.4) +
  annotate("text", x = 0.5, y = 0.5,
           label = "excluded_external_cohort: 7 external synovial cohorts\n(SCP469, GSE216884, GSE200815, GSE155527, E-MTAB, etc.)",
           size = 1.95, color = "#334E68", fontface = "bold", lineheight = 1.15) +
  coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
  theme_void() + theme(plot.margin = margin(1, 6, 2, 6))

pG <- plot_grid(pG_heat, pG_note, ncol = 1, rel_heights = c(0.82, 0.18))

# ==============================================================================
# Panel H: Spatial T/NK Negative Control (ssGSEA_TNK_neg_ctrl) + SDY2213 Exclusion
# ==============================================================================
sp_all <- bind_rows(sp_57, sp_58)
assert_no_flat_violin(filter(sp_all, tnk_spot_class %in% c("CNBP+ macrophage", "T/NK cell")),
                      "tnk_spot_class", "ssGSEA_TNK_neg_ctrl", "SFig6H_Spatial_TNK", min_nonzero_groups = 2L)
assert_no_flat_violin(filter(sp_all, mye_spot_class %in% c("CNBP+ macrophage", "Other myeloid")),
                      "mye_spot_class", "CNBP_CD68", "SFig6I_Spatial_CNBP_CD68", min_nonzero_groups = 2L)

make_s6_sp_box <- function(df_sp, slide_id, grp_col, grp_lvls, grp_cols, val_col, y_lab = NULL) {
  d <- df_sp %>%
    filter(sample == slide_id, .data[[grp_col]] %in% grp_lvls, is.finite(.data[[val_col]])) %>%
    mutate(grp = factor(.data[[grp_col]], levels = grp_lvls))
  pv <- suppressWarnings(wilcox.test(d[[val_col]] ~ d$grp)$p.value)
  ymax_v <- max(d[[val_col]], na.rm = TRUE)
  ymin_v <- min(d[[val_col]], na.rm = TRUE)
  dy <- max(ymax_v - ymin_v, 0.1)

  ggplot(d, aes(x = grp, y = .data[[val_col]], fill = grp)) +
    geom_boxplot(width = 0.56, color = "#222222", linewidth = 0.45, outlier.shape = NA) +
    scale_fill_manual(values = grp_cols, guide = "none") +
    annotate("text", x = 1.5, y = ymax_v + 0.08 * dy, label = fmt_p_pub(pv), size = 2.6, fontface = "bold") +
    scale_y_continuous(limits = c(ymin_v - 0.03 * dy, ymax_v + 0.16 * dy), breaks = pretty_breaks(n = 4)) +
    labs(title = slide_id, x = NULL, y = y_lab) +
    theme_paper4_pub(base_size = 7.4) +
    theme(
      plot.title = element_text(size = 7.8, face = "bold", hjust = 0.5, margin = margin(b = 2)),
      axis.text.x = element_blank(),
      axis.text.y = element_text(size = 6.6, face = "bold"),
      axis.title.y = element_text(size = 7.4, face = "bold"),
      plot.margin = margin(4, 4, 2, 4)
    )
}

tnk_lvls <- c("CNBP+ macrophage", "T/NK cell")
tnk_cols <- c("CNBP+ macrophage" = "#F6D682", "T/NK cell" = "#A9CF86")
pH_excl <- make_exclusion_slot(
  header_label = "RA Slides (RA3A, RA3B, RA6A, RA6B)",
  badge_text = "excluded_external_cohort (SDY2213)",
  body_lines = c(
    "ImmPort SDY2213 RA Visium slides",
    "require login-gated download.",
    "Only open PsA slides (GSM7146857,",
    "GSM7146858) are analyzed locally."
  )
)
pH_57 <- make_s6_sp_box(sp_all, "GSM7146857", "tnk_spot_class", tnk_lvls, tnk_cols, "ssGSEA_TNK_neg_ctrl", "T/NK genes")
pH_58 <- make_s6_sp_box(sp_all, "GSM7146858", "tnk_spot_class", tnk_lvls, tnk_cols, "ssGSEA_TNK_neg_ctrl", NULL)

pH_leg_plot <- ggplot() +
  annotate("rect", xmin = 0.24, xmax = 0.27, ymin = 0.25, ymax = 0.75, fill = tnk_cols["CNBP+ macrophage"], color = "#222222", linewidth = 0.45) +
  annotate("text", x = 0.285, y = 0.50, label = "CNBP+ macrophage", hjust = 0, size = 2.75, fontface = "bold") +
  annotate("rect", xmin = 0.56, xmax = 0.59, ymin = 0.25, ymax = 0.75, fill = tnk_cols["T/NK cell"], color = "#222222", linewidth = 0.45) +
  annotate("text", x = 0.605, y = 0.50, label = "T/NK cell", hjust = 0, size = 2.75, fontface = "bold") +
  coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
  theme_void()
pH_top <- plot_grid(pH_excl, pH_57, pH_58, nrow = 1, rel_widths = c(0.46, 0.28, 0.26))
pH <- plot_grid(pH_top, pH_leg_plot, ncol = 1, rel_heights = c(0.86, 0.14))

# ==============================================================================
# Panel I: Spatial CNBP_CD68 Expression + SDY2213 Exclusion
# ==============================================================================
mye_lvls <- c("CNBP+ macrophage", "Other myeloid")
mye_cols <- c("CNBP+ macrophage" = "#F6D682", "Other myeloid" = "#8FAADC")
pI_excl <- make_exclusion_slot(
  header_label = "RA Slides (RA3A, RA3B, RA6A, RA6B)",
  badge_text = "excluded_external_cohort (SDY2213)",
  body_lines = c(
    "ImmPort SDY2213 RA Visium slides omitted under P1 boundary.",
    "Open GEO PsA Visium slides GSM7146857 & GSM7146858 shown right."
  )
)
pI_57 <- make_s6_sp_box(sp_all, "GSM7146857", "mye_spot_class", mye_lvls, mye_cols, "CNBP_CD68", "CNBP_CD68")
pI_58 <- make_s6_sp_box(sp_all, "GSM7146858", "mye_spot_class", mye_lvls, mye_cols, "CNBP_CD68", NULL)

pI_leg <- ggplot(data.frame(g = factor(mye_lvls, levels = mye_lvls), x = 1:2, y = 1:2), aes(x, y, fill = g)) +
  geom_tile(color = NA) +
  scale_fill_manual(values = mye_cols, name = NULL) +
  theme_void() +
  theme(legend.position = "right", legend.text = element_text(size = 7.6, face = "bold"), legend.key.size = unit(0.42, "cm"))

pI <- plot_grid(pI_excl, pI_57, pI_58, cowplot::get_legend(pI_leg), nrow = 1, rel_widths = c(0.42, 0.22, 0.20, 0.16))

# ==============================================================================
# Compose Full Supp Figure 6 Matching Cropped Official Aspect Ratio
# ==============================================================================
orig_dims <- get_png_dims(file.path(base_dir, "intake", "figures_official", "SFig6.png"))
fig_w <- 13.5
fig_h <- fig_w / orig_dims$aspect
cat(sprintf("Official SFig6.png: %dx%d (AR=%.4f) -> Replica canvas: %.2f x %.2f in\n",
            orig_dims$width, orig_dims$height, orig_dims$aspect, fig_w, fig_h))

tag_panel <- function(p, letter, x = 0.008, y = 0.988) {
  ggdraw(p) + draw_label(letter, x = x, y = y, hjust = 0, vjust = 1, fontface = "bold", fontfamily = "serif", size = 13)
}

row1 <- plot_grid(tag_panel(pA, "A"), tag_panel(pB, "B"), nrow = 1, rel_widths = c(0.40, 0.60))
row2 <- tag_panel(pC, "C")
row3 <- plot_grid(tag_panel(pD, "D"), tag_panel(pE, "E"), tag_panel(pF, "F"), nrow = 1, rel_widths = c(0.36, 0.29, 0.35))
row4 <- plot_grid(tag_panel(pG, "G"), tag_panel(pH, "H"), nrow = 1, rel_widths = c(0.30, 0.70))
row5 <- tag_panel(pI, "I")

sfig6_final <- plot_grid(
  row1, row2, row3, row4, row5,
  ncol = 1, rel_heights = c(0.25, 0.20, 0.23, 0.18, 0.14)
) + theme(plot.background = element_rect(fill = "white", color = NA))

save_fig_dual(sfig6_final, file.path(base_dir, "review", "sfig06_replica"), width_in = fig_w, height_in = fig_h, dpi = 300)
