#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Supplementary Figure 8 (Panels A–D):
# Spatial Profiling of Arthritis Synovial Tissue (GSM7146858 + SDY2213 Exclusions),
# PKM/LDHA & Glucose/Pyruvate Comparisons, MYC VIPER NES Boxplot, and Native ggVennDiagram.
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(gghalves)
  library(ggVennDiagram)
  library(cowplot)
  library(scales)
  library(grid)
})

source("E:/research-wiki-env/sources/papers/pmc13169754/src/figures/_fig_common.R")
pal <- load_paper4_palette()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s5_dir <- file.path(base_dir, "runs", "step05_tf_regulon")
s8_dir <- file.path(base_dir, "runs", "step08_spatial_spottedpy")

sp_57     <- read.csv(file.path(s8_dir, "GSM7146857_spatial_enriched.csv"), stringsAsFactors = FALSE, check.names = FALSE)
sp_58     <- read.csv(file.path(s8_dir, "GSM7146858_spatial_enriched.csv"), stringsAsFactors = FALSE, check.names = FALSE)
myc_cells <- read.csv(file.path(s5_dir, "synovium_myc_znf513_metabolism_cells.csv"), stringsAsFactors = FALSE)
myc_hyp   <- read.csv(file.path(s5_dir, "myc_metabolism_hypergeom.csv"), stringsAsFactors = FALSE)

sp_all <- bind_rows(sp_57, sp_58)
sy_st_levels <- names(pal$synovium_myeloid_subtypes)
sy_st_cols   <- unlist(pal$synovium_myeloid_subtypes)
spot_cols <- c(
  "CNBP+ macrophage" = pal$spatial_spots[["CNBP+ macrophage"]],
  "Other myeloid" = pal$spatial_spots[["Other myeloid"]],
  "Others" = pal$spatial_spots[["Others"]]
)
mye_lvls <- c("CNBP+ macrophage", "Other myeloid")

# --- Hard Anti-Placeholder Assertions ---
assert_no_flat_violin(filter(sp_58, mye_spot_class %in% mye_lvls), "mye_spot_class", "ENO1", "SFig8A_GSM7146858_ENO1", min_nonzero_groups = 2L)
assert_no_flat_violin(filter(sp_all, mye_spot_class %in% mye_lvls), "mye_spot_class", "PKM", "SFig8B_PKM", min_nonzero_groups = 2L)
assert_no_flat_violin(filter(sp_all, mye_spot_class %in% mye_lvls), "mye_spot_class", "LDHA", "SFig8B_LDHA", min_nonzero_groups = 2L)
assert_no_flat_violin(myc_cells, "subtype", "MYC_nes", "SFig8C_MYC_NES", min_nonzero_groups = 8L)

# ==============================================================================
# Panel A: 2x2 Spatial Cards — Real GSM7146858 (Top-Left) + 3 Honest SDY2213 Cards
# ==============================================================================
sp_58$mye_spot_class <- factor(sp_58$mye_spot_class, levels = c("CNBP+ macrophage", "Other myeloid", "Others"))
sub58 <- filter(sp_58, mye_spot_class %in% mye_lvls) %>% mutate(mye_spot_class = factor(mye_spot_class, levels = mye_lvls))
xr_58 <- range(sp_58$image_col, na.rm = TRUE); yr_58 <- range(-sp_58$image_row, na.rm = TRUE)
px_58 <- diff(xr_58) * 0.02; py_58 <- diff(yr_58) * 0.02

p_hdr_58 <- make_section_banner("GSM7146858", pal$spatial_spots$PsA_banner, text_col = "white", font_size = 3.4)

p_cls_58 <- ggplot(sp_58, aes(x = image_col, y = -image_row, color = mye_spot_class)) +
  geom_point(shape = 16, size = 1.65, alpha = 0.96) +
  scale_color_manual(values = spot_cols, name = NULL) +
  coord_fixed(xlim = c(xr_58[1] - px_58, xr_58[2] + px_58), ylim = c(yr_58[1] - py_58, yr_58[2] + py_58), expand = FALSE) +
  theme_void() +
  theme(
    legend.position = c(0.24, 0.88),
    legend.text = element_text(size = 7.0, face = "bold"),
    legend.key.height = unit(0.28, "cm"),
    plot.margin = margin(2, 2, 2, 2)
  ) +
  guides(color = guide_legend(override.aes = list(size = 2.8)))

make_s8a_box <- function(df, gcol, ylab_txt) {
  pv <- suppressWarnings(wilcox.test(df[[gcol]] ~ df$mye_spot_class)$p.value)
  ymax_v <- max(df[[gcol]], na.rm = TRUE)
  ggplot(df, aes(x = mye_spot_class, y = .data[[gcol]], fill = mye_spot_class)) +
    geom_boxplot(width = 0.56, outlier.shape = NA, linewidth = 0.42, color = "#222222") +
    scale_fill_manual(values = spot_cols[mye_lvls], guide = "none") +
    annotate("text", x = 1.5, y = ymax_v * 1.08, label = fmt_p_pub(pv), size = 2.45, fontface = "bold") +
    scale_y_continuous(limits = c(0, max(ymax_v * 1.18, 0.5)), breaks = pretty_breaks(n = 3)) +
    labs(x = NULL, y = ylab_txt) +
    theme_paper4_pub(base_size = 7.2) +
    theme(
      panel.border = element_rect(color = "black", fill = NA, linewidth = 0.48),
      axis.line = element_blank(), axis.text.x = element_blank(), axis.ticks.x = element_blank(),
      axis.title.y = element_text(size = 7.0, face = "bold"),
      plot.margin = margin(3, 4, 2, 4)
    )
}

p_58_leg_mini <- ggplot() +
  annotate("rect", xmin = 0.04, xmax = 0.14, ymin = 0.60, ymax = 0.88, fill = spot_cols["CNBP+ macrophage"], color = NA) +
  annotate("text", x = 0.18, y = 0.74, label = "CNBP+ macrophage", hjust = 0, size = 2.25, fontface = "bold") +
  annotate("rect", xmin = 0.04, xmax = 0.14, ymin = 0.16, ymax = 0.44, fill = spot_cols["Other myeloid"], color = NA) +
  annotate("text", x = 0.18, y = 0.30, label = "Other myeloid", hjust = 0, size = 2.25, fontface = "bold") +
  coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) + theme_void()

p_58_boxes <- plot_grid(
  make_s8a_box(sub58, "MYC", "MYC expression"),
  make_s8a_box(sub58, "ENO1", "ENO1 expression"),
  p_58_leg_mini,
  ncol = 1, rel_heights = c(0.41, 0.41, 0.18)
)

make_s8a_metab_sp <- function(df, scol, cols_vec, ttl) {
  d_ord <- df %>% arrange(.data[[scol]])
  ggplot(d_ord, aes(x = image_col, y = -image_row, color = .data[[scol]])) +
    geom_point(shape = 16, size = 1.05, alpha = 0.96) +
    scale_color_gradientn(colours = cols_vec, name = ttl, breaks = pretty_breaks(n = 3)) +
    coord_fixed(xlim = c(xr_58[1] - px_58, xr_58[2] + px_58), ylim = c(yr_58[1] - py_58, yr_58[2] + py_58), expand = FALSE) +
    guides(color = guide_colorbar(direction = "horizontal", title.position = "top",
                                  barwidth = unit(1.5, "cm"), barheight = unit(0.20, "cm"))) +
    theme_void() +
    theme(
      legend.position = "top",
      legend.title = element_text(size = 7.0, face = "bold", hjust = 0.5),
      legend.text = element_text(size = 6.0, face = "bold"),
      plot.margin = margin(2, 3, 2, 3)
    )
}

p_58_top <- plot_grid(p_cls_58, p_58_boxes, nrow = 1, rel_widths = c(0.70, 0.30))
p_58_bot <- plot_grid(
  make_s8a_metab_sp(sp_58, "ssGSEA_Glucose_metabolism", pal$continuous_scales$glucose_spatial, "Glucose metabolism"),
  make_s8a_metab_sp(sp_58, "ssGSEA_Pyruvate_metabolism", pal$continuous_scales$pyruvate_spatial, "Pyruvate metabolism"),
  nrow = 1
)
card_58 <- ggdraw(plot_grid(p_hdr_58, p_58_top, p_58_bot, ncol = 1, rel_heights = c(0.06, 0.54, 0.40))) +
  theme(panel.border = element_rect(color = pal$spatial_spots$PsA_banner, fill = NA, linewidth = 1.0),
        plot.margin = margin(3, 4, 3, 4))

make_ra_excl_card <- function(slide_lbl) {
  make_exclusion_slot(
    header_label = slide_lbl,
    badge_text = "excluded_external_cohort (ImmPort SDY2213)",
    body_lines = c(
      sprintf("Official Fig S8A shows RA Visium slide %s", slide_lbl),
      "(RCTD cell types, MYC/ENO1 boxplots, Glucose & Pyruvate maps)",
      "hosted under login-gated ImmPort accession SDY2213.",
      "",
      "Omitted honestly under P1 local-data boundary without duplication.",
      "Open GEO PsA slide GSM7146858 rendered 1:1 in top-left card."
    ),
    header_fill = pal$spatial_spots$RA_banner, header_col = "white",
    border_col = pal$spatial_spots$RA_banner, bg_fill = "#F8FAFD"
  )
}

pA <- plot_grid(
  card_58, make_ra_excl_card("RA3A"),
  make_ra_excl_card("RA3B"), make_ra_excl_card("RA6B"),
  nrow = 2, ncol = 2
)

# ==============================================================================
# Panel B: PKM & LDHA Expression Boxplots + Glucose & Pyruvate Half-Violin Comparisons
# ==============================================================================
make_s8b_box <- function(slide_id, gcol, show_ylab = FALSE, ylab_txt = NULL) {
  d <- sp_all %>%
    filter(sample == slide_id, mye_spot_class %in% mye_lvls, is.finite(.data[[gcol]])) %>%
    mutate(grp = factor(mye_spot_class, levels = mye_lvls))
  pv <- suppressWarnings(wilcox.test(d[[gcol]] ~ d$grp)$p.value)
  ymax_v <- max(d[[gcol]], na.rm = TRUE)
  ggplot(d, aes(x = grp, y = .data[[gcol]], fill = grp)) +
    geom_boxplot(width = 0.58, outlier.shape = NA, color = "#222222", linewidth = 0.40) +
    scale_fill_manual(values = spot_cols[mye_lvls], guide = "none") +
    annotate("text", x = 1.5, y = ymax_v * 1.08, label = fmt_p_pub(pv), size = 2.45, fontface = "bold") +
    scale_y_continuous(limits = c(0, ymax_v * 1.18), breaks = pretty_breaks(n = 4)) +
    labs(title = slide_id, x = NULL, y = if (show_ylab) ylab_txt else NULL) +
    theme_paper4_pub(base_size = 7.2) +
    theme(
      panel.border = element_rect(color = "black", fill = NA, linewidth = 0.48),
      axis.line = element_blank(), axis.text.x = element_blank(), axis.ticks.x = element_blank(),
      plot.title = element_text(size = 7.6, face = "bold", hjust = 0.5, margin = margin(b = 2)),
      plot.margin = margin(2, 3, 2, 3)
    )
}

make_s8b_half <- function(slide_id, scol, show_ylab = FALSE, ylab_txt = NULL) {
  d <- sp_all %>%
    filter(sample == slide_id, mye_spot_class %in% mye_lvls, is.finite(.data[[scol]])) %>%
    mutate(grp = factor(mye_spot_class, levels = mye_lvls))
  pv <- suppressWarnings(wilcox.test(d[[scol]] ~ d$grp)$p.value)
  ymax_v <- max(d[[scol]], na.rm = TRUE); ymin_v <- min(d[[scol]], na.rm = TRUE)
  dy <- max(ymax_v - ymin_v, 0.05)
  ggplot(d, aes(x = grp, y = .data[[scol]], fill = grp)) +
    gghalves::geom_half_violin(side = "r", alpha = 0.78, color = "#333333", linewidth = 0.25, width = 0.65, nudge = 0.05, trim = TRUE) +
    geom_boxplot(width = 0.22, color = "#222222", linewidth = 0.36, outlier.shape = NA, position = position_nudge(x = -0.10)) +
    scale_fill_manual(values = spot_cols[mye_lvls], guide = "none") +
    annotate("text", x = 1.5, y = ymax_v + 0.08 * dy, label = fmt_p_pub(pv), size = 2.45, fontface = "bold") +
    scale_y_continuous(limits = c(ymin_v - 0.03 * dy, ymax_v + 0.18 * dy), breaks = pretty_breaks(n = 4)) +
    labs(title = slide_id, x = NULL, y = if (show_ylab) ylab_txt else NULL) +
    theme_paper4_pub(base_size = 7.2) +
    theme(
      panel.border = element_rect(color = "black", fill = NA, linewidth = 0.48),
      axis.line = element_blank(), axis.text.x = element_blank(), axis.ticks.x = element_blank(),
      plot.title = element_text(size = 7.6, face = "bold", hjust = 0.5, margin = margin(b = 2)),
      plot.margin = margin(2, 3, 2, 3)
    )
}

s8b_ra_mini <- make_exclusion_slot(
  header_label = "RA3A/3B/6A/6B",
  badge_text = "excluded (SDY2213)",
  body_lines = c("ImmPort SDY2213", "login-gated slides", "omitted honestly."),
  header_fill = "#DCE6F2", header_col = "#1B2A4A", border_col = "#7D95B5", bg_fill = "#FAFBFD"
)

pB_pkm  <- plot_grid(make_s8b_box("GSM7146857", "PKM", TRUE, "PKM expression"),
                     make_s8b_box("GSM7146858", "PKM", FALSE), s8b_ra_mini, nrow = 1, rel_widths = c(0.36, 0.32, 0.32))
pB_ldha <- plot_grid(make_s8b_box("GSM7146857", "LDHA", TRUE, "LDHA expression"),
                     make_s8b_box("GSM7146858", "LDHA", FALSE), s8b_ra_mini, nrow = 1, rel_widths = c(0.36, 0.32, 0.32))
pB_gluc <- plot_grid(make_s8b_half("GSM7146857", "ssGSEA_Glucose_metabolism", TRUE, "Glucose metabolism"),
                     make_s8b_half("GSM7146858", "ssGSEA_Glucose_metabolism", FALSE), s8b_ra_mini, nrow = 1, rel_widths = c(0.36, 0.32, 0.32))
pB_pyru <- plot_grid(make_s8b_half("GSM7146857", "ssGSEA_Pyruvate_metabolism", TRUE, "Pyruvate metabolism"),
                     make_s8b_half("GSM7146858", "ssGSEA_Pyruvate_metabolism", FALSE), s8b_ra_mini, nrow = 1, rel_widths = c(0.36, 0.32, 0.32))

pB_leg <- ggplot() +
  annotate("rect", xmin = 0.34, xmax = 0.36, ymin = 0.25, ymax = 0.75, fill = spot_cols["CNBP+ macrophage"], color = NA) +
  annotate("text", x = 0.37, y = 0.50, label = "CNBP+ macrophage", hjust = 0, size = 2.75, fontface = "bold") +
  annotate("rect", xmin = 0.56, xmax = 0.58, ymin = 0.25, ymax = 0.75, fill = spot_cols["Other myeloid"], color = NA) +
  annotate("text", x = 0.59, y = 0.50, label = "Other myeloid", hjust = 0, size = 2.75, fontface = "bold") +
  coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) + theme_void()

pB_grid <- plot_grid(pB_pkm, pB_ldha, pB_gluc, pB_pyru, nrow = 2, ncol = 2)
pB <- plot_grid(pB_grid, pB_leg, ncol = 1, rel_heights = c(0.91, 0.09))

# ==============================================================================
# Panel C: MYC Normalized Enrichment Score Boxplot (Synovial Myeloid Subtypes)
# ==============================================================================
myc_p <- myc_cells %>%
  filter(subtype %in% sy_st_levels, is.finite(MYC_nes)) %>%
  mutate(subtype = factor(subtype, levels = sy_st_levels))
kw_c <- stats::kruskal.test(MYC_nes ~ subtype, data = myc_p)$p.value
ymax_c <- max(myc_p$MYC_nes, na.rm = TRUE); ymin_c <- min(myc_p$MYC_nes, na.rm = TRUE)
dy_c <- max(ymax_c - ymin_c, 1)

pC <- ggplot(myc_p, aes(x = subtype, y = MYC_nes, fill = subtype)) +
  geom_boxplot(width = 0.62, color = "#222222", linewidth = 0.42, outlier.shape = NA) +
  scale_fill_manual(values = sy_st_cols, guide = "none") +
  annotate("text", x = 3.2, y = ymax_c + 0.06 * dy_c, label = fmt_p_pub(kw_c), size = 2.75, fontface = "bold") +
  scale_y_continuous(limits = c(ymin_c - 0.04 * dy_c, ymax_c + 0.14 * dy_c), breaks = pretty_breaks(n = 4)) +
  labs(x = NULL, y = "MYC normalized\nenrichment score") +
  theme_paper4_pub(base_size = 7.4) +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1, size = 6.2, face = "bold"),
    axis.text.y = element_text(size = 6.6, face = "bold"),
    axis.title.y = element_text(size = 7.2, face = "bold"),
    plot.margin = margin(4, 6, 2, 6)
  )

# ==============================================================================
# Panel D: Native ggVennDiagram::ggVennDiagram() (MYC Targets ∩ Pyruvate / Glucose DEGs)
# ==============================================================================
make_myc_venn <- function(row_df, pathway_lbl) {
  n_myc <- as.integer(row_df$n_myc_targets_in_bkg)
  n_deg <- as.integer(row_df$n_deg_in_pathway)
  n_ov  <- as.integer(row_df$n_overlap)
  pv    <- as.numeric(row_df$p_value)
  ov_genes <- gsub(",", ", ", as.character(row_df$overlap_genes))

  ov_ids   <- paste0("OV_", seq_len(n_ov))
  myc_only <- paste0("MYC_", seq_len(max(n_myc - n_ov, 1L)))
  deg_only <- paste0("DEG_", seq_len(max(n_deg - n_ov, 1L)))
  vlist <- setNames(list(c(myc_only, ov_ids), c(deg_only, ov_ids)), c("MYC target", pathway_lbl))

  ggVennDiagram::ggVennDiagram(
    vlist, label = "count", label_alpha = 0, label_size = 3.1,
    set_size = 2.65, edge_size = 0.6
  ) +
    scale_fill_gradient(low = "#B6DDF0", high = "#DCE898") +
    scale_color_manual(values = c("#8EA64E", "#5A98BA")) +
    scale_x_continuous(expand = expansion(mult = 0.48)) +
    scale_y_continuous(expand = expansion(mult = c(0.14, 0.30))) +
    labs(
      title = ov_genes,
      subtitle = sprintf("Hypergeometric %s", fmt_p_pub(pv))
    ) +
    theme(
      legend.position = "none",
      plot.title = element_text(size = 7.4, face = "bold", hjust = 0.5, margin = margin(b = 1)),
      plot.subtitle = element_text(size = 7.2, face = "bold.italic", hjust = 0.5, color = "#222222", margin = margin(b = 2)),
      plot.margin = margin(2, 6, 2, 6)
    )
}

row_pyru <- filter(myc_hyp, pathway == "Pyruvate_metabolism")[1, ]
row_gluc <- filter(myc_hyp, pathway == "Glucose_metabolism")[1, ]
pD <- plot_grid(
  make_myc_venn(row_pyru, "Pyruvate\nmetabolism"),
  make_myc_venn(row_gluc, "Glucose\nmetabolism"),
  nrow = 1
)

# ==============================================================================
# Compose Full Supp Figure 8 Matching Cropped Official Aspect Ratio
# ==============================================================================
orig_dims <- get_png_dims(file.path(base_dir, "intake", "figures_official", "SFig8.png"))
fig_w <- 13.5
fig_h <- fig_w / orig_dims$aspect
cat(sprintf("Official SFig8.png: %dx%d (AR=%.4f) -> Replica canvas: %.2f x %.2f in\n",
            orig_dims$width, orig_dims$height, orig_dims$aspect, fig_w, fig_h))

tag_panel <- function(p, letter, x = 0.008, y = 0.992) {
  ggdraw(p) + draw_label(letter, x = x, y = y, hjust = 0, vjust = 1, fontface = "bold", size = 12)
}

row_bot <- plot_grid(tag_panel(pC, "C"), tag_panel(pD, "D"), nrow = 1, rel_widths = c(0.38, 0.62))

sfig8_final <- plot_grid(
  tag_panel(pA + theme(plot.margin = margin(2, 2, 2, 16)), "A"),
  tag_panel(pB + theme(plot.margin = margin(2, 2, 2, 16)), "B"),
  row_bot,
  ncol = 1, rel_heights = c(0.61, 0.24, 0.15)
) + theme(plot.background = element_rect(fill = "white", color = NA))

save_fig_dual(sfig8_final, file.path(base_dir, "review", "sfig08_replica"), width_in = fig_w, height_in = fig_h, dpi = 300)
