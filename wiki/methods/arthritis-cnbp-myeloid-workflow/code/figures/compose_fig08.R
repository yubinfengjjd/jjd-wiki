#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Main Figure 8 (Panels A–B): Spatial Co-Localization of CNBP+ Macrophages
# & CD56+CD16- NK Cells via ANXA1–FPR3 Signaling + Honest mIF Microscopy Exclusion Slot (8B).
# Wave 3B Upgrade: Dense honeycomb Visium spot sizing (size=1.15 main / 0.90 mini) + tight spatial crop.
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(patchwork)
  library(cowplot)
  library(viridis)
  library(scales)
  library(grid)
})

source("E:/research-wiki-env/sources/papers/pmc13169754/src/figures/_fig_common.R")
pal <- load_paper4_palette()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s8_dir <- file.path(base_dir, "runs", "step08_spatial_spottedpy")

# Load real Step 08 tables (RCTD + ANXA1_FPR3 + 1,000-permutation tests)
sp_57 <- read.csv(file.path(s8_dir, "GSM7146857_spatial_enriched.csv"), stringsAsFactors = FALSE, check.names = FALSE)
sp_58 <- read.csv(file.path(s8_dir, "GSM7146858_spatial_enriched.csv"), stringsAsFactors = FALSE, check.names = FALSE)
perm_df <- read.csv(file.path(s8_dir, "anxa1_fpr3_permutation_1000.csv"), stringsAsFactors = FALSE)

# --- Hard Anti-Placeholder Assertions ---
assert_no_flat_violin(filter(sp_57, nk_coloc_class %in% c("CNBP+ macrophage & CD56+CD16- NK", "Other myeloid & NK")),
                      "nk_coloc_class", "ANXA1_FPR3", "Fig8A_GSM7146857_ANXA1_FPR3", min_nonzero_groups = 2L)
assert_no_flat_violin(filter(sp_58, nk_coloc_class %in% c("CNBP+ macrophage & CD56+CD16- NK", "Other myeloid & NK")),
                      "nk_coloc_class", "ANXA1_FPR3", "Fig8A_GSM7146858_ANXA1_FPR3", min_nonzero_groups = 2L)
assert_series_distinct(
  list(GSM7146857 = sp_57$ANXA1_FPR3, GSM7146858 = sp_58$ANXA1_FPR3),
  label = "Fig8A_Slides_ANXA1_FPR3"
)

coloc_cols <- c(
  "CNBP+ macrophage & CD56+CD16- NK" = pal$spatial_spots[["CNBP+ macrophage & CD56+CD16- NK"]],
  "Other myeloid & NK" = pal$spatial_spots[["Other myeloid & NK"]],
  "Others" = pal$spatial_spots[["Others"]]
)
abund_cols <- c("#F5F3DC", "#F4D39E", "#E68A5C", "#B22222")
anxa_cols <- pal$continuous_scales$anxa1_fpr3_spatial
ra_navy <- pal$spatial_spots$RA_banner
psa_green <- pal$spatial_spots$PsA_banner

# ==============================================================================
# Helper: Full 1:1 Spatial Co-Localization Slide Card (Dense Honeycomb Spots)
# ==============================================================================
build_coloc_card <- function(sp_df, sample_id, banner_hex) {
  sp_df$nk_coloc_class <- factor(sp_df$nk_coloc_class,
                                 levels = c("CNBP+ macrophage & CD56+CD16- NK", "Other myeloid & NK", "Others"))
  xr_sp <- range(sp_df$image_col, na.rm = TRUE)
  yr_sp <- range(-sp_df$image_row, na.rm = TRUE)
  px <- diff(xr_sp) * 0.02; py <- diff(yr_sp) * 0.02

  p_hdr <- make_section_banner(sample_id, banner_hex, text_col = "white", font_size = 3.2)

  # 1. Spatial Co-Localization Classification Map (Dense honeycomb size=1.15)
  p_cls <- ggplot(sp_df, aes(x = image_col, y = -image_row, color = nk_coloc_class)) +
    geom_point(shape = 16, size = 1.15, alpha = 0.96) +
    scale_color_manual(values = coloc_cols, name = NULL) +
    coord_fixed(xlim = c(xr_sp[1] - px, xr_sp[2] + px), ylim = c(yr_sp[1] - py, yr_sp[2] + py), expand = FALSE) +
    theme_void() +
    theme(
      legend.position = "bottom",
      legend.text = element_text(size = 5.6, face = "bold"),
      legend.key.height = unit(0.20, "cm"),
      legend.key.width = unit(0.20, "cm"),
      plot.margin = margin(2, 2, 1, 2)
    ) +
    guides(color = guide_legend(ncol = 1, override.aes = list(size = 2.2)))

  # 2. CNBP+ macrophage RCTD abundance map (Dense honeycomb size=0.90)
  d1 <- sp_df %>% arrange(`CNBP+ macrophage`)
  p_ab1 <- ggplot(d1, aes(x = image_col, y = -image_row, color = `CNBP+ macrophage`)) +
    geom_point(shape = 16, size = 0.90, alpha = 0.96) +
    scale_color_gradientn(colours = abund_cols, name = NULL) +
    coord_fixed(xlim = c(xr_sp[1] - px, xr_sp[2] + px), ylim = c(yr_sp[1] - py, yr_sp[2] + py), expand = FALSE) +
    labs(title = expression(bold("CNBP"^"+" * " macrophage"))) +
    theme_void() +
    theme(
      plot.title = element_text(size = 6.4, face = "bold", hjust = 0.5, margin = margin(b = 1)),
      panel.border = element_rect(color = "#333333", fill = NA, linewidth = 0.45),
      legend.position = "right",
      legend.key.height = unit(0.45, "cm"),
      legend.key.width = unit(0.14, "cm"),
      legend.text = element_text(size = 5.4),
      plot.margin = margin(1, 3, 1, 2)
    )

  # 3. CD56+CD16- NK RCTD abundance map (Dense honeycomb size=0.90)
  d2 <- sp_df %>% arrange(`CD56+CD16- NK`)
  p_ab2 <- ggplot(d2, aes(x = image_col, y = -image_row, color = `CD56+CD16- NK`)) +
    geom_point(shape = 16, size = 0.90, alpha = 0.96) +
    scale_color_gradientn(colours = abund_cols, name = NULL) +
    coord_fixed(xlim = c(xr_sp[1] - px, xr_sp[2] + px), ylim = c(yr_sp[1] - py, yr_sp[2] + py), expand = FALSE) +
    labs(title = expression(bold("CD56"^"+" * "CD16"^"-" * " NK"))) +
    theme_void() +
    theme(
      plot.title = element_text(size = 6.4, face = "bold", hjust = 0.5, margin = margin(b = 1)),
      panel.border = element_rect(color = "#333333", fill = NA, linewidth = 0.45),
      legend.position = "right",
      legend.key.height = unit(0.45, "cm"),
      legend.key.width = unit(0.14, "cm"),
      legend.text = element_text(size = 5.4),
      plot.margin = margin(1, 3, 1, 2)
    )

  # 4. Bottom-Left: ANXA1_FPR3 Boxplot
  sub2 <- sp_df %>%
    filter(nk_coloc_class %in% c("CNBP+ macrophage & CD56+CD16- NK", "Other myeloid & NK")) %>%
    mutate(nk_coloc_class = factor(nk_coloc_class, levels = c("CNBP+ macrophage & CD56+CD16- NK", "Other myeloid & NK")))
  pv_w <- suppressWarnings(wilcox.test(ANXA1_FPR3 ~ nk_coloc_class, data = sub2)$p.value)
  pm_sub <- filter(perm_df, sample == sample_id)
  pv_perm <- if (nrow(pm_sub) > 0 && "perm_p" %in% colnames(pm_sub)) pm_sub$perm_p[1] else NA_real_
  ymax_b <- max(sub2$ANXA1_FPR3, na.rm = TRUE)

  p_box <- ggplot(sub2, aes(x = nk_coloc_class, y = ANXA1_FPR3, fill = nk_coloc_class)) +
    geom_boxplot(width = 0.52, outlier.shape = NA, color = "#222222", linewidth = 0.38) +
    scale_fill_manual(values = coloc_cols[c("CNBP+ macrophage & CD56+CD16- NK", "Other myeloid & NK")], guide = "none") +
    annotate("text", x = 1.5, y = ymax_b * 1.06,
             label = sprintf("%s\n(Perm %s)", fmt_p_pub(pv_w), fmt_p_pub(pv_perm)),
             size = 1.95, fontface = "bold", lineheight = 0.95) +
    scale_y_continuous(limits = c(0, ymax_b * 1.22)) +
    labs(x = NULL, y = "ANXA1_FPR3") +
    theme_paper4_pub(base_size = 6.6) +
    theme(
      panel.border = element_rect(color = "black", fill = NA, linewidth = 0.45),
      axis.line = element_blank(), axis.text.x = element_blank(), axis.ticks.x = element_blank(),
      plot.margin = margin(2, 2, 2, 3)
    )

  # 5. Bottom-Right: ANXA1_FPR3 Spatial Co-Expression Map (Dense honeycomb size=0.90)
  d3 <- sp_df %>% arrange(ANXA1_FPR3)
  p_anx <- ggplot(d3, aes(x = image_col, y = -image_row, color = ANXA1_FPR3)) +
    geom_point(shape = 16, size = 0.90, alpha = 0.96) +
    scale_color_gradientn(colours = anxa_cols, name = NULL) +
    coord_fixed(xlim = c(xr_sp[1] - px, xr_sp[2] + px), ylim = c(yr_sp[1] - py, yr_sp[2] + py), expand = FALSE) +
    labs(title = "ANXA1_FPR3") +
    theme_void() +
    theme(
      plot.title = element_text(size = 6.4, face = "bold", hjust = 0.5, margin = margin(b = 1)),
      panel.border = element_rect(color = "#333333", fill = NA, linewidth = 0.45),
      legend.position = "right",
      legend.key.height = unit(0.48, "cm"),
      legend.key.width = unit(0.14, "cm"),
      legend.text = element_text(size = 5.4),
      plot.margin = margin(2, 3, 2, 2)
    )

  right_col <- plot_grid(p_ab1, p_ab2, p_anx, ncol = 1, rel_heights = c(0.33, 0.33, 0.34))
  left_col  <- plot_grid(p_cls, p_box, ncol = 1, rel_heights = c(0.65, 0.35))
  body <- plot_grid(p_hdr, plot_grid(left_col, right_col, nrow = 1, rel_widths = c(0.54, 0.46)),
                    ncol = 1, rel_heights = c(0.08, 0.92))
  ggdraw(body) + theme(panel.border = element_rect(color = banner_hex, fill = NA, linewidth = 0.9))
}

build_excluded_ra_8a <- function(slide_id) {
  make_exclusion_slot(
    header_label = slide_id,
    badge_text = "excluded_external_cohort (ImmPort SDY2213)",
    body_lines = c(
      sprintf("Original RA Visium slide %s is hosted under", slide_id),
      "ImmPort accession SDY2213 (registration/login-gated).",
      "",
      "Per strict zero-duplication rules, open GEO PsA",
      "slides (GSM7146857 & GSM7146858) are NEVER copied",
      "into RA slots. Real RCTD NK/macrophage co-localization",
      "and 1,000-permutation ANXA1-FPR3 tests run natively",
      "on both open GEO PsA Visium slides (right column)."
    ),
    header_fill = ra_navy, header_col = "white", border_col = ra_navy, bg_fill = "#F7F9FC"
  )
}

rowA1 <- plot_grid(build_excluded_ra_8a("RA3A"), build_excluded_ra_8a("RA3B"),
                   build_coloc_card(sp_57, "GSM7146857", psa_green), nrow = 1)
rowA2 <- plot_grid(build_excluded_ra_8a("RA6A"), build_excluded_ra_8a("RA6B"),
                   build_coloc_card(sp_58, "GSM7146858", psa_green), nrow = 1)
pA <- plot_grid(rowA1, rowA2, ncol = 1)

# ==============================================================================
# Panel B: Clean Styled Honest Excluded Multiplex IF Microscopy Slots (2x2 Grid)
# ==============================================================================
pB_11 <- make_exclusion_slot(
  "NO.12-26477938 — CNBP / CD68 / ANXA1 / FPR3 / DAPI mIF",
  "excluded_imaging",
  c("5-channel multiplex immunofluorescence microscopy (2000 / 50 / 5 um)",
    "confirming CNBP+CD68+ macrophages expressing FPR3 adjacent to ANXA1.",
    "Wet-lab clinical imaging is excluded and never synthetically fabricated."),
  header_fill = "#1B2A4A", header_col = "white", border_col = "#4A6282"
)
pB_12 <- make_exclusion_slot(
  "NO.12-26477938 — CD56 / CD3 / ANXA1 / FPR3 / DAPI mIF",
  "excluded_imaging",
  c("Paired serial synovial section mIF validating CD56+CD3- NK cells",
    "co-localized with ANXA1–FPR3 signaling niches in RA synovium.",
    "Wet-lab clinical imaging is excluded and never synthetically fabricated."),
  header_fill = "#1B2A4A", header_col = "white", border_col = "#4A6282"
)
pB_21 <- make_exclusion_slot(
  "NO.10-26269263 — CNBP / CD68 / ANXA1 / FPR3 / DAPI mIF",
  "excluded_imaging",
  c("Second RA patient 5-channel synovial mIF microscopy (2000 / 50 / 5 um)",
    "validating spatial proximity of CNBP+CD68+ macrophages and ANXA1/FPR3.",
    "Wet-lab clinical imaging is excluded and never synthetically fabricated."),
  header_fill = "#1B2A4A", header_col = "white", border_col = "#4A6282"
)
pB_22 <- make_exclusion_slot(
  "NO.10-26269263 — CD56 / CD3 / ANXA1 / FPR3 / DAPI mIF",
  "excluded_imaging",
  c("Second RA patient serial mIF microscopy confirming CD56+CD3- NK cell",
    "infiltration alongside ANXA1–FPR3 ligand-receptor expression.",
    "Wet-lab clinical imaging is excluded and never synthetically fabricated."),
  header_fill = "#1B2A4A", header_col = "white", border_col = "#4A6282"
)

pB <- plot_grid(
  plot_grid(pB_11, pB_12, nrow = 1),
  plot_grid(pB_21, pB_22, nrow = 1),
  ncol = 1
)

# ==============================================================================
# Compose Full Figure 8 Matching Official Aspect Ratio & Exact Grid Proportions
# ==============================================================================
orig_dims <- get_png_dims(file.path(base_dir, "intake", "figures_official", "Fig8.png"))
fig_w <- 14.5
fig_h <- fig_w / orig_dims$aspect
cat(sprintf("Official Fig8.png: %dx%d (AR=%.4f) -> Replica canvas: %.2f x %.2f in\n",
            orig_dims$width, orig_dims$height, orig_dims$aspect, fig_w, fig_h))

tag_panel <- function(p, letter, x = 0.008, y = 0.992) {
  ggdraw(p) + draw_label(letter, x = x, y = y, hjust = 0, vjust = 1, fontface = "bold", size = 12)
}

fig8_final <- plot_grid(
  tag_panel(pA + theme(plot.margin = margin(16, 2, 2, 2)), "A"),
  tag_panel(pB + theme(plot.margin = margin(16, 2, 2, 2)), "B"),
  ncol = 1, rel_heights = c(0.60, 0.40)
) + theme(plot.background = element_rect(fill = "white", color = NA))

save_fig_dual(fig8_final, file.path(base_dir, "review", "fig08_replica"), width_in = fig_w, height_in = fig_h, dpi = 300)
