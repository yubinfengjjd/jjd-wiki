# Atomic Panel Script: SFig 3B — 4 public GSE210616 Visium slices (H&E + C10_lpFib_ABCA8 + CD8_Cytotoxic_T) [Polish]
# Native pkg: Seurat + grid::rasterGrob + ggplot2 + cowplot (L2)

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
  library(grid)
})

# Top 4 distinct-patient GSE210616 public slices with highest ABCA8 + CD8_Cytotoxic_T signal & full H&E raster
pub_slices <- c("GSM6433621", "GSM6433623", "GSM6433589", "GSM6433616")

make_rctd_tile <- function(base_df, vals, title_txt) {
  q99 <- as.numeric(quantile(vals, 0.99, na.rm = TRUE))
  if (is.na(q99) || q99 <= 0) q99 <- max(vals, 0.05, na.rm = TRUE)
  d <- data.frame(sx = base_df$sx, sy = base_df$sy, val = pmin(vals, q99))
  d <- d[order(d$val), ]
  brks <- c(0, q99 / 2, q99)
  lbl_fn <- if (q99 < 0.04) function(x) sprintf("%.3f", x) else function(x) sprintf("%.2f", x)

  ggplot(d, aes(sx, sy, colour = val)) +
    geom_point(size = 0.46, shape = 16, stroke = 0) +
    scale_colour_gradientn(
      colours = c("#3B4CC0", "#3D7399", "#5AB27C", "#E8E276", "#EE8242", "#D7191C"),
      limits = c(0, q99),
      breaks = brks,
      labels = lbl_fn,
      name = title_txt
    ) +
    square_pad_coord(d$sx, d$sy, pad_mult = 1.07) +
    theme_void() +
    theme(
      legend.position = "top",
      legend.title = element_text(size = 7.4, colour = "#111111", vjust = 0.8),
      legend.text = element_text(size = 6.2, colour = "#111111"),
      legend.margin = margin(0, 0, 2, 0),
      plot.margin = margin(2, 4, 2, 4)
    ) +
    guides(colour = guide_colorbar(
      direction = "horizontal", title.position = "left",
      barwidth = unit(1.65, "cm"), barheight = unit(0.20, "cm")
    ))
}

make_pub_triplet <- function(sid) {
  v <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "visium_rctd", sprintf("seurat_visium_%s.rds", sid)))
  img <- v@images[[Images(v)[1]]]@image
  # Crop outer 12% white/fiducial border so the crisp H&E breast tumor section fills the frame cleanly
  ih <- dim(img)[1]; iw <- dim(img)[2]
  r0 <- max(1L, as.integer(round(0.11 * ih))); r1 <- min(ih, as.integer(round(0.90 * ih)))
  c0 <- max(1L, as.integer(round(0.11 * iw))); c1 <- min(iw, as.integer(round(0.90 * iw)))
  img_crop <- img[r0:r1, c0:c1, , drop = FALSE]
  # Iron Law 8A: preserve exact H&E pixel aspect ratio (<= 0.1% distortion) symmetrically centered inside 1x1 square
  ch <- dim(img_crop)[1]; cw <- dim(img_crop)[2]
  asp <- cw / ch
  if (asp >= 1) {
    x0 <- 0; x1 <- 1; hh <- 0.5 / asp; y0 <- 0.5 - hh; y1 <- 0.5 + hh
  } else {
    y0 <- 0; y1 <- 1; hw <- 0.5 * asp; x0 <- 0.5 - hw; x1 <- 0.5 + hw
  }
  p_he <- ggplot() +
    annotation_raster(img_crop, xmin = x0, xmax = x1, ymin = y0, ymax = y1, interpolate = TRUE) +
    coord_fixed(ratio = 1, xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
    theme_void() +
    theme(plot.margin = margin(16, 3, 3, 3))

  coords <- GetTissueCoordinates(v)
  if (all(c("x", "y") %in% colnames(coords))) {
    cx <- coords$y; cy <- -coords$x
  } else {
    cx <- coords[[2]]; cy <- -coords[[1]]
  }
  base_df <- data.frame(barcode = rownames(coords), sx = as.numeric(cx), sy = as.numeric(cy), stringsAsFactors = FALSE)
  meta <- v@meta.data[base_df$barcode, , drop = FALSE]
  rm(v); gc(FALSE)

  p_abca8 <- make_rctd_tile(base_df, as.numeric(meta$w_C10_lpFib_ABCA8), "C10_lpFib_ABCA8")
  p_cd8   <- make_rctd_tile(base_df, as.numeric(meta$w_Cytotoxic_T), "CD8_Cytotoxic_T")

  plot_grid(p_he, p_abca8, p_cd8, ncol = 3, rel_widths = c(0.92, 1.04, 1.04))
}

trips <- lapply(pub_slices, make_pub_triplet)
row1 <- plot_grid(trips[[1]], trips[[2]], ncol = 2, rel_widths = c(1, 1))
row2 <- plot_grid(trips[[3]], trips[[4]], ncol = 2, rel_widths = c(1, 1))
p_all <- plot_grid(row1, row2, ncol = 1, rel_heights = c(1, 1))

save_panel_outputs(plot_obj = p_all, fig_id = "sfig03", panel_id = "B", width_in = 11.88, height_in = 4.22)
cat("[DONE] sfig03_B (4 top distinct-patient GSE210616 slices: GSM6433621, GSM6433623, GSM6433589, GSM6433616)\n")
