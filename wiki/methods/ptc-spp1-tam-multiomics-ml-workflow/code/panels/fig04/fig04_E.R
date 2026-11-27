#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 4 Panel E (Atomic Panel Script · Round 2/2 Focal Contours)
# Visium 16-Cluster Spot UMAP with Focal Enriched-Spot 2D Density Contours
# Physical Size : 3.45 x 2.65 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(grid)
})

sp_umap  <- data.table::fread(file.path(DATA_DIR, "fig04", "fig04_spatial_umap.tsv"), data.table = FALSE)
sp_spots <- data.table::fread(file.path(DATA_DIR, "fig04", "fig04_spatial_spots.tsv"), data.table = FALSE)
stopifnot(nrow(sp_umap) > 1000, all(is.finite(sp_umap$UMAP_1)), all(is.finite(sp_umap$UMAP_2)))

cl_lvls <- as.character(sort(unique(sp_umap$cluster)))
sp_umap$cluster_f <- factor(as.character(sp_umap$cluster), levels = cl_lvls)

# Use frozen spot-level enrichment flags to draw focal high-density dashed contours (matching ORIG Fig 4E!)
m_df <- dplyr::left_join(
  sp_umap,
  sp_spots[, c("spot_id", "is_SPP1TAM_spot", "is_TM4SF1Malig_spot")],
  by = "spot_id"
)
tam_spots <- m_df %>% dplyr::filter(is_SPP1TAM_spot == TRUE | is_SPP1TAM_spot == "TRUE")
mal_spots <- m_df %>% dplyr::filter(is_TM4SF1Malig_spot == TRUE | is_TM4SF1Malig_spot == "TRUE")
# Cluster 2/4 = top co-enriched TAM/Malig niche (left-upper); Cluster 9 = TM4SF1+Malig-predominant niche (upper-right)
tam_core <- tam_spots %>% dplyr::filter(cluster %in% c(2, 4))
mal_core <- mal_spots %>% dplyr::filter(cluster %in% c(9, 10))

xr <- range(sp_umap$UMAP_1); yr <- range(sp_umap$UMAP_2)

p_E <- ggplot2::ggplot(sp_umap, ggplot2::aes(x = UMAP_1, y = UMAP_2, colour = cluster_f)) +
  ggplot2::geom_point(size = 0.28, alpha = 0.88, shape = 16, stroke = 0) +
  ggplot2::stat_density_2d(
    data = tam_core, ggplot2::aes(x = UMAP_1, y = UMAP_2),
    inherit.aes = FALSE, breaks = 0.035, colour = "#8B1A26", linetype = "dashed", linewidth = 0.55
  ) +
  ggplot2::stat_density_2d(
    data = mal_core, ggplot2::aes(x = UMAP_1, y = UMAP_2),
    inherit.aes = FALSE, breaks = 0.035, colour = "#1E4273", linetype = "dashed", linewidth = 0.55
  ) +
  ggplot2::annotate("text", x = xr[1] + 0.04 * diff(xr), y = yr[2] - 0.04 * diff(yr),
                    label = 'bold("SPP1"^"+"*"TAM")', parse = TRUE, hjust = 0, size = 2.45, colour = "#8B1A26") +
  ggplot2::annotate("text", x = xr[2] - 0.02 * diff(xr), y = yr[2] - 0.04 * diff(yr),
                    label = 'bold("TM4SF1"^"+"*"Malig")', parse = TRUE, hjust = 1, size = 2.45, colour = "#1E4273") +
  ggplot2::scale_colour_manual(values = W3_PAL_SP_CL16, name = "Cluster") +
  ggplot2::coord_equal() +
  ggplot2::guides(colour = ggplot2::guide_legend(ncol = 2, override.aes = list(size = 1.9, alpha = 1))) +
  ggplot2::theme_void(base_size = 7.0, base_family = TOKEN_FONT_FAMILY) +
  ggplot2::theme(
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    legend.position   = "right",
    legend.title      = ggplot2::element_text(size = 6.6, face = "bold", colour = TOKEN_INK_PRIMARY),
    legend.text       = ggplot2::element_text(size = 5.6, colour = TOKEN_INK_PRIMARY),
    legend.key.height = grid::unit(6.8, "pt"),
    legend.key.width  = grid::unit(6.0, "pt"),
    plot.margin       = ggplot2::margin(10, 4, 2, 10)
  )

export_panel_ggplot(p_E, "fig04", "E", width_in = 3.45, height_in = 2.65, dpi = 300L)
rm(list = ls()); gc()
