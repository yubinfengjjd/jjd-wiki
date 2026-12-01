# Atomic Panel Script: Fig 6G — Spatial RCTD colocalization of C4_TipEC_PGF, Macrophage, M2_LAM1_FABP5 on LNA
# Native pkg: Seurat + ggplot2 (L2)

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

v <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "visium_rctd", "seurat_visium_LNA.rds"))
coords <- GetTissueCoordinates(v)
if (all(c("x", "y") %in% colnames(coords))) {
  cx <- coords$y; cy <- -coords$x
} else {
  cx <- coords[[2]]; cy <- -coords[[1]]
}
base_df <- data.frame(barcode = rownames(coords), sx = as.numeric(cx), sy = as.numeric(cy), stringsAsFactors = FALSE)
meta <- v@meta.data[base_df$barcode, , drop = FALSE]

feats <- c("C4_TipEC_PGF" = "w_C4_TipEC_PGF", "Macrophage" = "w_Macrophage", "M2_LAM1_FABP5" = "w_M2_LAM1_FABP5")

tiles <- mapply(function(lbl, col_nm) {
  vals <- as.numeric(meta[[col_nm]]); vals[is.na(vals)] <- 0
  q99 <- as.numeric(quantile(vals, 0.99, na.rm = TRUE))
  mx <- if (q99 > 0) q99 else max(vals, 1e-6)
  d <- data.frame(sx = base_df$sx, sy = base_df$sy, val = pmin(vals / mx, 1))
  d <- d[order(d$val), ]

  bar_df <- data.frame(x = seq(0, 1, length.out = 60), y = 1)
  p_hdr <- ggplot(bar_df, aes(x, y, fill = x)) +
    geom_tile() +
    scale_fill_gradientn(colours = PAL_SPECTRAL_REV) +
    annotate("text", x = -0.06, y = 1.0, label = lbl, hjust = 1, size = 2.8, colour = "#111111") +
    annotate("text", x = 0, y = 1.85, label = "Min", hjust = 0, size = 2.2, colour = "#111111") +
    annotate("text", x = 1, y = 1.85, label = "Max", hjust = 1, size = 2.2, colour = "#111111") +
    coord_cartesian(xlim = c(-1.45, 1.05), ylim = c(0.4, 2.3), clip = "off") +
    theme_void() + theme(legend.position = "none")

  p_map <- ggplot(d, aes(sx, sy, colour = val)) +
    geom_point(size = 0.50, shape = 16, stroke = 0) +
    scale_colour_gradientn(colours = PAL_SPECTRAL_REV, limits = c(0, 1)) +
    coord_fixed(expand = TRUE) + theme_void() +
    theme(legend.position = "none", plot.margin = margin(0, 2, 2, 2))

  plot_grid(p_hdr, p_map, ncol = 1, rel_heights = c(0.15, 0.85))
}, names(feats), unname(feats), SIMPLIFY = FALSE)

p_all <- plot_grid(plotlist = tiles, ncol = 3)
save_panel_outputs(plot_obj = p_all, fig_id = "fig06", panel_id = "G", width_in = 5.32, height_in = 3.28)
cat("[DONE] fig06_G\n")
