#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 2 Panel D (Atomic Panel Script · Iron Law 6 1:1 Topology)
# Native Package: Seurat::VlnPlot (L2) on data_small/step04_epi_annotated.rds
#                 Borderless Violins + Internal Black Dot-Whisker, Open Classic Axes
# Physical Size : 2.35 x 2.45 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(dplyr)
  library(ggplot2)
  library(grid)
})

epi <- readRDS(file.path(DATA_DIR, "step04_epi_annotated.rds"))
mp_ucell <- data.table::fread(file.path(DATA_DIR, "fig02", "fig02_mp_ucell_scores.tsv"), data.table = FALSE)
stopifnot(inherits(epi, "Seurat"), all(mp_ucell$cell_id %in% colnames(epi)), all(is.finite(mp_ucell$MP8_UCell)))

tiss_ord <- c("ANT", "Tumor(LN-)", "Tumor(LN+)")
epi_sub <- subset(epi, cells = mp_ucell$cell_id)
meta_add <- data.frame(
  MP8_UCell_f = mp_ucell$MP8_UCell,
  tiss_ord    = factor(mp_ucell$tissue_group, levels = tiss_ord),
  row.names   = mp_ucell$cell_id
)
epi_sub <- Seurat::AddMetaData(epi_sub, metadata = meta_add)
Seurat::Idents(epi_sub) <- epi_sub$tiss_ord

ymin <- min(0, min(mp_ucell$MP8_UCell, na.rm = TRUE) * 1.05)
ymax <- max(mp_ucell$MP8_UCell, na.rm = TRUE)
stat_df <- mp_ucell %>%
  dplyr::mutate(ident = factor(tissue_group, levels = tiss_ord)) %>%
  dplyr::group_by(ident) %>%
  dplyr::summarise(
    mn  = mean(MP8_UCell, na.rm = TRUE),
    sd  = stats::sd(MP8_UCell, na.rm = TRUE),
    med = stats::median(MP8_UCell, na.rm = TRUE),
    lo  = pmax(ymin, mn - sd),
    hi  = mn + sd,
    .groups = "drop"
  )

p_base <- Seurat::VlnPlot(
  object   = epi_sub,
  features = "MP8_UCell_f",
  group.by = "tiss_ord",
  pt.size  = 0,
  cols     = unname(W2_PAL_TISSUE3[tiss_ord])
)
p_base$layers[[1]]$aes_params$colour <- NA

p_D <- p_base +
  ggplot2::geom_linerange(
    data = stat_df, ggplot2::aes(x = ident, ymin = lo, ymax = hi),
    inherit.aes = FALSE, colour = "#111111", linewidth = 0.72
  ) +
  ggplot2::geom_point(
    data = stat_df, ggplot2::aes(x = ident, y = mn),
    inherit.aes = FALSE, colour = "#111111", size = 2.0, shape = 16
  ) +
  ggplot2::geom_text(
    data = stat_df, ggplot2::aes(x = ident, y = ymax * 1.07, label = sprintf("%.2f", med)),
    inherit.aes = FALSE, size = 2.1, colour = TOKEN_INK_PRIMARY
  ) +
  ggplot2::scale_x_discrete(labels = w2_fmt_tissue(tiss_ord)) +
  ggplot2::scale_y_continuous(limits = c(ymin, ymax * 1.18), expand = c(0.01, 0)) +
  ggplot2::labs(
    title = "MP8",
    x = NULL, y = "UCell score"
  ) +
  theme_npj_panel(base_size = 7.6, framed = FALSE) +
  ggplot2::theme(
    legend.position = "none",
    axis.line       = ggplot2::element_line(colour = "#222222", linewidth = 0.60),
    plot.title      = ggplot2::element_text(size = 8.4, face = "bold"),
    axis.text.x     = ggplot2::element_text(angle = 38, hjust = 1, size = 7.0),
    plot.margin     = ggplot2::margin(8, 4, 4, 6)
  )

export_panel_ggplot(p_D, "fig02", "D", width_in = 2.35, height_in = 2.45, dpi = 300L)
rm(list = ls()); gc()
