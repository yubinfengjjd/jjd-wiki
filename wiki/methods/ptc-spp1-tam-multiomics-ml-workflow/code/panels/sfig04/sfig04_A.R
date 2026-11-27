#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — SFig. 4 Panel A (Iron Law 7 Pure Canvas · Native ComplexHeatmap)
# Native Package: ComplexHeatmap::Heatmap + circlize::colorRamp2
#                 16 Spatial Clusters x 11 Cell Types Uncapped RCTD Z-score Matrix
#                 Vector plotmath superscripts (ZERO tofu!), centered 'Z-score' colorbar <=0.5pt
# Physical Size : 5.90 x 5.10 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) dirname(dirname(dirname(normalizePath(.this_script)))) else "src"
source(file.path(.src_root, "figures", "theme_tokens.R"))

suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
  library(tidyr)
  library(ComplexHeatmap)
  library(circlize)
  library(grid)
})

z_df <- data.table::fread(file.path(DATA_DIR, "fig04", "sfig04_rctd_cluster_zscore.tsv"), data.table = FALSE)
stopifnot(nrow(z_df) == 176L, all(is.finite(z_df$z_score)))

CT_MAP <- c(
  "SPP1..TAM"     = "SPP1+TAM",
  "TM4SF1..Malig" = "TM4SF1+Malig",
  "nTFCs"         = "nTFCs",
  "Other_Malig"   = "Other Malig",
  "Other_Myeloid" = "Other Myeloid",
  "T.cell"        = "T cell",
  "NK.cell"       = "NK cell",
  "B.cell"        = "B cell",
  "Plasma"        = "Plasma",
  "Fib"           = "Fib",
  "Endo"          = "Endo"
)
CT_ORD11 <- c("B cell", "Endo", "Fib", "NK cell", "nTFCs", "Other Malig",
              "Other Myeloid", "Plasma", "SPP1+TAM", "T cell", "TM4SF1+Malig")

COL_EXPR <- expression(
  "B cell", "Endo", "Fib", "NK cell", "nTFCs", "Other Malig",
  "Other Myeloid", "Plasma", bold("SPP1"^"+" * "TAM"), "T cell", bold("TM4SF1"^"+" * "Malig")
)

top_spp1_cl <- z_df %>% dplyr::filter(cell_type == "SPP1..TAM") %>% dplyr::arrange(dplyr::desc(z_score)) %>% utils::head(2) %>% dplyr::pull(cluster)
top_tm4_cl  <- z_df %>% dplyr::filter(cell_type == "TM4SF1..Malig") %>% dplyr::arrange(dplyr::desc(z_score)) %>% utils::head(2) %>% dplyr::pull(cluster)
hi_clusters <- unique(c(top_spp1_cl, top_tm4_cl))

z_wide <- z_df %>%
  dplyr::mutate(ct_clean = dplyr::recode(cell_type, !!!CT_MAP)) %>%
  dplyr::select(cluster, ct_clean, z_score) %>%
  tidyr::pivot_wider(names_from = ct_clean, values_from = z_score) %>%
  dplyr::arrange(dplyr::desc(cluster))

mat <- as.matrix(z_wide[, CT_ORD11, drop = FALSE])
rownames(mat) <- as.character(z_wide$cluster)
assert_matrix_nonconstant(mat, "sfig04_A_rctd_zscore")

z_min_obs <- min(mat, na.rm = TRUE)
z_max_obs <- max(mat, na.rm = TRUE)
z_lo <- min(-1.90, floor(z_min_obs * 20) / 20)
z_hi <- max(3.75,  ceiling(z_max_obs * 20) / 20)
stopifnot(z_min_obs >= z_lo, z_max_obs <= z_hi)

col_fun <- circlize::colorRamp2(
  c(z_lo, z_lo / 2, 0, z_hi / 2, z_hi),
  c("#2C5784", "#8AB4D4", "#F7F7F7", "#EB9B8E", "#C6362B")
)

row_cols <- ifelse(as.integer(rownames(mat)) %in% hi_clusters, "#C63B2B", "#111111")
row_ff   <- ifelse(as.integer(rownames(mat)) %in% hi_clusters, "bold", "plain")
col_cols <- ifelse(colnames(mat) %in% c("SPP1+TAM", "TM4SF1+Malig"), "#C63B2B", "#111111")

ht <- ComplexHeatmap::Heatmap(
  mat,
  name                = "rctd_hm",
  col                 = col_fun,
  cluster_rows        = FALSE,
  cluster_columns     = FALSE,
  show_row_names      = TRUE,
  row_names_side      = "left",
  row_names_gp        = grid::gpar(fontsize = 9.8, col = row_cols, fontface = row_ff),
  row_title           = "Spatial cluster",
  row_title_side      = "left",
  row_title_gp        = grid::gpar(fontsize = 11.4, fontface = "plain", col = "#111111"),
  show_column_names   = TRUE,
  column_labels       = COL_EXPR,
  column_names_side   = "bottom",
  column_names_rot    = 42,
  column_names_gp     = grid::gpar(fontsize = 9.8, col = col_cols),
  rect_gp             = grid::gpar(col = "white", lwd = 0.70),
  border              = FALSE,
  show_heatmap_legend = FALSE
)

lgd_z <- ComplexHeatmap::Legend(
  title        = NULL,
  col_fun      = col_fun,
  direction    = "horizontal",
  at           = c(-1.5, 0, 1.5, 3.0),
  labels       = c("\u22121.5", "0", "1.5", "3.0"),
  legend_width = grid::unit(38.0, "mm"),
  grid_height  = grid::unit(3.4, "mm"),
  border       = NA,
  labels_gp    = grid::gpar(fontsize = 9.0, col = "#111111")
)

draw_sfig04_A <- function() {
  grid::grid.newpage()
  ComplexHeatmap::draw(
    ht,
    padding = grid::unit(c(4.0, 5.5, 16.5, 4.0), "mm"),
    newpage = FALSE
  )
  ComplexHeatmap::decorate_heatmap_body("rctd_hm", {
    grid::grid.text(
      "Z-score",
      x = grid::unit(0.5, "npc"),
      y = grid::unit(1, "npc") + grid::unit(12.2, "mm"),
      just = c("centre", "bottom"),
      gp = grid::gpar(fontsize = 10.6, fontface = "bold", col = "#111111")
    )
    grid::pushViewport(grid::viewport(
      x = grid::unit(0.5, "npc"),
      y = grid::unit(1, "npc") + grid::unit(6.8, "mm"),
      just = c("centre", "centre")
    ))
    ComplexHeatmap::draw(lgd_z)
    grid::popViewport()
  })
}

export_panel_draw(draw_sfig04_A, "sfig04", "A", width_in = 5.90, height_in = 5.10, dpi = 300L)
rm(list = ls()); gc()
