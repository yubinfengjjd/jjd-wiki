# Atomic Panel Script: Fig 5B — 2x2 Mural signature & marker FeaturePlot (Angiogenic, Quiescent, ACTA2, RGS5)
# Native pkg: scCustomize + Seurat (L2); Wiki ref: feature-umap-contrast-grid

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

suppressPackageStartupMessages({
  library(Seurat)
  library(scCustomize)
  library(patchwork)
})

srt <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "seurat_mural_display.rds"))
feats <- c("Angiogenic_Score", "Quiescent_Score", "ACTA2", "RGS5")
titles <- c("Angiogenic_signature", "Quiescent_signature", "ACTA2", "RGS5")
pal_spec <- colorRampPalette(PAL_SPECTRAL_REV)(100)

plots <- mapply(function(f, tt) {
  FeaturePlot_scCustom(
    seurat_object = srt, features = f, reduction = "HarmonyUMAP2D",
    pt.size = 0.78, order = TRUE, colors_use = pal_spec
  ) +
    NoAxes() +
    labs(title = tt) +
    theme(
      plot.title = element_text(hjust = 0.5, size = 9.0, colour = "#111111", margin = margin(b = 1)),
      legend.key.width = unit(0.18, "cm"),
      legend.key.height = unit(0.75, "cm"),
      legend.text = element_blank(),
      legend.title = element_blank(),
      legend.margin = margin(0, 0, 0, -4),
      plot.margin = margin(2, 2, 2, 2)
    )
}, feats, titles, SIMPLIFY = FALSE)

p <- wrap_plots(plots, ncol = 2) &
  theme(plot.margin = margin(3, 2, 2, 2))
p <- p + plot_annotation(theme = theme(plot.margin = margin(22, 2, 2, 14)))
save_panel_outputs(plot_obj = p, fig_id = "fig05", panel_id = "B", width_in = 3.30, height_in = 3.78)
cat("[DONE] fig05_B\n")
