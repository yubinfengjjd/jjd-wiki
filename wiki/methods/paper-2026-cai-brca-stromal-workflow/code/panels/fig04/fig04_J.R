# Atomic Panel Script: Fig 4J — 3x6 (18 tiles!) EC spatial RCTD feature grid across 6 slices [Iron Law 8A]
# Native pkg: Seurat + ggplot2 (L2); strictly 3x6=18 identical centered square viewports

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

suppressPackageStartupMessages({
  library(cowplot)
})

df <- read.delim(file.path(PAPER_ROOT, "data_small", "tables", "fig4j_ec_spatial_6slices.tsv"),
                 check.names = FALSE)
df$pl <- to_paper_label(df$celltype)

rows_ec <- c("C4_TipEC_PGF", "C5_VenEC_HIF1A", "C9_emtEC_COL1A1")
slices6 <- c("CAA", "CAB", "CAC", "LNA", "LNC", "LND")
slices_use <- intersect(slices6, unique(df$slice_id))

make_row <- function(ct) {
  tiles <- lapply(slices_use, function(sid) {
    d <- df %>% filter(pl == ct, slice_id == sid)
    vals <- as.numeric(d$weight)
    vals[is.na(vals)] <- 0
    q99 <- as.numeric(quantile(vals, 0.99, na.rm = TRUE))
    mx <- if (q99 > 0) q99 else max(vals, 1e-6)
    d$sc <- pmin(vals / mx, 1)
    d <- d[order(d$sc), ]
    ggplot(d, aes(y, -x, colour = sc)) +
      geom_point(size = 0.36, shape = 16, stroke = 0) +
      scale_colour_gradientn(colours = PAL_SPECTRAL_REV, limits = c(0, 1)) +
      square_pad_coord(d$y, -d$x, pad_mult = 1.06) +
      theme_void() +
      theme(legend.position = "none", plot.margin = margin(1, 1.5, 1, 1.5))
  })
  # Dedicated thin header row above all 6 tiles (mini bar above col 1 only, Iron Law 8B: 1:1 original ~0.062x grid width, ~28.7 pt)
  bar_df <- data.frame(x = seq(0, 1, length.out = 60), y = 1)
  p_bar <- ggplot(bar_df, aes(x, y, fill = x)) +
    geom_tile() +
    scale_fill_gradientn(colours = PAL_SPECTRAL_REV) +
    coord_cartesian(xlim = c(-0.88, 1.88), ylim = c(0.40, 1.60), expand = FALSE) +
    theme_void() + theme(legend.position = "none")
  hdr_row <- plot_grid(p_bar, NULL, NULL, NULL, NULL, NULL, ncol = 6)
  tile_row <- plot_grid(plotlist = tiles, ncol = length(tiles))
  body_r <- plot_grid(hdr_row, tile_row, ncol = 1, rel_heights = c(0.11, 0.89))

  lbl <- ggdraw() + draw_label(ct, angle = 90, size = 8.2, colour = "#111111")
  plot_grid(lbl, body_r, ncol = 2, rel_widths = c(0.055, 0.945))
}

rplots <- lapply(rows_ec, make_row)
p_all <- plot_grid(plotlist = rplots, ncol = 1)

save_panel_outputs(plot_obj = p_all, fig_id = "fig04", panel_id = "J", width_in = 6.86, height_in = 3.20)
cat("[DONE] fig04_J (Iron Law 8A: 18/18 identical centered square viewports)\n")
