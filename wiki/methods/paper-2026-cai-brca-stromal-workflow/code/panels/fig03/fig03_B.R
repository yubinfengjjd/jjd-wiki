# Atomic Panel Script: Fig 3B — 4x4 Spatial RCTD grid (2 ABCA8-high + 2 ABCA8-low slices) [Iron Law 8A]
# Native pkg: Seurat + ggplot2 (L2); strict 16/16 identical square outer frames via symmetric square_pad_coord + dedicated top header row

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

slices <- c("LNA", "LNC", "GSM6433593", "GSM6433599")
features <- c("w_Epi", "w_C10_lpFib_ABCA8", "w_Cytotoxic_T", "w_Exhausted_T")
col_titles <- c("Tumor cell", "C10_lpFib_ABCA8", "CD8_Cytotoxic_T", "Exhausted_T")

get_slice_df <- function(sid) {
  v <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "visium_rctd", sprintf("seurat_visium_%s.rds", sid)))
  coords <- GetTissueCoordinates(v)
  if (all(c("x", "y") %in% colnames(coords))) {
    cx <- coords$y; cy <- -coords$x
  } else {
    cx <- coords[[2]]; cy <- -coords[[1]]
  }
  df <- data.frame(barcode = rownames(coords), sx = as.numeric(cx), sy = as.numeric(cy), stringsAsFactors = FALSE)
  meta <- v@meta.data[df$barcode, features, drop = FALSE]
  df <- cbind(df, meta)
  rm(v); gc(FALSE)
  df
}

slice_dfs <- lapply(slices, get_slice_df)
names(slice_dfs) <- slices

make_tile <- function(df, feat) {
  vals <- as.numeric(df[[feat]])
  vals[is.na(vals)] <- 0
  q99 <- as.numeric(quantile(vals, 0.99, na.rm = TRUE))
  mx <- if (q99 > 0) q99 else max(vals, na.rm = TRUE)
  scaled <- if (mx > 0) pmin(vals / mx, 1) else rep(0, length(vals))
  d <- data.frame(sx = df$sx, sy = df$sy, val = scaled)
  d <- d[order(d$val), ]
  ggplot(d, aes(sx, sy, colour = val)) +
    geom_point(size = 0.60, shape = 16, stroke = 0) +
    scale_colour_gradientn(colours = PAL_SPECTRAL_REV, limits = c(0, 1)) +
    square_pad_coord(d$sx, d$sy, pad_mult = 1.07) +
    theme_void() +
    theme(
      panel.border = element_rect(colour = "#111111", fill = NA, linewidth = 0.65),
      legend.position = "none",
      plot.margin = margin(2.5, 2.5, 2.5, 2.5)
    )
}

# Dedicated top column-header row so ALL 4 slice rows have mathematically identical frame height (0.00% diff!)
hdr_tiles <- lapply(col_titles, function(ttl) {
  ggplot() +
    annotate("text", x = 0.5, y = 0.35, label = ttl, size = 3.1, colour = "#111111") +
    coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
    theme_void() +
    theme(plot.margin = margin(0, 2.5, 0, 2.5))
})
p_hdr <- plot_grid(NULL, plot_grid(plotlist = hdr_tiles, ncol = 4), ncol = 2, rel_widths = c(0.06, 0.94))

row_plots <- lapply(1:4, function(r) {
  tiles <- lapply(1:4, function(c) make_tile(slice_dfs[[r]], features[c]))
  plot_grid(plotlist = tiles, ncol = 4)
})

lbl_high <- ggdraw() + draw_label(expression("Samples enriched with ABCA8"^"+"*" lpFibs"),
                                  angle = 90, size = 9.0, colour = "#111111")
lbl_low  <- ggdraw() + draw_label(expression("Samples lacking ABCA8"^"+"*" lpFibs"),
                                  angle = 90, size = 9.0, colour = "#111111")

top_grp <- plot_grid(lbl_high, plot_grid(row_plots[[1]], row_plots[[2]], ncol = 1, rel_heights = c(1, 1)),
                     ncol = 2, rel_widths = c(0.06, 0.94))
bot_grp <- plot_grid(lbl_low, plot_grid(row_plots[[3]], row_plots[[4]], ncol = 1, rel_heights = c(1, 1)),
                     ncol = 2, rel_widths = c(0.06, 0.94))

# Bottom-right horizontal Cell density legend (Iron Law 8B: 1:1 original bar/grid width ~0.188x, ~77 pt)
leg_df <- data.frame(x = seq(0, 1, length.out = 100), y = 1)
p_leg <- ggplot(leg_df, aes(x, y, fill = x)) +
  geom_tile() +
  scale_fill_gradientn(colours = PAL_SPECTRAL_REV) +
  annotate("text", x = -0.08, y = 1, label = "Cell density", hjust = 1, size = 3.0, colour = "#111111") +
  annotate("text", x = 0, y = 0.15, label = "Min", hjust = 0, size = 2.7, colour = "#111111") +
  annotate("text", x = 1, y = 0.15, label = "Max", hjust = 1, size = 2.7, colour = "#111111") +
  coord_cartesian(xlim = c(-1.22, 1.06), ylim = c(-0.20, 1.55), expand = FALSE, clip = "off") +
  theme_void() + theme(legend.position = "none", plot.margin = margin(0, 4, 0, 0))

leg_row <- plot_grid(NULL, p_leg, ncol = 2, rel_widths = c(0.60, 0.40))

# Identical rel_heights for top_grp and bot_grp (0.435 vs 0.435) => 16/16 frames 100% identical squares!
p_all <- plot_grid(p_hdr, top_grp, NULL, bot_grp, leg_row, ncol = 1, rel_heights = c(0.04, 0.435, 0.02, 0.435, 0.07))
save_panel_outputs(plot_obj = p_all, fig_id = "fig03", panel_id = "B", width_in = 6.20, height_in = 6.25)
cat("[DONE] fig03_B (Iron Law 8A: 16/16 identical square frames)\n")
