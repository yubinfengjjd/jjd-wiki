# src/panels/fig06/fig06_D.R — Turquoise (positive-MBDS) module Top 10 GO BP bar chart (gtable-locked width with 6E)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave2.R"))

suppressPackageStartupMessages(library(grid))

go <- read.delim(file.path(PAPER_ROOT, "data_small", "fig06_go_brown_blue.tsv"), check.names = FALSE)
sub <- go[go$module == "turquoise", , drop = FALSE]
sub <- sub[order(sub$qvalue, -sub$neg_log10_q), , drop = FALSE]
top10 <- head(sub, 10)
top10$Description <- factor(top10$Description, levels = rev(top10$Description))

xmax <- ceiling(max(top10$neg_log10_q) / 10) * 10
if (xmax < 50) xmax <- 50

p <- ggplot(top10, aes(x = neg_log10_q, y = Description, fill = neg_log10_q)) +
  geom_col(width = 0.72, colour = NA) +
  scale_fill_gradientn(
    colours = PAL_GO_POS,
    name = NULL,
    breaks = c(15, 25, 35),
    guide = guide_colorbar(
      barwidth = unit(10, "pt"),
      barheight = unit(46, "pt"),
      ticks = FALSE,
      frame.colour = NA
    )
  ) +
  scale_x_continuous(limits = c(0, xmax), breaks = seq(0, xmax, by = 10),
                     labels = fmt_num_axis(), expand = c(0, 0)) +
  labs(title = "Turquoise module", x = expression(-log[10]*q), y = NULL) +
  theme_sun_classic() +
  theme(
    plot.title   = element_text(size = 10.6, colour = INK_BLACK, hjust = 0.15, margin = margin(b = 4)),
    axis.title.x = element_text(size = 10.0, colour = INK_BLACK, margin = margin(t = 2)),
    axis.text.x  = element_text(size = 8.4, colour = INK_BLACK),
    axis.text.y  = element_text(size = 8.0, colour = INK_BLACK),
    axis.ticks.y = element_blank(),
    legend.position = c(0.82, 0.34),
    legend.background = element_rect(fill = alpha("white", 0.85), colour = NA),
    legend.text = element_text(size = 8.0, colour = INK_BLACK),
    plot.margin = margin(8, 10, 4, 6)
  )

draw_fn <- function() {
  gt <- ggplot2::ggplotGrob(p)
  p_idx <- which(gt$layout$name == "panel")
  # Lock exact y-axis label column width AND bar-panel width identically across 6D & 6E (0.00% drift)
  gt$widths[gt$layout$l[p_idx[1]] - 1L] <- grid::unit(214.0, "pt")
  gt$widths[gt$layout$l[p_idx[1]]]      <- grid::unit(132.0, "pt")
  grid::grid.draw(gt)
}

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig06", "fig06_D.pdf"), 5.16, 2.80, draw_fn = draw_fn)
