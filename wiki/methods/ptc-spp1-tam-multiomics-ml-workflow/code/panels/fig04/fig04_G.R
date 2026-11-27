#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 4 Panel G (Atomic Panel Script)
# 2x4 Visium H&E Sections (Row 1 = 16 Clusters; Row 2 = SPP1+TAM / TM4SF1+Malig / Co-enriched)
# Physical Size : 10.75 x 6.15 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) {
  dirname(dirname(dirname(normalizePath(.this_script))))
} else {
  "src"
}
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig04", "fig04_helpers.R"))

suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
  library(ggplot2)
  library(cowplot)
  library(png)
  library(grid)
})

sp_spots <- data.table::fread(file.path(DATA_DIR, "fig04", "fig04_spatial_spots.tsv"), data.table = FALSE)
stopifnot(nrow(sp_spots) > 5000)

sp_spots <- sp_spots %>%
  dplyr::mutate(
    cluster_f = factor(as.character(cluster), levels = as.character(sort(unique(cluster)))),
    spot_pop = dplyr::case_when(
      is_coenriched_same_spot == TRUE | is_coenriched_same_spot == "TRUE" ~ "Co-enriched",
      is_SPP1TAM_spot == TRUE | is_SPP1TAM_spot == "TRUE"                 ~ "SPP1+TAM",
      is_TM4SF1Malig_spot == TRUE | is_TM4SF1Malig_spot == "TRUE"         ~ "TM4SF1+Malig",
      TRUE ~ "Other"
    )
  )

he_imgs <- lapply(seq_len(nrow(W3_SLICE_META)), function(i) w3_load_he_raster(W3_SLICE_META$gsm[i], step = 3L))
names(he_imgs) <- W3_SLICE_META$sample_id

make_he_slice <- function(sid, gsm, mode = c("cluster", "pop")) {
  mode <- match.arg(mode)
  sub <- sp_spots %>% dplyr::filter(sample_id == sid)
  im  <- he_imgs[[sid]]
  xr  <- range(sub$hires_col, na.rm = TRUE)
  yr  <- range(-sub$hires_row, na.rm = TRUE)
  pad_x <- 0.06 * diff(xr); pad_y <- 0.06 * diff(yr)

  p <- ggplot2::ggplot(sub, ggplot2::aes(x = hires_col, y = -hires_row)) +
    ggplot2::annotation_raster(im$raster, xmin = 0, xmax = im$w, ymin = -im$h, ymax = 0) +
    ggplot2::coord_fixed(
      xlim = c(max(0, xr[1] - pad_x), min(im$w, xr[2] + pad_x)),
      ylim = c(max(-im$h, yr[1] - pad_y), min(0, yr[2] + pad_y)),
      expand = FALSE
    )

  if (mode == "cluster") {
    p <- p +
      ggplot2::geom_point(ggplot2::aes(colour = cluster_f), size = 1.12, alpha = 0.74, shape = 16, stroke = 0) +
      ggplot2::scale_colour_manual(values = W3_PAL_SP_CL16) +
      ggplot2::labs(title = paste0(gsm, "_", sid))
  } else {
    sub_hi <- sub %>% dplyr::filter(spot_pop != "Other")
    p <- p +
      ggplot2::geom_point(data = sub_hi, ggplot2::aes(colour = spot_pop), size = 1.16, alpha = 0.90, shape = 16, stroke = 0) +
      ggplot2::scale_colour_manual(
        values = c("SPP1+TAM" = "#9E2B38", "TM4SF1+Malig" = "#2B5C8F", "Co-enriched" = "#7B3294"),
        name = NULL
      )
  }

  p + ggplot2::theme_void(base_size = 7.4, base_family = TOKEN_FONT_FAMILY) +
    ggplot2::theme(
      panel.border    = ggplot2::element_rect(fill = NA, colour = "#222222", linewidth = 0.55),
      plot.title      = ggplot2::element_text(size = 7.4, face = "bold", colour = TOKEN_INK_PRIMARY, hjust = 0.5, margin = ggplot2::margin(b = 2)),
      legend.position = "none",
      plot.background = ggplot2::element_rect(fill = "white", colour = NA),
      plot.margin     = ggplot2::margin(2, 3, 2, 3)
    )
}

min_sym <- intToUtf8(0x2212L)
# Top group header bar (cols 1-3 = PTC(LN-), col 4 = PTC(LN+))
p_hdr <- ggplot2::ggplot() +
  ggplot2::annotate("segment", x = 0.03, xend = 0.73, y = 0.20, yend = 0.20, colour = "#222222", linewidth = 0.65) +
  ggplot2::annotate("text", x = 0.38, y = 0.68,
                    label = paste0('bold("PTC (LN"^"', min_sym, '"*")")'), parse = TRUE,
                    size = 3.1, colour = TOKEN_INK_PRIMARY) +
  ggplot2::annotate("segment", x = 0.77, xend = 0.97, y = 0.20, yend = 0.20, colour = "#222222", linewidth = 0.65) +
  ggplot2::annotate("text", x = 0.87, y = 0.68,
                    label = 'bold("PTC (LN"^"+"*")")', parse = TRUE,
                    size = 3.1, colour = TOKEN_INK_PRIMARY) +
  ggplot2::scale_x_continuous(limits = c(0, 1), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = c(0, 1), expand = c(0, 0)) +
  ggplot2::theme_void() +
  ggplot2::theme(plot.margin = ggplot2::margin(4, 2, 0, 14))

g_row1 <- lapply(seq_len(4), function(i) make_he_slice(W3_SLICE_META$sample_id[i], W3_SLICE_META$gsm[i], "cluster"))
g_row2 <- lapply(seq_len(4), function(i) make_he_slice(W3_SLICE_META$sample_id[i], W3_SLICE_META$gsm[i], "pop"))

leg_df <- data.frame(
  x = c(0.04, 0.20, 0.40),
  col = c("#9E2B38", "#2B5C8F", "#7B3294"),
  expr = c('bold("SPP1"^"+"*"TAM")', 'bold("TM4SF1"^"+"*"Malig")', 'bold("Same-spot Co-enriched")'),
  stringsAsFactors = FALSE
)
p_leg <- ggplot2::ggplot(leg_df) +
  ggplot2::geom_point(ggplot2::aes(x = x, y = 0.5, colour = I(col)), size = 2.6) +
  ggplot2::geom_text(ggplot2::aes(x = x + 0.018, y = 0.5, label = expr), parse = TRUE, hjust = 0, size = 2.45, colour = TOKEN_INK_PRIMARY) +
  ggplot2::scale_x_continuous(limits = c(0, 1), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = c(0, 1), expand = c(0, 0)) +
  ggplot2::theme_void() +
  ggplot2::theme(plot.margin = ggplot2::margin(0, 6, 2, 14))

p_G <- cowplot::plot_grid(
  p_hdr,
  cowplot::plot_grid(plotlist = g_row1, nrow = 1),
  cowplot::plot_grid(plotlist = g_row2, nrow = 1),
  p_leg,
  ncol = 1, rel_heights = c(0.075, 0.445, 0.425, 0.055)
) + ggplot2::theme(plot.background = ggplot2::element_rect(fill = "white", colour = NA))

export_panel_ggplot(p_G, "fig04", "G", width_in = 10.75, height_in = 6.15, dpi = 300L)
rm(list = ls()); gc()
