# Atomic Panel Script: Fig 3E — Visium LNC H&E Top-25% joint-high + 2x2 marker expression [Iron Law 8A/8B]
# Native pkg: Seurat::SpatialDimPlot + ggplot2 (L2)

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

v <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "visium_rctd", "seurat_visium_LNC.rds"))
f3e <- read.delim(file.path(PAPER_ROOT, "data_small", "tables", "fig3e_joint_top25_spots.tsv"),
                  check.names = FALSE)
sp <- f3e %>% filter(record_type == "spot", slice_id == "LNC")
jh_barcodes <- intersect(sp$barcode[as.logical(sp$joint_high)], colnames(v))

p_he <- SpatialDimPlot(
  v,
  cells.highlight = jh_barcodes,
  cols.highlight = c("#E31A1C", "#B0B0B0"),
  pt.size.factor = 1.45,
  image.alpha = 0.85,
  stroke = NA
) +
  labs(title = "C10_lpFib_ABCA8/T cell") +
  theme(
    legend.position = "none",
    plot.title = element_text(hjust = 0.5, size = 9.2, colour = "#111111", margin = margin(b = 2)),
    plot.margin = margin(2, 2, 2, 2)
  )

coords <- GetTissueCoordinates(v)
if (all(c("x", "y") %in% colnames(coords))) {
  cx <- coords$y; cy <- -coords$x
} else {
  cx <- coords[[2]]; cy <- -coords[[1]]
}
base_df <- data.frame(barcode = rownames(coords), sx = as.numeric(cx), sy = as.numeric(cy), stringsAsFactors = FALSE)
mat_expr <- GetAssayData(v, assay = "Spatial", layer = "data")
sq_coord <- square_pad_coord(base_df$sx, base_df$sy, pad_mult = 1.06)

genes_map <- c("LGALS3" = "LGALS3", "HAVCR2" = "HAVCR2", "CD86" = "CD86", "CTLA4" = "CTLA4")

make_gene_tile <- function(disp_nm, real_gene) {
  vals <- as.numeric(mat_expr[real_gene, base_df$barcode])
  q99 <- as.numeric(quantile(vals[vals > 0], 0.98, na.rm = TRUE))
  if (is.na(q99) || q99 <= 0) q99 <- max(vals, 1)
  sc <- pmin(vals / q99, 1)
  d <- data.frame(sx = base_df$sx, sy = base_df$sy, val = sc)
  d <- d[order(d$val), ]
  ggplot() +
    geom_point(data = filter(d, val == 0), aes(sx, sy), colour = "#DCDCDC", size = 0.35, shape = 16) +
    geom_point(data = filter(d, val > 0), aes(sx, sy, colour = val), size = 0.42, shape = 16) +
    scale_colour_gradientn(colours = PAL_SPECTRAL_REV, limits = c(0, 1)) +
    sq_coord +
    labs(title = disp_nm) +
    theme_void() +
    theme(
      plot.title = element_text(hjust = 0.5, size = 9.5, colour = "#111111", margin = margin(b = 2)),
      panel.border = element_rect(colour = "#111111", fill = NA, linewidth = 0.65),
      legend.position = "none",
      plot.margin = margin(2, 3, 2, 3)
    )
}

g_tiles <- mapply(make_gene_tile, names(genes_map), unname(genes_map), SIMPLIFY = FALSE)
grid_2x2 <- plot_grid(plotlist = g_tiles, ncol = 2)

# Bottom horizontal Expression colorbar (Iron Law 8B: restrained 0.60x width of 2x2 matrix)
leg_df <- data.frame(x = seq(0, 1, length.out = 100), y = 1)
p_leg <- ggplot(leg_df, aes(x, y, fill = x)) +
  geom_tile() +
  scale_fill_gradientn(colours = PAL_SPECTRAL_REV) +
  annotate("text", x = -0.06, y = 1, label = "Expression", hjust = 1, size = 2.9, colour = "#111111") +
  annotate("text", x = 0, y = 0.12, label = "Min", hjust = 0, size = 2.6, colour = "#111111") +
  annotate("text", x = 1, y = 0.12, label = "Max", hjust = 1, size = 2.6, colour = "#111111") +
  coord_cartesian(xlim = c(-0.85, 1.15), ylim = c(-0.2, 1.55), clip = "off") +
  theme_void() + theme(legend.position = "none")

right_col <- plot_grid(grid_2x2, p_leg, ncol = 1, rel_heights = c(0.89, 0.11))
p_all <- plot_grid(p_he, right_col, ncol = 2, rel_widths = c(0.48, 0.52))

save_panel_outputs(plot_obj = p_all, fig_id = "fig03", panel_id = "E", width_in = 6.20, height_in = 3.90)
cat("[DONE] fig03_E (Iron Law 8A/8B square 2x2 tiles + restrained Expression colorbar)\n")
