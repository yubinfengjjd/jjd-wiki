# src/panels/fig08/fig08_F.R — TCGA-LIHC druggable gene correlation volcano highlighting CACNB1 (locked with 8H)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave3.R"))

suppressPackageStartupMessages(library(grid))

ts <- read.delim(file.path(PAPER_ROOT, "01_analysis", "cadd", "fig8efghi_target_screen.tsv"), check.names = FALSE)
is_true <- function(v) tolower(as.character(v)) == "true"
dg <- ts[is_true(ts$in_dgidb_druggable) & is.finite(ts$pearson_r_tcga_expr), , drop = FALSE]
# Exact frozen p_value_tcga_expr across all 4,279 DGIdb druggable genes (0 zeros; min p = 6.22e-60)
dg$neglogp <- -log10(dg$p_value_tcga_expr)
dg$is_hit <- is_true(dg$passes_tcga_expr_r_gt_05_p005)

cac <- dg[dg$gene == "CACNB1", , drop = FALSE]

p <- ggplot(dg, aes(x = pearson_r_tcga_expr, y = neglogp)) +
  geom_vline(xintercept = 0.5, linetype = "dashed", colour = INK_BLACK, linewidth = 0.55) +
  geom_point(data = dg[!dg$is_hit, ], colour = "#CCCCCC", size = 0.85, alpha = 0.70, shape = 16) +
  geom_point(data = dg[dg$is_hit & dg$gene != "CACNB1", ], colour = "#F7A459", size = 1.15, alpha = 0.80, shape = 16) +
  geom_point(data = cac, colour = "#F26419", size = 3.2, shape = 16) +
  annotate("segment", x = -0.05, y = cac$neglogp + 12, xend = cac$pearson_r_tcga_expr - 0.06, yend = cac$neglogp + 1.5,
           colour = INK_BLACK, linewidth = 0.65,
           arrow = grid::arrow(length = unit(4.0, "pt"), type = "closed")) +
  annotate("text", x = -0.08, y = cac$neglogp + 13, label = "CACNB1",
           hjust = 1, vjust = 0.5, fontface = "bold", size = 7.8 / ggplot2::.pt, colour = INK_BLACK) +
  scale_x_continuous(limits = c(-1.0, 1.0), breaks = seq(-1.0, 1.0, 0.5), labels = fmt_num_axis(1)) +
  scale_y_continuous(labels = fmt_num_axis(), expand = expansion(mult = c(0.03, 0.12))) +
  labs(x = "Correlation coefficient", y = expression(-log[10]*p*"-"*value)) +
  theme_sun_box() +
  theme(
    axis.title = element_text(size = 8.4, colour = INK_BLACK),
    axis.text  = element_text(size = 7.4, colour = INK_BLACK),
    plot.margin = margin(14, 6, 4, 12)
  )

draw_fn <- function() {
  gt <- ggplot2::ggplotGrob(p)
  p_idx <- which(gt$layout$name == "panel")
  gt$widths[gt$layout$l[p_idx[1]]]  <- grid::unit(106.0, "pt")
  gt$heights[gt$layout$t[p_idx[1]]] <- grid::unit(154.0, "pt")
  grid::grid.draw(gt)
}

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig08", "fig08_F.pdf"), 2.11, 2.98, draw_fn = draw_fn)
