# src/panels/fig04/fig04_A.R — Native Seurat::DimPlot 10-cell-type UMAP of Cirrhotic1 (n=5,565) with tidydr corner axes
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave2.R"))

suppressPackageStartupMessages({
  library(Seurat)
  library(tidydr)
  library(ggrepel)
})

s4 <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "fig04_seurat_cirrhotic1_slim.rds"))
s4$cell_type <- factor(s4$cell_type, levels = names(PAL_CELLTYPE10))

emb <- as.data.frame(Seurat::Embeddings(s4, "umap"))
colnames(emb) <- c("umap_1", "umap_2")
emb$cell_type <- s4$cell_type
cent <- emb %>%
  group_by(cell_type) %>%
  summarise(u1 = median(umap_1), u2 = median(umap_2), .groups = "drop")

p <- Seurat::DimPlot(
  s4,
  reduction = "umap",
  group.by = "cell_type",
  cols = PAL_CELLTYPE10,
  pt.size = 0.25,
  label = FALSE,
  raster = FALSE
) +
  ggrepel::geom_text_repel(
    data = cent, aes(x = u1, y = u2, label = cell_type),
    inherit.aes = FALSE, colour = INK_BLACK, size = 7.4 / ggplot2::.pt,
    fontface = "plain", box.padding = 0.15, point.padding = 0.10,
    min.segment.length = 0.3, segment.size = 0.3, seed = 42
  ) +
  labs(title = "NAFLD-derived cirrhosis", x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(xlength = 0.22, ylength = 0.22, arrow = grid::arrow(length = unit(0.10, "inches"), type = "closed")) +
  theme(
    legend.position = "none",
    panel.grid = element_blank(),
    plot.background = element_rect(fill = BG_WHITE, colour = NA),
    plot.title = element_text(size = 10.4, face = "plain", colour = INK_BLACK, hjust = 0.5, margin = margin(b = 2)),
    axis.title = element_text(size = 8.4, colour = INK_BLACK),
    plot.margin = margin(12, 4, 4, 8)
  )

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig04", "fig04_A.pdf"), 2.35, 2.45)
