#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 1 Panel E (Atomic Panel Script)
# 5-Sample Faceted Global UMAP (True Minus & Superscript LN-/LN+ Strips)
# Physical Size : 14.40 x 3.30 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(data.table)
  library(ggplot2)
  library(grid)
})

um <- data.table::fread(file.path(DATA_DIR, "fig01", "fig01_umap_cells.tsv"), data.table = FALSE)
stopifnot(nrow(um) > 20000, all(is.finite(um$UMAP_1)))

ct_ord <- c("B cell", "Endo", "Fib", "Myeloid", "NK cell", "Plasma", "T cell", "Throcytes")
samp_raw <- c("Patient 01# Tumor(LN-)", "Patient 01# ANT", "Patient 02# Tumor(LN+)",
              "Patient 03# ANT", "Patient 03# Tumor(LN-)")
minus_ch <- intToUtf8(0x2212L)
samp_expr <- c(
  paste0('bold("Patient 01# Tumor("*italic("LN")^"', minus_ch, '"*")")'),
  'bold("Patient 01# ANT")',
  'bold("Patient 02# Tumor("*italic("LN")^"+"*")")',
  'bold("Patient 03# ANT")',
  paste0('bold("Patient 03# Tumor("*italic("LN")^"', minus_ch, '"*")")')
)
um$celltype  <- factor(um$celltype, levels = ct_ord)
um$sample_id <- factor(um$sample_id, levels = samp_raw, labels = samp_expr)

p_E <- ggplot2::ggplot(um, ggplot2::aes(x = UMAP_1, y = UMAP_2, colour = celltype)) +
  ggplot2::geom_point(size = 0.28, alpha = 0.88, shape = 16, stroke = 0) +
  ggplot2::scale_colour_manual(values = W2_PAL_FIG1_CT8, name = NULL) +
  ggplot2::facet_wrap(~sample_id, nrow = 1, labeller = ggplot2::label_parsed) +
  ggplot2::labs(x = "UMAP_1", y = "UMAP_2") +
  ggplot2::guides(colour = ggplot2::guide_legend(override.aes = list(size = 3.0, alpha = 1))) +
  theme_npj_panel(base_size = 8.4, framed = FALSE) +
  ggplot2::theme(
    strip.background  = ggplot2::element_blank(),
    strip.text        = ggplot2::element_text(size = 8.4, face = "bold", colour = TOKEN_INK_PRIMARY, margin = ggplot2::margin(b = 3)),
    axis.text         = ggplot2::element_text(size = 7.2),
    axis.title        = ggplot2::element_text(size = 8.4),
    panel.spacing     = grid::unit(8, "pt"),
    legend.position   = "right",
    legend.text       = ggplot2::element_text(size = 8.0, face = "italic"),
    legend.key.height = grid::unit(12, "pt"),
    plot.margin       = ggplot2::margin(12, 8, 4, 14)
  )

export_panel_ggplot(p_E, "fig01", "E", width_in = 14.40, height_in = 3.30, dpi = 300L)
rm(list = ls()); gc()
