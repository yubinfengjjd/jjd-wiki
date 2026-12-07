# src/panels/fig08/fig08_G.R — CACNB1 expression vs MBDS scatter + precomputed OLS 95% CI (zero on-the-fly lm)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave3.R"))

suppressPackageStartupMessages(library(grid))

pts <- read.delim(file.path(PAPER_ROOT, "data_small", "fig08g_cacnb1_mbds_points.tsv"), check.names = FALSE)
ols <- read.delim(file.path(PAPER_ROOT, "data_small", "fig08g_cacnb1_mbds_ols.tsv"), check.names = FALSE)

r_v <- ols$pearson_r[1]
p_v <- ols$p_value[1]
stat_lbl <- fmt_minus(sprintf("r = %.3f\np = %.2e", r_v, p_v))

y_rng <- range(pts$cacnb1_expr, na.rm = TRUE)
x_rng <- range(pts$mbds_score, na.rm = TRUE)

p <- ggplot(pts, aes(x = mbds_score, y = cacnb1_expr)) +
  geom_point(colour = "#F26419", size = 1.35, alpha = 0.85, shape = 16) +
  geom_ribbon(data = ols, aes(x = mbds_score, ymin = ci_low, ymax = ci_high),
              inherit.aes = FALSE, fill = "#F7A459", alpha = 0.34, colour = NA) +
  geom_line(data = ols, aes(x = mbds_score, y = fit),
            inherit.aes = FALSE, colour = "#D94E0F", linewidth = 0.90) +
  annotate("text", x = x_rng[2], y = y_rng[1] - 0.14 * diff(y_rng), label = stat_lbl,
           hjust = 1.02, vjust = 0, size = 7.6 / ggplot2::.pt, colour = INK_BLACK, lineheight = 1.12) +
  scale_x_continuous(labels = fmt_num_axis(1)) +
  scale_y_continuous(labels = fmt_num_axis(), expand = expansion(mult = c(0.18, 0.06))) +
  labs(x = "MBDS score", y = "Expression of CACNB1") +
  theme_sun_classic() +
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

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig08", "fig08_G.pdf"), 2.17, 2.98, draw_fn = draw_fn)
