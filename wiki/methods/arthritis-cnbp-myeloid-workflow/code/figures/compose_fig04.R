#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Main Figure 4 (Panels A–C): Spatial Deconvolution (RCTD) & SpottedPy Hotspots
# Wave 3B Upgrade: Dense honeycomb Visium spots (4A) + corner-proximity radial sage shading on ternary simplex (4B).
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(patchwork)
  library(cowplot)
  library(gghalves)
  library(png)
  library(grid)
  library(scales)
})

source("E:/research-wiki-env/sources/papers/pmc13169754/src/figures/_fig_common.R")
pal <- load_paper4_palette()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s8_dir <- file.path(base_dir, "runs", "step08_spatial_spottedpy")

# Load real Step 08 tables (RCTD + GSVA ssGSEA + SpottedPy Gi*)
sp_57 <- read.csv(file.path(s8_dir, "GSM7146857_spatial_enriched.csv"), stringsAsFactors = FALSE, check.names = FALSE)
sp_58 <- read.csv(file.path(s8_dir, "GSM7146858_spatial_enriched.csv"), stringsAsFactors = FALSE, check.names = FALSE)
tern_57 <- read.csv(file.path(s8_dir, "GSM7146857_ternary_hotspot_coords.csv"), stringsAsFactors = FALSE)
tern_58 <- read.csv(file.path(s8_dir, "GSM7146858_ternary_hotspot_coords.csv"), stringsAsFactors = FALSE)
dist_all <- read.csv(file.path(s8_dir, "all_slides_spottedpy_distances.csv"), stringsAsFactors = FALSE)

# --- Hard Anti-Placeholder Assertions ---
assert_no_flat_violin(filter(sp_57, mye_spot_class %in% c("CNBP+ macrophage", "Other myeloid")),
                      "mye_spot_class", "ssGSEA_MHC_class_II", "Fig4A_GSM7146857_MHC2", min_nonzero_groups = 2L)
assert_no_flat_violin(filter(sp_58, mye_spot_class %in% c("CNBP+ macrophage", "Other myeloid")),
                      "mye_spot_class", "ssGSEA_MHC_class_II", "Fig4A_GSM7146858_MHC2", min_nonzero_groups = 2L)
assert_no_flat_violin(filter(dist_all, sample == "GSM7146857", primary_variable %in% c("CNBP_macrophage_hot", "CNBP_macrophage_cold")),
                      "primary_variable", "min_distance", "Fig4C_GSM7146857_dist", min_nonzero_groups = 2L)
assert_series_distinct(
  list(GSM7146857_MHC = sp_57$ssGSEA_MHC_class_II, GSM7146858_MHC = sp_58$ssGSEA_MHC_class_II),
  label = "Fig4A_Slides_Distinct"
)

spot_cols <- c(
  "CNBP+ macrophage" = pal$spatial_spots[["CNBP+ macrophage"]],
  "Other myeloid" = pal$spatial_spots[["Other myeloid"]],
  "Others" = pal$spatial_spots[["Others"]]
)
coexpr_cols <- pal$continuous_scales$cnbp_cd68_coexpr
ra_navy <- pal$spatial_spots$RA_banner
psa_green <- pal$spatial_spots$PsA_banner

# ==============================================================================
# Helper: Full 1:1 Spatial Slide Card for Open GEO PsA Slides (Dense Honeycomb Spots)
# ==============================================================================
build_visium_card <- function(sp_df, sample_id, banner_hex) {
  sp_df$mye_spot_class <- factor(sp_df$mye_spot_class, levels = c("CNBP+ macrophage", "Other myeloid", "Others"))
  xr_sp <- range(sp_df$image_col, na.rm = TRUE)
  yr_sp <- range(-sp_df$image_row, na.rm = TRUE)
  px <- diff(xr_sp) * 0.02; py <- diff(yr_sp) * 0.02

  p_hdr <- make_section_banner(sample_id, banner_hex, text_col = "white", font_size = 3.2)

  # 2. Spatial Spot Classification Map (Dense honeycomb shape=16, size=1.18)
  p_cls <- ggplot(sp_df, aes(x = image_col, y = -image_row, color = mye_spot_class)) +
    geom_point(shape = 16, size = 1.18, alpha = 0.96) +
    scale_color_manual(values = spot_cols, name = NULL) +
    coord_fixed(xlim = c(xr_sp[1] - px, xr_sp[2] + px), ylim = c(yr_sp[1] - py, yr_sp[2] + py), expand = FALSE) +
    theme_void() +
    theme(
      legend.position = c(0.28, 0.90),
      legend.text = element_text(size = 6.4, face = "bold"),
      legend.key.height = unit(0.23, "cm"),
      plot.margin = margin(2, 2, 2, 2)
    ) +
    guides(color = guide_legend(override.aes = list(size = 2.4)))

  # 3. Real H&E Tissue Image Thumbnail
  he_candidates <- c(
    file.path(base_dir, "data_small", paste0("visium_", sample_id), "spatial", "tissue_lowres_image.png"),
    file.path(base_dir, "data_small", paste0("visium_", sample_id), "spatial", "tissue_hires_image.png")
  )
  he_path <- he_candidates[file.exists(he_candidates)][1]
  if (!is.na(he_path)) {
    img_arr <- png::readPNG(he_path)
    g_he <- rasterGrob(img_arr, interpolate = TRUE)
    p_he <- ggplot() +
      annotation_custom(g_he, xmin = 0, xmax = 1, ymin = 0, ymax = 1) +
      coord_fixed(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
      labs(title = "H&E image") +
      theme_void() +
      theme(
        plot.title = element_text(size = 6.8, face = "bold", hjust = 0.5, margin = margin(b = 1)),
        panel.border = element_rect(color = "#333333", fill = NA, linewidth = 0.45),
        plot.margin = margin(2, 3, 2, 2)
      )
  } else {
    p_he <- make_exclusion_slot("H&E image", "missing", "H&E PNG not found")
  }

  # 4. CNBP_CD68 Geometric-Mean Spatial Map (Dense honeycomb size=0.90)
  sp_ord <- sp_df %>% arrange(CNBP_CD68)
  p_co <- ggplot(sp_ord, aes(x = image_col, y = -image_row, color = CNBP_CD68)) +
    geom_point(shape = 16, size = 0.90, alpha = 0.96) +
    scale_color_gradientn(colours = coexpr_cols, name = NULL,
                          breaks = range(sp_ord$CNBP_CD68, na.rm = TRUE), labels = c("min", "max")) +
    coord_fixed(xlim = c(xr_sp[1] - px, xr_sp[2] + px), ylim = c(yr_sp[1] - py, yr_sp[2] + py), expand = FALSE) +
    labs(title = "CNBP_CD68") +
    theme_void() +
    theme(
      plot.title = element_text(size = 6.8, face = "bold", hjust = 0.5, margin = margin(b = 1)),
      panel.border = element_rect(color = "#333333", fill = NA, linewidth = 0.45),
      legend.position = "left",
      legend.key.height = unit(0.45, "cm"),
      legend.key.width = unit(0.14, "cm"),
      legend.text = element_text(size = 5.6, face = "bold"),
      plot.margin = margin(2, 3, 2, 2)
    )

  # 5. Bottom-Left: T-cell Differentiation Raincloud
  sub2 <- sp_df %>%
    filter(mye_spot_class %in% c("CNBP+ macrophage", "Other myeloid")) %>%
    mutate(mye_spot_class = factor(mye_spot_class, levels = c("CNBP+ macrophage", "Other myeloid")))
  p_tc_val <- suppressWarnings(wilcox.test(ssGSEA_T_cell_diff_immune ~ mye_spot_class, data = sub2)$p.value)

  set.seed(42)
  sub2 <- sub2 %>% mutate(x_jit = as.numeric(mye_spot_class) - 0.15 - runif(n(), 0, 0.18))
  p_tc <- ggplot(sub2, aes(x = mye_spot_class, y = ssGSEA_T_cell_diff_immune, fill = mye_spot_class, color = mye_spot_class)) +
    gghalves::geom_half_violin(side = "r", alpha = 0.72, color = "#333333", linewidth = 0.25, width = 0.85) +
    geom_boxplot(width = 0.20, outlier.shape = NA, alpha = 0.9, color = "#222222", linewidth = 0.3) +
    geom_point(aes(x = x_jit), size = 0.45, alpha = 0.35) +
    coord_flip() +
    scale_fill_manual(values = spot_cols[c("CNBP+ macrophage", "Other myeloid")], guide = "none") +
    scale_color_manual(values = spot_cols[c("CNBP+ macrophage", "Other myeloid")], guide = "none") +
    annotate("text", x = 2.42, y = max(sub2$ssGSEA_T_cell_diff_immune) * 0.92,
             label = fmt_p_pub(p_tc_val), hjust = 1, size = 2.2, fontface = "bold") +
    labs(x = NULL, y = "T cell differentiation involved\nin immune response") +
    theme_paper4_pub(base_size = 6.8) +
    theme(
      panel.border = element_rect(color = "black", fill = NA, linewidth = 0.45),
      axis.line = element_blank(), axis.text.y = element_blank(), axis.ticks.y = element_blank(),
      plot.margin = margin(2, 2, 2, 3)
    )

  # 6. Bottom-Right: Mirrored MHC Class II Split Half-Violin + Boxplot
  p_mhc_val <- suppressWarnings(wilcox.test(ssGSEA_MHC_class_II ~ mye_spot_class, data = sub2)$p.value)
  p_mhc <- ggplot(sub2, aes(x = 1, y = ssGSEA_MHC_class_II, fill = mye_spot_class)) +
    gghalves::geom_half_violin(data = filter(sub2, mye_spot_class == "Other myeloid"),
                               side = "r", alpha = 0.78, color = "#222222", linewidth = 0.25, width = 0.8) +
    gghalves::geom_half_violin(data = filter(sub2, mye_spot_class == "CNBP+ macrophage"),
                               side = "l", alpha = 0.78, color = "#222222", linewidth = 0.25, width = 0.8) +
    geom_boxplot(aes(x = ifelse(mye_spot_class == "Other myeloid", 1.12, 0.88)),
                 width = 0.14, outlier.shape = NA, color = "#222222", linewidth = 0.3) +
    coord_flip() +
    scale_fill_manual(values = spot_cols[c("CNBP+ macrophage", "Other myeloid")], guide = "none") +
    annotate("text", x = 1.48, y = min(sub2$ssGSEA_MHC_class_II) + 0.05 * diff(range(sub2$ssGSEA_MHC_class_II)),
             label = fmt_p_pub(p_mhc_val), hjust = 0, size = 2.2, fontface = "bold") +
    labs(x = NULL, y = "MHC class II molecules") +
    theme_paper4_pub(base_size = 6.8) +
    theme(
      panel.border = element_rect(color = "black", fill = NA, linewidth = 0.45),
      axis.line = element_blank(), axis.text.y = element_blank(), axis.ticks.y = element_blank(),
      plot.margin = margin(2, 3, 2, 2)
    )

  top_right <- plot_grid(p_he, p_co, ncol = 1, rel_heights = c(0.46, 0.54))
  top_part  <- plot_grid(p_cls, top_right, nrow = 1, rel_widths = c(0.56, 0.44))
  bot_part  <- plot_grid(p_tc, p_mhc, nrow = 1, rel_widths = c(0.50, 0.50))
  card_body <- plot_grid(p_hdr, top_part, bot_part, ncol = 1, rel_heights = c(0.08, 0.56, 0.36))
  ggdraw(card_body) + theme(panel.border = element_rect(color = banner_hex, fill = NA, linewidth = 0.9))
}

build_excluded_ra_card <- function(slide_id) {
  make_exclusion_slot(
    header_label = slide_id,
    badge_text = "excluded_external_cohort (ImmPort SDY2213)",
    body_lines = c(
      sprintf("Original RA Visium slide %s is hosted under", slide_id),
      "ImmPort accession SDY2213 (registration/login-gated).",
      "",
      "Per strict zero-fabrication & zero-duplication rules:",
      "PsA slides (GSM7146857 / GSM7146858) are NEVER",
      "duplicated into RA slots. Full RCTD deconvolution,",
      "H&E alignment, ssGSEA & SpottedPy Gi* run natively",
      "on the two open GEO PsA Visium slides (right column)."
    ),
    header_fill = ra_navy, header_col = "white", border_col = ra_navy, bg_fill = "#F7F9FC"
  )
}

card_ra3a <- build_excluded_ra_card("RA3A")
card_ra3b <- build_excluded_ra_card("RA3B")
card_ra6a <- build_excluded_ra_card("RA6A")
card_ra6b <- build_excluded_ra_card("RA6B")
card_57   <- build_visium_card(sp_57, "GSM7146857", psa_green)
card_58   <- build_visium_card(sp_58, "GSM7146858", psa_green)

rowA_1 <- plot_grid(card_ra3a, card_ra3b, card_57, nrow = 1, rel_widths = c(1, 1, 1))
rowA_2 <- plot_grid(card_ra6a, card_ra6b, card_58, nrow = 1, rel_widths = c(1, 1, 1))
pA <- plot_grid(rowA_1, rowA_2, ncol = 1, rel_heights = c(1, 1))

# ==============================================================================
# Panel B: Ternary Simplex Plots with Radial Sage Vertex Shading (Fig 4B)
# ==============================================================================
sig_labels_b <- c(
  "MHC_class_II_hot" = "MHC class II molecules hotspots",
  "Acute_inflam_antigen_hot" = "Regulation of acute inflammatory response to antigenic stimulus hotspots",
  "T_cell_diff_immune_hot" = "T cell differentiation involved in immune response hotspots"
)
sig_cols_b <- c(
  "MHC class II molecules hotspots" = "#F4B89A",
  "Regulation of acute inflammatory response to antigenic stimulus hotspots" = "#8CC892",
  "T cell differentiation involved in immune response hotspots" = "#9AC8EB"
)

H_tri <- sqrt(3) / 2
bary_to_xy <- function(top_pct, left_pct, right_pct) {
  tot <- pmax(top_pct + left_pct + right_pct, 1e-8)
  t_f <- top_pct / tot; l_f <- left_pct / tot; r_f <- right_pct / tot
  data.frame(tx = r_f + 0.5 * t_f, ty = t_f * H_tri)
}

# Build fine radial sage shading triangles inside the simplex (stronger near bottom-left & bottom-right hotspot vertices)
build_ternary_bg_mesh <- function(n_sub = 22) {
  polys <- list()
  pid <- 0L
  col_ramp <- grDevices::colorRampPalette(c("#F9FBF7", "#E6F1E0", "#C8E2BE"))
  pal_bg <- col_ramp(100)
  for (i in 0:(n_sub - 1)) {
    for (j in 0:(n_sub - 1 - i)) {
      # Upward subtriangle vertices in barycentric (left, right, top)
      v <- rbind(
        c(i, j, n_sub - i - j),
        c(i + 1, j, n_sub - i - 1 - j),
        c(i, j + 1, n_sub - i - j - 1)
      ) / n_sub
      xy <- bary_to_xy(v[, 3], v[, 1], v[, 2])
      # Distance to bottom hotspot edge / corners
      d_hot <- max(mean(v[, 1])^1.3, mean(v[, 2])^1.3, 0.35 * (1 - mean(v[, 3])))
      idx_c <- max(1L, min(100L, round(d_hot * 99) + 1L))
      pid <- pid + 1L
      polys[[pid]] <- data.frame(id = pid, x = xy$tx, y = xy$ty, fill = pal_bg[idx_c], stringsAsFactors = FALSE)
      if (i + j + 1 < n_sub) {
        v2 <- rbind(
          c(i + 1, j, n_sub - i - 1 - j),
          c(i + 1, j + 1, n_sub - i - j - 2),
          c(i, j + 1, n_sub - i - j - 1)
        ) / n_sub
        xy2 <- bary_to_xy(v2[, 3], v2[, 1], v2[, 2])
        d_hot2 <- max(mean(v2[, 1])^1.3, mean(v2[, 2])^1.3, 0.35 * (1 - mean(v2[, 3])))
        idx_c2 <- max(1L, min(100L, round(d_hot2 * 99) + 1L))
        pid <- pid + 1L
        polys[[pid]] <- data.frame(id = pid, x = xy2$tx, y = xy2$ty, fill = pal_bg[idx_c2], stringsAsFactors = FALSE)
      }
    }
  }
  bind_rows(polys)
}
tern_bg_mesh <- build_ternary_bg_mesh(22)

build_ternary_plot <- function(tern_df, slide_title) {
  xy <- bary_to_xy(tern_df$pct_cnbp_cold, tern_df$pct_cnbp_hot, tern_df$pct_myeloid_hot)
  d <- tern_df %>%
    mutate(
      tx = xy$tx, ty = xy$ty,
      sig_lbl = factor(sig_labels_b[signature], levels = unname(sig_labels_b))
    )

  grid_segs <- list()
  for (g in c(20, 40, 60, 80)) {
    p1 <- bary_to_xy(g, 100 - g, 0); p2 <- bary_to_xy(g, 0, 100 - g)
    grid_segs[[length(grid_segs) + 1]] <- data.frame(x = p1$tx, y = p1$ty, xend = p2$tx, yend = p2$ty)
    p3 <- bary_to_xy(100 - g, g, 0); p4 <- bary_to_xy(0, g, 100 - g)
    grid_segs[[length(grid_segs) + 1]] <- data.frame(x = p3$tx, y = p3$ty, xend = p4$tx, yend = p4$ty)
    p5 <- bary_to_xy(100 - g, 0, g); p6 <- bary_to_xy(0, 100 - g, g)
    grid_segs[[length(grid_segs) + 1]] <- data.frame(x = p5$tx, y = p5$ty, xend = p6$tx, yend = p6$ty)
  }
  gseg_df <- bind_rows(grid_segs)
  tri_poly <- data.frame(x = c(0, 1, 0.5), y = c(0, 0, H_tri))

  ticks_v <- c(20, 40, 60, 80, 100)
  tk_left <- bary_to_xy(100 - ticks_v, ticks_v, 0) %>% mutate(lbl = ticks_v, tx = tx - 0.045, ty = ty)
  tk_right <- bary_to_xy(ticks_v, 0, 100 - ticks_v) %>% mutate(lbl = ticks_v, tx = tx + 0.045, ty = ty)
  tk_bot <- bary_to_xy(0, 100 - ticks_v, ticks_v) %>% mutate(lbl = ticks_v, tx = tx, ty = ty - 0.04)

  ggplot() +
    geom_polygon(data = tern_bg_mesh, aes(x = x, y = y, group = id, fill = I(fill)), color = NA) +
    geom_polygon(data = tri_poly, aes(x = x, y = y), fill = NA, color = "#555555", linewidth = 0.55) +
    geom_segment(data = gseg_df, aes(x = x, y = y, xend = xend, yend = yend), color = "#C4D4C0", linewidth = 0.3) +
    geom_point(data = d, aes(x = tx, y = ty, fill = sig_lbl), shape = 21, size = 2.3, color = "#333333", stroke = 0.30, alpha = 0.78) +
    scale_fill_manual(values = sig_cols_b, name = NULL) +
    geom_text(data = tk_left, aes(x = tx, y = ty, label = lbl), size = 2.0, fontface = "bold") +
    geom_text(data = tk_right, aes(x = tx, y = ty, label = lbl), size = 2.0, fontface = "bold") +
    geom_text(data = tk_bot, aes(x = tx, y = ty, label = lbl), size = 2.0, fontface = "bold") +
    annotate("text", x = 0.5, y = H_tri + 0.06, label = "x", size = 2.5, fontface = "bold") +
    annotate("text", x = -0.05, y = -0.03, label = "y", size = 2.5, fontface = "bold") +
    annotate("text", x = 1.05, y = -0.03, label = "z", size = 2.5, fontface = "bold") +
    annotate("text", x = 0.05, y = H_tri * 0.52, label = "CNBP+ macrophage hotspots", angle = 60, size = 2.35, fontface = "bold") +
    annotate("text", x = 0.95, y = H_tri * 0.52, label = "CNBP+ macrophage coldspots", angle = -60, size = 2.35, fontface = "bold") +
    annotate("text", x = 0.50, y = -0.115, label = "Myeloid hotspots", size = 2.4, fontface = "bold") +
    annotate("text", x = -0.08, y = H_tri + 0.05, label = slide_title, hjust = 0, size = 2.9, fontface = "bold") +
    coord_fixed(xlim = c(-0.20, 1.20), ylim = c(-0.17, H_tri + 0.11), clip = "off") +
    theme_void() +
    theme(legend.position = "none", plot.margin = margin(2, 4, 2, 4))
}

pB_ra <- make_exclusion_slot(
  header_label = "RA3A / RA6A Ternary Simplex (ImmPort SDY2213)",
  badge_text = "excluded_external_cohort",
  body_lines = c(
    "ImmPort SDY2213 RA Visium slides require",
    "registration/login and are not duplicated.",
    "",
    "Native SpottedPy Getis-Ord Gi* ternary",
    "distance distributions for both open GEO",
    "PsA Visium slides (GSM7146857 & GSM7146858)",
    "are shown directly to the right."
  ),
  header_fill = ra_navy, header_col = "white", border_col = ra_navy, bg_fill = "#F7F9FC"
)
pB_57 <- build_ternary_plot(tern_57, "GSM7146857")
pB_58 <- build_ternary_plot(tern_58, "GSM7146858")

leg_b_df <- data.frame(
  sig = factor(unname(sig_labels_b), levels = unname(sig_labels_b)),
  x = c(0.05, 0.34, 0.72), y = 0.5
)
pB_leg <- ggplot(leg_b_df, aes(x = x, y = y, fill = sig)) +
  geom_point(shape = 21, size = 3.2, color = "#444444", stroke = 0.35) +
  geom_text(aes(x = x + 0.018, label = sig), hjust = 0, size = 2.45, fontface = "bold") +
  scale_fill_manual(values = sig_cols_b, guide = "none") +
  coord_cartesian(xlim = c(0.02, 1.04), ylim = c(0.2, 0.8), expand = FALSE) +
  theme_void()

pB <- plot_grid(
  plot_grid(pB_ra, pB_57, pB_58, nrow = 1, rel_widths = c(0.30, 0.35, 0.35)),
  pB_leg, ncol = 1, rel_heights = c(0.88, 0.12)
)

# ==============================================================================
# Panel C: Horizontal Half-Violin + Dot Distance Comparison (Hotspots vs Coldspots)
# ==============================================================================
comp_map_c <- c(
  "MHC_class_II_hot" = "MHC class II molecules hotspots",
  "Acute_inflam_antigen_hot" = "Regulation of acute inflammatory\nresponse to antigenic stimulus hotspots",
  "T_cell_diff_immune_hot" = "T cell differentiation involved\nin immune response hotspots"
)
dist_c <- dist_all %>%
  filter(
    primary_variable %in% c("CNBP_macrophage_hot", "CNBP_macrophage_cold"),
    comparison_variable %in% names(comp_map_c)
  ) %>%
  mutate(
    dist_u = min_distance,
    group_lbl = factor(ifelse(primary_variable == "CNBP_macrophage_hot",
                              "CNBP+ macrophage hotspots", "CNBP+ macrophage coldspots"),
                       levels = c("CNBP+ macrophage hotspots", "CNBP+ macrophage coldspots")),
    comp_lbl = factor(comp_map_c[comparison_variable], levels = unname(comp_map_c))
  )

hc_cols <- c(
  "CNBP+ macrophage hotspots" = pal$spatial_spots[["CNBP+ macrophage hotspots"]],
  "CNBP+ macrophage coldspots" = pal$spatial_spots[["CNBP+ macrophage coldspots"]]
)

build_dist_panel <- function(slide_id, show_y = FALSE) {
  d <- filter(dist_c, sample == slide_id)
  stat_df <- d %>%
    group_by(comp_lbl, group_lbl) %>%
    summarise(med = median(dist_u), q25 = quantile(dist_u, 0.25), q75 = quantile(dist_u, 0.75), .groups = "drop")
  pvals <- d %>%
    group_by(comp_lbl) %>%
    summarise(p = suppressWarnings(wilcox.test(dist_u ~ group_lbl)$p.value),
              xmax = max(dist_u, na.rm = TRUE), .groups = "drop")

  ggplot(d, aes(x = comp_lbl, y = dist_u, fill = group_lbl)) +
    gghalves::geom_half_violin(data = filter(d, group_lbl == "CNBP+ macrophage hotspots"),
                               side = "r", alpha = 0.85, color = NA, width = 0.75) +
    gghalves::geom_half_violin(data = filter(d, group_lbl == "CNBP+ macrophage coldspots"),
                               side = "l", alpha = 0.82, color = NA, width = 0.75) +
    geom_linerange(data = stat_df, aes(x = comp_lbl, ymin = q25, ymax = q75, group = group_lbl),
                   position = position_dodge(width = 0.14), inherit.aes = FALSE, color = "#222222", linewidth = 0.45) +
    geom_point(data = stat_df, aes(x = comp_lbl, y = med, group = group_lbl),
               position = position_dodge(width = 0.14), inherit.aes = FALSE, color = "black", size = 1.8) +
    geom_text(data = pvals, aes(x = as.numeric(comp_lbl) + 0.22, y = xmax * 0.65, label = fmt_p_pub(p)),
              inherit.aes = FALSE, size = 2.15, fontface = "bold", hjust = 0.5) +
    coord_flip() +
    scale_fill_manual(values = hc_cols, name = NULL) +
    labs(title = slide_id, x = NULL, y = "distance") +
    theme_paper4_pub(base_size = 7.2) +
    theme(
      panel.border = element_rect(color = "black", fill = NA, linewidth = 0.5),
      axis.line = element_blank(),
      axis.text.y = if (show_y) element_text(size = 6.5, face = "bold") else element_blank(),
      axis.ticks.y = if (show_y) element_line() else element_blank(),
      legend.position = "none",
      plot.margin = margin(2, 4, 2, 2)
    )
}

pC_57 <- build_dist_panel("GSM7146857", show_y = TRUE)
pC_58 <- build_dist_panel("GSM7146858", show_y = FALSE)
pC_ra_note <- make_exclusion_slot(
  header_label = "RA3A / RA3B / RA6A / RA6B",
  badge_text = "excluded_external_cohort (SDY2213)",
  body_lines = c(
    "4 RA Visium slides are ImmPort login-gated.",
    "Hotspot vs coldspot distances computed natively",
    "via SpottedPy on open GEO PsA slides (left)."
  ),
  header_fill = ra_navy, header_col = "white", border_col = ra_navy, bg_fill = "#F7F9FC"
)

leg_c_df <- data.frame(
  lbl = factor(names(hc_cols), levels = names(hc_cols)),
  col = unname(hc_cols),
  x = c(0.15, 0.55), y = 0.5
)
pC_leg <- ggplot(leg_c_df, aes(x = x, y = y)) +
  geom_tile(aes(fill = I(col)), width = 0.035, height = 0.48, color = "#333333", linewidth = 0.25) +
  geom_text(aes(x = x + 0.03, label = lbl), hjust = 0, size = 2.45, fontface = "bold") +
  coord_cartesian(xlim = c(0, 1), ylim = c(0.1, 0.9), expand = FALSE) +
  theme_void()

pC <- plot_grid(
  plot_grid(pC_57, pC_58, pC_ra_note, nrow = 1, rel_widths = c(0.42, 0.30, 0.28)),
  pC_leg, ncol = 1, rel_heights = c(0.86, 0.14)
)

# ==============================================================================
# Compose Full Figure 4 Matching Official Aspect Ratio & Exact Grid Proportions
# ==============================================================================
orig_dims <- get_png_dims(file.path(base_dir, "intake", "figures_official", "Fig4.png"))
fig_w <- 14.5
fig_h <- fig_w / orig_dims$aspect
cat(sprintf("Official Fig4.png: %dx%d (AR=%.4f) -> Replica canvas: %.2f x %.2f in\n",
            orig_dims$width, orig_dims$height, orig_dims$aspect, fig_w, fig_h))

tag_panel <- function(p, letter, x = 0.008, y = 0.992) {
  ggdraw(p) + draw_label(letter, x = x, y = y, hjust = 0, vjust = 1, fontface = "bold", size = 12)
}

fig4_final <- plot_grid(
  tag_panel(pA + theme(plot.margin = margin(16, 2, 2, 2)), "A"),
  tag_panel(pB + theme(plot.margin = margin(16, 2, 2, 2)), "B"),
  tag_panel(pC + theme(plot.margin = margin(14, 2, 2, 2)), "C"),
  ncol = 1, rel_heights = c(0.55, 0.26, 0.19)
) + theme(plot.background = element_rect(fill = "white", color = NA))

save_fig_dual(fig4_final, file.path(base_dir, "review", "fig04_replica"), width_in = fig_w, height_in = fig_h, dpi = 300)
