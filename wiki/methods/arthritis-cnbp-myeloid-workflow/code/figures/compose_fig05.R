#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Main Figure 5 (Panels A–F): Glycolysis / Pyruvate / Lactate Metabolism,
# MYC & RFX5/ZNF513 Regulons, Slingshot Pseudotime Trajectory, and Spatial Metabolism Mapping.
# Wave 3B Upgrade: Tight UMAP + original green-olive-red scale (5A), 2D binned mosaic density + zero grey box (5D),
# crisp whitespace above GSM7146857 banner + dense honeycomb Visium spots (5F).
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(patchwork)
  library(cowplot)
  library(ggridges)
  library(gghalves)
  library(scales)
  library(grid)
})

source("E:/research-wiki-env/sources/papers/pmc13169754/src/figures/_fig_common.R")
pal <- load_paper4_palette()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s2_dir <- file.path(base_dir, "runs", "step02_clustering_annotation")
s4_dir <- file.path(base_dir, "runs", "step04_aucell_gsea_roc")
s5_dir <- file.path(base_dir, "runs", "step05_tf_regulon")
s6_dir <- file.path(base_dir, "runs", "step06_trajectory")
s8_dir <- file.path(base_dir, "runs", "step08_spatial_spottedpy")

# Load real Wave 1 tables
syno_umap <- read.csv(file.path(s2_dir, "synovium_myeloid_umap.csv"), stringsAsFactors = FALSE)
syno_auc <- read.csv(file.path(s4_dir, "synovium_myeloid_aucell_scores.csv"), stringsAsFactors = FALSE)
myc_df <- read.csv(file.path(s5_dir, "synovium_myc_znf513_metabolism_cells.csv"), stringsAsFactors = FALSE)
traj_df <- read.csv(file.path(s6_dir, "synovium_myeloid_trajectory.csv"), stringsAsFactors = FALSE)
sp_57 <- read.csv(file.path(s8_dir, "GSM7146857_spatial_enriched.csv"), stringsAsFactors = FALSE, check.names = FALSE)
sp_58 <- read.csv(file.path(s8_dir, "GSM7146858_spatial_enriched.csv"), stringsAsFactors = FALSE, check.names = FALSE)

st_levels <- names(pal$synovium_myeloid_subtypes)
st_cols <- unlist(pal$synovium_myeloid_subtypes)
syno_auc$subtype <- factor(syno_auc$subtype, levels = st_levels)
myc_df$subtype <- factor(myc_df$subtype, levels = st_levels)
traj_df$subtype <- factor(traj_df$subtype, levels = st_levels)

# --- Hard Anti-Placeholder Assertions ---
assert_no_flat_violin(syno_auc, "subtype", "Lactate_metabolic_process", "Fig5B_Lactate", min_nonzero_groups = 8L)
assert_no_flat_violin(traj_df, "subtype", "pseudotime", "Fig5E_Pseudotime", min_nonzero_groups = 8L)
assert_no_flat_violin(filter(sp_57, mye_spot_class %in% c("CNBP+ macrophage", "Other myeloid")),
                      "mye_spot_class", "ssGSEA_Glucose_metabolism", "Fig5F_Glucose", min_nonzero_groups = 2L)
assert_series_distinct(
  list(
    MYC = myc_df$MYC_activity,
    ZNF = myc_df$ZNF513_activity,
    Gluc = myc_df$Glucose_metabolism,
    Pyru = myc_df$Pyruvate_metabolism,
    Lact = myc_df$Lactate_metabolic_process
  ),
  label = "Fig5D_6panel_distinct_series"
)

# ==============================================================================
# Panel A: Pyruvate Metabolism AUCell Feature UMAP (Tight Framing + Green->Olive->BrickRed)
# ==============================================================================
umap_5a <- syno_umap %>%
  left_join(syno_auc %>% dplyr::select(cell_id, Pyruvate_metabolism), by = "cell_id") %>%
  arrange(Pyruvate_metabolism)

pA_base <- ggplot(umap_5a, aes(x = UMAP_1, y = UMAP_2, color = Pyruvate_metabolism)) +
  geom_point(size = 2.3, alpha = 0.92, stroke = 0) +
  scale_color_gradientn(colours = c("#4E9A51", "#8CC47E", "#C6D8A8", "#E69573", "#D94E3B"), name = "AUCell") +
  labs(title = "Pyruvate metabolism")

pA <- add_umap_l_axes(pA_base, umap_5a$UMAP_1, umap_5a$UMAP_2, frac = 0.25, text_size = 2.8, tight = TRUE) +
  theme(
    plot.title = element_text(size = 9.0, face = "bold", family = "serif", hjust = 0.5),
    legend.position = c(0.86, 0.78),
    legend.key.height = unit(0.45, "cm"),
    legend.key.width = unit(0.20, "cm"),
    legend.title = element_text(size = 7.0, face = "bold", family = "serif"),
    legend.text = element_text(size = 6.4, family = "serif"),
    plot.margin = margin(4, 2, 4, 4)
  )

# ==============================================================================
# Panel B: Lactate Metabolic Process Violin + Boxplot across 10 Subtypes
# ==============================================================================
kw_lac <- suppressWarnings(kruskal.test(Lactate_metabolic_process ~ subtype, data = syno_auc)$p.value)
cnbp_lac_med <- median(syno_auc$Lactate_metabolic_process[syno_auc$subtype == "CNBP+ macrophage"], na.rm = TRUE)

pB <- ggplot(syno_auc, aes(x = subtype, y = Lactate_metabolic_process, fill = subtype)) +
  geom_violin(trim = TRUE, scale = "width", alpha = 0.85, color = "#111111", linewidth = 0.48) +
  geom_boxplot(width = 0.24, fill = "white", outlier.shape = NA, linewidth = 0.48, color = "#111111") +
  geom_hline(yintercept = cnbp_lac_med, linetype = "dashed", color = "#333333", linewidth = 0.55) +
  scale_fill_manual(values = st_cols, guide = "none") +
  annotate("text", x = 2.8, y = max(syno_auc$Lactate_metabolic_process) * 1.05,
           label = fmt_p_pub(kw_lac), size = 2.75, fontface = "bold.italic", family = "serif") +
  labs(x = NULL, y = "Lactate metabolic process") +
  theme_paper4_pub(base_size = 7.8) +
  theme(
    axis.text.x = element_text(angle = 48, hjust = 1, size = 6.7, face = "bold", family = "serif"),
    plot.margin = margin(4, 4, 2, 4)
  )

# ==============================================================================
# Panel C: Curved Directed TF -> Glycolysis/Pyruvate Targets -> Pathway Network
# ==============================================================================
nodes_5c <- data.frame(
  name = c("GAPDH", "ENO1", "PPP2R1A", "PFKL", "SEC13", "PKM", "ACYP2", "LDHB", "LDHA",
           "Glucose metabolism", "Pyruvate metabolism", "Lactate metabolic process"),
  x = c(-0.85, -0.45, 0.15, -0.82, -0.40, 0.10, 0.50, 0.90, 1.25,
        -0.42, 0.65, 1.08),
  y = c(0.82, 0.98, 0.86, 0.12, 0.02, 0.15, 0.36, 0.34, 0.14,
        0.52, -0.15, 0.72),
  type = c("MYC", "MYC", "RFX5 / ZNF513", "RFX5 / ZNF513", "RFX5 / ZNF513", "MYC", "MYC", "MYC", "MYC",
           "Pathway", "Pathway", "Pathway"),
  stringsAsFactors = FALSE
)
edges_5c <- data.frame(
  from = c("GAPDH", "ENO1", "PPP2R1A", "PFKL", "SEC13", "PKM",
           "PKM", "ACYP2", "LDHB", "LDHA",
           "LDHB", "LDHA"),
  to   = c("Glucose metabolism", "Glucose metabolism", "Glucose metabolism", "Glucose metabolism", "Glucose metabolism", "Glucose metabolism",
           "Pyruvate metabolism", "Pyruvate metabolism", "Pyruvate metabolism", "Pyruvate metabolism",
           "Lactate metabolic process", "Lactate metabolic process"),
  curv = c(0.22, -0.20, 0.22, -0.22, 0.22, 0.18,
           0.22, -0.22, 0.22, -0.22,
           -0.25, 0.28),
  stringsAsFactors = FALSE
) %>%
  left_join(nodes_5c %>% dplyr::select(from = name, x, y), by = "from") %>%
  left_join(nodes_5c %>% dplyr::select(to = name, xend = x, yend = y), by = "to")

node_cols_5c <- c("MYC" = "#B8DCB8", "RFX5 / ZNF513" = "#C5BBD9", "Pathway" = "#A6C8EB")
arr_5c <- arrow(length = unit(0.14, "cm"), type = "closed")

pC <- ggplot()
for (i in seq_len(nrow(edges_5c))) {
  pC <- pC + geom_curve(
    data = edges_5c[i, ], aes(x = x, y = y, xend = xend, yend = yend),
    curvature = edges_5c$curv[i], color = "#BFA762", linewidth = 0.90, arrow = arr_5c
  )
}
pC <- pC +
  geom_point(data = nodes_5c, aes(x = x, y = y, fill = type), shape = 21, size = 8.8, color = "white", stroke = 0.7) +
  geom_text(data = nodes_5c, aes(x = x, y = y, label = name), size = 2.35, fontface = "bold", family = "serif", color = "black") +
  scale_fill_manual(values = node_cols_5c, name = NULL) +
  coord_cartesian(xlim = c(-1.15, 1.55), ylim = c(-0.35, 1.12), clip = "off") +
  theme_void(base_family = "serif") +
  theme(
    legend.position = "bottom",
    legend.text = element_text(size = 7.2, face = "bold", family = "serif"),
    legend.key.size = unit(0.32, "cm"),
    plot.margin = margin(4, 4, 2, 4)
  ) +
  guides(fill = guide_legend(override.aes = list(size = 4.2)))

# ==============================================================================
# Panel D: 2x3 Spearman 2D Binned Mosaic Density + Smooth Stacked Marginals (Zero Grey Box)
# ==============================================================================
tf2_lbl <- unique(myc_df$ZNF513_tf_name)[1]
if (is.na(tf2_lbl) || !nzchar(tf2_lbl)) tf2_lbl <- "RFX5"

make_corr_mosaic <- function(df, xcol, ycol, xlab_txt = NULL, ylab_txt = NULL, show_x = FALSE, show_y = FALSE) {
  ct <- suppressWarnings(cor.test(df[[xcol]], df[[ycol]], method = "spearman"))
  r_v <- as.numeric(ct$estimate); p_v <- ct$p.value
  ann <- sprintf("R = %.2f, %s", r_v, fmt_p_pub(p_v))

  xv <- df[[xcol]]; yv <- df[[ycol]]
  xr <- range(xv, na.rm = TRUE); yr <- range(yv, na.rm = TRUE)
  nb <- 22L
  xb <- seq(xr[1], xr[2], length.out = nb + 1L)
  yb <- seq(yr[1], yr[2], length.out = nb + 1L)
  dx_bin <- xb[2] - xb[1]; dy_bin <- yb[2] - yb[1]

  bin_df <- df %>%
    mutate(
      bx = pmin(nb, pmax(1L, findInterval(.data[[xcol]], xb, rightmost.closed = TRUE))),
      by = pmin(nb, pmax(1L, findInterval(.data[[ycol]], yb, rightmost.closed = TRUE)))
    ) %>%
    count(bx, by, subtype) %>%
    group_by(bx, by) %>%
    summarise(
      dom_st = subtype[which.max(n)],
      n_tot = sum(n),
      .groups = "drop"
    ) %>%
    mutate(
      xc = xb[bx] + 0.5 * dx_bin,
      yc = yb[by] + 0.5 * dy_bin,
      alp = scales::rescale(log1p(n_tot), to = c(0.32, 0.88))
    )

  ggplot() +
    geom_tile(data = bin_df, aes(x = xc, y = yc, fill = dom_st, alpha = alp),
              width = dx_bin * 0.98, height = dy_bin * 0.98) +
    geom_smooth(data = df, aes(x = .data[[xcol]], y = .data[[ycol]]),
                method = "lm", se = FALSE, color = "#111111", linewidth = 0.80) +
    scale_fill_manual(values = st_cols, guide = "none") +
    scale_alpha_identity() +
    annotate("text", x = xr[1], y = yr[2] * 0.97,
             label = ann, hjust = 0, vjust = 1, size = 2.50, fontface = "bold.italic", family = "serif") +
    labs(x = if (show_x) xlab_txt else NULL, y = if (show_y) ylab_txt else NULL) +
    theme_paper4_pub(base_size = 7.5) +
    theme(
      panel.border = element_rect(color = "black", fill = NA, linewidth = 0.55),
      axis.line = element_blank(),
      axis.text.x = if (show_x) element_text(size = 6.7, family = "serif", face = "bold") else element_blank(),
      axis.ticks.x = if (show_x) element_line() else element_blank(),
      axis.text.y = if (show_y) element_text(size = 6.7, family = "serif", face = "bold") else element_blank(),
      axis.ticks.y = if (show_y) element_line() else element_blank(),
      plot.margin = margin(2, 2, 2, 2)
    )
}

make_top_dens <- function(df, xcol) {
  ggplot(df, aes(x = .data[[xcol]], color = subtype, fill = subtype)) +
    geom_density(alpha = 0.25, linewidth = 0.45) +
    scale_color_manual(values = st_cols, guide = "none") +
    scale_fill_manual(values = st_cols, guide = "none") +
    theme_void() +
    theme(plot.margin = margin(1, 2, 0, 2), plot.background = element_rect(fill = "white", color = NA))
}

make_right_dens <- function(df, ycol) {
  ggplot(df, aes(x = .data[[ycol]], color = subtype, fill = subtype)) +
    geom_density(alpha = 0.25, linewidth = 0.45) +
    coord_flip() +
    scale_color_manual(values = st_cols, guide = "none") +
    scale_fill_manual(values = st_cols, guide = "none") +
    theme_void() +
    theme(plot.margin = margin(2, 1, 2, 0), plot.background = element_rect(fill = "white", color = NA))
}

td1 <- make_top_dens(myc_df, "Glucose_metabolism")
td2 <- make_top_dens(myc_df, "Pyruvate_metabolism")
td3 <- make_top_dens(myc_df, "Lactate_metabolic_process")

s11 <- make_corr_mosaic(myc_df, "Glucose_metabolism", "ZNF513_activity", ylab_txt = paste0(tf2_lbl, " (DoRothEA)"), show_y = TRUE)
s12 <- make_corr_mosaic(myc_df, "Pyruvate_metabolism", "ZNF513_activity")
s13 <- make_corr_mosaic(myc_df, "Lactate_metabolic_process", "ZNF513_activity")
rd1 <- make_right_dens(myc_df, "ZNF513_activity")

s21 <- make_corr_mosaic(myc_df, "Glucose_metabolism", "MYC_activity", xlab_txt = "Glucose metabolism", ylab_txt = "MYC", show_x = TRUE, show_y = TRUE)
s22 <- make_corr_mosaic(myc_df, "Pyruvate_metabolism", "MYC_activity", xlab_txt = "Pyruvate metabolism", show_x = TRUE)
s23 <- make_corr_mosaic(myc_df, "Lactate_metabolic_process", "MYC_activity", xlab_txt = "Lactate metabolic process", show_x = TRUE)
rd2 <- make_right_dens(myc_df, "MYC_activity")

leg_5d <- ggplot(data.frame(y = rev(seq_along(st_levels)), st = factor(st_levels, levels = st_levels)), aes(x = 0.08, y = y, color = st)) +
  geom_point(size = 2.4) +
  geom_text(aes(x = 0.16, label = st), hjust = 0, size = 2.20, fontface = "bold", family = "serif", color = "black") +
  scale_color_manual(values = st_cols, guide = "none") +
  coord_cartesian(xlim = c(0, 1.35), ylim = c(0.4, 10.6), clip = "off") +
  theme_void(base_family = "serif") +
  theme(plot.background = element_rect(fill = "white", color = NA))

blank_white_5d <- ggplot() + theme_void() + theme(plot.background = element_rect(fill = "white", color = NA))
d_top_row <- plot_grid(td1, td2, td3, blank_white_5d, nrow = 1, rel_widths = c(1, 1, 1, 0.35))
d_r1 <- plot_grid(s11, s12, s13, rd1, nrow = 1, rel_widths = c(1, 1, 1, 0.35))
d_r2 <- plot_grid(s21, s22, s23, rd2, nrow = 1, rel_widths = c(1, 1, 1, 0.35))
d_mat <- plot_grid(d_top_row, d_r1, d_r2, ncol = 1, rel_heights = c(0.24, 0.95, 1.05))
pD <- plot_grid(d_mat, leg_5d, nrow = 1, rel_widths = c(0.80, 0.20))

# ==============================================================================
# Panel E: Aligned ENO1 Smoothed Trajectory Above Slingshot Pseudotime Ridgeline
# ==============================================================================
pE_top <- ggplot(traj_df, aes(x = pseudotime, y = ENO1, color = subtype, fill = subtype)) +
  geom_smooth(method = "loess", se = TRUE, alpha = 0.18, linewidth = 0.60, span = 0.9) +
  geom_smooth(aes(group = 1), method = "loess", se = TRUE, color = "#111111", fill = "#CCCCCC", linewidth = 0.90, alpha = 0.28) +
  scale_color_manual(values = st_cols, guide = "none") +
  scale_fill_manual(values = st_cols, guide = "none") +
  labs(title = "ENO1", x = NULL, y = "Expression") +
  theme_paper4_pub(base_size = 7.7) +
  theme(
    axis.text.x = element_blank(), axis.ticks.x = element_blank(),
    plot.margin = margin(4, 4, 0, 4)
  )

pE_bot <- ggplot(traj_df, aes(x = pseudotime, y = subtype, fill = subtype)) +
  ggridges::geom_density_ridges(scale = 1.5, alpha = 0.86, color = "#111111", linewidth = 0.50) +
  scale_fill_manual(values = st_cols, guide = "none") +
  labs(x = "Pseudotime (Slingshot)", y = NULL) +
  theme_paper4_pub(base_size = 7.7) +
  theme(
    axis.text.y = element_text(size = 6.7, face = "bold", family = "serif"),
    plot.margin = margin(1, 4, 2, 4)
  )

pE <- pE_top / pE_bot + plot_layout(heights = c(0.32, 0.68))

# ==============================================================================
# Panel F: Dual-Slide Spatial Metabolism Card (Dense Honeycomb Spots + Clean Margin)
# ==============================================================================
spot_cols <- c(
  "CNBP+ macrophage" = pal$spatial_spots[["CNBP+ macrophage"]],
  "Other myeloid" = pal$spatial_spots[["Other myeloid"]],
  "Others" = pal$spatial_spots[["Others"]]
)
sp_57$mye_spot_class <- factor(sp_57$mye_spot_class, levels = c("CNBP+ macrophage", "Other myeloid", "Others"))
sub57 <- sp_57 %>%
  filter(mye_spot_class %in% c("CNBP+ macrophage", "Other myeloid")) %>%
  mutate(mye_spot_class = factor(mye_spot_class, levels = c("CNBP+ macrophage", "Other myeloid")))

xr_57 <- range(sp_57$image_col, na.rm = TRUE); yr_57 <- range(-sp_57$image_row, na.rm = TRUE)
px_57 <- diff(xr_57) * 0.02; py_57 <- diff(yr_57) * 0.02

p_hdr_57 <- make_section_banner("GSM7146857", pal$spatial_spots$PsA_banner, text_col = "white", font_size = 3.3)

p_cls_57 <- ggplot(sp_57, aes(x = image_col, y = -image_row, color = mye_spot_class)) +
  geom_point(shape = 16, size = 1.48, alpha = 0.96) +
  scale_color_manual(values = spot_cols, name = NULL) +
  coord_fixed(xlim = c(xr_57[1] - px_57, xr_57[2] + px_57), ylim = c(yr_57[1] - py_57, yr_57[2] + py_57), expand = FALSE) +
  theme_void(base_family = "serif") +
  theme(
    legend.position = c(0.24, 0.88),
    legend.text = element_text(size = 6.8, face = "bold", family = "serif"),
    legend.key.height = unit(0.25, "cm"),
    plot.margin = margin(2, 2, 2, 2)
  ) +
  guides(color = guide_legend(override.aes = list(size = 2.8)))

make_gene_box_5f <- function(df, gcol, ttl) {
  pv <- suppressWarnings(wilcox.test(df[[gcol]] ~ df$mye_spot_class)$p.value)
  ggplot(df, aes(x = mye_spot_class, y = .data[[gcol]], fill = mye_spot_class)) +
    geom_boxplot(width = 0.55, outlier.shape = NA, linewidth = 0.48, color = "#111111") +
    coord_flip() +
    scale_fill_manual(values = spot_cols[c("CNBP+ macrophage", "Other myeloid")], guide = "none") +
    annotate("text", x = 2.25, y = max(df[[gcol]], na.rm = TRUE) * 0.88, label = fmt_p_pub(pv), hjust = 1, size = 2.35, fontface = "bold.italic", family = "serif") +
    labs(title = ttl, x = NULL, y = NULL) +
    theme_paper4_pub(base_size = 7.2) +
    theme(
      panel.border = element_rect(color = "black", fill = NA, linewidth = 0.55),
      axis.line = element_blank(), axis.text.y = element_blank(), axis.ticks.y = element_blank(),
      plot.margin = margin(2, 4, 2, 2)
    )
}

p_myc_b <- make_gene_box_5f(sub57, "MYC", "MYC expression")
p_eno_b <- make_gene_box_5f(sub57, "ENO1", "ENO1 expression")

make_metab_spatial <- function(df, scol, cols_vec, ttl) {
  d_ord <- df %>% arrange(.data[[scol]])
  ggplot(d_ord, aes(x = image_col, y = -image_row, color = .data[[scol]])) +
    geom_point(shape = 16, size = 1.08, alpha = 0.96) +
    scale_color_gradientn(colours = cols_vec, name = NULL) +
    coord_fixed(xlim = c(xr_57[1] - px_57, xr_57[2] + px_57), ylim = c(yr_57[1] - py_57, yr_57[2] + py_57), expand = FALSE) +
    labs(title = ttl) +
    theme_void(base_family = "serif") +
    theme(
      plot.title = element_text(size = 7.4, face = "bold", family = "serif", hjust = 0.5, margin = margin(b = 1)),
      panel.border = element_rect(color = "#222222", fill = NA, linewidth = 0.55),
      legend.position = "right",
      legend.key.height = unit(0.55, "cm"),
      legend.key.width = unit(0.16, "cm"),
      legend.text = element_text(size = 6.0, family = "serif"),
      plot.margin = margin(2, 3, 2, 3)
    )
}

p_gluc_sp <- make_metab_spatial(sp_57, "ssGSEA_Glucose_metabolism", pal$continuous_scales$glucose_spatial, "Glucose metabolism")
p_pyru_sp <- make_metab_spatial(sp_57, "ssGSEA_Pyruvate_metabolism", pal$continuous_scales$pyruvate_spatial, "Pyruvate metabolism")

make_metab_rain <- function(df, scol) {
  pv <- suppressWarnings(wilcox.test(df[[scol]] ~ df$mye_spot_class)$p.value)
  set.seed(42)
  df <- df %>% mutate(x_jit = as.numeric(mye_spot_class) - 0.14 - runif(n(), 0, 0.14))
  ggplot(df, aes(x = mye_spot_class, y = .data[[scol]], fill = mye_spot_class, color = mye_spot_class)) +
    gghalves::geom_half_violin(side = "r", alpha = 0.78, color = "#111111", linewidth = 0.42, width = 0.85) +
    geom_boxplot(width = 0.20, outlier.shape = NA, color = "#111111", linewidth = 0.45) +
    geom_point(aes(x = x_jit), size = 0.50, alpha = 0.40) +
    coord_flip() +
    scale_fill_manual(values = spot_cols[c("CNBP+ macrophage", "Other myeloid")], guide = "none") +
    scale_color_manual(values = spot_cols[c("CNBP+ macrophage", "Other myeloid")], guide = "none") +
    annotate("text", x = 1.65, y = min(df[[scol]], na.rm = TRUE) + 0.05 * diff(range(df[[scol]], na.rm = TRUE)),
             label = fmt_p_pub(pv), hjust = 0, size = 2.35, fontface = "bold.italic", family = "serif") +
    labs(x = NULL, y = NULL) +
    theme_paper4_pub(base_size = 7.0) +
    theme(
      panel.border = element_rect(color = "black", fill = NA, linewidth = 0.55),
      axis.line = element_blank(), axis.text.y = element_blank(), axis.ticks.y = element_blank(),
      plot.margin = margin(2, 3, 2, 3)
    )
}

p_gluc_rn <- make_metab_rain(sub57, "ssGSEA_Glucose_metabolism")
p_pyru_rn <- make_metab_rain(sub57, "ssGSEA_Pyruvate_metabolism")

f57_top <- plot_grid(p_cls_57, plot_grid(p_myc_b, p_eno_b, ncol = 1), nrow = 1, rel_widths = c(0.62, 0.38))
f57_mid <- plot_grid(p_gluc_sp, p_pyru_sp, nrow = 1)
f57_bot <- plot_grid(p_gluc_rn, p_pyru_rn, nrow = 1)
card_57 <- ggdraw(plot_grid(p_hdr_57, f57_top, f57_mid, f57_bot, ncol = 1, rel_heights = c(0.075, 0.40, 0.32, 0.205))) +
  theme(panel.border = element_rect(color = pal$spatial_spots$PsA_banner, fill = NA, linewidth = 0.9))

sub58 <- filter(sp_58, mye_spot_class %in% c("CNBP+ macrophage", "Other myeloid"))
p58_g <- suppressWarnings(wilcox.test(ssGSEA_Glucose_metabolism ~ mye_spot_class, data = sub58)$p.value)
p58_p <- suppressWarnings(wilcox.test(ssGSEA_Pyruvate_metabolism ~ mye_spot_class, data = sub58)$p.value)

card_ra6a <- make_exclusion_slot(
  header_label = "RA6A",
  badge_text = "excluded_external_cohort (ImmPort SDY2213)",
  body_lines = c(
    "Original Fig 5F right column shows RA Visium slide RA6A",
    "hosted under ImmPort accession SDY2213 (registration/login-gated).",
    "",
    "Per strict zero-duplication policy, PsA Visium data are NEVER",
    "copied into the RA6A slot. Open GEO PsA slide GSM7146857 is",
    "rendered in full 1:1 layout on the left (RCTD + GSVA ssGSEA).",
    "",
    "Independent open GEO PsA slide GSM7146858 metabolic stats:",
    sprintf("  CNBP+ spots = %d | Other myeloid spots = %d",
            sum(sub58$mye_spot_class == "CNBP+ macrophage"),
            sum(sub58$mye_spot_class == "Other myeloid")),
    sprintf("  Glucose metabolism Wilcoxon %s | Pyruvate %s",
            fmt_p_pub(p58_g), fmt_p_pub(p58_p))
  ),
  header_fill = pal$spatial_spots$RA_banner, header_col = "white",
  border_col = pal$spatial_spots$RA_banner, bg_fill = "#F7F9FC"
)

pF <- plot_grid(card_57, card_ra6a, nrow = 1, rel_widths = c(1, 1))

# ==============================================================================
# Compose Full Figure 5 Matching Official Aspect Ratio & Exact Grid Proportions
# ==============================================================================
orig_dims <- get_png_dims(file.path(base_dir, "intake", "figures_official", "Fig5.png"))
fig_w <- 14.5
fig_h <- fig_w / orig_dims$aspect
cat(sprintf("Official Fig5.png: %dx%d (AR=%.4f) -> Replica canvas: %.2f x %.2f in\n",
            orig_dims$width, orig_dims$height, orig_dims$aspect, fig_w, fig_h))

tag_panel <- function(p, letter, x = 0.010, y = 0.990) {
  ggdraw(p) + draw_label(letter, x = x, y = y, hjust = 0, vjust = 1, fontface = "bold", fontfamily = "serif", size = 13)
}

row1 <- plot_grid(tag_panel(pA, "A"), tag_panel(pB, "B"), tag_panel(pC, "C"), nrow = 1, rel_widths = c(0.279, 0.370, 0.351))
row2 <- plot_grid(tag_panel(pD, "D"), tag_panel(pE, "E"), nrow = 1, rel_widths = c(0.635, 0.365))
row3 <- tag_panel(pF + theme(plot.margin = margin(22, 4, 2, 4)), "F", x = 0.008, y = 0.996)

fig5_final <- plot_grid(row1, row2, row3, ncol = 1, rel_heights = c(0.21, 0.36, 0.43)) +
  theme(plot.background = element_rect(fill = "white", color = NA))

save_fig_dual(fig5_final, file.path(base_dir, "review", "fig05_replica"), width_in = fig_w, height_in = fig_h, dpi = 300)
