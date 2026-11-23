#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Main Figure 2 (Panels A–N): PB Myeloid & CNBP+ Monocyte Atlas
# Wave 3B Upgrade: Native GseaVis::gseaNb on full ranked PB CNBP+ monocyte DEGs (2L),
# 6-TF + 5-pathway semicircular ring heatmap (2M), tighter aligned Ro/e combo (2B), tight UMAPs (2A/2J).
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(Seurat)
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(patchwork)
  library(cowplot)
  library(ggrepel)
  library(ggridges)
  library(gghalves)
  library(clusterProfiler)
  library(GseaVis)
  library(msigdbr)
  library(dorothea)
  library(ggplotify)
  library(scales)
  library(grid)
  library(jsonlite)
})

source("E:/research-wiki-env/sources/papers/pmc13169754/src/figures/_fig_common.R")
pal <- load_paper4_palette()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s2_dir <- file.path(base_dir, "runs", "step02_clustering_annotation")
s3_dir <- file.path(base_dir, "runs", "step03_proportion_roe")
s4_dir <- file.path(base_dir, "runs", "step04_aucell_gsea_roc")
s5_dir <- file.path(base_dir, "runs", "step05_tf_regulon")
s6_dir <- file.path(base_dir, "runs", "step06_trajectory")

# Load real Wave 1 tables
pb_umap <- read.csv(file.path(s2_dir, "pb_myeloid_umap.csv"), stringsAsFactors = FALSE)
pb_roe <- read.csv(file.path(s3_dir, "pb_myeloid_roe.csv"), stringsAsFactors = FALSE)
pb_sam <- read.csv(file.path(s3_dir, "pb_cnbp_sample_proportions.csv"), stringsAsFactors = FALSE)
pb_chisq <- read.csv(file.path(s3_dir, "pb_cnbp_roe_chisq.csv"), stringsAsFactors = FALSE)
pb_age_roe <- read.csv(file.path(s3_dir, "pb_cxcr2_age_roe.csv"), stringsAsFactors = FALSE)
pb_auc <- read.csv(file.path(s4_dir, "pb_myeloid_aucell_scores.csv"), stringsAsFactors = FALSE)
pb_tf_cell <- read.csv(file.path(s5_dir, "pb_myeloid_tf_activity_cells.csv"), stringsAsFactors = FALSE)
pb_tf_mean <- read.csv(file.path(s5_dir, "pb_myeloid_tf_mean_by_subtype.csv"), stringsAsFactors = FALSE)
pb_cyto <- read.csv(file.path(s6_dir, "pb_myeloid_cytotrace2.csv"), stringsAsFactors = FALSE)

pb_st_levels <- names(pal$pb_myeloid_subtypes)
pb_st_cols <- unlist(pal$pb_myeloid_subtypes)
cond_cols <- unlist(pal$conditions)

pb_umap$subtype <- factor(pb_umap$subtype, levels = pb_st_levels)
pb_auc$subtype <- factor(pb_auc$subtype, levels = pb_st_levels)
pb_tf_cell$subtype <- factor(pb_tf_cell$subtype, levels = pb_st_levels)
pb_cyto$subtype <- factor(pb_cyto$subtype, levels = pb_st_levels)

# --- Hard Anti-Placeholder Assertions ---
assert_no_flat_violin(pb_auc, "subtype", "Senescence", "Fig2H_Senescence", min_nonzero_groups = 6L)
assert_no_flat_violin(pb_auc, "subtype", "ICAM1", "Fig2I_ICAM1", min_nonzero_groups = 3L)
assert_no_flat_violin(pb_cyto, "subtype", "CytoTRACE2_Score", "Fig2G_CytoTRACE2", min_nonzero_groups = 6L)
assert_no_flat_violin(pb_tf_cell, "subtype", "CEBPB", "Fig2K_CEBPB_regulon", min_nonzero_groups = 6L)

roe_wide_chk <- pb_roe %>%
  dplyr::select(condition, subtype, Ro_e) %>%
  pivot_wider(names_from = subtype, values_from = Ro_e, values_fill = 0)
rm_chk <- as.matrix(roe_wide_chk[, -1, drop = FALSE])
rownames(rm_chk) <- roe_wide_chk$condition
assert_heatmap_nonzero_variance(rm_chk, "Fig2B_ROE_Heatmap")

tf6_cols <- intersect(c("TCF7L2", "TBX21", "MYC", "STAT1", "NFKB1", "CEBPB"), colnames(pb_tf_mean))
assert_series_distinct(
  setNames(lapply(seq_len(nrow(pb_tf_mean)), function(i) as.numeric(pb_tf_mean[i, tf6_cols])), pb_tf_mean$subtype),
  label = "Fig2N_TF6_lines"
)

# ==============================================================================
# Panel A: PB Myeloid 10-Subtype UMAP (Tight Framing, Rich Dots + L-Arrows)
# ==============================================================================
pb_umap$cl_num <- match(as.character(pb_umap$subtype), pb_st_levels) - 1L
cent_a <- pb_umap %>%
  group_by(subtype, cl_num) %>%
  summarise(x = median(UMAP_1), y = median(UMAP_2), .groups = "drop")
leg_labels_a <- paste0(pb_st_levels, ": ", seq_along(pb_st_levels) - 1L)
names(leg_labels_a) <- pb_st_levels

pA_base <- ggplot(pb_umap, aes(x = UMAP_1, y = UMAP_2, color = subtype)) +
  geom_point(size = 2.25, alpha = 0.90, stroke = 0) +
  geom_text_repel(
    data = cent_a, aes(x = x, y = y, label = cl_num),
    inherit.aes = FALSE, size = 3.3, fontface = "bold", family = "serif", color = "black",
    box.padding = 0.16, point.padding = 0.06, min.segment.length = 0.3, segment.size = 0.25, seed = 42
  ) +
  scale_color_manual(values = pb_st_cols, labels = leg_labels_a, name = NULL) +
  guides(color = guide_legend(ncol = 1, override.aes = list(size = 3.1, alpha = 1)))

pA <- add_umap_l_axes(pA_base, pb_umap$UMAP_1, pb_umap$UMAP_2, frac = 0.24, text_size = 2.8, tight = TRUE) +
  theme(
    legend.position = "right",
    legend.text = element_text(size = 7.0, face = "bold", family = "serif"),
    legend.key.height = unit(0.28, "cm"),
    plot.margin = margin(4, 2, 4, 4)
  )

# ==============================================================================
# Panel B: Tightly Aligned Sample Composition + % Among Myeloid + log2(Ro/e) Heatmap
# ==============================================================================
cond_ord_b <- intersect(c("AS", "RA", "Healthy", "TNF", "JIA", "JIA+TNF"), unique(pb_roe$condition))
st_ord_b <- c("CNBP+ monocyte", setdiff(pb_st_levels, "CNBP+ monocyte"))

pb_roe_plot <- pb_roe %>%
  filter(condition %in% cond_ord_b, subtype %in% st_ord_b) %>%
  mutate(
    condition = factor(condition, levels = rev(cond_ord_b)),
    subtype = factor(subtype, levels = st_ord_b),
    log2_disp = ifelse(observed == 0, NA_real_, pmax(pmin(log2_Ro_e, 3.0), -2.5))
  )

top_bar_b <- pb_umap %>%
  count(subtype, condition) %>%
  group_by(subtype) %>%
  mutate(prop = n / sum(n)) %>%
  ungroup() %>%
  mutate(subtype = factor(subtype, levels = st_ord_b), condition = factor(condition, levels = cond_ord_b))

pB_top <- ggplot(top_bar_b, aes(x = subtype, y = prop, fill = condition)) +
  geom_col(width = 0.90, color = "white", linewidth = 0.20) +
  scale_fill_manual(values = cond_cols[cond_ord_b], name = NULL) +
  scale_y_continuous(position = "right", breaks = c(0, 0.5, 1), expand = c(0, 0)) +
  labs(x = NULL, y = "Sample composition") +
  theme_paper4_pub(base_size = 7.2) +
  theme(
    axis.text.x = element_blank(), axis.ticks.x = element_blank(), axis.line.x = element_blank(),
    axis.title.y.right = element_text(size = 6.8, face = "bold", family = "serif", angle = 270),
    legend.position = "none", plot.margin = margin(2, 2, 0, 0)
  )

left_bar_b <- pb_umap %>%
  count(condition, subtype) %>%
  group_by(condition) %>%
  mutate(prop = n / sum(n)) %>%
  ungroup() %>%
  mutate(condition = factor(condition, levels = rev(cond_ord_b)), subtype = factor(subtype, levels = st_ord_b))

pB_left <- ggplot(left_bar_b, aes(x = prop, y = condition, fill = subtype)) +
  geom_col(width = 0.88, color = "white", linewidth = 0.20) +
  scale_fill_manual(values = pb_st_cols[st_ord_b], guide = "none") +
  scale_x_reverse(breaks = c(0, 0.5, 1.0), labels = c("0.0", "0.5", "1.0"), expand = c(0, 0)) +
  labs(x = "% Among myeloid", y = NULL) +
  theme_paper4_pub(base_size = 7.2) +
  theme(
    axis.text.y = element_blank(), axis.ticks.y = element_blank(), axis.line.y = element_blank(),
    axis.title.x = element_text(size = 6.8, face = "bold", family = "serif"),
    plot.margin = margin(0, 0, 2, 2)
  )

pB_hm <- ggplot(pb_roe_plot, aes(x = subtype, y = condition, fill = log2_disp)) +
  geom_tile(color = "white", linewidth = 0.60) +
  scale_fill_gradientn(
    colours = c("#7BC09D", "#F7F7F7", "#F2C4C4", "#DF6D6D"),
    limits = c(-2.5, 3.0), na.value = "#C7C7C7",
    name = "Log2(R o/e)"
  ) +
  scale_y_discrete(position = "right") +
  labs(x = NULL, y = NULL) +
  theme_paper4_pub(base_size = 7.2) +
  theme(
    axis.line = element_blank(),
    axis.ticks = element_blank(),
    axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1, size = 6.5, face = "bold", family = "serif"),
    axis.text.y.right = element_text(size = 7.0, face = "bold", family = "serif"),
    legend.position = "bottom",
    legend.margin = margin(t = 3, b = 0),
    legend.key.height = unit(0.22, "cm"),
    legend.key.width = unit(0.55, "cm"),
    legend.title = element_text(size = 6.6, face = "bold", family = "serif"),
    legend.text = element_text(size = 6.2, family = "serif"),
    plot.margin = margin(0, 2, 2, 0)
  )

leg_cond_df <- data.frame(
  cond = factor(cond_ord_b, levels = cond_ord_b),
  x = rep(c(0.06, 0.54), length.out = length(cond_ord_b)),
  y = rev(rep(seq_len(ceiling(length(cond_ord_b) / 2)), each = 2))[seq_along(cond_ord_b)]
)
pB_leg <- ggplot(leg_cond_df, aes(x = x, y = y)) +
  geom_tile(aes(fill = cond), width = 0.13, height = 0.62, color = "white", linewidth = 0.35) +
  geom_text(aes(x = x + 0.09, label = cond), hjust = 0, size = 2.35, fontface = "bold", family = "serif") +
  scale_fill_manual(values = cond_cols[cond_ord_b], guide = "none") +
  coord_cartesian(xlim = c(0, 1.08), ylim = c(0.4, max(leg_cond_df$y) + 0.6)) +
  theme_void(base_family = "serif") +
  theme(plot.margin = margin(2, 2, 0, 2))

pB <- (pB_leg | pB_top) / (pB_left | pB_hm) +
  plot_layout(widths = c(0.32, 0.68), heights = c(0.28, 0.72)) &
  theme(plot.margin = margin(1, 1, 1, 1))

# ==============================================================================
# Panel C: Horizontal Boxplot + Jitter (CNBP+ Monocyte Proportion across Groups)
# ==============================================================================
pb_sam$group3 <- factor(pb_sam$group3, levels = c("Healthy", "TNF", "Arthritis"))
g3_cols <- c("Healthy" = "#6D94C5", "TNF" = "#82B97C", "Arthritis" = "#D96B6B")
p_ar_hc <- suppressWarnings(wilcox.test(cnbp_prop ~ group3, data = filter(pb_sam, group3 %in% c("Arthritis", "Healthy")))$p.value)
p_ar_tn <- suppressWarnings(wilcox.test(cnbp_prop ~ group3, data = filter(pb_sam, group3 %in% c("Arthritis", "TNF")))$p.value)
xmax_c <- max(pb_sam$cnbp_prop, na.rm = TRUE)

pC <- ggplot(pb_sam, aes(x = cnbp_prop, y = group3, color = group3)) +
  geom_boxplot(width = 0.48, outlier.shape = NA, fill = "white", linewidth = 0.55) +
  geom_jitter(height = 0.16, size = 1.7, alpha = 0.85) +
  scale_color_manual(values = g3_cols, guide = "none") +
  annotate("segment", x = xmax_c * 1.12, xend = xmax_c * 1.18, y = 2, yend = 2, linewidth = 0.45) +
  annotate("segment", x = xmax_c * 1.12, xend = xmax_c * 1.18, y = 3, yend = 3, linewidth = 0.45) +
  annotate("segment", x = xmax_c * 1.18, xend = xmax_c * 1.18, y = 2, yend = 3, linewidth = 0.45) +
  annotate("text", x = xmax_c * 1.22, y = 2.5, label = fmt_p_pub(p_ar_tn), hjust = 0, size = 2.35, fontface = "bold.italic", family = "serif") +
  annotate("segment", x = xmax_c * 1.55, xend = xmax_c * 1.61, y = 1, yend = 1, linewidth = 0.45) +
  annotate("segment", x = xmax_c * 1.55, xend = xmax_c * 1.61, y = 3, yend = 3, linewidth = 0.45) +
  annotate("segment", x = xmax_c * 1.61, xend = xmax_c * 1.61, y = 1, yend = 3, linewidth = 0.45) +
  annotate("text", x = xmax_c * 1.65, y = 2.0, label = fmt_p_pub(p_ar_hc), hjust = 0, size = 2.35, fontface = "bold.italic", family = "serif") +
  scale_x_continuous(limits = c(-0.005, xmax_c * 2.15), breaks = pretty_breaks(n = 3)) +
  labs(title = expression(bold("CNBP"^"+" * " monocyte")), x = "Proportion", y = NULL) +
  theme_paper4_pub(base_size = 7.7) +
  theme(plot.margin = margin(4, 6, 2, 4))

# ==============================================================================
# Panel D: Multi-Condition log2(Ro/e) Lollipop Plot with Chi-Square P-Values
# ==============================================================================
pb_chisq_p <- pb_chisq %>%
  mutate(
    condition = factor(condition, levels = intersect(c("AS", "RA", "Healthy", "TNF", "JIA", "JIA+TNF"), condition)),
    y_val = pmax(log2_Ro_e, -2.5),
    p_lbl = ifelse(condition == "Healthy", "P = 1", fmt_p_pub(p_value)),
    zero_note = ifelse(Ro_e == 0, "\n(0 obs)", "")
  )

pD <- ggplot(pb_chisq_p, aes(x = condition, y = y_val, color = condition)) +
  geom_hline(yintercept = 0, linetype = "dashed", color = "#222222", linewidth = 0.55) +
  geom_segment(aes(xend = condition, y = 0, yend = y_val), linewidth = 0.90) +
  geom_point(size = 3.8) +
  geom_text(aes(label = paste0(p_lbl, zero_note), vjust = ifelse(y_val >= 0, -0.55, 1.35)),
            size = 2.15, fontface = "bold.italic", family = "serif", color = "black") +
  scale_color_manual(values = cond_cols, guide = "none") +
  scale_y_continuous(limits = c(-3.2, max(pb_chisq_p$y_val, 1.5) * 1.35)) +
  labs(x = NULL, y = "Log2(R o/e)") +
  theme_paper4_pub(base_size = 7.7) +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1, size = 7.2, face = "bold", family = "serif"),
    plot.margin = margin(2, 6, 2, 4)
  )

# ==============================================================================
# Panel E: Horizontal Mirrored Raincloud (Sphingolipid Metabolism AUCell)
# ==============================================================================
pb_auc_e <- pb_auc %>%
  mutate(grp_e = factor(ifelse(condition %in% c("Healthy", "TNF"), "Healthy/TNF", "Arthritis"),
                        levels = c("Healthy/TNF", "Arthritis")))
p_sph <- suppressWarnings(wilcox.test(Sphingolipid_metabolism ~ grp_e, data = pb_auc_e)$p.value)

set.seed(42)
pb_auc_e <- pb_auc_e %>%
  mutate(x_jit = as.numeric(grp_e) - 0.16 - runif(n(), 0, 0.18))

pE <- ggplot(pb_auc_e, aes(x = grp_e, y = Sphingolipid_metabolism, fill = grp_e)) +
  gghalves::geom_half_violin(side = "r", alpha = 0.68, color = "#222222", linewidth = 0.40, trim = TRUE, width = 0.9) +
  geom_boxplot(width = 0.22, outlier.shape = NA, alpha = 0.92, linewidth = 0.52, color = "#111111") +
  geom_point(aes(x = x_jit, color = grp_e), size = 0.60, alpha = 0.38, inherit.aes = TRUE) +
  coord_flip() +
  scale_fill_manual(values = c("Arthritis" = "#E8B0BA", "Healthy/TNF" = "#B4CBE0"), name = NULL) +
  scale_color_manual(values = c("Arthritis" = "#C87082", "Healthy/TNF" = "#6C8FB5"), guide = "none") +
  annotate("text", x = 2.4, y = max(pb_auc_e$Sphingolipid_metabolism) * 0.65,
           label = fmt_p_pub(p_sph), size = 2.55, fontface = "bold.italic", family = "serif") +
  labs(title = "Sphingolipid metabolism", x = "Group", y = "AUCell score") +
  theme_paper4_pub(base_size = 7.7) +
  theme(
    axis.text.y = element_blank(), axis.ticks.y = element_blank(),
    legend.position = "bottom",
    legend.key.size = unit(0.28, "cm"),
    legend.text = element_text(size = 6.8, face = "bold", family = "serif"),
    plot.margin = margin(4, 4, 2, 4)
  )

# ==============================================================================
# Panel F: Condition-Stratified CXCR2+ Monocyte vs Other Myeloid log2(Ro/e) Dot Plot
# ==============================================================================
cond_ord_f <- intersect(c("Healthy", "AS", "RA", "TNF", "JIA", "JIA+TNF"), unique(pb_umap$condition))
pb_cxcr2_cond <- pb_umap %>%
  mutate(
    condition = factor(condition, levels = cond_ord_f),
    cxcr2_grp = ifelse(as.character(subtype) == "CXCR2+ monocyte", "CXCR2+ monocyte", "Other myeloid cells")
  )
tab_f <- table(pb_cxcr2_cond$condition, pb_cxcr2_cond$cxcr2_grp)
chi_f <- suppressWarnings(chisq.test(tab_f))
roe_f <- chi_f$observed / pmax(chi_f$expected, 1e-8)
pb_age_p <- as.data.frame(as.table(roe_f), stringsAsFactors = FALSE)
colnames(pb_age_p) <- c("condition", "subtype", "Ro_e")
pb_age_p <- pb_age_p %>%
  mutate(
    condition = factor(condition, levels = cond_ord_f),
    y_val = pmax(log2(pmax(Ro_e, 1e-3)), -2.4)
  )

assert_series_distinct(
  list(
    CXCR2 = pb_age_p$y_val[pb_age_p$subtype == "CXCR2+ monocyte"],
    Other = pb_age_p$y_val[pb_age_p$subtype == "Other myeloid cells"]
  ),
  label = "Fig2F_CXCR2_vs_Other_ROE"
)
if (stats::var(pb_age_p$y_val[pb_age_p$subtype == "CXCR2+ monocyte"]) <= 1e-6) {
  stop("[Fig2F] Zero variance in CXCR2+ monocyte Log2(Ro/e)")
}

pF <- ggplot(pb_age_p, aes(x = condition, y = y_val, color = subtype, shape = subtype)) +
  geom_hline(yintercept = 0, linetype = "dashed", color = "#333333", linewidth = 0.45) +
  geom_segment(
    data = pb_age_p %>% pivot_wider(id_cols = condition, names_from = subtype, values_from = y_val),
    aes(x = condition, xend = condition, y = `Other myeloid cells`, yend = `CXCR2+ monocyte`),
    inherit.aes = FALSE, color = "#999999", linewidth = 0.45, linetype = "dotted"
  ) +
  geom_point(size = 3.0, alpha = 0.94) +
  scale_color_manual(values = c("CXCR2+ monocyte" = "#8CC892", "Other myeloid cells" = "#F3B786"), name = NULL) +
  scale_shape_manual(values = c("CXCR2+ monocyte" = 16, "Other myeloid cells" = 17), name = NULL) +
  scale_y_continuous(limits = c(min(pb_age_p$y_val) - 0.35, max(pb_age_p$y_val) + 0.45)) +
  labs(x = "Condition stratum\n(age unavailable in GEO)", y = "Log2(R o/e)") +
  theme_paper4_pub(base_size = 7.3) +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1, size = 6.6, face = "bold"),
    legend.position = "bottom",
    legend.text = element_text(size = 6.3, face = "bold"),
    legend.key.size = unit(0.28, "cm"),
    plot.margin = margin(2, 4, 2, 4)
  )

# ==============================================================================
# Panel G: CytoTRACE2 Potency Ridgeline Plot Across 10 PB Myeloid Subtypes
# ==============================================================================
kw_cyto <- suppressWarnings(kruskal.test(CytoTRACE2_Score ~ subtype, data = pb_cyto)$p.value)
pG <- ggplot(pb_cyto, aes(x = CytoTRACE2_Score, y = subtype, fill = subtype)) +
  ggridges::geom_density_ridges(scale = 1.45, alpha = 0.85, color = "#111111", linewidth = 0.52) +
  scale_fill_manual(values = pb_st_cols, guide = "none") +
  annotate("text", x = 0.5, y = 10.9, label = fmt_p_pub(kw_cyto), size = 2.75, fontface = "bold.italic", family = "serif") +
  scale_x_continuous(limits = c(-0.05, 1.05), breaks = c(0, 0.4, 0.8)) +
  labs(x = "CytoTRACE2", y = NULL) +
  theme_paper4_pub(base_size = 7.7) +
  theme(
    axis.text.y = element_text(size = 7.0, face = "bold", family = "serif"),
    plot.margin = margin(6, 4, 2, 4)
  )

# ==============================================================================
# Panel H: Senescence AUCell Violin + Inner Boxplot across 10 Subtypes
# ==============================================================================
kw_sen <- suppressWarnings(kruskal.test(Senescence ~ subtype, data = pb_auc)$p.value)
pH <- ggplot(pb_auc, aes(x = subtype, y = Senescence, fill = subtype)) +
  geom_violin(trim = TRUE, scale = "width", alpha = 0.85, color = "#111111", linewidth = 0.50) +
  geom_boxplot(width = 0.22, fill = "white", outlier.shape = NA, color = "#111111", linewidth = 0.50) +
  scale_fill_manual(values = pb_st_cols, guide = "none") +
  annotate("text", x = 5.5, y = max(pb_auc$Senescence) * 1.06, label = fmt_p_pub(kw_sen), size = 2.65, fontface = "bold.italic", family = "serif") +
  labs(x = NULL, y = "Senescence") +
  theme_paper4_pub(base_size = 7.7) +
  theme(
    axis.text.x = element_blank(),
    plot.margin = margin(4, 4, 1, 4)
  )

# ==============================================================================
# Panel I: ICAM1 Expression Violin Plot across 10 Subtypes
# ==============================================================================
pI <- ggplot(pb_auc, aes(x = subtype, y = ICAM1, fill = subtype)) +
  geom_violin(trim = TRUE, scale = "width", alpha = 0.85, color = "#111111", linewidth = 0.45) +
  stat_summary(fun = median, geom = "point", size = 1.2, color = "#111111") +
  scale_fill_manual(values = pb_st_cols, guide = "none") +
  labs(title = "ICAM1", x = NULL, y = "Expression level") +
  theme_paper4_pub(base_size = 7.7) +
  theme(
    axis.text.x = element_text(angle = 50, hjust = 1, size = 6.6, face = "bold", family = "serif"),
    plot.margin = margin(2, 4, 2, 4)
  )

# ==============================================================================
# Panel J: CSRNP1 Expression Feature UMAP (Tight Framing + Larger Dots)
# ==============================================================================
pb_umap_j <- pb_umap %>%
  left_join(pb_auc %>% dplyr::select(cell_id, CSRNP1), by = "cell_id") %>%
  arrange(CSRNP1)

pJ_base <- ggplot(pb_umap_j, aes(x = UMAP_1, y = UMAP_2, color = CSRNP1)) +
  geom_point(size = 2.0, alpha = 0.92, stroke = 0) +
  scale_color_gradientn(colours = c("#ECECEC", "#F3B5A0", "#C84A38", "#8B1A1A"), name = "Expression") +
  labs(title = "CSRNP1")

pJ <- add_umap_l_axes(pJ_base, pb_umap_j$UMAP_1, pb_umap_j$UMAP_2, frac = 0.24, text_size = 2.4, tight = TRUE) +
  theme(
    plot.title = element_text(size = 8.2, face = "bold", hjust = 0.5),
    legend.position = "right",
    legend.key.height = unit(0.55, "cm"),
    legend.key.width = unit(0.22, "cm"),
    legend.title = element_text(size = 6.8, face = "bold"),
    legend.text = element_text(size = 6.3),
    plot.margin = margin(2, 2, 2, 2)
  )

# ==============================================================================
# Panel K: CEBPB Regulon Activity Boxplot across 10 Subtypes
# ==============================================================================
kw_tf <- suppressWarnings(kruskal.test(CEBPB ~ subtype, data = pb_tf_cell)$p.value)
pK <- ggplot(pb_tf_cell, aes(x = subtype, y = CEBPB, fill = subtype)) +
  geom_boxplot(width = 0.65, outlier.shape = NA, linewidth = 0.52, color = "#111111", alpha = 0.88) +
  scale_fill_manual(values = pb_st_cols, guide = "none") +
  annotate("text", x = 5.5, y = quantile(pb_tf_cell$CEBPB, 0.99) * 1.12,
           label = fmt_p_pub(kw_tf), size = 2.55, fontface = "bold.italic", family = "serif") +
  labs(x = NULL, y = "CEBPB regulon") +
  theme_paper4_pub(base_size = 7.7) +
  theme(
    axis.text.x = element_text(angle = 50, hjust = 1, size = 6.6, face = "bold", family = "serif"),
    plot.margin = margin(2, 4, 2, 4)
  )

# ==============================================================================
# Panel L: NATIVE GseaVis::gseaNb() on Full Ranked PB CNBP+ Monocyte DEGs
# ==============================================================================
pb_mye <- readRDS(file.path(s2_dir, "pb_myeloid.rds"))
Idents(pb_mye) <- pb_mye$subtype
mk_cnbp <- FindMarkers(pb_mye, ident.1 = "CNBP+ monocyte", only.pos = TRUE,
                       logfc.threshold = 0.01, min.pct = 0.01, verbose = FALSE)
mk_cnbp <- mk_cnbp[mk_cnbp$pct.1 - mk_cnbp$pct.2 > 0, , drop = FALSE]
ranked_lfc <- sort(setNames(mk_cnbp$avg_log2FC, rownames(mk_cnbp)), decreasing = TRUE)

msig_h <- msigdbr(species = "Homo sapiens", collection = "H")
msig_c5 <- msigdbr(species = "Homo sapiens", collection = "C5", subcollection = "GO:BP")
get_gs <- function(df, name) unique(df$gene_symbol[df$gs_name == name])

t2g_infl <- bind_rows(
  data.frame(term = "HALLMARK_INFLAMMATORY_RESPONSE", gene = get_gs(msig_h, "HALLMARK_INFLAMMATORY_RESPONSE")),
  data.frame(term = "GOBP_INFLAMMATORY_RESPONSE", gene = get_gs(msig_c5, "GOBP_INFLAMMATORY_RESPONSE"))
)

set.seed(42)
gsea_full <- clusterProfiler::GSEA(
  ranked_lfc, TERM2GENE = t2g_infl, minGSSize = 3, maxGSSize = 1000,
  pvalueCutoff = 1.0, pAdjustMethod = "BH", seed = TRUE, verbose = FALSE
)
gsea_df_chk <- as.data.frame(gsea_full)
cat(sprintf("Fig 2L GSEA full ranked genes = %d | sets = %s\n",
            length(ranked_lfc), paste(gsea_df_chk$ID, collapse = ", ")))

# Verify the two running enrichment score profiles are distinct
gs_h_curve <- enrichplot:::gsInfo(gsea_full, geneSetID = "HALLMARK_INFLAMMATORY_RESPONSE")$runningScore
gs_g_curve <- enrichplot:::gsInfo(gsea_full, geneSetID = "GOBP_INFLAMMATORY_RESPONSE")$runningScore
assert_series_distinct(list(Hallmark = gs_h_curve, GOBP = gs_g_curve), "Fig2L_GSEA_curves")

old_th <- ggplot2::theme_get()
ggplot2::theme_set(ggplot2::theme_bw(base_family = "serif"))
pL_native <- GseaVis::gseaNb(
  object = gsea_full,
  geneSetID = c("HALLMARK_INFLAMMATORY_RESPONSE", "GOBP_INFLAMMATORY_RESPONSE"),
  subPlot = 3,
  base_size = 7.6,
  lineSize = 0.95,
  addPval = TRUE,
  pCol = "black",
  pFill = "#F4F6F9",
  pvalSize = 2.15,
  pvalX = 0.64,
  pvalY = 0.64,
  curveCol = c(pal$continuous_scales$gsea_hallmark, pal$continuous_scales$gsea_gobp),
  termWidth = 40,
  rmPrefix = FALSE,
  nesDigit = 3,
  pDigit = 3,
  legend.position = c(0.26, 0.88)
)
ggplot2::theme_set(old_th)
pL <- ggdraw(ggplotify::as.grob(pL_native)) +
  draw_label("CNBP+ monocyte", x = 0.55, y = 0.98, hjust = 0.5, vjust = 1, fontface = "bold", fontfamily = "serif", size = 9.0)

# ==============================================================================
# Panel M: 1:1 Semicircular Double-Ring TF–Target–Pathway Plot (6 TFs + 5 Pathways)
# ==============================================================================
data("dorothea_hs", package = "dorothea")
tfs_m <- c("IKZF3", "BCL11B", "TCF7L2", "TBX21", "MYBL1", "PITX2")
edges_m <- dorothea_hs %>%
  filter(tf %in% tfs_m) %>%
  dplyr::select(tf, target) %>%
  distinct()

pw_sets_m <- list(
  "Regulation of T cell activation" = get_gs(msig_c5, "GOBP_REGULATION_OF_T_CELL_ACTIVATION"),
  "Positive regulation of T cell activation" = unique(c(
    get_gs(msig_c5, "GOBP_POSITIVE_REGULATION_OF_ALPHA_BETA_T_CELL_ACTIVATION"),
    get_gs(msig_c5, "GOBP_T_CELL_ACTIVATION_INVOLVED_IN_IMMUNE_RESPONSE")
  )),
  "Positive regulation of cell-cell adhesion" = get_gs(msig_c5, "GOBP_POSITIVE_REGULATION_OF_CELL_CELL_ADHESION"),
  "Regulation of leukocyte cell-cell adhesion" = unique(c(
    get_gs(msig_c5, "GOBP_POSITIVE_REGULATION_OF_LEUKOCYTE_CELL_CELL_ADHESION"),
    get_gs(msig_c5, "GOBP_LEUKOCYTE_CELL_CELL_ADHESION")
  )),
  "T cell receptor signaling pathway" = get_gs(msig_c5, "GOBP_T_CELL_RECEPTOR_SIGNALING_PATHWAY")
)
pw_names_m <- names(pw_sets_m)
all_pw_genes <- unique(unlist(pw_sets_m))

# Select real targets of the 6 TFs that participate in the 5 T-cell pathways (group by primary TF for clean blocks)
edges_pw <- edges_m %>%
  filter(target %in% all_pw_genes) %>%
  mutate(tf = factor(tf, levels = tfs_m)) %>%
  arrange(tf, target)

# Pick up to 5 targets per TF (unique target per slot, preserving all 6 TF blocks)
picked <- edges_pw %>%
  distinct(target, .keep_all = TRUE) %>%
  group_by(tf) %>%
  slice_head(n = 5) %>%
  ungroup()
# Fallback if any TF had <2 unique pathway targets: take top targets for that TF
missing_tfs <- setdiff(tfs_m, unique(as.character(picked$tf)))
if (length(missing_tfs) > 0) {
  extra <- edges_m %>%
    filter(tf %in% missing_tfs, !(target %in% picked$target)) %>%
    group_by(tf) %>%
    slice_head(n = 3) %>%
    ungroup()
  picked <- bind_rows(picked, extra) %>%
    mutate(tf = factor(tf, levels = tfs_m)) %>%
    arrange(tf, target)
}

top_targets_m <- picked$target
target_primary_tf <- as.character(picked$tf)
n_g <- length(top_targets_m)

tf_ring_cols <- setNames(c("#F5D08A", "#B9DC8E", "#C63B3B", "#B8A6D8", "#F09CA5", "#D97724"), tfs_m)
pw_ring_cols <- c(
  "Regulation of T cell activation" = "#5E8DC7",
  "Positive regulation of T cell activation" = "#88A8D8",
  "Positive regulation of cell-cell adhesion" = "#73BD98",
  "Regulation of leukocyte cell-cell adhesion" = "#B4DA8A",
  "T cell receptor signaling pathway" = "#DCEEB0"
)

# 1 outer TF block ring + 5 concentric pathway tile rings (inner to outer)
outer_tiles <- data.frame(
  x = seq_len(n_g),
  y = 6.35,
  target = top_targets_m,
  tf = target_primary_tf,
  fill_col = tf_ring_cols[target_primary_tf],
  stringsAsFactors = FALSE
)

inner_tiles <- expand.grid(g_idx = seq_len(n_g), pw_idx = seq_along(pw_names_m), stringsAsFactors = FALSE) %>%
  mutate(
    target = top_targets_m[g_idx],
    pw = pw_names_m[pw_idx],
    present = mapply(function(g, p) g %in% pw_sets_m[[p]], target, pw),
    x = g_idx,
    y = 3.55 + pw_idx * 0.44,
    fill_col = ifelse(present, pw_ring_cols[pw], "#FAFBFD")
  )

to_semi <- function(x_idx, r_val, n_total) {
  th <- pi - (x_idx - 0.5) / n_total * pi
  data.frame(cx = r_val * cos(th), cy = r_val * sin(th), th = th)
}

make_arc_polys <- function(df_tiles, dr = 0.20, dth_frac = 0.43) {
  polys <- vector("list", nrow(df_tiles))
  dth <- (pi / n_g) * dth_frac
  for (i in seq_len(nrow(df_tiles))) {
    th0 <- pi - (df_tiles$x[i] - 0.5) / n_g * pi
    r0 <- df_tiles$y[i] - dr
    r1 <- df_tiles$y[i] + dr
    th_v <- c(th0 - dth, th0 + dth, th0 + dth, th0 - dth)
    r_v <- c(r0, r0, r1, r1)
    polys[[i]] <- data.frame(
      id = paste0("p", i), x = r_v * cos(th_v), y = r_v * sin(th_v),
      fill_col = df_tiles$fill_col[i], stringsAsFactors = FALSE
    )
  }
  bind_rows(polys)
}

poly_out <- make_arc_polys(outer_tiles, dr = 0.28, dth_frac = 0.44)
poly_in  <- make_arc_polys(inner_tiles, dr = 0.19, dth_frac = 0.43)
lbl_xy <- to_semi(seq_len(n_g), 7.25, n_g)
lbl_df_m <- data.frame(
  cx = lbl_xy$cx, cy = lbl_xy$cy, label = top_targets_m,
  rot = ifelse(lbl_xy$th > pi / 2, (lbl_xy$th - pi) * 180 / pi, lbl_xy$th * 180 / pi),
  stringsAsFactors = FALSE
)

tf_leg_df <- data.frame(
  tf = names(tf_ring_cols), col = unname(tf_ring_cols),
  x = rep(c(-2.35, -0.55, 1.25), length.out = 6),
  y = rep(c(2.10, 1.65), each = 3)
)
pw_leg_df <- data.frame(
  pw = names(pw_ring_cols), col = unname(pw_ring_cols),
  x = -2.35, y = seq(1.02, -0.42, length.out = 5)
)

pM <- ggplot() +
  geom_polygon(data = poly_out, aes(x = x, y = y, group = id, fill = I(fill_col)), color = "#333333", linewidth = 0.35) +
  geom_polygon(data = poly_in, aes(x = x, y = y, group = id, fill = I(fill_col)), color = "#333333", linewidth = 0.35) +
  geom_text(data = lbl_df_m, aes(x = cx, y = cy, label = label, angle = rot),
            size = 2.20, fontface = "bold", family = "serif", hjust = 0.5, vjust = 0.5) +
  annotate("rect", xmin = -2.70, xmax = 2.95, ymin = 1.38, ymax = 2.55, fill = "white", color = "#222222", linewidth = 0.45) +
  annotate("text", x = -2.55, y = 2.40, label = "TF", hjust = 0, size = 2.30, fontface = "bold", family = "serif") +
  geom_tile(data = tf_leg_df, aes(x = x, y = y, fill = I(col)), width = 0.35, height = 0.25, color = "#333333", linewidth = 0.25) +
  geom_text(data = tf_leg_df, aes(x = x + 0.25, y = y, label = tf), hjust = 0, size = 2.05, fontface = "bold", family = "serif") +
  annotate("rect", xmin = -2.70, xmax = 2.95, ymin = -0.68, ymax = 1.32, fill = "white", color = "#222222", linewidth = 0.45) +
  annotate("text", x = -2.55, y = 1.20, label = "Pathway", hjust = 0, size = 2.30, fontface = "bold", family = "serif") +
  geom_tile(data = pw_leg_df, aes(x = x, y = y, fill = I(col)), width = 0.35, height = 0.22, color = "#333333", linewidth = 0.25) +
  geom_text(data = pw_leg_df, aes(x = x + 0.25, y = y, label = pw), hjust = 0, size = 1.90, fontface = "bold", family = "serif") +
  coord_fixed(xlim = c(-8.8, 8.8), ylim = c(-0.85, 8.8), clip = "off") +
  theme_void(base_family = "serif") +
  theme(plot.margin = margin(2, 2, 2, 2))

# ==============================================================================
# Panel N: 6-TF Mean Scaled Regulon Activity Multi-Line Plot across 10 Subtypes
# ==============================================================================
tf6_long <- pb_tf_mean %>%
  dplyr::select(subtype, all_of(tf6_cols)) %>%
  mutate(across(all_of(tf6_cols), ~ as.numeric(scale(.x)))) %>%
  pivot_longer(-subtype, names_to = "tf", values_to = "activity") %>%
  mutate(
    subtype = factor(subtype, levels = pb_st_levels),
    tf = factor(tf, levels = tf6_cols)
  )

pN <- ggplot(tf6_long, aes(x = tf, y = activity, group = subtype, color = subtype)) +
  geom_line(linewidth = 0.65, alpha = 0.9) +
  geom_point(size = 1.9) +
  scale_color_manual(values = pb_st_cols, name = NULL) +
  labs(x = NULL, y = "Mean regulon (Z)") +
  theme_paper4_pub(base_size = 7.5) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.5),
    axis.line = element_blank(),
    axis.text.x = element_text(size = 6.8, face = "bold"),
    legend.position = "bottom",
    legend.text = element_text(size = 6.0, face = "bold"),
    legend.key.size = unit(0.24, "cm"),
    plot.margin = margin(4, 4, 2, 4)
  ) +
  guides(color = guide_legend(ncol = 2, override.aes = list(size = 2.0)))

# ==============================================================================
# Compose Full Figure 2 Matching Official Aspect Ratio & Exact Grid Proportions
# ==============================================================================
orig_dims <- get_png_dims(file.path(base_dir, "intake", "figures_official", "Fig2.png"))
fig_w <- 15.5
fig_h <- fig_w / orig_dims$aspect
cat(sprintf("Official Fig2.png: %dx%d (AR=%.4f) -> Replica canvas: %.2f x %.2f in\n",
            orig_dims$width, orig_dims$height, orig_dims$aspect, fig_w, fig_h))

tag_panel <- function(p, letter, x = 0.012, y = 0.985) {
  ggdraw(p) + draw_label(letter, x = x, y = y, hjust = 0, vjust = 1, fontface = "bold", fontfamily = "serif", size = 13)
}

row1_cd <- plot_grid(tag_panel(pC, "C"), tag_panel(pD, "D"), ncol = 1, rel_heights = c(0.45, 0.55))
row1 <- plot_grid(tag_panel(pA, "A"), tag_panel(pB, "B"), row1_cd, nrow = 1, rel_widths = c(0.405, 0.355, 0.240))

mid_ef <- plot_grid(tag_panel(pE, "E"), tag_panel(pF, "F"), ncol = 1, rel_heights = c(0.50, 0.50))
mid_hi <- plot_grid(tag_panel(pH, "H"), tag_panel(pI, "I"), ncol = 1, rel_heights = c(0.48, 0.52))
mid_jk <- plot_grid(tag_panel(pJ, "J"), tag_panel(pK, "K"), ncol = 1, rel_heights = c(0.48, 0.52))
row2 <- plot_grid(mid_ef, tag_panel(pG, "G"), mid_hi, mid_jk, nrow = 1, rel_widths = c(0.225, 0.283, 0.247, 0.245))

row3 <- plot_grid(tag_panel(pL, "L"), tag_panel(pM, "M"), tag_panel(pN, "N"), nrow = 1, rel_widths = c(0.310, 0.435, 0.255))

fig2_final <- plot_grid(row1, row2, row3, ncol = 1, rel_heights = c(0.36, 0.39, 0.25)) +
  theme(plot.background = element_rect(fill = "white", color = NA))

save_fig_dual(fig2_final, file.path(base_dir, "review", "fig02_replica"), width_in = fig_w, height_in = fig_h, dpi = 300)
