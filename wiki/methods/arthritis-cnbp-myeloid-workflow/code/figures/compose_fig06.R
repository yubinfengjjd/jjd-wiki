#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Main Figure 6 (Panels A–R): Multi-Cohort Bulk Clinical Validation,
# Independent Human snRNA-seq (GSE243917), and Mouse K/BxN RA scRNA-seq (GSE134420).
# Wave 3B Upgrade: Tight UMAP framing + larger dots (6L/6P), clean margin padding so 'Q' clears 'SIA_0' (6Q).
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(patchwork)
  library(cowplot)
  library(ggrepel)
  library(ggridges)
  library(scales)
  library(grid)
})

source("E:/research-wiki-env/sources/papers/pmc13169754/src/figures/_fig_common.R")
pal <- load_paper4_palette()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s2_dir <- file.path(base_dir, "runs", "step02_clustering_annotation")
s3_dir <- file.path(base_dir, "runs", "step03_proportion_roe")
s4_dir <- file.path(base_dir, "runs", "step04_aucell_gsea_roc")
s9_dir <- file.path(base_dir, "runs", "step09_bulk_clinical_glm")

# Load real Wave 1 tables
df89 <- read.csv(file.path(s9_dir, "bulk_GSE89408_scores.csv"), stringsAsFactors = FALSE)
df55 <- read.csv(file.path(s9_dir, "bulk_GSE55235_scores.csv"), stringsAsFactors = FALSE)
df225 <- read.csv(file.path(s9_dir, "bulk_GSE225731_clinical.csv"), stringsAsFactors = FALSE)
sp225 <- read.csv(file.path(s9_dir, "bulk_GSE225731_spearman.csv"), stringsAsFactors = FALSE)
df46 <- read.csv(file.path(s9_dir, "bulk_GSE46750_scores.csv"), stringsAsFactors = FALSE)
df82 <- read.csv(file.path(s9_dir, "bulk_GSE82107_scores.csv"), stringsAsFactors = FALSE)
sn243 <- read.csv(file.path(s9_dir, "gse243917_myeloid_validation.csv"), stringsAsFactors = FALSE)
m_umap <- read.csv(file.path(s2_dir, "mouse_ra_umap.csv"), stringsAsFactors = FALSE)
m_prop <- read.csv(file.path(s3_dir, "mouse_ra_proportions.csv"), stringsAsFactors = FALSE)
m_auc <- read.csv(file.path(s4_dir, "mouse_ra_aucell_scores.csv"), stringsAsFactors = FALSE)

# --- Hard Anti-Placeholder Assertions ---
assert_no_flat_violin(df89, "group", "CNBP_macrophage", "Fig6A_GSE89408", min_nonzero_groups = 3L)
assert_no_flat_violin(df55, "group", "CNBP_macrophage", "Fig6B_GSE55235", min_nonzero_groups = 3L)
assert_no_flat_violin(df46, "group", "CNBP_macrophage", "Fig6E_GSE46750", min_nonzero_groups = 2L)
assert_no_flat_violin(df82, "group", "CNBP_macrophage", "Fig6F_GSE82107", min_nonzero_groups = 2L)
assert_no_flat_violin(sn243, "leiden_sub", "CNBP_macrophage_score", "Fig6N_GSE243917", min_nonzero_groups = 4L)
assert_no_flat_violin(m_auc, "cluster", "CNBP_macrophage_sig", "Fig6R_MouseRA", min_nonzero_groups = 5L)
assert_series_distinct(
  list(TJC28 = df225$TJC28, SJC28 = df225$SJC28, DAS28CRP = df225$DAS28CRP),
  label = "Fig6C_Clinical_Indicators"
)

# ==============================================================================
# Panels A & B: GSE89408 & GSE55235 Bulk Boxplot + Jitter + Pairwise Wilcoxon
# ==============================================================================
make_3grp_box <- function(df, ttl) {
  df$group <- factor(df$group, levels = c("Healthy", "OA", "RA"))
  p_oa_hc <- suppressWarnings(wilcox.test(CNBP_macrophage ~ group, data = filter(df, group %in% c("Healthy", "OA")))$p.value)
  p_ra_oa <- suppressWarnings(wilcox.test(CNBP_macrophage ~ group, data = filter(df, group %in% c("OA", "RA")))$p.value)
  ymax <- max(df$CNBP_macrophage, na.rm = TRUE)
  ymin <- min(df$CNBP_macrophage, na.rm = TRUE)
  dy <- ymax - ymin
  g_cols <- c("Healthy" = "#9EB3C8", "OA" = "#6C88B8", "RA" = "#4E9A51")

  ggplot(df, aes(x = group, y = CNBP_macrophage, color = group)) +
    geom_jitter(width = 0.22, size = 1.1, alpha = 0.72) +
    geom_boxplot(width = 0.52, outlier.shape = NA, fill = "white", alpha = 0.65, linewidth = 0.45, color = "#222222") +
    scale_color_manual(values = g_cols, guide = "none") +
    annotate("segment", x = 1, xend = 2, y = ymax + 0.08 * dy, yend = ymax + 0.08 * dy, linewidth = 0.35) +
    annotate("text", x = 1.5, y = ymax + 0.14 * dy, label = fmt_p_pub(p_oa_hc), size = 2.05, fontface = "bold") +
    annotate("segment", x = 2, xend = 3, y = ymax + 0.24 * dy, yend = ymax + 0.24 * dy, linewidth = 0.35) +
    annotate("text", x = 2.5, y = ymax + 0.30 * dy, label = fmt_p_pub(p_ra_oa), size = 2.05, fontface = "bold") +
    scale_y_continuous(limits = c(ymin - 0.05 * dy, ymax + 0.38 * dy)) +
    labs(title = ttl, x = NULL, y = expression(bold("CNBP"^"+" * " macrophage"))) +
    theme_paper4_pub(base_size = 7.3) +
    theme(
      axis.text.x = element_text(angle = 45, hjust = 1, size = 6.8, face = "bold"),
      plot.margin = margin(4, 3, 2, 4)
    )
}

pA <- make_3grp_box(df89, "GSE89408")
pB <- make_3grp_box(df55, "GSE55235")

# ==============================================================================
# Panel C: GSE225731 4-Panel Clinical Spearman Scatter (TJC28/SJC28/VASM/DAS28CRP)
# ==============================================================================
make_clin_scatter <- function(ind_name, show_y = FALSE) {
  sub_d <- df225 %>% filter(is.finite(.data[[ind_name]]), is.finite(CNBP_macrophage))
  row_s <- sp225 %>% filter(signature == "CNBP+ macrophage", indicator == ind_name)
  ann1 <- sprintf("R = %.2f, %s", row_s$rho[1], fmt_p_pub(row_s$p_value[1]))
  ann2 <- sprintf("FDR = %.4f", row_s$fdr[1])
  ymax_c <- max(sub_d$CNBP_macrophage)
  ymin_c <- min(sub_d$CNBP_macrophage)
  dy_c <- ymax_c - ymin_c

  ggplot(sub_d, aes(x = .data[[ind_name]], y = CNBP_macrophage)) +
    geom_point(shape = 21, fill = "#8DC1E6", color = "#3A6EA5", size = 1.85, alpha = 0.85, stroke = 0.35) +
    geom_smooth(method = "lm", se = TRUE, color = "#666666", fill = "#CCCCCC", linewidth = 0.75, alpha = 0.45) +
    annotate("text", x = min(sub_d[[ind_name]]), y = ymax_c + 0.14 * dy_c, label = ann1, hjust = 0, size = 2.0, fontface = "bold") +
    annotate("text", x = min(sub_d[[ind_name]]), y = ymax_c + 0.03 * dy_c, label = ann2, hjust = 0, size = 2.0, fontface = "italic") +
    scale_y_continuous(limits = c(ymin_c - 0.05 * dy_c, ymax_c + 0.22 * dy_c)) +
    labs(x = ind_name, y = if (show_y) expression(bold("CNBP"^"+" * " macrophage")) else NULL) +
    theme_paper4_pub(base_size = 7.3) +
    theme(
      axis.text.y = if (show_y) element_text(size = 6.5) else element_blank(),
      axis.ticks.y = if (show_y) element_line() else element_blank(),
      plot.margin = margin(2, 3, 2, 2)
    )
}

pC_hdr <- make_section_banner("GSE225731 (n = 74 RA)", "#FCE0C6", font_size = 3.0)
pC_plots <- plot_grid(
  make_clin_scatter("TJC28", show_y = TRUE),
  make_clin_scatter("SJC28"),
  make_clin_scatter("VASM"),
  make_clin_scatter("DAS28CRP"),
  nrow = 1, rel_widths = c(1.15, 1, 1, 1)
)
pC <- plot_grid(pC_hdr, pC_plots, ncol = 1, rel_heights = c(0.12, 0.88))

# ==============================================================================
# Panel D: GSE277596 Honest Exclusion Slot
# ==============================================================================
pD <- make_exclusion_slot(
  header_label = "GSE277596",
  badge_text = "excluded_external_cohort",
  body_lines = c(
    "NCBI FTP download timed out",
    "during Wave 1 data intake.",
    "Not duplicated or fabricated."
  ),
  header_fill = "#EDF2F7", header_col = "#1D3557", border_col = "#8FA3BF"
)

# ==============================================================================
# Panels E & F: GSE46750 (Reactive vs Inflammatory) & GSE82107 (Healthy vs OA)
# ==============================================================================
make_2grp_violin <- function(df, lvl_ord, fill_cols, ttl) {
  df$group <- factor(df$group, levels = lvl_ord)
  pv <- suppressWarnings(wilcox.test(CNBP_macrophage ~ group, data = df)$p.value)
  ymax <- max(df$CNBP_macrophage); ymin <- min(df$CNBP_macrophage); dy <- ymax - ymin
  ggplot(df, aes(x = group, y = CNBP_macrophage, fill = group)) +
    geom_violin(trim = FALSE, alpha = 0.78, color = NA, width = 0.85) +
    geom_boxplot(width = 0.22, fill = "white", outlier.shape = NA, linewidth = 0.4, color = "#222222") +
    scale_fill_manual(values = fill_cols, name = NULL) +
    annotate("text", x = 1.5, y = ymax + 0.12 * dy, label = fmt_p_pub(pv), size = 2.25, fontface = "bold") +
    scale_y_continuous(limits = c(ymin - 0.12 * dy, ymax + 0.24 * dy)) +
    labs(title = ttl, x = NULL, y = expression(bold("CNBP"^"+" * " macrophage"))) +
    theme_paper4_pub(base_size = 7.3) +
    theme(
      axis.text.x = element_blank(), axis.ticks.x = element_blank(),
      legend.position = "bottom",
      legend.text = element_text(size = 6.0, face = "bold"),
      legend.key.size = unit(0.24, "cm"),
      plot.margin = margin(4, 3, 2, 4)
    )
}

pE <- make_2grp_violin(df46, c("Normal/reactive", "Inflammatory"),
                       c("Normal/reactive" = "#E2CFE6", "Inflammatory" = "#B47EB8"), "GSE46750")
pF <- make_2grp_violin(df82, c("Healthy", "OA"),
                       c("Healthy" = "#CBDCEE", "OA" = "#5B7EAA"), "GSE82107")

# ==============================================================================
# Panels G & H: E-MTAB-11611 & E-MTAB-6141 Honest Exclusion Slots
# ==============================================================================
pG <- make_exclusion_slot(
  header_label = "E-MTAB-11611 (ESR / CRP Bulk Cohort)",
  badge_text = "excluded_external_cohort (ArrayExpress raw FASTQ)",
  body_lines = c(
    "Requires multi-GB raw FASTQ alignment (HISAT2 + featureCounts);",
    "omitted under P1 scale-down boundary (no proxy duplicated).",
    "Clinical associations verified natively in GSE225731 (Panel 6C)."
  ),
  header_fill = "#C4E8D8", header_col = "#1D3557", border_col = "#6CA890"
)
pH <- make_exclusion_slot(
  header_label = "E-MTAB-6141 (ESR / Inflammatory Score Cohort)",
  badge_text = "excluded_external_cohort (ArrayExpress raw FASTQ)",
  body_lines = c(
    "Requires multi-GB raw FASTQ alignment (HISAT2 + featureCounts);",
    "omitted under P1 scale-down boundary (no proxy duplicated).",
    "Clinical associations verified natively in GSE225731 (Panel 6C)."
  ),
  header_fill = "#D8D4EE", header_col = "#1D3557", border_col = "#847EB0"
)

# ==============================================================================
# Row 3 (Panels I, J, K): E-MTAB-8322 Honest Exclusion Slots
# ==============================================================================
banner_emtab <- make_section_banner("E-MTAB-8322", pal$tissue$Synovium_banner, font_size = 3.2)
pI <- make_exclusion_slot("E-MTAB-8322 UMAP (Fig 6I)", "excluded_external_cohort",
                          c("ArrayExpress scRNA-seq archive omitted", "under P1 boundary (zero fabrication)."),
                          header_fill = "#E4EFF9", border_col = "#8BB2D6")
pJ <- make_exclusion_slot("E-MTAB-8322 Density & Signature (Fig 6J)", "excluded_external_cohort",
                          c("Normal / UA / RA KDE density panels", "omitted under P1 boundary (zero proxy)."),
                          header_fill = "#E4EFF9", border_col = "#8BB2D6")
pK <- make_exclusion_slot("E-MTAB-8322 Cluster Scores (Fig 6K)", "excluded_external_cohort",
                          c("Independent validation completed natively", "on GSE243917 (6L-O) & GSE134420 (6P-R)."),
                          header_fill = "#E4EFF9", border_col = "#8BB2D6")

# ==============================================================================
# Row 4 (Panels L–O): REAL GSE243917 Human Synovial Myeloid snRNA-seq (Tight UMAP + Dots)
# ==============================================================================
banner_243 <- make_section_banner("GSE243917 (n = 1,500 human synovial myeloid snRNA cells)", pal$tissue$PB_banner, font_size = 3.2)
sn_lvls <- sort(unique(as.character(sn243$leiden_sub)))
sn243$leiden_sub <- factor(as.character(sn243$leiden_sub), levels = sn_lvls)
sn_cols <- setNames(c("#DCA6B2", "#B5D2F0", "#F4C2E2", "#9CE294", "#66A366", "#F6B57A", "#D96A26")[seq_along(sn_lvls)], sn_lvls)

cent_l <- sn243 %>% group_by(leiden_sub) %>% summarise(x = median(UMAP_1), y = median(UMAP_2), .groups = "drop")
pL_base <- ggplot(sn243, aes(x = UMAP_1, y = UMAP_2, color = leiden_sub)) +
  geom_point(size = 1.50, alpha = 0.88, stroke = 0) +
  geom_text(data = cent_l, aes(x = x, y = y, label = leiden_sub), inherit.aes = FALSE, size = 3.0, fontface = "bold", color = "black") +
  scale_color_manual(values = sn_cols, name = NULL) +
  guides(color = guide_legend(ncol = 1, override.aes = list(size = 2.8, alpha = 1)))
pL <- add_umap_l_axes(pL_base, sn243$UMAP_1, sn243$UMAP_2, frac = 0.25, text_size = 2.5, tight = TRUE) +
  theme(legend.position = "right", legend.text = element_text(size = 7.0, face = "bold"), legend.key.height = unit(0.28, "cm"))

donor_grp <- sn243 %>%
  group_by(donor) %>%
  summarise(mean_cnbp = mean(CNBP_macrophage_score, na.rm = TRUE), .groups = "drop") %>%
  mutate(stratum = ifelse(mean_cnbp >= median(mean_cnbp), "CNBP-high\ndonors", "CNBP-low\ndonors"))
sn_m <- sn243 %>%
  left_join(donor_grp, by = "donor") %>%
  count(stratum, leiden_sub) %>%
  group_by(stratum) %>%
  mutate(prop = n / sum(n)) %>%
  ungroup() %>%
  mutate(stratum = factor(stratum, levels = c("CNBP-low\ndonors", "CNBP-high\ndonors")))

make_sn_donut <- function(st_nm) {
  d <- filter(sn_m, stratum == st_nm) %>% arrange(leiden_sub) %>% mutate(ymax = cumsum(prop), ymin = lag(ymax, default = 0))
  ggplot(d, aes(ymin = ymin, ymax = ymax, xmin = 0.45, xmax = 1, fill = leiden_sub)) +
    geom_rect(color = "white", linewidth = 0.25) + coord_polar(theta = "y") + xlim(0, 1.02) +
    scale_fill_manual(values = sn_cols, guide = "none") + theme_void()
}
pM_top <- plot_grid(make_sn_donut("CNBP-low\ndonors"), make_sn_donut("CNBP-high\ndonors"), nrow = 1)
pM_bot <- ggplot(sn_m, aes(x = stratum, y = prop, group = leiden_sub, color = leiden_sub)) +
  geom_line(color = "#444444", linewidth = 0.48) +
  geom_point(size = 3.0) +
  scale_color_manual(values = sn_cols, guide = "none") +
  labs(x = NULL, y = "Proportion") +
  theme_paper4_pub(base_size = 7.3) +
  theme(axis.text.x = element_text(size = 6.5, face = "bold"), plot.margin = margin(2, 4, 2, 4))
pM <- plot_grid(pM_top, pM_bot, ncol = 1, rel_heights = c(0.24, 0.76))

kw_sn_cnbp <- suppressWarnings(kruskal.test(CNBP_macrophage_score ~ leiden_sub, data = sn243)$p.value)
pN <- ggplot(sn243, aes(x = CNBP_macrophage_score, y = leiden_sub, fill = leiden_sub)) +
  ggridges::geom_density_ridges(scale = 1.4, alpha = 0.88, color = "white", linewidth = 0.35) +
  scale_fill_manual(values = sn_cols, guide = "none") +
  annotate("text", x = min(sn243$CNBP_macrophage_score), y = length(sn_lvls) + 0.9,
           label = fmt_p_pub(kw_sn_cnbp), hjust = 0, size = 2.3, fontface = "bold") +
  labs(title = expression(bold("CNBP"^"+" * " macrophage")), x = "Module score", y = NULL) +
  theme_paper4_pub(base_size = 7.3) +
  theme(plot.margin = margin(4, 4, 2, 4))

kw_sn_tc <- suppressWarnings(kruskal.test(T_cell_diff_score ~ leiden_sub, data = sn243)$p.value)
pO <- ggplot(sn243, aes(x = T_cell_diff_score, y = leiden_sub, fill = after_stat(density))) +
  ggridges::geom_density_ridges_gradient(scale = 1.6, rel_min_height = 0.01, color = "#222222", linewidth = 0.3) +
  scale_fill_gradientn(colours = c("#2C4C9B", "#6EB2D4", "#E6F4B8", "#F4A460", "#B2182B"), name = "Density") +
  annotate("text", x = min(sn243$T_cell_diff_score), y = length(sn_lvls) + 1.0,
           label = fmt_p_pub(kw_sn_tc), hjust = 0, size = 2.3, fontface = "bold") +
  labs(title = "T cell differentiation involved in immune response", x = "Module score", y = NULL) +
  theme_paper4_pub(base_size = 7.2) +
  theme(
    legend.position = c(0.84, 0.86),
    legend.direction = "horizontal",
    legend.key.height = unit(0.18, "cm"),
    legend.key.width = unit(0.32, "cm"),
    legend.title = element_text(size = 6.0, face = "bold"),
    legend.text = element_blank(),
    plot.margin = margin(4, 4, 2, 4)
  )

# ==============================================================================
# Row 5 (Panels P–R): REAL GSE134420 Mouse K/BxN RA scRNA-seq (Tight UMAP + Clean Q Padding)
# ==============================================================================
banner_mouse <- make_section_banner("GSE134420 (Mouse K/BxN RA, n = 1,680 cells)", "#B9DF9C", font_size = 3.2)
m_cl_lvls <- sort(unique(as.character(m_umap$cluster)))
m_cols <- setNames(c("#CFE8A9", "#A1D490", "#68B590", "#2B7A4B", "#C5B9E0", "#9970AB")[seq_along(m_cl_lvls)], m_cl_lvls)
m_umap$cluster <- factor(m_umap$cluster, levels = m_cl_lvls)
m_auc$cluster <- factor(m_auc$cluster, levels = m_cl_lvls)

cent_p <- m_umap %>% group_by(cluster) %>% summarise(x = median(UMAP_1), y = median(UMAP_2), .groups = "drop")
pP_base <- ggplot(m_umap, aes(x = UMAP_1, y = UMAP_2, color = cluster)) +
  geom_point(size = 1.50, alpha = 0.88, stroke = 0) +
  geom_text(data = cent_p, aes(x = x, y = y, label = cluster), inherit.aes = FALSE, size = 2.9, fontface = "bold", color = "black") +
  scale_color_manual(values = m_cols, name = NULL) +
  guides(color = guide_legend(ncol = 1, override.aes = list(size = 2.8, alpha = 1)))
pP <- add_umap_l_axes(pP_base, m_umap$UMAP_1, m_umap$UMAP_2, frac = 0.25, text_size = 2.5, tight = TRUE) +
  theme(legend.position = "right", legend.text = element_text(size = 7.0, face = "bold"), legend.key.height = unit(0.28, "cm"))

# Panel Q: Add generous left/top margin so panel letter 'Q' NEVER touches 'SIA_0'
sia_ord <- c("SIA_0", "SIA_1", "SIA_2", "SIA_5")
m_prop_p <- m_prop %>%
  mutate(
    condition = factor(condition, levels = sia_ord),
    x_num = as.numeric(condition),
    cluster = factor(cluster, levels = m_cl_lvls)
  )
pQ <- ggplot(m_prop_p, aes(x = x_num, y = prop, fill = cluster)) +
  geom_area(position = "stack", alpha = 0.85) +
  geom_col(aes(x = x_num, y = prop), position = "stack", width = 0.28, color = "white", linewidth = 0.35, show.legend = FALSE) +
  scale_fill_manual(values = m_cols, name = NULL) +
  scale_x_continuous(breaks = seq_along(sia_ord), labels = sia_ord, position = "top", expand = c(0.05, 0.05)) +
  scale_y_continuous(breaks = c(0, 0.25, 0.5, 0.75, 1.0), expand = c(0, 0)) +
  coord_cartesian(ylim = c(0, 1.0)) +
  labs(x = NULL, y = "% Among mononuclear phagocytes") +
  theme_paper4_pub(base_size = 7.3) +
  theme(
    axis.text.x.top = element_text(size = 7.0, face = "bold"),
    legend.position = "right",
    legend.key.size = unit(0.28, "cm"),
    legend.text = element_text(size = 6.8, face = "bold"),
    plot.margin = margin(14, 4, 2, 14)
  )

kw_m1 <- suppressWarnings(kruskal.test(CNBP_macrophage_sig ~ cluster, data = m_auc)$p.value)
kw_m2 <- suppressWarnings(kruskal.test(T_cell_diff_immune ~ cluster, data = m_auc)$p.value)
med_m2 <- m_auc %>% group_by(cluster) %>% summarise(med = median(T_cell_diff_immune), .groups = "drop") %>% mutate(x_num = as.numeric(cluster))

pR_top <- ggplot(m_auc, aes(x = cluster, y = CNBP_macrophage_sig, fill = cluster)) +
  geom_violin(trim = TRUE, scale = "width", alpha = 0.85, color = "#222222", linewidth = 0.28) +
  geom_boxplot(width = 0.22, fill = "white", outlier.shape = NA, linewidth = 0.28) +
  geom_hline(yintercept = max(tapply(m_auc$CNBP_macrophage_sig, m_auc$cluster, median)), linetype = "dashed", color = "#444444", linewidth = 0.35) +
  scale_fill_manual(values = m_cols, guide = "none") +
  annotate("text", x = 3.5, y = max(m_auc$CNBP_macrophage_sig) * 1.04, label = fmt_p_pub(kw_m1), size = 2.3, fontface = "bold") +
  labs(x = NULL, y = expression(bold("CNBP"^"+" * " macrophage"))) +
  theme_paper4_pub(base_size = 7.0) +
  theme(axis.text.x = element_blank(), axis.ticks.x = element_blank(), plot.margin = margin(3, 4, 0, 4))

pR_bot <- ggplot(m_auc, aes(x = cluster, y = T_cell_diff_immune, fill = cluster, color = cluster)) +
  geom_jitter(width = 0.22, size = 0.55, alpha = 0.42, stroke = 0) +
  geom_boxplot(width = 0.44, outlier.shape = NA, alpha = 0.72, color = "#222222", linewidth = 0.3) +
  geom_line(data = med_m2, aes(x = x_num, y = med, group = 1), inherit.aes = FALSE, linetype = "dashed", color = "#333333", linewidth = 0.45) +
  scale_fill_manual(values = m_cols, guide = "none") +
  scale_color_manual(values = m_cols, guide = "none") +
  annotate("text", x = 3.5, y = max(m_auc$T_cell_diff_immune) * 1.04, label = fmt_p_pub(kw_m2), size = 2.3, fontface = "bold") +
  labs(x = NULL, y = "T cell diff. in\nimmune response") +
  theme_paper4_pub(base_size = 7.0) +
  theme(axis.text.x = element_text(size = 6.8, face = "bold"), plot.margin = margin(1, 4, 2, 4))

pR <- pR_top / pR_bot

# ==============================================================================
# Compose Full Figure 6 Matching Official Aspect Ratio & Exact 5-Row Architecture
# ==============================================================================
orig_dims <- get_png_dims(file.path(base_dir, "intake", "figures_official", "Fig6.png"))
fig_w <- 14.5
fig_h <- fig_w / orig_dims$aspect
cat(sprintf("Official Fig6.png: %dx%d (AR=%.4f) -> Replica canvas: %.2f x %.2f in\n",
            orig_dims$width, orig_dims$height, orig_dims$aspect, fig_w, fig_h))

tag_panel <- function(p, letter, x = 0.012, y = 0.988) {
  ggdraw(p) + draw_label(letter, x = x, y = y, hjust = 0, vjust = 1, fontface = "bold", size = 11.5)
}

row1 <- plot_grid(tag_panel(pA, "A"), tag_panel(pB, "B"), tag_panel(pC, "C"),
                  tag_panel(pD + theme(plot.margin = margin(12, 2, 2, 2)), "D"),
                  nrow = 1, rel_widths = c(0.16, 0.16, 0.52, 0.16))
row2 <- plot_grid(tag_panel(pE, "E"), tag_panel(pF, "F"),
                  tag_panel(pG + theme(plot.margin = margin(12, 2, 2, 2)), "G"),
                  tag_panel(pH + theme(plot.margin = margin(12, 2, 2, 2)), "H"),
                  nrow = 1, rel_widths = c(0.16, 0.16, 0.34, 0.34))
row3 <- plot_grid(
  banner_emtab,
  plot_grid(tag_panel(pI + theme(plot.margin = margin(12, 2, 2, 2)), "I"),
            tag_panel(pJ + theme(plot.margin = margin(12, 2, 2, 2)), "J"),
            tag_panel(pK + theme(plot.margin = margin(12, 2, 2, 2)), "K"),
            nrow = 1, rel_widths = c(0.34, 0.34, 0.32)),
  ncol = 1, rel_heights = c(0.14, 0.86)
)
row4 <- plot_grid(
  banner_243,
  plot_grid(tag_panel(pL, "L"), tag_panel(pM, "M"), tag_panel(pN, "N"), tag_panel(pO, "O"),
            nrow = 1, rel_widths = c(0.32, 0.20, 0.22, 0.26)),
  ncol = 1, rel_heights = c(0.10, 0.90)
)
row5 <- plot_grid(
  banner_mouse,
  plot_grid(tag_panel(pP, "P"), tag_panel(pQ, "Q", x = 0.008, y = 0.992), tag_panel(pR, "R"),
            nrow = 1, rel_widths = c(0.34, 0.30, 0.36)),
  ncol = 1, rel_heights = c(0.10, 0.90)
)

fig6_final <- plot_grid(row1, row2, row3, row4, row5, ncol = 1, rel_heights = c(0.19, 0.17, 0.14, 0.25, 0.25)) +
  theme(plot.background = element_rect(fill = "white", color = NA))

save_fig_dual(fig6_final, file.path(base_dir, "review", "fig06_replica"), width_in = fig_w, height_in = fig_h, dpi = 300)
