#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 3 Panel K (Atomic Panel Script · Iron Law 6 1:1 Topology)
# Native Package: Seurat::VlnPlot (L2) on step05_myeloid_annotated.rds (n=1,142)
#                 Borderless Saturated Violins + Internal Black Dot-Whisker
# Physical Size : 2.95 x 3.05 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.tokens_path <- if (!is.na(.this_script) && nzchar(.this_script)) {
  file.path(dirname(dirname(dirname(normalizePath(.this_script)))), "figures", "theme_tokens.R")
} else {
  file.path("src", "figures", "theme_tokens.R")
}
source(.tokens_path)

suppressPackageStartupMessages({
  library(Seurat)
  library(data.table)
  library(dplyr)
  library(ggplot2)
  library(grid)
})

seu <- readRDS(file.path(DATA_DIR, "step05_myeloid_annotated.rds"))
pol_df <- data.table::fread(file.path(DATA_DIR, "fig03", "fig03_macro_m1_m2_hypoxia.tsv"), data.table = FALSE)
stopifnot(inherits(seu, "Seurat"), all(pol_df$cell_id %in% colnames(seu)), all(is.finite(pol_df$Hypoxia_UCell)))

mac_ord <- c("APOC1+ TAM", "C1Q+ TAM", "Cycling Mye", "SPP1+ TAM")
pal_jk  <- c("APOC1+ TAM" = "#C84C37", "C1Q+ TAM" = "#9DCE78", "Cycling Mye" = "#8EBAD9", "SPP1+ TAM" = "#305A88")

seu_mac <- subset(seu, cells = pol_df$cell_id)
meta_add <- data.frame(
  Hypoxia_UCell = pol_df$Hypoxia_UCell,
  mac_subtype   = factor(pol_df$mye_subtype, levels = mac_ord),
  row.names     = pol_df$cell_id
)
seu_mac <- Seurat::AddMetaData(seu_mac, metadata = meta_add)
Seurat::Idents(seu_mac) <- seu_mac$mac_subtype

ymax <- max(pol_df$Hypoxia_UCell, na.rm = TRUE)
stat_df <- pol_df %>%
  dplyr::mutate(ident = factor(mye_subtype, levels = mac_ord)) %>%
  dplyr::group_by(ident) %>%
  dplyr::summarise(
    mn  = mean(Hypoxia_UCell, na.rm = TRUE),
    sd  = stats::sd(Hypoxia_UCell, na.rm = TRUE),
    med = stats::median(Hypoxia_UCell, na.rm = TRUE),
    lo  = pmax(0, mn - sd),
    hi  = mn + sd,
    .groups = "drop"
  )

x_expr <- make_subtype_expr(mac_ord, bold_target = "SPP1+ TAM")
x_cols <- ifelse(mac_ord == "SPP1+ TAM", TOKEN_CRIMSON_HI, TOKEN_INK_PRIMARY)

# Native Seurat::VlnPlot (L2) with borderless violin fill + solid black mean +/- SD pointrange
p_base <- Seurat::VlnPlot(
  object   = seu_mac,
  features = "Hypoxia_UCell",
  group.by = "mac_subtype",
  pt.size  = 0,
  cols     = unname(pal_jk[mac_ord])
)
p_base$layers[[1]]$aes_params$colour <- NA

p_K <- p_base +
  ggplot2::geom_linerange(
    data = stat_df, ggplot2::aes(x = ident, ymin = lo, ymax = hi),
    inherit.aes = FALSE, colour = "#111111", linewidth = 0.78
  ) +
  ggplot2::geom_point(
    data = stat_df, ggplot2::aes(x = ident, y = mn),
    inherit.aes = FALSE, colour = "#111111", size = 2.2, shape = 16
  ) +
  ggplot2::geom_text(
    data = stat_df, ggplot2::aes(x = ident, y = ymax * 1.07, label = sprintf("med=%.2f", med)),
    inherit.aes = FALSE, size = 2.15, colour = TOKEN_INK_PRIMARY
  ) +
  ggplot2::scale_x_discrete(labels = x_expr) +
  ggplot2::scale_y_continuous(limits = c(0, ymax * 1.17), expand = c(0.01, 0)) +
  ggplot2::labs(
    title = NULL,
    x = NULL, y = "CancerSEA (hypoxia)"
  ) +
  theme_npj_panel(base_size = 8.0, framed = TRUE) +
  ggplot2::theme(
    legend.position = "none",
    panel.border    = ggplot2::element_rect(fill = NA, colour = "#222222", linewidth = 0.65),
    axis.text.x     = ggplot2::element_text(angle = 40, hjust = 1, size = 7.6, colour = x_cols),
    plot.margin     = ggplot2::margin(8, 4, 4, 4)
  )

export_panel_ggplot(p_K, "fig03", "K", width_in = 2.95, height_in = 3.05, dpi = 300L)
rm(list = ls()); gc()
