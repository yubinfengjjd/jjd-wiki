# Atomic Panel Script: Fig 4B — 2x2 EC marker FeaturePlot (SEMA3G, ACKR1, RGCC, LYVE1)
# Native pkg: scCustomize + Seurat (L2); Wiki ref: scrna-feature-umap-grid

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

srt <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "seurat_ec_display.rds"))
emb <- as.data.frame(Embeddings(srt, "fastMNNUMAP2D"))[, 1:2]
colnames(emb) <- c("u1", "u2")
mat <- GetAssayData(srt, assay = "RNA", layer = "data")

markers <- c("SEMA3G", "ACKR1", "RGCC", "LYVE1")
pal_4b <- c("#DCDCDC", "#66C2A5", "#FEE08B", "#F46D43", "#D53E4F")

plots <- lapply(markers, function(g) {
  v <- if (g %in% rownames(mat)) as.numeric(mat[g, rownames(emb)]) else rep(0, nrow(emb))
  q99 <- quantile(v[v > 0], 0.98, na.rm = TRUE)
  if (is.na(q99) || q99 <= 0) q99 <- max(v, 1)
  sc <- pmin(v / q99, 1)
  d <- data.frame(u1 = emb$u1, u2 = emb$u2, val = sc)
  d <- d[order(d$val), ]
  ggplot() +
    geom_point(data = filter(d, val == 0), aes(u1, u2), colour = "#DCDCDC", size = 0.65, stroke = 0) +
    geom_point(data = filter(d, val > 0), aes(u1, u2, colour = val), size = 0.78, stroke = 0) +
    scale_colour_gradientn(colours = pal_4b, limits = c(0, 1)) +
    labs(title = g) +
    theme_void() +
    theme(
      plot.title = element_text(hjust = 0.5, size = 10.2, colour = "#111111", margin = margin(b = 1)),
      legend.position = "none",
      plot.margin = margin(2, 2, 2, 2)
    )
})

grid2 <- plot_grid(plotlist = plots, ncol = 2)

# Shared vertical Min-Max colorbar on right matching original Fig 4B
bar_df <- data.frame(y = seq(0, 1, length.out = 100), x = 1)
p_bar <- ggplot(bar_df, aes(x, y, fill = y)) +
  geom_tile() +
  annotate("rect", xmin = 0.5, xmax = 1.5, ymin = 0, ymax = 1, fill = NA, colour = "#111111", linewidth = 0.6) +
  annotate("text", x = 1.75, y = 0.98, label = "Max", hjust = 0, size = 2.7, colour = "#111111") +
  annotate("text", x = 1.75, y = 0.02, label = "Min", hjust = 0, size = 2.7, colour = "#111111") +
  scale_fill_gradientn(colours = PAL_SPECTRAL_REV) +
  coord_cartesian(xlim = c(0.3, 3.2), ylim = c(-0.6, 1.6), clip = "off") +
  theme_void() + theme(legend.position = "none")

p_all <- plot_grid(grid2, p_bar, ncol = 2, rel_widths = c(0.84, 0.16))
save_panel_outputs(plot_obj = p_all, fig_id = "fig04", panel_id = "B", width_in = 3.18, height_in = 3.80)
cat("[DONE] fig04_B\n")
