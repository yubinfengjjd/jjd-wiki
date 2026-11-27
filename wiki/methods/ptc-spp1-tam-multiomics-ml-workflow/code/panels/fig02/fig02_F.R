#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 2 Panel F (Atomic Panel Script)
# Native Package: tidydr::theme_dr (L2) — 14-Cluster Epithelial t-SNE
#                 with Signature Colored Circular Badges & 6-Subtype Legend
# Physical Size : 4.95 x 4.20 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(dplyr)
  library(ggplot2)
  library(ggrepel)
  library(tidydr)
  library(cowplot)
  library(grid)
})

ts <- data.table::fread(file.path(DATA_DIR, "fig02", "fig02_tsne_cells.tsv"), data.table = FALSE)
stopifnot(nrow(ts) > 500, all(is.finite(ts$tsne_1)), all(is.finite(ts$tsne_2)))

cl_lvls <- sort(unique(as.character(ts$epi_cluster)))
ts$epi_cluster <- factor(as.character(ts$epi_cluster), levels = cl_lvls)

cent <- ts %>%
  dplyr::group_by(epi_cluster) %>%
  dplyr::summarise(x = stats::median(tsne_1), y = stats::median(tsne_2), .groups = "drop") %>%
  dplyr::mutate(
    lbl     = tolower(as.character(epi_cluster)),
    txt_col = ifelse(as.character(epi_cluster) %in% c("C00", "C03", "C06", "C07", "C13"), "#FFFFFF", TOKEN_INK_PRIMARY)
  )

# Main t-SNE with lush point density & signature pure circular badges matching right circular legend 1:1!
p_tsne <- ggplot2::ggplot(ts, ggplot2::aes(x = tsne_1, y = tsne_2, colour = epi_cluster)) +
  ggplot2::geom_point(size = 1.08, alpha = 0.92, shape = 16, stroke = 0) +
  ggplot2::geom_point(
    data = cent,
    ggplot2::aes(x = x, y = y, fill = epi_cluster),
    inherit.aes = FALSE, shape = 21, size = 5.4, colour = "#222222", stroke = 0.40,
    show.legend = FALSE
  ) +
  ggplot2::geom_text(
    data = cent,
    ggplot2::aes(x = x, y = y, label = lbl, colour = I(txt_col)),
    inherit.aes = FALSE, size = 2.00, fontface = "bold", show.legend = FALSE
  ) +
  ggplot2::scale_colour_manual(values = W2_PAL_EPI_CLUSTERS) +
  ggplot2::scale_fill_manual(values = W2_PAL_EPI_CLUSTERS) +
  ggplot2::labs(x = "tSNE_1", y = "tSNE_2") +
  tidydr::theme_dr(
    xlength = 0.24, ylength = 0.24,
    arrow = grid::arrow(length = grid::unit(0.08, "inches"), type = "closed")
  ) +
  ggplot2::theme(
    legend.position  = "none",
    panel.grid       = ggplot2::element_blank(),
    plot.background  = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background = ggplot2::element_rect(fill = "white", colour = NA),
    axis.title       = ggplot2::element_text(size = 8.0, colour = TOKEN_INK_PRIMARY),
    plot.margin      = ggplot2::margin(14, 2, 4, 8)
  )

# Right 6-subtype grouped circular badge legend (exact original Fig 2F layout!)
sub_ord <- c("nTFCs", "APOE+ Malig", "IGSF1+ Malig", "C3+ Malig", "TM4SF1+ Malig", "FN1+ Malig")
cl_map <- ts %>%
  dplyr::count(epi_subtype, epi_cluster) %>%
  dplyr::group_by(epi_cluster) %>%
  dplyr::slice_max(n, n = 1, with_ties = FALSE) %>%
  dplyr::ungroup()

badge_rows <- list()
lbl_rows   <- list()
y_pos <- 6.0
for (st in sub_ord) {
  cls <- sort(as.character(cl_map$epi_cluster[cl_map$epi_subtype == st]))
  if (length(cls) == 0) next
  n_c <- length(cls)
  # Layout up to 4 badges per row (2 rows if >4)
  for (k in seq_along(cls)) {
    row_off <- if (n_c > 4 && k > 4) -0.34 else if (n_c > 4) 0.14 else 0.0
    col_i   <- if (k > 4) k - 4 else k
    badge_rows[[length(badge_rows) + 1]] <- data.frame(
      x = 0.08 + (col_i - 1) * 0.16, y = y_pos + row_off,
      cl = cls[k], lbl = tolower(cls[k]), stringsAsFactors = FALSE
    )
  }
  x_txt <- 0.08 + min(n_c, 4) * 0.16 + 0.02
  lbl_rows[[length(lbl_rows) + 1]] <- data.frame(
    x = x_txt, y = y_pos - ifelse(n_c > 4, 0.10, 0.0),
    st = st, stringsAsFactors = FALSE
  )
  y_pos <- y_pos - ifelse(n_c > 4, 1.05, 0.85)
}
badge_df <- dplyr::bind_rows(badge_rows)
lbl_df   <- dplyr::bind_rows(lbl_rows)
lbl_df$expr_str <- sapply(lbl_df$st, function(nm) {
  if (grepl("+", nm, fixed = TRUE)) {
    ps <- trimws(strsplit(nm, "+", fixed = TRUE)[[1]])
    sprintf('italic("%s"^"+"*"%s")', ps[1], ps[2])
  } else {
    sprintf('italic("%s")', nm)
  }
})

p_leg <- ggplot2::ggplot() +
  ggplot2::geom_point(
    data = badge_df, ggplot2::aes(x = x, y = y, fill = cl),
    shape = 21, size = 6.2, colour = "#222222", stroke = 0.38
  ) +
  ggplot2::geom_text(
    data = badge_df, ggplot2::aes(x = x, y = y, label = lbl),
    size = 2.05, fontface = "bold", colour = TOKEN_INK_PRIMARY
  ) +
  ggplot2::geom_text(
    data = lbl_df, ggplot2::aes(x = x, y = y, label = expr_str),
    parse = TRUE, hjust = 0, size = 2.65, colour = TOKEN_INK_PRIMARY
  ) +
  ggplot2::scale_fill_manual(values = W2_PAL_EPI_CLUSTERS) +
  ggplot2::scale_x_continuous(limits = c(0, 1.35), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = c(y_pos + 0.2, 6.75), expand = c(0, 0)) +
  ggplot2::labs(title = "Epithelial Clusters:") +
  ggplot2::theme_void(base_size = 8.0, base_family = TOKEN_FONT_FAMILY) +
  ggplot2::theme(
    legend.position = "none",
    plot.title      = ggplot2::element_text(size = 8.0, face = "bold", colour = TOKEN_INK_PRIMARY, hjust = 0.04, margin = ggplot2::margin(b = 2)),
    plot.margin     = ggplot2::margin(20, 2, 10, 0)
  )

p_F <- cowplot::plot_grid(p_tsne, p_leg, nrow = 1, rel_widths = c(0.60, 0.40))
export_panel_ggplot(p_F, "fig02", "F", width_in = 4.95, height_in = 4.20, dpi = 300L)
rm(list = ls()); gc()
