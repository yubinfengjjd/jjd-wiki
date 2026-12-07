# src/panels/fig01/fig01_M.R — Dual-cluster 2D filled KDE contour (Notch signaling vs ECM assembly)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))

suppressPackageStartupMessages(library(MASS))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig01_fibrosis_features.tsv"), check.names = FALSE)
cc <- read.delim(file.path(PAPER_ROOT, "data_small", "fig01_notch_ecm_corr.tsv"), check.names = FALSE)

d1 <- df[df$cluster == "MBC1", , drop = FALSE]
d2 <- df[df$cluster == "MBC2", , drop = FALSE]
r1 <- cc$r[cc$cluster == "MBC1"][1]; p1 <- cc$p_value[cc$cluster == "MBC1"][1]
r2 <- cc$r[cc$cluster == "MBC2"][1]; p2 <- cc$p_value[cc$cluster == "MBC2"][1]

xr <- quantile(df$Notch_signaling, c(0.01, 0.99), na.rm = TRUE)
yr <- quantile(df$ECM_assembly, c(0.01, 0.99), na.rm = TRUE)
x_lim <- c(min(-2.1, xr[1] - 0.35), max(2.2, xr[2] + 0.35))
y_lim <- c(min(-2.1, yr[1] - 0.35), max(2.2, yr[2] + 0.35))

# Deterministic 2D KDE on 84x84 grid, emitting sparse vector tiles ONLY for contour support
# (zero background tiles under top-left / bottom-right correlation text blocks)
n_grid <- 84L
n_bins <- 10L
k1 <- MASS::kde2d(d1$Notch_signaling, d1$ECM_assembly, n = n_grid, lims = c(x_lim, y_lim))
k2 <- MASS::kde2d(d2$Notch_signaling, d2$ECM_assembly, n = n_grid, lims = c(x_lim, y_lim))

z1 <- k1$z / max(k1$z, na.rm = TRUE)
z2 <- k2$z / max(k2$z, na.rm = TRUE)
b1 <- pmin(floor(z1 * n_bins), n_bins)
b2 <- pmin(floor(z2 * n_bins), n_bins)

ramp1 <- grDevices::colorRamp(c("#D9E9C6", "#5E8E2A"))(seq(0, 1, length.out = n_bins)) / 255
ramp2 <- grDevices::colorRamp(c("#FAD3CF", "#E32622"))(seq(0, 1, length.out = n_bins)) / 255
alphas <- seq(0.26, 0.92, length.out = n_bins)

grid_df <- expand.grid(ix = seq_len(n_grid), iy = seq_len(n_grid))
grid_df$x  <- k1$x[grid_df$ix]
grid_df$y  <- k1$y[grid_df$iy]
grid_df$b1 <- as.integer(b1[cbind(grid_df$ix, grid_df$iy)])
grid_df$b2 <- as.integer(b2[cbind(grid_df$ix, grid_df$iy)])
grid_df <- grid_df[grid_df$b1 >= 1L | grid_df$b2 >= 1L, , drop = FALSE]

# Exact alpha compositing of MBC1 over MBC2 over white background per active contour tile
r_col <- rep(1.0, nrow(grid_df))
g_col <- rep(1.0, nrow(grid_df))
b_col <- rep(1.0, nrow(grid_df))
m2 <- grid_df$b2 >= 1L
if (any(m2)) {
  a2 <- alphas[grid_df$b2[m2]]
  r_col[m2] <- a2 * ramp2[grid_df$b2[m2], 1] + (1 - a2) * r_col[m2]
  g_col[m2] <- a2 * ramp2[grid_df$b2[m2], 2] + (1 - a2) * g_col[m2]
  b_col[m2] <- a2 * ramp2[grid_df$b2[m2], 3] + (1 - a2) * b_col[m2]
}
m1 <- grid_df$b1 >= 1L
if (any(m1)) {
  a1 <- alphas[grid_df$b1[m1]]
  r_col[m1] <- a1 * ramp1[grid_df$b1[m1], 1] + (1 - a1) * r_col[m1]
  g_col[m1] <- a1 * ramp1[grid_df$b1[m1], 2] + (1 - a1) * g_col[m1]
  b_col[m1] <- a1 * ramp1[grid_df$b1[m1], 3] + (1 - a1) * b_col[m1]
}
grid_df$hex <- grDevices::rgb(r_col, g_col, b_col)
dx <- diff(k1$x[1:2]) * 1.04
dy <- diff(k1$y[1:2]) * 1.04

p <- ggplot(grid_df, aes(x = x, y = y, fill = hex)) +
  geom_tile(width = dx, height = dy, colour = NA) +
  scale_fill_identity() +
  annotate("text", x = x_lim[1] + 0.04 * diff(x_lim), y = y_lim[2] - 0.04 * diff(y_lim),
           label = "MBC1", colour = "#5E8E2A", fontface = "bold", hjust = 0, vjust = 1, size = 8.4 / ggplot2::.pt) +
  annotate("text", x = x_lim[1] + 0.04 * diff(x_lim), y = y_lim[2] - 0.14 * diff(y_lim),
           label = sprintf("r = %.3f\n%s", r1, fmt_p_display(p1)),
           colour = INK_BLACK, fontface = "bold", hjust = 0, vjust = 1, size = 7.8 / ggplot2::.pt, lineheight = 1.12) +
  annotate("text", x = x_lim[2] - 0.04 * diff(x_lim), y = y_lim[1] + 0.24 * diff(y_lim),
           label = "MBC2", colour = "#DB123C", fontface = "bold", hjust = 1, vjust = 1, size = 8.4 / ggplot2::.pt) +
  annotate("text", x = x_lim[2] - 0.04 * diff(x_lim), y = y_lim[1] + 0.14 * diff(y_lim),
           label = sprintf("r = %.3f\n%s", r2, fmt_p_display(p2)),
           colour = INK_BLACK, fontface = "bold", hjust = 1, vjust = 1, size = 7.8 / ggplot2::.pt, lineheight = 1.12) +
  scale_x_continuous(labels = fmt_num_axis()) +
  scale_y_continuous(labels = fmt_num_axis()) +
  coord_cartesian(xlim = x_lim, ylim = y_lim, expand = FALSE) +
  labs(x = "Notch signaling", y = "ECM assembly") +
  theme_sun_box() +
  theme(plot.margin = margin(6, 5, 4, 5))

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig01", "fig01_M.pdf"), 2.28, 2.45)
