#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — SFig. 3 Panel B (Iron Law 7 Pure Canvas · 1:1 Pure Violin Grid)
# Epithelial MP1-MP7 UCell Distributions across ANT / Tumor(LN-) / Tumor(LN+)
# Exact ORIG topology: pure filled violins with thin dark-grey border, ZERO internal
# white boxplots, ZERO floating median text, ZERO repeated Y-axis titles, ZERO grey banners!
# Physical Size : 10.60 x 6.25 in (exact 1:1 vector PDF + 300-DPI PNG)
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

grp_lvls <- c("ANT", "Tumor(LN\u2212)", "Tumor(LN+)")
mp_df <- mp_umap %>%
  dplyr::left_join(mp_ucell %>% dplyr::select(cell_id, MP1_UCell:MP7_UCell), by = "cell_id") %>%
  dplyr::mutate(
    tissue_clean = ifelse(tissue_group == "Tumor(LN-)", "Tumor(LN\u2212)", as.character(tissue_group)),
    tissue_clean = factor(tissue_clean, levels = grp_lvls)
  )
stopifnot(nrow(mp_df) == 2528L, !any(is.na(mp_df$tissue_clean)))

pal_s3 <- c("ANT" = "#B5C8D6", "Tumor(LN\u2212)" = "#276098", "Tumor(LN+)" = "#B0DB86")

vln_plots <- lapply(1:7, function(k) {
  col_k <- paste0("MP", k, "_UCell")
  ggplot2::ggplot(mp_df, ggplot2::aes(x = tissue_clean, y = .data[[col_k]], fill = tissue_clean)) +
    ggplot2::geom_violin(trim = TRUE, colour = "#555555", linewidth = 0.50, scale = "width", width = 0.84) +
    ggplot2::scale_fill_manual(values = pal_s3) +
    ggplot2::scale_y_continuous(breaks = scales::pretty_breaks(n = 4), expand = ggplot2::expansion(mult = c(0.02, 0.05))) +
    ggplot2::labs(title = paste0("MP", k), x = NULL, y = NULL) +
    theme_npj_panel(base_size = 11.0, framed = FALSE) +
    ggplot2::theme(
      legend.position   = "none",
      axis.line         = ggplot2::element_line(colour = "#111111", linewidth = 0.85),
      axis.ticks        = ggplot2::element_line(colour = "#111111", linewidth = 0.78),
      axis.ticks.length = grid::unit(3.6, "pt"),
      plot.title        = ggplot2::element_text(size = 14.2, face = "bold", colour = "#111111",
                                                hjust = 0.5, margin = ggplot2::margin(b = 4)),
      axis.text.x       = ggplot2::element_text(angle = 45, hjust = 1, vjust = 1, size = 10.6, colour = "#111111"),
      axis.text.y       = ggplot2::element_text(size = 10.2, colour = "#111111"),
      plot.margin       = ggplot2::margin(10, 10, 4, 14)
    )
})
vln_plots[[8]] <- patchwork::plot_spacer()

p_B <- patchwork::wrap_plots(vln_plots, nrow = 2, ncol = 4) &
  ggplot2::theme(plot.background = ggplot2::element_rect(fill = "white", colour = NA))

export_panel_ggplot(p_B, "sfig03", "B", width_in = 10.60, height_in = 6.25, dpi = 300L)
rm(list = ls()); gc()
