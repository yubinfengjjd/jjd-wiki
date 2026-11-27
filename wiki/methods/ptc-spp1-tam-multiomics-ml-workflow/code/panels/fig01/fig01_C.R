#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 1 Panel C (Atomic Panel Script)
# Native Package: Seurat::FeaturePlot (L2) on data_small/step01_scrna_full_qc.rds
# Physical Size : 4.15 x 3.55 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) {
  dirname(dirname(dirname(normalizePath(.this_script))))
} else {
  "src"
}
source(file.path(.src_root, "figures", "theme_tokens.R"))

suppressPackageStartupMessages({
  library(Seurat)
  library(ggplot2)
  library(patchwork)
  library(cowplot)
  library(grid)
})

seu <- readRDS(file.path(DATA_DIR, "step01_scrna_full_qc.rds"))
feat_genes <- c("CD3D", "NKG7", "MS4A1", "SDC1", "EPCAM", "TPO", "LYZ", "COL1A1", "VWF")
stopifnot(inherits(seu, "Seurat"), all(feat_genes %in% rownames(seu)), "umap" %in% names(seu@reductions))

fp_list <- Seurat::FeaturePlot(
  object     = seu,
  features   = feat_genes,
  reduction  = "umap",
  order      = TRUE,
  pt.size    = 0.10,
  max.cutoff = "q98",
  cols       = c("#EAEAEA", "#9B1D2C"),
  combine    = FALSE
)

fp_clean <- lapply(seq_along(fp_list), function(i) {
  fp_list[[i]] +
    ggplot2::scale_colour_gradientn(colors = c("#EBEBEB", "#E4B2B2", "#C75656", "#9B1D2C")) +
    ggplot2::labs(title = feat_genes[i]) +
    ggplot2::theme_void(base_size = 7.4, base_family = TOKEN_FONT_FAMILY) +
    ggplot2::theme(
      plot.title      = ggplot2::element_text(hjust = 0.5, face = "bold", size = 7.8, colour = TOKEN_INK_PRIMARY, margin = ggplot2::margin(b = 1)),
      legend.position = "none",
      plot.margin     = ggplot2::margin(1, 1, 1, 1)
    )
})

cbar_df <- data.frame(x = 1, y = seq(0.45, 0.90, length.out = 60), val = seq(0, 1, length.out = 60))
p_cbar <- ggplot2::ggplot(cbar_df, ggplot2::aes(x = x, y = y, fill = val)) +
  ggplot2::geom_tile(width = 0.65) +
  ggplot2::annotate("rect", xmin = 0.675, xmax = 1.325, ymin = 0.445, ymax = 0.905,
                    fill = NA, colour = TOKEN_BORDER_BLACK, linewidth = 0.35) +
  ggplot2::scale_fill_gradientn(colors = c("#EBEBEB", "#E4B2B2", "#C75656", "#9B1D2C")) +
  ggplot2::scale_y_continuous(limits = c(0, 1.04), breaks = c(0.46, 0.89), labels = c("min", "max"),
                              position = "right", expand = c(0, 0)) +
  ggplot2::scale_x_continuous(expand = c(0, 0)) +
  ggplot2::coord_cartesian(xlim = c(0.5, 1.5), ylim = c(0, 1.04), clip = "off") +
  ggplot2::annotate("text", x = 1.0, y = 0.97, label = "Exp.", size = 2.5, fontface = "bold", colour = TOKEN_INK_PRIMARY) +
  ggplot2::theme_void(base_size = 7.0, base_family = TOKEN_FONT_FAMILY) +
  ggplot2::theme(
    legend.position   = "none",
    axis.text.y.right = ggplot2::element_text(size = 6.4, colour = TOKEN_INK_PRIMARY, margin = ggplot2::margin(l = 2)),
    plot.margin       = ggplot2::margin(10, 10, 4, 2)
  )

p_grid <- patchwork::wrap_plots(fp_clean, ncol = 3) +
  patchwork::plot_annotation(theme = ggplot2::theme(plot.margin = ggplot2::margin(12, 0, 2, 6)))
p_C <- cowplot::plot_grid(p_grid, p_cbar, nrow = 1, rel_widths = c(0.81, 0.19))

export_panel_ggplot(p_C, "fig01", "C", width_in = 4.15, height_in = 3.55, dpi = 300L)
rm(list = ls()); gc()
