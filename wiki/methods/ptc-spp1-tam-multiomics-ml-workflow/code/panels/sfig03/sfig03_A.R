#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — SFig. 3 Panel A (Iron Law 7 Pure Canvas · Dense 2x4 UMAP Grid)
# Epithelial MP1-MP7 Activity Gradient UMAPs (Full Observed Untruncated UCell Range)
# Zero grey slot-8 note box (MP8 & range provenance in runs/sfig03_notes.md)
# Physical Size : 10.60 x 5.35 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) dirname(dirname(dirname(normalizePath(.this_script)))) else "src"
source(file.path(.src_root, "figures", "theme_tokens.R"))

suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
  library(ggplot2)
  library(patchwork)
})

F2_DIR   <- file.path(DATA_DIR, "fig02")
mp_umap  <- data.table::fread(file.path(F2_DIR, "fig02_mp_umap.tsv"), data.table = FALSE)
mp_ucell <- data.table::fread(file.path(F2_DIR, "fig02_mp_ucell_scores.tsv"), data.table = FALSE)

mp_df <- mp_umap %>%
  dplyr::left_join(mp_ucell %>% dplyr::select(cell_id, MP1_UCell:MP7_UCell), by = "cell_id")
stopifnot(nrow(mp_df) == 2528L)
for (k in 1:7) {
  col_k <- paste0("MP", k, "_UCell")
  stopifnot(all(is.finite(mp_df[[col_k]])), stats::var(mp_df[[col_k]]) > 0)
}

umap_plots <- lapply(1:7, function(k) {
  col_k <- paste0("MP", k, "_UCell")
  d <- mp_df[order(mp_df[[col_k]]), , drop = FALSE]
  rng_k <- range(d[[col_k]], na.rm = TRUE)
  ggplot2::ggplot(d, ggplot2::aes(x = umap_mp_1, y = umap_mp_2, color = .data[[col_k]])) +
    ggplot2::geom_point(size = 1.38, alpha = 0.94, shape = 16, stroke = 0) +
    ggplot2::scale_color_gradientn(
      colors = c("#EDF5EE", "#B5DDC7", "#6FB1BA", "#3B70A2", "#1E3668"),
      limits = rng_k,
      breaks = scales::pretty_breaks(n = 4),
      name   = NULL
    ) +
    ggplot2::labs(title = paste0("MP", k), x = "umapmp_1", y = "umapmp_2") +
    ggplot2::guides(color = ggplot2::guide_colorbar(barwidth = grid::unit(0.28, "cm"),
                                                    barheight = grid::unit(2.05, "cm"),
                                                    ticks = FALSE)) +
    theme_npj_panel(base_size = 10.5, framed = FALSE) +
    ggplot2::theme(
      axis.line       = ggplot2::element_line(colour = "#111111", linewidth = 0.80),
      axis.text       = ggplot2::element_blank(),
      axis.ticks      = ggplot2::element_blank(),
      plot.title      = ggplot2::element_text(size = 13.5, face = "bold", colour = "#111111",
                                              hjust = 0.5, margin = ggplot2::margin(b = 3)),
      axis.title.x    = ggplot2::element_text(size = 10.4, colour = "#111111", margin = ggplot2::margin(t = 3)),
      axis.title.y    = ggplot2::element_text(size = 10.4, colour = "#111111", margin = ggplot2::margin(r = 3)),
      legend.position = "right",
      legend.text     = ggplot2::element_text(size = 8.8, colour = "#111111"),
      legend.margin   = ggplot2::margin(0, 2, 0, -2),
      plot.margin     = ggplot2::margin(6, 4, 6, 8)
    )
})
umap_plots[[8]] <- patchwork::plot_spacer()

p_A <- patchwork::wrap_plots(umap_plots, nrow = 2, ncol = 4) &
  ggplot2::theme(plot.background = ggplot2::element_rect(fill = "white", colour = NA))

export_panel_ggplot(p_A, "sfig03", "A", width_in = 10.60, height_in = 5.35, dpi = 300L)
rm(list = ls()); gc()
