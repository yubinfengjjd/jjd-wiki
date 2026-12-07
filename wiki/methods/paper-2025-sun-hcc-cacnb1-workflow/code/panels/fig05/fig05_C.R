# src/panels/fig05/fig05_C.R — Native Seurat::FeaturePlot + Seurat::VlnPlot MFB marker (MYH11) card (locked frame with 5B)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave2.R"))

suppressPackageStartupMessages({
  library(Seurat)
  library(grid)
})

s5 <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "fig05_seurat_mesenchyme.rds"))
s5$subcluster <- factor(s5$subcluster, levels = c("State 1", "State 2", "State 3"))
emb5 <- as.data.frame(Seurat::Embeddings(s5, "umap"))

p_umap <- Seurat::FeaturePlot(
  s5, features = "MYH11", reduction = "umap",
  pt.size = 1.05, order = TRUE, raster = FALSE
) +
  annotate("text", x = mean(range(emb5[, 1])), y = min(emb5[, 2]) - 0.14 * diff(range(emb5[, 2])),
           label = "MYH11", fontface = "bold", size = 9.0 / ggplot2::.pt, colour = INK_BLACK) +
  scale_colour_gradientn(
    colours = c("#D5D5D5", PAL_FEAT_PLASMA),
    values  = scales::rescale(c(0, 0.01, 1.0, 2.0, 3.2, 4.4)),
    name = NULL,
    guide = guide_colorbar(barwidth = unit(8.5, "pt"), barheight = unit(58, "pt"), ticks = FALSE, frame.colour = NA)
  ) +
  scale_y_continuous(expand = expansion(mult = c(0.18, 0.08))) +
  labs(title = NULL, x = NULL, y = NULL) +
  theme_sun_box() +
  theme(
    axis.text = element_blank(), axis.ticks = element_blank(),
    legend.position = "right",
    legend.text = element_text(size = 8.0, colour = INK_BLACK),
    plot.margin = margin(4, 2, 4, 4)
  )

set.seed(42)
p_vln <- Seurat::VlnPlot(
  s5, features = "MYH11", group.by = "subcluster",
  cols = PAL_MES_STATE, pt.size = 0.55
) +
  scale_x_discrete(labels = c("1", "2", "3")) +
  scale_y_continuous(labels = fmt_num_axis(), expand = expansion(mult = c(0.03, 0.08))) +
  labs(title = NULL, x = NULL, y = "Expression Level", fill = NULL) +
  theme_sun_classic() +
  theme(
    axis.title.y = element_text(size = 9.0, colour = INK_BLACK),
    axis.text    = element_text(size = 8.4, colour = INK_BLACK),
    legend.position = c(0.20, 0.82),
    legend.background = element_rect(fill = alpha("white", 0.94), colour = INK_BLACK, linewidth = 0.35),
    legend.key.height = unit(9, "pt"),
    legend.key.width  = unit(9, "pt"),
    legend.text = element_text(size = 7.4, colour = INK_BLACK),
    legend.margin = margin(2, 3, 2, 3),
    plot.margin = margin(4, 6, 4, 4)
  )

draw_fn <- function() {
  grid.text("MFB marker", x = 0.50, y = 0.955, gp = gpar(fontsize = 10.4, col = INK_BLACK, fontfamily = FONT_FAMILY))
  grid.rect(x = 0.50, y = 0.455, width = unit(353.0, "pt"), height = unit(145.5, "pt"),
            gp = gpar(fill = NA, col = INK_BLACK, lty = "dashed", lwd = 0.75))
  pushViewport(viewport(x = 0.26, y = 0.455, width = unit(169.0, "pt"), height = unit(135.2, "pt")))
  grid.draw(ggplot2::ggplotGrob(p_umap))
  popViewport()
  pushViewport(viewport(x = 0.73, y = 0.455, width = unit(169.0, "pt"), height = unit(135.2, "pt")))
  grid.draw(ggplot2::ggplotGrob(p_vln))
  popViewport()
}

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig05", "fig05_C.pdf"), 5.14, 2.35, draw_fn = draw_fn)
