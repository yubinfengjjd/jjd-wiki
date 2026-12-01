# Atomic Panel Script: SFig 6B — 8 in-house Visium slices dual-color spatial co-expression (CCL19 blue + CCR7 red) [T3 R2]
# Native pkg: Seurat + ggplot2 + cowplot (L2)
# Unified cross-slice absolute scale across all 8 in-house slices (visium_inhouse/{CAA..LND}.rds, bypassing corrupted visium_rctd/LNB).

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

suppressPackageStartupMessages({
  library(Seurat)
  library(cowplot)
})

slices_8 <- c("CAA", "CAB", "CAC", "CAD", "LNA", "LNB", "LNC", "LND")

# Pass 1: extract lightweight (sx, sy, v1, v2) per slice & compute pooled cross-slice positive q98 upper bounds
slice_data <- lapply(slices_8, function(sid) {
  v <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "visium_inhouse", sprintf("%s.rds", sid)))
  coords <- GetTissueCoordinates(v)
  if (all(c("x", "y") %in% colnames(coords))) {
    cx <- coords$y; cy <- -coords$x
  } else {
    cx <- coords[[2]]; cy <- -coords[[1]]
  }
  bc <- rownames(coords)
  mat <- GetAssayData(v, assay = "Spatial", layer = "data")
  v1 <- if ("CCL19" %in% rownames(mat)) as.numeric(mat["CCL19", bc]) else rep(0, length(bc))
  v2 <- if ("CCR7"  %in% rownames(mat)) as.numeric(mat["CCR7",  bc]) else rep(0, length(bc))
  rm(v, mat); gc(FALSE)
  data.frame(sx = as.numeric(cx), sy = as.numeric(cy), v1 = v1, v2 = v2)
})
names(slice_data) <- slices_8

all_v1 <- unlist(lapply(slice_data, `[[`, "v1"), use.names = FALSE)
all_v2 <- unlist(lapply(slice_data, `[[`, "v2"), use.names = FALSE)
q1_glob <- as.numeric(quantile(all_v1[all_v1 > 0], 0.98, na.rm = TRUE))
q2_glob <- as.numeric(quantile(all_v2[all_v2 > 0], 0.98, na.rm = TRUE))
vmax_g1 <- ceiling(max(q1_glob, 1.0) * 10) / 10
vmax_g2 <- ceiling(max(q2_glob, 1.0) * 10) / 10

b_pal <- scales::col_numeric(c("#DCE9F7", "#2B6CB0"), domain = c(0, 1))
r_pal <- scales::col_numeric(c("#FADBD8", "#C82333"), domain = c(0, 1))

# Pass 2: render all 8 slices on the EXACT shared cross-slice absolute scale [0, vmax_g1] & [0, vmax_g2]
tiles <- lapply(slices_8, function(sid) {
  sd <- slice_data[[sid]]
  s1 <- pmin(sd$v1 / vmax_g1, 1)
  s2 <- pmin(sd$v2 / vmax_g2, 1)
  cols <- rep("#E5E5E5", length(s1))
  idx_b <- which(s1 > 0 & s1 >= s2)
  idx_r <- which(s2 > 0 & s2 > s1)
  if (length(idx_b) > 0) cols[idx_b] <- b_pal(s1[idx_b])
  if (length(idx_r) > 0) cols[idx_r] <- r_pal(s2[idx_r])

  d <- data.frame(sx = sd$sx, sy = sd$sy, col = cols, sig = pmax(s1, s2), stringsAsFactors = FALSE)
  d <- d[order(d$sig), ]
  mx_span <- max(diff(range(d$sx)), diff(range(d$sy))) * 1.06
  cx_m <- mean(range(d$sx)); cy_m <- mean(range(d$sy))
  ggplot(d, aes(sx, sy, colour = col)) +
    geom_point(size = 0.24, shape = 16, stroke = 0) +
    scale_colour_identity() +
    coord_fixed(xlim = cx_m + c(-0.5, 0.5) * mx_span, ylim = cy_m + c(-0.5, 0.5) * mx_span, expand = FALSE) +
    theme_void() +
    theme(
      panel.border = element_rect(colour = "#AAAAAA", fill = NA, linewidth = 0.45),
      plot.margin = margin(2, 2, 2, 2)
    )
})

p_grid <- plot_grid(plotlist = tiles, ncol = 4, nrow = 2)

# Iron Law 8B 4D: sleek slim vertical gradient strip (~8.5pt wide, ~7:1 aspect) matching 400-DPI original SFig 6B 1:1
make_vbar <- function(title_txt, lo_col, hi_col, vmax) {
  df_b <- data.frame(x = 1.0, y = seq(0, vmax, length.out = 80))
  brks <- c(0, round(vmax / 2, 1), vmax)
  tk_df <- data.frame(y = brks, lbl = sprintf("%.1f", brks))
  ggplot(df_b, aes(x, y, fill = y)) +
    geom_tile(width = 0.66) +
    annotate("rect", xmin = 0.67, xmax = 1.33, ymin = 0, ymax = vmax, fill = NA, colour = "#222222", linewidth = 0.45) +
    geom_text(data = tk_df, aes(x = 1.56, y = y, label = lbl), inherit.aes = FALSE,
              hjust = 0, size = 2.15, colour = "#111111") +
    scale_fill_gradient(low = lo_col, high = hi_col) +
    labs(title = title_txt) +
    coord_cartesian(xlim = c(0.50, 4.40), ylim = c(-0.04 * vmax, 1.04 * vmax), clip = "off") +
    theme_void() +
    theme(
      legend.position = "none",
      plot.title = element_text(hjust = 0, size = 7.4, colour = "#111111", margin = margin(b = 2)),
      plot.margin = margin(2, 4, 2, 4)
    )
}

# Vertically centered slim dual colorbars (~0.80x 2x4 spatial matrix height)
p_leg <- plot_grid(
  NULL,
  make_vbar("CCL19", "#DCE9F7", "#2B6CB0", vmax_g1),
  NULL,
  make_vbar("CCR7",  "#FADBD8", "#C82333", vmax_g2),
  NULL,
  ncol = 1, rel_heights = c(0.10, 0.37, 0.06, 0.37, 0.10)
)

p_all <- plot_grid(p_grid, p_leg, ncol = 2, rel_widths = c(0.87, 0.13))
save_panel_outputs(plot_obj = p_all, fig_id = "sfig06", panel_id = "B", width_in = 6.35, height_in = 3.15)
cat(sprintf("[DONE] sfig06_B (unified global q98 scale: CCL19 [0, %.1f], CCR7 [0, %.1f])\n", vmax_g1, vmax_g2))
