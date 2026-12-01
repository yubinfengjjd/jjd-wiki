# Atomic Panel Script: Fig 2B — 2x2 CAF functional module FeaturePlot (lpCAF, mCAF, tCAF, ifnCAF)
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

srt <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "seurat_caf_display.rds"))
mods <- c("lpCAF", "mCAF", "tCAF", "ifnCAF")
pal_spec <- colorRampPalette(PAL_SPECTRAL_REV)(100)

plots <- lapply(mods, function(m) {
  vals <- srt@meta.data[[m]]
  q02 <- as.numeric(quantile(vals, 0.02, na.rm = TRUE))
  q98 <- as.numeric(quantile(vals, 0.98, na.rm = TRUE))
  srt@meta.data[[m]] <- pmin(pmax(vals, q02), q98)
  FeaturePlot_scCustom(
    seurat_object = srt, features = m, reduction = "HarmonyUMAP2D",
    pt.size = 0.80, order = TRUE, colors_use = pal_spec
  ) +
    NoAxes() +
    labs(title = m) +
    scale_colour_gradientn(
      colours = pal_spec, limits = c(q02, q98),
      breaks = c(q02, q98), labels = c("Min", "Max")
    ) +
    theme(
      plot.title = element_text(hjust = 0.5, size = 10.2, colour = "#111111", margin = margin(b = 1)),
      legend.key.width = unit(0.22, "cm"),
      legend.key.height = unit(0.82, "cm"),
      legend.text = element_text(size = 8.0, colour = "#111111"),
      legend.title = element_blank(),
      legend.margin = margin(0, 0, 0, -4),
      plot.margin = margin(2, 2, 2, 2)
    )
})

p <- wrap_plots(plots, ncol = 2)
save_panel_outputs(plot_obj = p, fig_id = "fig02", panel_id = "B", width_in = 3.30, height_in = 3.85)
cat("[DONE] fig02_B\n")
