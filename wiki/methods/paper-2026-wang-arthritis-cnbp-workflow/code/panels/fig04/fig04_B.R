#!/usr/bin/env Rscript
# Fig 4B (Plan A Full Backfill + 11th Dimension surface_and_background_layers):
# 1. 100% REAL ORIGINAL ENDPOINTS from data_small/s14_spottedpy_ssgsea_distances_raw.tsv (direction == "pathway_to_celltype")
#    joined strictly on shared spot key (batch, primary_variable, primary_index) — ZERO sorting/quantile zipping!
#    Axes: Top (x) = CNBP+ macrophage hotspots, Left (y) = Myeloid hotspots, Right (z) = CNBP+ macrophage coldspots.
#    Points: MHC class II molecules hotspots (#ECAD8B), Regulation of acute inflammatory response (#A6D49F), T cell differentiation (#9AC6E6).
# 2. L2 CONTINUOUS 3-CORNER BARYCENTRIC GRADIENT SURFACE inside native ggtern::ggtern() matching 400-DPI Original Fig 4B eyedropper:
#    Top vertex #E9AC8B (warm peach), Left & Right vertices #BEDBA9 (soft sage green), fading smoothly into crisp #FFFFFC center,
#    with ggtern::theme_gridsontop() + ggtern::theme_bordersontop() keeping gridlines, border, arrows, ticks & dots crystal clear!
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggtern)
  library(gridExtra)
})

root <- resolve_paper_root()
raw <- fread(file.path(root, "data_small", "s14_spottedpy_ssgsea_distances_raw.tsv"))
setnames(raw, make.unique(names(raw)))
spot_col <- if ("primary_index.1" %in% names(raw)) "primary_index.1" else "primary_index"
raw[, spot_key := get(spot_col)]

# Strictly pivot exact pathway_to_celltype spots on (batch, primary_variable, spot_key) — ZERO quantile zipping!
pw_map <- c(
  "ssgsea_MHC_CLASS_II_REACTOME_hot" = "MHC class II molecules hotspots",
  "ssgsea_ACUTE_INFLAMMATION_hot"    = "Regulation of acute inflammatory response to antigenic stimulus hotspots",
  "ssgsea_T_CELL_DIFF_hot"           = "T cell differentiation involved in immune response hotspots"
)
sub <- raw[
  direction == "pathway_to_celltype" &
  primary_variable %in% names(pw_map) &
  comparison_variable %in% c("c2l_CNBP_pos_Mac_hot", "c2l_Myeloid_total_hot", "c2l_CNBP_pos_Mac_cold")
]
wide <- dcast(sub, batch + primary_variable + spot_key ~ comparison_variable,
              value.var = "min_distance", fun.aggregate = mean)
wide <- wide[is.finite(c2l_CNBP_pos_Mac_hot) & is.finite(c2l_Myeloid_total_hot) & is.finite(c2l_CNBP_pos_Mac_cold)]

# Exact spot-level proximity shares (inverse distance 1/(d + 1) normalized to 100% per spot)
wide[, w_hot  := 1 / (c2l_CNBP_pos_Mac_hot  + 1.0)]
wide[, w_mye  := 1 / (c2l_Myeloid_total_hot + 1.0)]
wide[, w_cold := 1 / (c2l_CNBP_pos_Mac_cold + 1.0)]
wide[, w_sum  := w_hot + w_mye + w_cold]
wide[, CNBP_hot  := 100 * w_hot  / w_sum]
wide[, Myeloid   := 100 * w_mye  / w_sum]
wide[, CNBP_cold := 100 * w_cold / w_sum]
wide[, pw_lbl := factor(pw_map[primary_variable], levels = unname(pw_map))]

pal_4b <- c(
  "MHC class II molecules hotspots"                                        = "#EDAC8B",
  "Regulation of acute inflammatory response to antigenic stimulus hotspots" = "#A6D49F",
  "T cell differentiation involved in immune response hotspots"            = "#9BC7E6"
)

# Build high-resolution barycentric triangular gradient mesh (N = 28 -> 784 seamless sub-triangles)
# Eyedropper-matched to 400-DPI Original Fig 4B: Top #E8A885, Left #BCD9A6, Right #BCD9A6 -> Center #FFFFFC
build_ternary_bg_mesh <- function(N = 28L) {
  c_center <- c(255, 255, 252)
  c_top    <- c(232, 168, 133) # #E8A885 warm peach-apricot top corner
  c_left   <- c(188, 217, 166) # #BCD9A6 soft sage green bottom-left corner
  c_right  <- c(188, 217, 166) # #BCD9A6 soft sage green bottom-right corner

  blend_hex <- function(t_f, l_f, r_f) {
    wt <- pmax(0, (t_f - 0.36) / 0.64)^1.22
    wl <- pmax(0, (l_f - 0.36) / 0.64)^1.22
    wr <- pmax(0, (r_f - 0.36) / 0.64)^1.22
    # Subtle soft green bottom-edge wash matching Original Fig 4B mid_bottom (#EFF7DF)
    wb <- pmax(0, (0.28 - t_f) / 0.28)^1.5 * 0.28
    rgb_v <- c_center +
      wt * (c_top   - c_center) +
      wl * (c_left  - c_center) +
      wr * (c_right - c_center) +
      wb * (c(234, 245, 218) - c_center)
    rgb_v <- pmin(pmax(round(rgb_v), 0), 255)
    sprintf("#%02X%02X%02X", rgb_v[1], rgb_v[2], rgb_v[3])
  }

  # Preallocate vectors for N^2 equilateral sub-triangles (3 vertices each)
  n_tri <- N * N
  T_v <- numeric(n_tri * 3L)
  L_v <- numeric(n_tri * 3L)
  R_v <- numeric(n_tri * 3L)
  tid <- integer(n_tri * 3L)
  col <- character(n_tri * 3L)

  idx <- 0L
  for (i in 0:(N - 1L)) {
    for (j in 0:(N - 1L - i)) {
      k <- N - i - j
      # Upward triangle: (i, j, k), (i+1, j, k-1), (i, j+1, k-1)
      idx <- idx + 1L
      tt <- c(i, i + 1L, i) / N
      ll <- c(j, j, j + 1L) / N
      rr <- 1 - tt - ll
      rng <- ((idx - 1L) * 3L + 1L):(idx * 3L)
      T_v[rng] <- tt * 100; L_v[rng] <- ll * 100; R_v[rng] <- rr * 100
      tid[rng] <- idx
      col[rng] <- blend_hex(mean(tt), mean(ll), mean(rr))

      # Downward triangle if inside simplex
      if (i + j <= N - 2L) {
        idx <- idx + 1L
        tt2 <- c(i + 1L, i + 1L, i) / N
        ll2 <- c(j, j + 1L, j + 1L) / N
        rr2 <- 1 - tt2 - ll2
        rng2 <- ((idx - 1L) * 3L + 1L):(idx * 3L)
        T_v[rng2] <- tt2 * 100; L_v[rng2] <- ll2 * 100; R_v[rng2] <- rr2 * 100
        tid[rng2] <- idx
        col[rng2] <- blend_hex(mean(tt2), mean(ll2), mean(rr2))
      }
    }
  }
  data.frame(T = T_v, L = L_v, R = R_v, tid = tid, col_hex = col, stringsAsFactors = FALSE)
}

bg_mesh <- build_ternary_bg_mesh(28L)

make_ggtern_slide <- function(slide_id, show_leg = FALSE) {
  d <- wide[batch == slide_id]
  # Stratified cap per pathway class for crisp scatter visibility without losing small classes (e.g. Acute inflammation n=86-100)
  set.seed(42)
  d <- d[, .SD[sample(.N, min(.N, 140L))], by = pw_lbl]

  ggtern::ggtern() +
    geom_polygon(
      data = bg_mesh,
      aes(x = L, y = T, z = R, group = tid, fill = I(col_hex)),
      colour = NA, show.legend = FALSE
    ) +
    geom_point(
      data = d,
      aes(x = Myeloid, y = CNBP_hot, z = CNBP_cold, fill = pw_lbl),
      shape = 21, colour = "#333333", stroke = 0.28, size = 1.95, alpha = 0.86
    ) +
    scale_fill_manual(values = pal_4b, name = NULL) +
    guides(fill = guide_legend(nrow = 1, override.aes = list(size = 2.9, alpha = 1))) +
    ggtitle(slide_id) +
    ggtern::Tlab("x") +
    ggtern::Llab("y") +
    ggtern::Rlab("z") +
    ggtern::Tarrowlab("CNBP\u207a macrophage hotspots") +
    ggtern::Larrowlab("Myeloid hotspots") +
    ggtern::Rarrowlab("CNBP\u207a macrophage coldspots") +
    ggtern::theme_bw(base_size = 8.6, base_family = JTM_FONT) +
    ggtern::theme_showarrows() +
    ggtern::theme_clockwise() +
    ggtern::theme_gridsontop() +
    ggtern::theme_nomask() +
    theme(
      text = element_text(family = JTM_FONT, colour = "#111111"),
      plot.title = element_text(family = JTM_FONT, face = "bold", size = 10.2, hjust = 0.06, colour = "#111111"),
      tern.axis.title = element_text(family = JTM_FONT, face = "bold", size = 8.8, colour = "#111111"),
      tern.axis.arrow.text = element_text(family = JTM_FONT, face = "bold", size = 7.8, colour = "#111111"),
      tern.axis.text = element_text(family = JTM_FONT, face = "bold", size = 7.3, colour = "#111111"),
      tern.axis.arrow.sep = 0.125,
      tern.panel.background = element_rect(fill = "transparent", colour = NA),
      tern.panel.grid.major = element_line(colour = alpha("#A8B4A0", 0.65), linewidth = 0.35),
      tern.panel.grid.minor = element_blank(),
      legend.position = if (show_leg) "bottom" else "none",
      legend.text = element_text(family = JTM_FONT, face = "bold", size = 6.9, colour = "#111111"),
      legend.key = element_blank(),
      legend.key.width = unit(3.2, "mm"),
      legend.spacing.x = unit(1.8, "mm"),
      plot.background = element_rect(fill = "white", colour = NA),
      plot.margin = margin(2, 6, 12, 6)
    )
}

p1 <- make_ggtern_slide("GSM7146857", show_leg = FALSE)
p2 <- make_ggtern_slide("GSM7146858", show_leg = FALSE)
p_leg_src <- make_ggtern_slide("GSM7146857", show_leg = TRUE)

g1 <- ggtern::ggplotGrob(p1)
g2 <- ggtern::ggplotGrob(p2)
g_leg_full <- ggtern::ggplotGrob(p_leg_src)
leg_idx <- which(vapply(g_leg_full$grobs, function(x) x$name, character(1)) == "guide-box")
shared_leg <- if (length(leg_idx) > 0L) g_leg_full$grobs[[leg_idx[1]]] else grid::nullGrob()

g_all <- gridExtra::arrangeGrob(
  gridExtra::arrangeGrob(g1, g2, ncol = 2),
  shared_leg,
  nrow = 2,
  heights = grid::unit.c(grid::unit(1, "npc") - grid::unit(7.0, "mm"), grid::unit(7.0, "mm"))
)

draw_fn <- function() {
  grid::grid.draw(g_all)
}

save_panel_pdf_png(NULL, "fig04", "B", width_in = 9.30, height_in = 3.00, draw_fn = draw_fn)
