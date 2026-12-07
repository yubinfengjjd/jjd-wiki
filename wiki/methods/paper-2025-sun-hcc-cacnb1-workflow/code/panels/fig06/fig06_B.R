# src/panels/fig06/fig06_B.R — Turquoise (MBDS+) MM vs GS continuous filled KDE contours + precomputed OLS line
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave2.R"))

suppressPackageStartupMessages(library(grid))

mm   <- read.delim(file.path(PAPER_ROOT, "data_small", "fig06_wgcna_brown_blue_mm_gs.tsv"), check.names = FALSE)
kde  <- read.delim(file.path(PAPER_ROOT, "data_small", "fig06bc_mm_gs_kde_grid.tsv"), check.names = FALSE)
ols  <- read.delim(file.path(PAPER_ROOT, "data_small", "fig06bc_mm_gs_ols_line.tsv"), check.names = FALSE)

n_g     <- sum(mm$module == "turquoise")
kde_sub <- kde[kde$module == "turquoise", , drop = FALSE]
ols_sub <- ols[ols$module == "turquoise", , drop = FALSE]

x_rng <- c(0.08, 0.80)
y_rng <- c(0.38, 1.02)

# Strictly precomputed KDE grid & OLS line (zero on-the-fly kde2d/OLS — Plan A strict decoupling)
kde_win <- kde_sub[kde_sub$gs >= x_rng[1] & kde_sub$gs <= x_rng[2] &
                   kde_sub$mm >= y_rng[1] & kde_sub$mm <= y_rng[2], , drop = FALSE]
ols_win <- ols_sub[ols_sub$gs >= 0.16 & ols_sub$gs <= 0.68 &
                   ols_sub$mm_fit >= y_rng[1] + 0.02 & ols_sub$mm_fit <= y_rng[2] - 0.06, , drop = FALSE]

zmax <- max(kde_win$density, na.rm = TRUE)
brks <- seq(zmax * 0.07, zmax * 1.01, length.out = 10)
pal_crimson <- colorRampPalette(c("#F9E2E0", "#E5B4AE", "#C96E67", "#9E2A25", "#7B1113"))(length(brks) - 1L)

p <- ggplot() +
  geom_contour_filled(data = kde_win, aes(x = gs, y = mm, z = density),
                      breaks = brks, show.legend = FALSE) +
  geom_contour(data = kde_win, aes(x = gs, y = mm, z = density),
               breaks = brks, colour = alpha("#7B1113", 0.22), linewidth = 0.20, show.legend = FALSE) +
  geom_line(data = ols_win, aes(x = gs, y = mm_fit), colour = "#8B0000", linewidth = 0.95) +
  annotate("text", x = x_rng[1] + 0.04 * diff(x_rng), y = y_rng[2] - 0.04 * diff(y_rng),
           label = sprintf("n = %d", n_g), hjust = 0, vjust = 1,
           size = 9.0 / ggplot2::.pt, colour = INK_BLACK) +
  scale_fill_manual(values = pal_crimson, guide = "none") +
  scale_x_continuous(limits = x_rng, breaks = pretty(x_rng, n = 4), labels = fmt_num_axis(1), expand = c(0.02, 0)) +
  scale_y_continuous(limits = y_rng, breaks = pretty(y_rng, n = 4), labels = fmt_num_axis(1), expand = c(0.02, 0)) +
  labs(x = "GS", y = "MM") +
  theme_sun_box() +
  theme(
    axis.title = element_text(size = 9.8, colour = INK_BLACK),
    axis.text  = element_text(size = 8.4, colour = INK_BLACK),
    plot.margin = margin(6, 6, 4, 10)
  )

draw_fn <- function() {
  gt <- ggplot2::ggplotGrob(p)
  p_idx <- which(gt$layout$name == "panel")
  gt$widths[gt$layout$l[p_idx[1]]]  <- grid::unit(114.0, "pt")
  gt$heights[gt$layout$t[p_idx[1]]] <- grid::unit(104.0, "pt")
  grid::grid.draw(gt)
}

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig06", "fig06_B.pdf"), 2.32, 2.04, draw_fn = draw_fn)
