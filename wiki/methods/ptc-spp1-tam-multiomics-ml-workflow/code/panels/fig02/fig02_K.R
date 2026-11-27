#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 2 Panel K (Atomic Panel Script · Iron Law 6 1:1 Topology)
# Native Package: Seurat::VlnPlot (L2) on data_small/step04_epi_annotated.rds
#                 Borderless Violins + Internal Black Dot-Whisker, Open Classic Axes
# Physical Size : 3.85 x 3.85 in (exact 1:1 vector PDF + 300-DPI PNG)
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
stem_df <- data.table::fread(file.path(DATA_DIR, "fig02", "fig02_cancersea_stemness.tsv"), data.table = FALSE)
stem_u <- stem_df %>% dplyr::filter(method == "UCell")
stopifnot(inherits(epi, "Seurat"), all(stem_u$cell_id %in% colnames(epi)), all(is.finite(stem_u$score)))

ord_df <- stem_u %>% dplyr::group_by(epi_subtype) %>% dplyr::summarise(m = stats::median(score), .groups = "drop") %>% dplyr::arrange(m)
sub_ord <- ord_df$epi_subtype

epi_sub <- subset(epi, cells = stem_u$cell_id)
meta_add <- data.frame(
  stem_val  = stem_u$score,
  epi_ord   = factor(stem_u$epi_subtype, levels = sub_ord),
  row.names = stem_u$cell_id
)
epi_sub <- Seurat::AddMetaData(epi_sub, metadata = meta_add)
Seurat::Idents(epi_sub) <- epi_sub$epi_ord

ymax <- max(stem_u$score, na.rm = TRUE)
stat_df <- stem_u %>%
  dplyr::mutate(ident = factor(epi_subtype, levels = sub_ord)) %>%
  dplyr::group_by(ident) %>%
  dplyr::summarise(
    mn  = mean(score, na.rm = TRUE),
    sd  = stats::sd(score, na.rm = TRUE),
    med = stats::median(score, na.rm = TRUE),
    lo  = pmax(0, mn - sd),
    hi  = mn + sd,
    .groups = "drop"
  )

x_expr <- make_subtype_expr(sub_ord)

p_base <- Seurat::VlnPlot(
  object   = epi_sub,
  features = "stem_val",
  group.by = "epi_ord",
  pt.size  = 0,
  cols     = unname(W2_PAL_EPI_SUBTYPE[sub_ord])
)
p_base$layers[[1]]$aes_params$colour <- NA

p_K <- p_base +
  ggplot2::geom_linerange(
    data = stat_df, ggplot2::aes(x = ident, ymin = lo, ymax = hi),
    inherit.aes = FALSE, colour = "#111111", linewidth = 0.75
  ) +
  ggplot2::geom_point(
    data = stat_df, ggplot2::aes(x = ident, y = mn),
    inherit.aes = FALSE, colour = "#111111", size = 2.1, shape = 16
  ) +
  ggplot2::geom_text(
    data = stat_df, ggplot2::aes(x = ident, y = ymax * 1.07, label = sprintf("%.2f", med)),
    inherit.aes = FALSE, size = 2.2, colour = TOKEN_INK_PRIMARY
  ) +
  ggplot2::scale_x_discrete(labels = x_expr) +
  ggplot2::scale_y_continuous(limits = c(0, ymax * 1.16), expand = c(0.01, 0)) +
  ggplot2::labs(
    title = "CancerSEA_Stemness (UCell)",
    x = NULL, y = NULL
  ) +
  theme_npj_panel(base_size = 8.2, framed = FALSE) +
  ggplot2::theme(
    legend.position = "none",
    axis.line       = ggplot2::element_line(colour = "#222222", linewidth = 0.60),
    plot.title      = ggplot2::element_text(size = 8.6, face = "bold"),
    axis.text.x     = ggplot2::element_text(angle = 38, hjust = 1, size = 7.6),
    plot.margin     = ggplot2::margin(10, 4, 4, 4)
  )

export_panel_ggplot(p_K, "fig02", "K", width_in = 3.85, height_in = 3.85, dpi = 300L)
rm(list = ls()); gc()
