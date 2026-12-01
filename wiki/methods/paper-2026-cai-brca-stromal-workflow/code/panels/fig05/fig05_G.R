# Atomic Panel Script: Fig 5G — Mural Differentiation state (Monocle3 PiYG pseudotime)
# Native pkg: monocle3 (L2)

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

suppressPackageStartupMessages({
  library(monocle3)
  library(SingleCellExperiment)
  library(cowplot)
})

cds <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "monocle3_cds_mural.rds"))
umap <- as.data.frame(SingleCellExperiment::reducedDims(cds)$UMAP)
colnames(umap)[1:2] <- c("u1", "u2")
pt <- monocle3::pseudotime(cds)
df <- data.frame(u1 = umap$u1, u2 = umap$u2, pt = as.numeric(pt[rownames(umap)]))
df <- df %>% filter(is.finite(pt))
q99 <- quantile(df$pt, 0.99, na.rm = TRUE)
df$pt_sc <- pmin(df$pt / max(q99, 1e-6), 1)

p_main <- ggplot(df, aes(u1, u2, colour = pt_sc)) +
  geom_point(size = 0.90, alpha = 0.90, stroke = 0) +
  scale_colour_gradientn(colours = PAL_PIYG_REV, limits = c(0, 1)) +
  labs(title = "Differentiation state (Monocle3)") +
  theme_void() +
  theme(
    plot.title = element_text(hjust = 0.5, size = 9.8, colour = "#111111", margin = margin(b = 2)),
    legend.position = "none",
    plot.margin = margin(2, 4, 2, 4)
  )

bar_df <- data.frame(x = seq(0, 1, length.out = 100), y = 1)
p_bar <- ggplot(bar_df, aes(x, y, fill = x)) +
  geom_tile() +
  annotate("rect", xmin = 0, xmax = 1, ymin = 0.5, ymax = 1.5, fill = NA, colour = "#111111", linewidth = 0.65) +
  scale_fill_gradientn(colours = PAL_PIYG_REV) +
  coord_cartesian(xlim = c(-0.22, 1.22), ylim = c(0.35, 1.65)) +
  theme_void() + theme(legend.position = "none")

p_all <- plot_grid(p_main, p_bar, ncol = 1, rel_heights = c(0.88, 0.12))
save_panel_outputs(plot_obj = p_all, fig_id = "fig05", panel_id = "G", width_in = 3.34, height_in = 3.08)
cat("[DONE] fig05_G\n")
