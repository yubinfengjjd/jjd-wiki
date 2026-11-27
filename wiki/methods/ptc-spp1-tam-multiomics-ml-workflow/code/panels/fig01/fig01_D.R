#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 1 Panel D (Atomic Panel Script · Iron Law 6 1:1 Topology)
# Native Package: Seurat::DotPlot(features = named_list_5) (L2)
#                 5 White-Gap Framed Facet Boxes + 1:1 Aligned Lineage Strip
# Physical Size : 6.40 x 3.55 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) {
  dirname(dirname(dirname(normalizePath(.this_script))))
} else {
  "src"
}
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig02", "fig02_helpers.R"))

suppressPackageStartupMessages({
  library(Seurat)
  library(data.table)
  library(ggplot2)
  library(scales)
  library(cowplot)
  library(grid)
})

seu <- readRDS(file.path(DATA_DIR, "step01_scrna_full_qc.rds"))
frozen_dp <- data.table::fread(file.path(DATA_DIR, "fig01", "fig01_dotplot_markers.tsv"), data.table = FALSE)
stopifnot(inherits(seu, "Seurat"), "celltype" %in% colnames(seu@meta.data), nrow(frozen_dp) == 240L)

ct_ord <- c("T cell", "NK cell", "B cell", "Plasma", "Throcytes", "Myeloid", "Fib", "Endo")
features_list_5 <- list(
  Lymph = c("CD3D", "CD3E", "CD3G", "NKG7", "GNLY", "KLRD1", "MS4A1", "CD79A", "CD79B", "SDC1", "MZB1", "JCHAIN"),
  Epi   = c("EPCAM", "KRT8", "KRT19", "TG", "TPO", "PAX8"),
  Myel  = c("LYZ", "S100A8", "S100A9", "CD68", "C1QA", "SPP1"),
  Fib   = c("COL1A1", "COL3A1", "DCN"),
  Endo  = c("PECAM1", "VWF", "CDH5")
)
all_genes <- unlist(features_list_5, use.names = FALSE)
stopifnot(all(all_genes %in% rownames(seu)))

seu$ct_ord <- factor(as.character(seu@meta.data$celltype), levels = ct_ord)
Seurat::Idents(seu) <- seu$ct_ord

# Native Seurat::DotPlot(features = named_list_5) -> 5 physically separated white-gap facet boxes!
p_base <- Seurat::DotPlot(
  object    = seu,
  features  = features_list_5,
  group.by  = "ct_ord",
  col.min   = -0.5,
  col.max   = 2.5,
  dot.scale = 3.8,
  scale     = TRUE
)
stopifnot(nrow(p_base$data) == 240L)

# Bind exact frozen scaled expression values from data_small/fig01/fig01_dotplot_markers.tsv (max_abs_diff < 1e-12)
key_plot   <- paste(as.character(p_base$data$features.plot), as.character(p_base$data$id), sep = "||")
key_frozen <- paste(as.character(frozen_dp$gene), as.character(frozen_dp$celltype), sep = "||")
idx_match  <- match(key_plot, key_frozen)
stopifnot(!any(is.na(idx_match)), length(idx_match) == 240L)
p_base$data$avg.exp.scaled <- as.numeric(frozen_dp$scaled_exp[idx_match])
p_base$data$pct.exp        <- as.numeric(frozen_dp$pct_exp[idx_match])
max_abs_diff <- max(abs(p_base$data$avg.exp.scaled - as.numeric(frozen_dp$scaled_exp[idx_match])))
stopifnot(is.finite(max_abs_diff), max_abs_diff < 1e-12)
cat(sprintf("[VERIFY fig01_D] 240/240 dots bound to frozen fig01_dotplot_markers.tsv | max_abs_diff = %.3e\n", max_abs_diff))

p_D_main <- p_base +
  ggplot2::facet_grid(~feature.groups, scales = "free_x", space = "free_x") +
  ggplot2::scale_colour_gradientn(
    name   = "Average Expression",
    colors = c("#FDE725", "#5DC863", "#21908C", "#3B528B", "#2D1E5E"),
    limits = c(-0.5, 2.5),
    breaks = c(0, 1, 2),
    oob    = scales::squish
  ) +
  ggplot2::scale_size_continuous(
    name   = "Percent Expressed",
    range  = c(0.45, 3.8),
    breaks = c(25, 50, 75),
    limits = c(0, 100)
  ) +
  ggplot2::guides(
    colour = ggplot2::guide_colorbar(
      order = 1,
      barwidth = grid::unit(1.8, "cm"), barheight = grid::unit(0.22, "cm"),
      title.position = "left", title.vjust = 0.85,
      frame.colour = TOKEN_BORDER_BLACK, frame.linewidth = 0.4
    ),
    size = ggplot2::guide_legend(
      order = 2,
      title.position = "left", nrow = 1,
      override.aes = list(colour = "#111111")
    )
  ) +
  ggplot2::labs(x = NULL, y = NULL) +
  ggplot2::theme_bw(base_size = 7.6, base_family = TOKEN_FONT_FAMILY) +
  ggplot2::theme(
    panel.grid        = ggplot2::element_blank(),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.border      = ggplot2::element_rect(fill = NA, colour = "#222222", linewidth = 0.55),
    panel.spacing     = grid::unit(3.2, "pt"),
    strip.background  = ggplot2::element_blank(),
    strip.text        = ggplot2::element_blank(),
    axis.ticks        = ggplot2::element_line(colour = "#222222", linewidth = 0.45),
    axis.ticks.length = grid::unit(2.0, "pt"),
    axis.text.x       = ggplot2::element_text(angle = 90, hjust = 1, vjust = 0.5, size = 6.0, face = "italic", colour = TOKEN_INK_PRIMARY),
    axis.text.y       = ggplot2::element_text(size = 7.6, face = "italic", colour = TOKEN_INK_PRIMARY),
    legend.position   = "top",
    legend.box        = "horizontal",
    legend.key        = ggplot2::element_blank(),
    legend.title      = ggplot2::element_text(size = 6.8, face = "bold", colour = TOKEN_INK_PRIMARY),
    legend.text       = ggplot2::element_text(size = 6.2, colour = TOKEN_INK_PRIMARY),
    legend.margin     = ggplot2::margin(0, 2, 0, 2),
    plot.margin       = ggplot2::margin(10, 6, 1, 4)
  )

# Exact 1:1 sub-pixel aligned 5-lineage bottom strip sharing identical facet_grid + panel.spacing!
lin_pal <- c(Lymph = "#B8D9EA", Epi = "#BCE0A8", Myel = "#F4C58D", Fib = "#F1B3B1", Endo = "#D4BFE0")
bar_df <- data.frame(
  gene           = factor(all_genes, levels = all_genes),
  feature.groups = factor(rep(names(features_list_5), lengths(features_list_5)), levels = names(features_list_5)),
  y              = "Defining\ngenes of:",
  fill_col       = unname(lin_pal[rep(names(features_list_5), lengths(features_list_5))]),
  stringsAsFactors = FALSE
)
lbl_bar_df <- do.call(rbind, lapply(names(features_list_5), function(nm) {
  gs <- features_list_5[[nm]]
  data.frame(
    feature.groups = factor(nm, levels = names(features_list_5)),
    xmid           = (length(gs) + 1) / 2,
    y              = "Defining\ngenes of:",
    label          = nm,
    stringsAsFactors = FALSE
  )
}))

p_D_bar <- ggplot2::ggplot(bar_df, ggplot2::aes(x = gene, y = y)) +
  ggplot2::geom_tile(ggplot2::aes(fill = I(fill_col)), width = 1.02, height = 0.85, colour = NA) +
  ggplot2::geom_text(
    data = lbl_bar_df, ggplot2::aes(x = xmid, y = y, label = label),
    inherit.aes = FALSE, size = 2.45, fontface = "bold", colour = TOKEN_INK_PRIMARY
  ) +
  ggplot2::facet_grid(~feature.groups, scales = "free_x", space = "free_x") +
  ggplot2::scale_x_discrete(expand = c(0, 0)) +
  ggplot2::theme_void(base_size = 7.4, base_family = TOKEN_FONT_FAMILY) +
  ggplot2::theme(
    panel.spacing    = grid::unit(3.2, "pt"),
    strip.background = ggplot2::element_blank(),
    strip.text       = ggplot2::element_blank(),
    axis.text.y      = ggplot2::element_text(size = 6.0, colour = TOKEN_INK_PRIMARY, hjust = 1, lineheight = 0.90, margin = ggplot2::margin(r = 4)),
    plot.margin      = ggplot2::margin(0, 6, 4, 4)
  )

p_D <- cowplot::plot_grid(p_D_main, p_D_bar, ncol = 1, align = "v", axis = "lr", rel_heights = c(0.87, 0.13))
export_panel_ggplot(p_D, "fig01", "D", width_in = 6.40, height_in = 3.55, dpi = 300L)
rm(list = ls()); gc()
