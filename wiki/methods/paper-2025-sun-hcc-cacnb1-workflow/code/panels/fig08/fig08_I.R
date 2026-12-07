# src/panels/fig08/fig08_I.R — DepMap 22 HCC CACNB1 CERES vs MBDS + precomputed OLS 95% CI (honest p=0.089)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave3.R"))

suppressPackageStartupMessages(library(grid))

pts <- read.delim(file.path(PAPER_ROOT, "01_analysis", "cadd", "depmap", "depmap_21q1_hcc_celllines.tsv"), check.names = FALSE)
ols <- read.delim(file.path(PAPER_ROOT, "data_small", "fig08i_ceres_mbds_ols.tsv"), check.names = FALSE)

r_v <- ols$pearson_r[1]
p_v <- ols$p_value[1]
stat_lbl <- fmt_minus(sprintf("r = %.3f\np = %.3f", r_v, p_v))

x_rng <- range(pts$MBDS_ssGSEA, na.rm = TRUE)
y_min <- min(c(pts$CACNB1_CERES, ols$ci_low), na.rm = TRUE)

p <- ggplot(pts, aes(x = MBDS_ssGSEA, y = CACNB1_CERES)) +
  geom_hline(yintercept = 0, linetype = "dashed", colour = "#E3342F", linewidth = 0.65) +
  geom_ribbon(data = ols, aes(x = mbds_score, ymin = ci_low, ymax = ci_high),
              inherit.aes = FALSE, fill = "#B5B2F0", alpha = 0.42, colour = NA) +
  geom_line(data = ols, aes(x = mbds_score, y = fit),
            inherit.aes = FALSE, colour = "#2B45E6", linewidth = 0.90) +
  geom_point(colour = "#2B45E6", size = 1.95, alpha = 0.92, shape = 16) +
  annotate("text", x = x_rng[1], y = y_min - 0.14 * abs(y_min), label = stat_lbl,
           hjust = 0, vjust = 0, size = 7.6 / ggplot2::.pt, colour = INK_BLACK, lineheight = 1.12) +
  scale_x_continuous(labels = fmt_num_axis(2)) +
  scale_y_continuous(limits = c(y_min - 0.18 * abs(y_min), 0.04),
                     breaks = seq(-0.4, 0.0, 0.1), labels = fmt_num_axis(1)) +
  labs(x = "MBDS score", y = "CERES of CACNB1") +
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

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig08", "fig08_I.pdf"), 2.17, 2.98, draw_fn = draw_fn)
