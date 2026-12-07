# src/panels/fig04/fig04_B.R — Native Seurat::FeaturePlot Glutathione metabolism UMAP inside closed black box
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave2.R"))

suppressPackageStartupMessages({
  library(Seurat)
  library(ggrepel)
})

s4 <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "fig04_seurat_cirrhotic1_slim.rds"))
emb <- as.data.frame(Seurat::Embeddings(s4, "umap"))
colnames(emb) <- c("umap_1", "umap_2")
emb$cell_type <- s4$cell_type
cent <- emb %>%
  group_by(cell_type) %>%
  summarise(u1 = median(umap_1), u2 = median(umap_2), .groups = "drop")

p <- Seurat::FeaturePlot(
  s4,
  features = "glutathione_metabolism",
  reduction = "umap",
  pt.size = 0.25,
  order = TRUE,
  min.cutoff = "q2",
  max.cutoff = "q98",
  raster = FALSE
) +
  ggrepel::geom_text_repel(
    data = cent, aes(x = u1, y = u2, label = cell_type),
    inherit.aes = FALSE, colour = INK_BLACK, size = 7.0 / ggplot2::.pt,
    box.padding = 0.14, point.padding = 0.08, min.segment.length = 0.3, segment.size = 0.3, seed = 42
  ) +
  scale_colour_gradientn(
    colours = PAL_GM_GRAD,
    name = NULL,
    labels = fmt_num_axis(2),
    guide = guide_colorbar(
      barwidth = unit(9, "pt"),
      barheight = unit(68, "pt"),
      ticks = FALSE,
      frame.colour = NA
    )
  ) +
  labs(title = "Glutathione metabolism", x = NULL, y = NULL) +
  theme_sun_box() +
  theme(
    axis.text = element_blank(),
    axis.ticks = element_blank(),
    plot.title = element_text(size = 10.4, face = "plain", colour = INK_BLACK, hjust = 0.5, margin = margin(b = 3)),
    legend.position = "right",
    legend.justification = "top",
    legend.text = element_text(size = 7.8, colour = INK_BLACK),
    plot.margin = margin(12, 4, 6, 12)
  )

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig04", "fig04_B.pdf"), 2.50, 2.45)
