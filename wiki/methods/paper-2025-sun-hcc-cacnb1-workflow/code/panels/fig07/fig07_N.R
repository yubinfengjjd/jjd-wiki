# src/panels/fig07/fig07_N.R — Native ComplexHeatmap 51-gene multi-omics immunomodulator composite
# Exact orig 7N structure: unified blue-white-red tracks, 4 colored bottom keys, 4 colored boxed right legends,
# honest full-range Amp (0..0.8) & Del (0..0.6) scales (0 saturation overflow), explicit ICOSLG NA (0 probes) key,
# and locked cell aspect 1.21 (2.54 x 2.10 mm).
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave3.R"))

suppressPackageStartupMessages({
  library(ComplexHeatmap)
  library(circlize)
  library(grid)
})

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig07_immunomodulators_multiomics.tsv"), check.names = FALSE)

cat_levels <- c("Co-stm", "Co-inb", "Ligand", "Receptor", "Cell adhesion")
gene_meta <- df %>%
  filter(mbds_group == "MBDS-low") %>%
  mutate(category = factor(category, levels = cat_levels)) %>%
  arrange(category)
genes <- gene_meta$gene

mk_mat <- function(val_col) {
  lo <- df[df$mbds_group == "MBDS-low",  c("gene", val_col)]
  hi <- df[df$mbds_group == "MBDS-high", c("gene", val_col)]
  m <- cbind(
    Low  = lo[[val_col]][match(genes, lo$gene)],
    High = hi[[val_col]][match(genes, hi$gene)]
  )
  rownames(m) <- genes
  m
}

m_expr   <- mk_mat("mean_expr")         # range 0.057 .. 11.756
m_methyl <- mk_mat("expr_methyl_cor")   # range -0.584 .. +0.388; ICOSLG = NA (0 probes)
m_amp    <- mk_mat("amp_freq")          # range 0.022 .. 0.754
m_del    <- mk_mat("del_freq")          # range 0.000 .. 0.514

# Full data-grounded ranges -> ZERO undisclosed saturation overflow!
col_expr   <- circlize::colorRamp2(c(0.0, 3.0, 6.0, 9.0, 12.0), PAL_7N_DIV)
col_methyl <- circlize::colorRamp2(c(-0.6, -0.3, 0.0, 0.3, 0.6), PAL_7N_DIV)
col_amp    <- circlize::colorRamp2(c(0.0, 0.2, 0.4, 0.6, 0.8), PAL_7N_DIV)
col_del    <- circlize::colorRamp2(c(0.0, 0.15, 0.30, 0.45, 0.60), PAL_7N_DIV)

ha_chk <- rowAnnotation(
  Checkpoint = gene_meta$checkpoint_type,
  col = list(Checkpoint = c("Inhibitory" = "#111111", "Stimulatory" = "#E69F00")),
  show_annotation_name = FALSE,
  show_legend = FALSE,
  simple_anno_size = unit(1.9, "mm")
)

make_top_mbds <- function() {
  HeatmapAnnotation(
    MBDS = c("Low", "High"),
    col = list(MBDS = c("Low" = "#2B6A99", "High" = "#E56B24")),
    show_annotation_name = FALSE,
    show_legend = FALSE,
    simple_anno_size = unit(2.1, "mm")
  )
}

make_bot_key <- function(fill_hex) {
  HeatmapAnnotation(
    Key = anno_block(gp = gpar(fill = fill_hex, col = INK_BLACK, lwd = 0.75)),
    show_annotation_name = FALSE,
    height = unit(2.5, "mm")
  )
}

# Locked cell aspect 1.21 matching independent 400-DPI original anchor (2.54 x 2.10 mm = 1.210)
cw <- unit(2.54, "mm")
ch <- unit(2.10, "mm")
row_cat <- gene_meta$category

ht_expr <- Heatmap(
  m_expr, name = "mRNA_Expr", col = col_expr, na_col = "#DCDCDC",
  cluster_rows = FALSE, cluster_columns = FALSE,
  row_split = row_cat, row_gap = unit(1.1, "mm"),
  row_title_rot = 0, row_title_gp = gpar(fontsize = 6.2, col = INK_BLACK, fontfamily = FONT_FAMILY),
  row_names_side = "left", row_names_gp = gpar(fontsize = 4.8, col = INK_BLACK, fontfamily = FONT_FAMILY),
  show_column_names = FALSE, show_heatmap_legend = FALSE,
  left_annotation = ha_chk,
  top_annotation = make_top_mbds(),
  bottom_annotation = make_bot_key(PAL_7N_TRACK_KEYS["expr"]),
  rect_gp = gpar(col = "#D4D4D4", lwd = 0.25),
  width = 2 * cw, height = nrow(m_expr) * ch
)

ht_meth <- Heatmap(
  m_methyl, name = "Expr_Methyl", col = col_methyl, na_col = "#DCDCDC",
  cluster_rows = FALSE, cluster_columns = FALSE,
  show_row_names = FALSE, show_column_names = FALSE, show_heatmap_legend = FALSE,
  top_annotation = make_top_mbds(),
  bottom_annotation = make_bot_key(PAL_7N_TRACK_KEYS["methyl"]),
  rect_gp = gpar(col = "#D4D4D4", lwd = 0.25),
  width = 2 * cw, height = nrow(m_methyl) * ch
)

ht_amp <- Heatmap(
  m_amp, name = "Amp_Freq", col = col_amp, na_col = "#DCDCDC",
  cluster_rows = FALSE, cluster_columns = FALSE,
  show_row_names = FALSE, show_column_names = FALSE, show_heatmap_legend = FALSE,
  top_annotation = make_top_mbds(),
  bottom_annotation = make_bot_key(PAL_7N_TRACK_KEYS["amp"]),
  rect_gp = gpar(col = "#D4D4D4", lwd = 0.25),
  width = 2 * cw, height = nrow(m_amp) * ch
)

ht_del <- Heatmap(
  m_del, name = "Del_Freq", col = col_del, na_col = "#DCDCDC",
  cluster_rows = FALSE, cluster_columns = FALSE,
  show_row_names = FALSE, show_column_names = FALSE, show_heatmap_legend = FALSE,
  top_annotation = make_top_mbds(),
  bottom_annotation = make_bot_key(PAL_7N_TRACK_KEYS["del"]),
  rect_gp = gpar(col = "#D4D4D4", lwd = 0.25),
  width = 2 * cw, height = nrow(m_del) * ch
)

ht_list <- ht_expr + ht_meth + ht_amp + ht_del

draw_boxed_colorbar <- function(x_c, y_c, w_mm, h_mm, bg_hex, title_txt, col_fun, ticks_num, rng) {
  pushViewport(viewport(x = unit(x_c, "mm"), y = unit(y_c, "mm"),
                        width = unit(w_mm, "mm"), height = unit(h_mm, "mm")))
  grid.rect(gp = gpar(fill = bg_hex, col = INK_BLACK, lwd = 0.75))
  grid.text(title_txt, x = unit(1.2, "mm"), y = unit(h_mm - 1.5, "mm"),
            just = c("left", "top"),
            gp = gpar(fontsize = 5.4, fontface = "bold", col = INK_BLACK, fontfamily = FONT_FAMILY, lineheight = 0.95))
  # Continuous gradient raster bar (top = high, bottom = low matching original Fig 7N)
  n_grad <- 80L
  vals <- seq(rng[2], rng[1], length.out = n_grad)
  bar_x <- 3.2
  bar_w <- 3.4
  bar_y0 <- 1.8
  bar_h  <- h_mm - 7.8
  grid.raster(matrix(col_fun(vals), ncol = 1),
              x = unit(bar_x, "mm"), y = unit(bar_y0 + 0.5 * bar_h, "mm"),
              width = unit(bar_w, "mm"), height = unit(bar_h, "mm"), interpolate = TRUE)
  grid.rect(x = unit(bar_x, "mm"), y = unit(bar_y0 + 0.5 * bar_h, "mm"),
            width = unit(bar_w, "mm"), height = unit(bar_h, "mm"),
            gp = gpar(fill = NA, col = "#444444", lwd = 0.35))
  for (tv in ticks_num) {
    frac <- (tv - rng[1]) / (rng[2] - rng[1])
    yt <- bar_y0 + frac * bar_h
    grid.lines(x = unit(c(bar_x + 0.5 * bar_w, bar_x + 0.5 * bar_w + 0.8), "mm"),
               y = unit(c(yt, yt), "mm"), gp = gpar(col = INK_BLACK, lwd = 0.4))
    grid.text(fmt_minus(as.character(tv)), x = unit(bar_x + 0.5 * bar_w + 1.3, "mm"), y = unit(yt, "mm"),
              just = c("left", "center"),
              gp = gpar(fontsize = 5.0, col = INK_BLACK, fontfamily = FONT_FAMILY))
  }
  popViewport()
}

draw_fn <- function() {
  # Left viewport: 51-gene 4-track ComplexHeatmap + bottom colored track keys
  pushViewport(viewport(x = 0.37, y = 0.50, width = 0.74, height = 0.98))
  draw(ht_list, ht_gap = unit(1.2, "mm"), padding = unit(c(2, 1, 2, 1), "mm"), newpage = FALSE)
  popViewport()

  # Right legend column (exact original Fig 7N order & 4 colored boxed colorbars + explicit ICOSLG NA key)
  x_leg <- 69.8  # mm on 80.77 mm wide panel
  w_box <- 17.6  # mm

  # 1. MBDS level
  grid.text("MBDS level", x = unit(x_leg - 0.5 * w_box, "mm"), y = unit(130.5, "mm"), just = c("left", "top"),
            gp = gpar(fontsize = 5.8, fontface = "bold", col = INK_BLACK, fontfamily = FONT_FAMILY))
  grid.rect(x = unit(x_leg - 0.5 * w_box + 1.4, "mm"), y = unit(125.8, "mm"), width = unit(2.6, "mm"), height = unit(2.6, "mm"),
            gp = gpar(fill = "#2B6A99", col = NA))
  grid.text("Low", x = unit(x_leg - 0.5 * w_box + 3.4, "mm"), y = unit(125.8, "mm"), just = c("left", "center"),
            gp = gpar(fontsize = 5.3, col = INK_BLACK, fontfamily = FONT_FAMILY))
  grid.rect(x = unit(x_leg - 0.5 * w_box + 1.4, "mm"), y = unit(122.4, "mm"), width = unit(2.6, "mm"), height = unit(2.6, "mm"),
            gp = gpar(fill = "#E56B24", col = NA))
  grid.text("High", x = unit(x_leg - 0.5 * w_box + 3.4, "mm"), y = unit(122.4, "mm"), just = c("left", "center"),
            gp = gpar(fontsize = 5.3, col = INK_BLACK, fontfamily = FONT_FAMILY))

  # 2. Immune checkpoint + Missing (NA 0 probes for ICOSLG)
  grid.text("Immune\ncheckpoint", x = unit(x_leg - 0.5 * w_box, "mm"), y = unit(118.2, "mm"), just = c("left", "top"),
            gp = gpar(fontsize = 5.8, fontface = "bold", col = INK_BLACK, fontfamily = FONT_FAMILY, lineheight = 0.95))
  grid.rect(x = unit(x_leg - 0.5 * w_box + 1.4, "mm"), y = unit(111.0, "mm"), width = unit(2.6, "mm"), height = unit(2.6, "mm"),
            gp = gpar(fill = "#111111", col = NA))
  grid.text("Inhibitory", x = unit(x_leg - 0.5 * w_box + 3.4, "mm"), y = unit(111.0, "mm"), just = c("left", "center"),
            gp = gpar(fontsize = 5.2, col = INK_BLACK, fontfamily = FONT_FAMILY))
  grid.rect(x = unit(x_leg - 0.5 * w_box + 1.4, "mm"), y = unit(107.6, "mm"), width = unit(2.6, "mm"), height = unit(2.6, "mm"),
            gp = gpar(fill = "#E69F00", col = NA))
  grid.text("Stimulatory", x = unit(x_leg - 0.5 * w_box + 3.4, "mm"), y = unit(107.6, "mm"), just = c("left", "center"),
            gp = gpar(fontsize = 5.2, col = INK_BLACK, fontfamily = FONT_FAMILY))
  grid.rect(x = unit(x_leg - 0.5 * w_box + 1.4, "mm"), y = unit(104.0, "mm"), width = unit(2.6, "mm"), height = unit(2.6, "mm"),
            gp = gpar(fill = "#DCDCDC", col = "#555555", lwd = 0.45))
  grid.text("NA (0 probes)", x = unit(x_leg - 0.5 * w_box + 3.4, "mm"), y = unit(104.0, "mm"), just = c("left", "center"),
            gp = gpar(fontsize = 4.9, col = INK_BLACK, fontfamily = FONT_FAMILY))

  # 3-6. Four colored boxed colorbar cards matching original Fig 7N bottom keys
  h_box <- 21.8
  draw_boxed_colorbar(x_leg, 89.0, w_box, h_box, PAL_7N_LEG_BG["expr"],
                      "mRNA\nExpr", col_expr, c(0, 4, 8, 12), c(0, 12))
  draw_boxed_colorbar(x_leg, 65.2, w_box, h_box, PAL_7N_LEG_BG["methyl"],
                      "Expr\nvs. Methyl", col_methyl, c(-0.6, 0, 0.6), c(-0.6, 0.6))
  draw_boxed_colorbar(x_leg, 41.4, w_box, h_box, PAL_7N_LEG_BG["amp"],
                      "Amp\nFreq", col_amp, c(0, 0.4, 0.8), c(0, 0.8))
  draw_boxed_colorbar(x_leg, 17.6, w_box, h_box, PAL_7N_LEG_BG["del"],
                      "Del\nFreq", col_del, c(0, 0.3, 0.6), c(0, 0.6))
}

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig07", "fig07_N.pdf"), 3.18, 5.36, draw_fn = draw_fn)
