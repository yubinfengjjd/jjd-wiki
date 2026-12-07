# src/panels/fig05/fig05_G.R — Native ComplexHeatmap 33-gene dynamic heatmap with frozen left row dendrogram
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave2.R"))

suppressPackageStartupMessages({
  library(ComplexHeatmap)
  library(circlize)
  library(grid)
})

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig05_dynamic_heatmap_genes.tsv"), check.names = FALSE)
dg <- readRDS(file.path(PAPER_ROOT, "data_small", "fig05g_row_dendrogram.rds"))

bin_ord  <- paste0("V", seq_len(length(unique(df$pt_bin))))
wide <- tidyr::pivot_wider(df, names_from = "pt_bin", values_from = "expr_z")
mat  <- as.matrix(wide[, bin_ord, drop = FALSE])
rownames(mat) <- wide$gene

# Align rows identically to frozen hclust labels (zero on-the-fly clustering)
hcl_labels <- dg$hclust$labels
mat <- mat[hcl_labels, , drop = FALSE]
cl6 <- factor(paste0("C", cutree(dg$hclust, 6)[hcl_labels]), levels = paste0("C", 1:6))
pal_blk <- c(C1 = "#20C9D9", C2 = "#F36BE5", C3 = "#5AA8FF", C4 = "#F8766D", C5 = "#B5B51C", C6 = "#2EC75B")

ha_left <- rowAnnotation(
  Cluster = cl6,
  col = list(Cluster = pal_blk),
  show_annotation_name = FALSE,
  show_legend = FALSE,
  simple_anno_size = unit(2.2, "mm")
)

col_fun <- circlize::colorRamp2(c(-3, -1.5, 0, 1.5, 3), PAL_DYN_HM_GRAD)

ht <- Heatmap(
  mat,
  name = "z",
  col = col_fun,
  cluster_rows = dg$dendrogram,
  cluster_columns = FALSE,
  show_row_dend = TRUE,
  row_dend_side = "left",
  row_dend_width = unit(7.0, "mm"),
  row_dend_gp = gpar(col = INK_BLACK, lwd = 0.55),
  row_split = 6,
  row_title = NULL,
  row_gap = unit(1.0, "mm"),
  left_annotation = ha_left,
  show_column_names = FALSE,
  show_row_names = TRUE,
  row_names_side = "right",
  row_names_gp = gpar(fontsize = 6.0, col = INK_BLACK, fontfamily = FONT_FAMILY),
  border = FALSE,
  use_raster = TRUE,
  raster_quality = 4,
  width  = unit(25.0, "mm"),
  height = unit(74.0, "mm"),
  heatmap_legend_param = list(
    title = NULL,
    at = c(-3, -2, -1, 0, 1, 2, 3),
    labels = fmt_minus(c(-3, -2, -1, 0, 1, 2, 3)),
    labels_gp = gpar(fontsize = 7.2, col = INK_BLACK),
    legend_height = unit(34, "mm"),
    grid_width = unit(3.0, "mm"),
    border = NA
  )
)

draw_fn <- function() {
  draw(ht, padding = unit(c(7, 2, 3, 2), "mm"))
  pushViewport(viewport(x = 0.45, y = 0.045, width = 0.52, height = 0.06))
  grid.lines(x = c(0.08, 0.90), y = c(0.72, 0.72),
             arrow = arrow(length = unit(4.5, "pt"), type = "closed"),
             gp = gpar(col = INK_BLACK, lwd = 1.0))
  grid.text("Pseudotime", x = 0.49, y = 0.20, gp = gpar(fontsize = 8.4, col = INK_BLACK, fontfamily = FONT_FAMILY))
  popViewport()
}

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig05", "fig05_G.pdf"), 2.58, 3.72, draw_fn = draw_fn)
