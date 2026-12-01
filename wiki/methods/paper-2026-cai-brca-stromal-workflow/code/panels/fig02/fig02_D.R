# Atomic Panel Script: Fig 2D — CAF Chemokines | MHC-I | MHC-II Z-score heatmap
# Native pkg: ComplexHeatmap (L1)

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

suppressPackageStartupMessages({
  library(ComplexHeatmap)
  library(circlize)
})

df <- read.delim(file.path(PAPER_ROOT, "data_small", "tables", "caf_functional_genes_zscore.tsv"),
                 check.names = FALSE)
gene_meta <- df %>%
  distinct(gene, gene_set) %>%
  mutate(
    gs_clean = trimws(as.character(gene_set)),
    gs_disp = dplyr::case_when(
      grepl("chemokine", gs_clean, ignore.case = TRUE) ~ "Chemokines",
      grepl("MHC.*II|MHC2|MHC_II", gs_clean, ignore.case = TRUE) ~ "MHC-II",
      grepl("MHC.*I|MHC1|MHC_I", gs_clean, ignore.case = TRUE) ~ "MHC-I",
      grepl("^HLA-D", gene) ~ "MHC-II",
      grepl("^HLA-|^MIC", gene) ~ "MHC-I",
      TRUE ~ "Chemokines"
    ),
    gs_disp = factor(gs_disp, levels = c("Chemokines", "MHC-I", "MHC-II"))
  ) %>%
  arrange(gs_disp)

wide <- df %>%
  select(paper_label, gene, zscore) %>%
  pivot_wider(names_from = gene, values_from = zscore)
mat <- as.matrix(wide[, gene_meta$gene, drop = FALSE])
rownames(mat) <- wide$paper_label
mat <- mat[intersect(FIB_PAPER_ORDER, rownames(mat)), , drop = FALSE]
mat[mat > 1] <- 1
mat[mat < -1] <- -1
mat[is.na(mat)] <- 0

col_fun <- circlize::colorRamp2(
  seq(-1, 1, length.out = 9),
  PAL_RDBU_REV
)

draw_2d <- function() {
  ht <- Heatmap(
    mat, name = "Z-scale", col = col_fun,
    cluster_rows = FALSE, cluster_columns = FALSE,
    column_split = gene_meta$gs_disp,
    column_gap = unit(2.2, "mm"),
    column_title_gp = gpar(fontsize = 9.5, fontface = "plain", col = "#111111"),
    row_names_side = "right",
    column_names_side = "bottom",
    column_names_rot = 90,
    row_names_gp = gpar(fontsize = 8.0, col = "#111111"),
    column_names_gp = gpar(fontsize = 7.2, col = "#111111"),
    rect_gp = gpar(col = "white", lwd = 0.85),
    heatmap_legend_param = list(
      title = "Z-scale",
      direction = "horizontal",
      title_position = "leftcenter",
      at = c(-1, -0.5, 0, 0.5, 1),
      labels = fmt_minus(c("-1", "-0.5", "0", "0.5", "1")),
      title_gp = gpar(fontsize = 8.0, fontface = "bold", col = "#111111"),
      labels_gp = gpar(fontsize = 7.2, col = "#111111"),
      legend_width = unit(26, "mm"),
      grid_height = unit(3.2, "mm")
    )
  )
  draw(ht, heatmap_legend_side = "bottom", padding = unit(c(2, 2, 2, 2), "mm"))
}

save_panel_outputs(draw_fn = draw_2d, fig_id = "fig02", panel_id = "D", width_in = 8.48, height_in = 3.25)
cat("[DONE] fig02_D\n")
