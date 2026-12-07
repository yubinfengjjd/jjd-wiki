# src/panels/fig06/fig06_A.R — Precomputed WGCNA ME dendrogram + native ComplexHeatmap 1x6 MBDS strip (aspect 0.448 ~ orig 0.440)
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

segs   <- read.delim(file.path(PAPER_ROOT, "data_small", "fig06a_me_dendrogram_segments.tsv"), check.names = FALSE)
leaves <- read.delim(file.path(PAPER_ROOT, "data_small", "fig06a_me_dendrogram_leaves.tsv"), check.names = FALSE)
mt     <- read.delim(file.path(PAPER_ROOT, "data_small", "fig06_wgcna_module_trait.tsv"), check.names = FALSE)

leaves <- leaves[order(leaves$leaf_index), , drop = FALSE]
mod_order <- leaves$module
n_mod <- nrow(leaves)
mt_ord <- mt[match(mod_order, mt$module), , drop = FALSE]

h_max <- max(leaves$max_height, na.rm = TRUE) * 1.06
h_min <- 0
col_fun <- circlize::colorRamp2(seq(-0.80, 0.80, length.out = length(PAL_WGCNA_COR)), PAL_WGCNA_COR)

fmt_rp <- function(r, p) {
  r_s <- fmt_minus(sprintf("%.2f", r))
  p_s <- if (p < 0.001) gsub("e-0?", "e-", sprintf("%.1e", p)) else sprintf("%.2f", p)
  paste0(r_s, "(", fmt_minus(p_s), ")")
}

# Build 1 x 6 matrix for TRUE native ComplexHeatmap::Heatmap() (exact aspect 11.2 / 25.0 = 0.448 vs orig 0.440)
mat_cor <- matrix(pmax(-0.80, pmin(0.80, mt_ord$cor_mbds)), nrow = 1, ncol = n_mod)
rownames(mat_cor) <- "MBDS"
colnames(mat_cor) <- mod_order
cell_labels <- mapply(fmt_rp, mt_ord$cor_mbds, mt_ord$p_value)

cell_w_mm <- 11.2
cell_h_mm <- 25.0
total_w_mm <- n_mod * cell_w_mm

ht <- ComplexHeatmap::Heatmap(
  mat_cor,
  name = "MBDS",
  col = col_fun,
  cluster_rows = FALSE,
  cluster_columns = FALSE,
  show_row_names = FALSE,
  show_column_names = FALSE,
  show_heatmap_legend = FALSE,
  rect_gp = gpar(col = INK_BLACK, lwd = 0.85),
  width  = unit(total_w_mm, "mm"),
  height = unit(cell_h_mm, "mm"),
  cell_fun = function(j, i, x, y, width, height, fill) {
    grid.text(cell_labels[j], x = x, y = y, rot = 90,
              gp = gpar(fontsize = 7.1, col = INK_BLACK, fontfamily = FONT_FAMILY))
  }
)

draw_fn <- function() {
  # Canvas: 5.10 x 3.55 in = 129.54 x 90.17 mm
  # Center 1x6 ComplexHeatmap cleanly so dotted leaders align to sub-0.1mm
  x0_mm <- 32.0
  x_hm_center <- x0_mm + 0.5 * total_w_mm
  y_hm_bot <- 10.5
  y_hm_top <- y_hm_bot + cell_h_mm
  y_hm_mid <- y_hm_bot + 0.5 * cell_h_mm

  y_den_bot <- 47.0
  y_den_top <- 85.5

  x_center_mm <- function(k) x0_mm + (k - 0.5) * cell_w_mm
  y_den_mm    <- function(h) y_den_bot + (h - h_min) / (h_max - h_min) * (y_den_top - y_den_bot)

  # 1) Height y-axis on left
  ticks <- pretty(c(0, max(leaves$max_height, na.rm = TRUE)), n = 5)
  ticks <- ticks[ticks >= 0 & ticks <= h_max]
  x_ax_mm <- 22.0
  grid.lines(
    x = unit(c(x_ax_mm, x_ax_mm), "mm"),
    y = unit(c(y_den_mm(min(ticks)), y_den_mm(max(ticks))), "mm"),
    gp = gpar(col = INK_BLACK, lwd = 0.85)
  )
  for (tk in ticks) {
    yt <- y_den_mm(tk)
    grid.lines(x = unit(c(x_ax_mm - 1.5, x_ax_mm), "mm"), y = unit(c(yt, yt), "mm"),
               gp = gpar(col = INK_BLACK, lwd = 0.75))
    grid.text(fmt_minus(sprintf("%.1f", tk)), x = unit(x_ax_mm - 2.3, "mm"), y = unit(yt, "mm"),
              just = c("right", "center"), gp = gpar(fontsize = 8.4, col = INK_BLACK, fontfamily = FONT_FAMILY))
  }
  grid.text("Height", x = unit(10.5, "mm"), y = unit(0.5 * (y_den_bot + y_den_top), "mm"),
            rot = 90, gp = gpar(fontsize = 10.0, col = INK_BLACK, fontfamily = FONT_FAMILY))

  # 2) Precomputed dendrogram segments (zero on-the-fly hclust)
  for (i in seq_len(nrow(segs))) {
    grid.lines(
      x = unit(c(x_center_mm(segs$x[i]), x_center_mm(segs$xend[i])), "mm"),
      y = unit(c(y_den_mm(segs$y[i]),    y_den_mm(segs$yend[i])), "mm"),
      gp = gpar(col = INK_BLACK, lwd = 0.85)
    )
  }

  # 3) Vertical module names + dotted vertical leaders down to ComplexHeatmap cell centers
  for (k in seq_len(n_mod)) {
    nm  <- mod_order[k]
    xk  <- x_center_mm(k)
    ylb <- y_den_mm(leaves$hang_y[k]) - 1.3
    grid.text(nm, x = unit(xk, "mm"), y = unit(ylb, "mm"),
              rot = 90, just = c("right", "center"),
              gp = gpar(fontsize = 8.8, col = INK_BLACK, fontfamily = FONT_FAMILY))
    txt_len_mm <- nchar(nm) * 1.56 + 1.8
    y_dot_top  <- max(y_hm_top + 1.0, ylb - txt_len_mm)
    grid.lines(
      x = unit(c(xk, xk), "mm"),
      y = unit(c(y_hm_top, y_dot_top), "mm"),
      gp = gpar(col = INK_BLACK, lwd = 0.75, lty = "dotted")
    )
  }

  # 4) Native ComplexHeatmap::Heatmap() 1x6 MBDS trait strip (exact 11.2 x 25.0 mm cells, aspect 0.448)
  grid.text("MBDS", x = unit(x0_mm - 2.6, "mm"), y = unit(y_hm_mid, "mm"),
            just = c("right", "center"), gp = gpar(fontsize = 9.6, col = INK_BLACK, fontfamily = FONT_FAMILY))
  pushViewport(viewport(x = unit(x_hm_center, "mm"), y = unit(y_hm_mid, "mm"),
                        width = unit(total_w_mm + 2.0, "mm"), height = unit(cell_h_mm + 2.0, "mm")))
  ComplexHeatmap::draw(ht, newpage = FALSE, padding = unit(c(0, 0, 0, 0), "mm"))
  popViewport()

  # 5) Uncrossed downward arrows from turquoise (k=2 -> 6B center) and yellow (k=6 -> 6C center)
  k_pos <- which(mod_order == "turquoise")
  k_neg <- which(mod_order == "yellow")
  draw_elbow_arrow <- function(x_from, x_to, y_top, y_bot) {
    y_mid <- 0.52 * (y_top + y_bot)
    if (abs(x_from - x_to) < 2.0) {
      grid.lines(
        x = unit(c(x_from, x_from), "mm"),
        y = unit(c(y_top, y_bot), "mm"),
        arrow = arrow(length = unit(2.5, "mm"), type = "closed"),
        gp = gpar(col = INK_BLACK, fill = INK_BLACK, lwd = 1.15)
      )
    } else {
      grid.lines(
        x = unit(c(x_from, x_from, x_to), "mm"),
        y = unit(c(y_top, y_mid, y_mid), "mm"),
        gp = gpar(col = INK_BLACK, lwd = 1.15)
      )
      grid.lines(
        x = unit(c(x_to, x_to), "mm"),
        y = unit(c(y_mid, y_bot), "mm"),
        arrow = arrow(length = unit(2.5, "mm"), type = "closed"),
        gp = gpar(col = INK_BLACK, fill = INK_BLACK, lwd = 1.15)
      )
    }
  }
  draw_elbow_arrow(x_center_mm(k_pos), 36.5, y_hm_bot, 1.5)
  draw_elbow_arrow(x_center_mm(k_neg), 98.5, y_hm_bot, 1.5)
}

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig06", "fig06_A.pdf"), 5.10, 3.55, draw_fn = draw_fn)
