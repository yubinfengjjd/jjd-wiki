# Atomic Panel Script: SFig 2C — Fib Angiogenic_signature FeaturePlot on HarmonyUMAP2D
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
})

srt <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "seurat_caf_display.rds"))
emb <- as.data.frame(Embeddings(srt, "HarmonyUMAP2D"))
colnames(emb)[1:2] <- c("u1", "u2")
vals <- as.numeric(srt@meta.data[rownames(emb), "Angiogenic"])
ql <- as.numeric(quantile(vals, 0.02, na.rm = TRUE))
qh <- as.numeric(quantile(vals, 0.98, na.rm = TRUE))
emb$score <- pmin(pmax(vals, ql), qh)
emb <- emb[order(emb$score), ]

xr <- range(emb$u1, na.rm = TRUE)
yr <- range(emb$u2, na.rm = TRUE)

p <- ggplot(emb, aes(u1, u2, colour = score)) +
  geom_point(size = 1.05, alpha = 0.90, stroke = 0) +
  scale_colour_gradientn(colours = PAL_SPECTRAL_REV, name = NULL, labels = fmt_minus) +
  labs(title = "Angiogenic_signature") +
  theme_void(base_size = 9.5) +
  theme(
    plot.title = element_text(hjust = 0.5, size = 10.4, colour = "#111111", margin = margin(b = 2)),
    legend.position = "right",
    legend.text = element_text(size = 8.2, colour = "#111111"),
    plot.margin = margin(6, 6, 8, 8)
  ) +
  guides(colour = guide_colorbar(barwidth = unit(0.28, "cm"), barheight = unit(2.0, "cm")))

p <- add_corner_l_axes(p, xr, yr, xlab = "HarmonyUMAP2D_1", ylab = "HarmonyUMAP2D_2",
                       frac = 0.22, text_size = 2.6, lwd = 0.6)

save_panel_outputs(plot_obj = p, fig_id = "sfig02", panel_id = "C", width_in = 5.00, height_in = 3.10)
cat("[DONE] sfig02_C\n")
