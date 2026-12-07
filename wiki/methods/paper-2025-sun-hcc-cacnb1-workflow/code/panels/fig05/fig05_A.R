# src/panels/fig05/fig05_A.R — Native Seurat::DimPlot global UMAP -> zoomed 3-state Mesenchymal UMAP (zero legend occlusion)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave2.R"))

suppressPackageStartupMessages({
  library(Seurat)
  library(cowplot)
  library(ggrepel)
})

s4 <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "fig04_seurat_cirrhotic1_slim.rds"))
s5 <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "fig05_seurat_mesenchyme.rds"))
s4$cell_type  <- factor(s4$cell_type, levels = names(PAL_CELLTYPE10))
s5$subcluster <- factor(s5$subcluster, levels = c("State 1", "State 2", "State 3"))

emb4 <- as.data.frame(Seurat::Embeddings(s4, "umap"))
colnames(emb4) <- c("umap_1", "umap_2")
emb4$cell_type <- s4$cell_type
cent_all <- emb4 %>%
  group_by(cell_type) %>%
  summarise(u1 = median(umap_1), u2 = median(umap_2), .groups = "drop")

m_pts <- emb4[emb4$cell_type == "Mesenchyme", , drop = FALSE]
mcx <- mean(m_pts$umap_1); mcy <- mean(m_pts$umap_2)
mrad <- max(sd(m_pts$umap_1), sd(m_pts$umap_2)) * 2.4
th <- seq(0, 2 * pi, length.out = 80)
circ_df <- data.frame(x = mcx + mrad * cos(th), y = mcy + mrad * sin(th))

p_left <- Seurat::DimPlot(
  s4, reduction = "umap", group.by = "cell_type",
  cols = PAL_CELLTYPE10, pt.size = 0.25, label = FALSE, raster = FALSE
) +
  geom_path(data = circ_df, aes(x = x, y = y), inherit.aes = FALSE, colour = INK_BLACK, linewidth = 0.75) +
  ggrepel::geom_text_repel(
    data = cent_all, aes(x = u1, y = u2, label = cell_type),
    inherit.aes = FALSE, colour = INK_BLACK, size = 6.6 / ggplot2::.pt,
    box.padding = 0.12, point.padding = 0.08, min.segment.length = 0.3, segment.size = 0.25, seed = 42
  ) +
  scale_x_continuous(labels = fmt_num_axis()) +
  scale_y_continuous(labels = fmt_num_axis()) +
  labs(title = NULL, x = "umap_1", y = "umap_2") +
  theme_sun_classic() +
  theme(
    legend.position = "none",
    axis.title = element_text(size = 8.6, colour = INK_BLACK),
    axis.text  = element_text(size = 7.4, colour = INK_BLACK),
    plot.margin = margin(10, 4, 4, 10)
  )

# Expand x rightwards so subclusters legend sits in 100% pure white corridor with ZERO blue-dot occlusion
# pt.size=0.95 matches 400-DPI original 5A dot diameter (~2.20% of right box width, ~12 px @300dpi)
p_right <- Seurat::DimPlot(
  s5, reduction = "umap", group.by = "subcluster",
  cols = PAL_MES_STATE, pt.size = 0.95, label = FALSE, raster = FALSE
) +
  scale_x_continuous(expand = expansion(mult = c(0.08, 0.56))) +
  scale_y_continuous(expand = expansion(mult = c(0.10, 0.10))) +
  labs(title = "Mesenchymal cells", x = NULL, y = NULL, colour = "subclusters") +
  guides(colour = guide_legend(title = "subclusters", override.aes = list(size = 2.4))) +
  theme_sun_box() +
  theme(
    axis.text = element_blank(),
    axis.ticks = element_blank(),
    plot.title = element_text(size = 10.0, face = "plain", colour = INK_BLACK, hjust = 0.5, margin = margin(b = 3)),
    legend.position = c(0.82, 0.50),
    legend.background = element_rect(fill = "white", colour = INK_BLACK, linewidth = 0.40),
    legend.title = element_text(size = 7.4, colour = INK_BLACK),
    legend.text  = element_text(size = 7.0, colour = INK_BLACK),
    legend.key.height = unit(9, "pt"),
    legend.key.width  = unit(8, "pt"),
    legend.margin = margin(2, 3, 2, 3),
    plot.margin = margin(10, 4, 8, 2)
  )

p_comb <- cowplot::ggdraw() +
  cowplot::draw_plot(p_left,  x = 0.00, y = 0.00, width = 0.48, height = 1.00) +
  cowplot::draw_plot(p_right, x = 0.56, y = 0.02, width = 0.43, height = 0.96) +
  cowplot::draw_label("Higher\nresolution \u2192", x = 0.52, y = 0.78, size = 6.8, fontface = "bold",
                      colour = INK_BLACK, lineheight = 1.05)

save_panel_pdf_png(p_comb, file.path(PAPER_ROOT, "runs", "panels", "fig05", "fig05_A.pdf"), 4.72, 2.75)
