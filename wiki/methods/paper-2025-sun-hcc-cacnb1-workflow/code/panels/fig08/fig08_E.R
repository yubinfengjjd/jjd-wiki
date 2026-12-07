# src/panels/fig08/fig08_E.R — Two-step druggable target screening Venn diagram (honest DGIdb counts)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave3.R"))

suppressPackageStartupMessages(library(ggforce))

ts <- read.delim(file.path(PAPER_ROOT, "01_analysis", "cadd", "fig8efghi_target_screen.tsv"), check.names = FALSE)
is_true <- function(v) tolower(as.character(v)) == "true"
dg <- ts[is_true(ts$in_dgidb_druggable), , drop = FALSE]
n_pos  <- sum(is_true(dg$passes_tcga_expr_r_gt_05_p005), na.rm = TRUE)
n_neg  <- sum(is_true(dg$passes_ceres_r_lt_neg05_p005), na.rm = TRUE)
n_both <- sum(is_true(dg$passes_fig8e_two_step_dgidb), na.rm = TRUE)

circ_df <- data.frame(
  x0 = c(0, 0),
  y0 = c(0.56, -0.56),
  r  = c(0.84, 0.84),
  grp = factor(c("top", "bot"), levels = c("top", "bot"))
)

# White intersection lens polygon (exact intersection of circles centered at (0, +/-0.56), r=0.84)
th_top <- seq(-pi / 2 - acos(0.56 / 0.84), -pi / 2 + acos(0.56 / 0.84), length.out = 80)
th_bot <- seq( pi / 2 - acos(0.56 / 0.84),  pi / 2 + acos(0.56 / 0.84), length.out = 80)
lens_df <- data.frame(
  x = c(0.84 * cos(th_top), 0.84 * cos(th_bot)),
  y = c(0.56 + 0.84 * sin(th_top), -0.56 + 0.84 * sin(th_bot))
)

p <- ggplot() +
  ggforce::geom_circle(data = circ_df, aes(x0 = x0, y0 = y0, r = r, fill = grp),
                       colour = INK_BLACK, linewidth = 0.90, alpha = 0.88, show.legend = FALSE) +
  geom_polygon(data = lens_df, aes(x = x, y = y), fill = "white", colour = INK_BLACK, linewidth = 0.85) +
  annotate("text", x = 0, y = 1.66, label = "HCC tumor samples", size = 8.0 / ggplot2::.pt, colour = INK_BLACK) +
  annotate("text", x = 0, y = -1.66, label = "HCC cell lines", size = 8.0 / ggplot2::.pt, colour = INK_BLACK) +
  annotate("text", x = 0, y = 0.72, label = sprintf("Pos cor\n(MBDS, expr)\nn = %d", n_pos),
           size = 7.0 / ggplot2::.pt, fontface = "bold", colour = INK_BLACK, lineheight = 1.05) +
  annotate("text", x = 0, y = -0.72, label = sprintf("Neg cor\n(MBDS, CERES)\nn = %d", n_neg),
           size = 7.0 / ggplot2::.pt, fontface = "bold", colour = INK_BLACK, lineheight = 1.05) +
  annotate("text", x = 0, y = 0.0, label = sprintf("Strict |r|>0.5:\nn = %d", n_both),
           size = 6.2 / ggplot2::.pt, fontface = "bold", colour = INK_BLACK, lineheight = 1.02) +
  scale_fill_manual(values = c(top = "#F3B36A", bot = "#B5B2F0"), guide = "none") +
  coord_equal(xlim = c(-1.05, 1.05), ylim = c(-1.90, 1.90), clip = "off") +
  theme_void() +
  theme(plot.margin = margin(14, 4, 8, 4))

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig08", "fig08_E.pdf"), 1.74, 2.98)
