#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 3 Panel A (Atomic Panel Script)
# Native Package: tidydr::theme_dr (corner L-axes) + ggrepel
# Physical Size : 4.90 x 3.85 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.tokens_path <- if (!is.na(.this_script) && nzchar(.this_script)) {
  file.path(dirname(dirname(dirname(normalizePath(.this_script)))), "figures", "theme_tokens.R")
} else {
  file.path("src", "figures", "theme_tokens.R")
}
source(.tokens_path)

suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
  library(ggplot2)
  library(ggrepel)
  library(tidydr)
  library(grid)
})

df <- data.table::fread(file.path(DATA_DIR, "fig03", "fig03_tsne_cells.tsv"), data.table = FALSE)
stopifnot(nrow(df) > 100, all(is.finite(df$tsne_1)), all(is.finite(df$tsne_2)))

sub_ord <- names(TOKEN_PAL_MYELOID11)
sub_ord <- intersect(sub_ord, unique(df$mye_subtype))
df$mye_subtype <- factor(df$mye_subtype, levels = sub_ord)

cent <- df %>%
  dplyr::group_by(mye_subtype) %>%
  dplyr::summarise(x = stats::median(tsne_1), y = stats::median(tsne_2), .groups = "drop") %>%
  dplyr::mutate(
    expr_lbl = sapply(as.character(mye_subtype), function(nm) {
      if (grepl("+", nm, fixed = TRUE)) {
        ps <- trimws(strsplit(nm, "+", fixed = TRUE)[[1]])
        sprintf('bold("%s"^"+"*"%s")', ps[1], ps[2])
      } else {
        sprintf('bold("%s")', nm)
      }
    }),
    lbl_col = ifelse(as.character(mye_subtype) == "SPP1+ TAM", TOKEN_CRIMSON_HI, TOKEN_INK_PRIMARY)
  )

tam_df <- df %>% dplyr::filter(mye_subtype %in% c("SPP1+ TAM", "APOC1+ TAM", "C1Q+ TAM"))
leg_expr <- make_subtype_expr(sub_ord, bold_target = "SPP1+ TAM")

p_A <- ggplot2::ggplot(df, ggplot2::aes(x = tsne_1, y = tsne_2, color = mye_subtype)) +
  ggplot2::geom_point(size = 0.92, alpha = 0.94, shape = 16, stroke = 0) +
  ggplot2::stat_ellipse(
    data = tam_df, ggplot2::aes(x = tsne_1, y = tsne_2),
    inherit.aes = FALSE, level = 0.82, linetype = "dashed",
    colour = "#222222", linewidth = 0.75
  ) +
  ggrepel::geom_text_repel(
    data = cent, ggplot2::aes(x = x, y = y, label = expr_lbl, colour = I(lbl_col)),
    inherit.aes = FALSE, parse = TRUE, size = 2.9,
    bg.color = "white", bg.r = 0.16, box.padding = 0.14, point.padding = 0.10,
    min.segment.length = 0.35, segment.size = 0.30, segment.colour = "#555555",
    max.overlaps = 30, seed = 42
  ) +
  ggplot2::scale_color_manual(values = TOKEN_PAL_MYELOID11, labels = leg_expr, name = NULL) +
  ggplot2::labs(x = "tSNE_1", y = "tSNE_2") +
  ggplot2::guides(color = ggplot2::guide_legend(override.aes = list(size = 2.8, alpha = 1))) +
  tidydr::theme_dr(
    xlength = 0.22, ylength = 0.22,
    arrow = grid::arrow(length = grid::unit(0.16, "cm"), type = "closed")
  ) +
  ggplot2::theme(
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    panel.grid        = ggplot2::element_blank(),
    axis.title        = ggplot2::element_text(size = 8.8, colour = TOKEN_INK_PRIMARY, family = TOKEN_FONT_FAMILY),
    legend.position   = "right",
    legend.key.height = grid::unit(10.5, "pt"),
    legend.key.width  = grid::unit(9.0, "pt"),
    legend.text       = ggplot2::element_text(size = 8.0, colour = TOKEN_INK_PRIMARY, hjust = 0),
    plot.margin       = ggplot2::margin(10, 4, 4, 6)
  )

export_panel_ggplot(p_A, "fig03", "A", width_in = 4.90, height_in = 3.85, dpi = 300L)
rm(list = ls()); gc()
