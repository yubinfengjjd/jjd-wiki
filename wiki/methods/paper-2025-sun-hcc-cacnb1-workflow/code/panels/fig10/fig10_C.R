# src/panels/fig10/fig10_C.R — Pan-cancer 32 solid tumors (all 9,676 patients) MBDS vs EMT scatter
# Consumes pre-frozen OLS (fig10c_pancancer_ols.tsv) + pre-frozen marginal densities
# (fig10c_pancancer_marginal_density.tsv) — ZERO on-the-fly lm/geom_smooth/geom_density!
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave4.R"))

suppressPackageStartupMessages(library(grid))

pts <- read.delim(file.path(PAPER_ROOT, "data_small", "fig10_pancancer_32cancers_mbds_emt.tsv"), check.names = FALSE)
ols <- read.delim(file.path(PAPER_ROOT, "data_small", "fig10c_pancancer_ols.tsv"), check.names = FALSE)
md  <- read.delim(file.path(PAPER_ROOT, "data_small", "fig10c_pancancer_marginal_density.tsv"), check.names = FALSE)

cancers <- sort(unique(pts$cancer_type))
pts$cancer_type <- factor(pts$cancer_type, levels = cancers)

r_val <- ols$pearson_r[1]
stat_lbl <- fmt_minus(sprintf("R = %.2f, p < 1e-300", r_val))

# Pre-frozen marginal density polygons (Plan A pure geom_polygon, zero geom_density)
dx <- md[md$axis == "mbds_score", , drop = FALSE]
dx <- dx[order(dx$coord), , drop = FALSE]
poly_x <- data.frame(
  x = c(dx$coord[1], dx$coord, dx$coord[nrow(dx)]),
  y = c(0, dx$density, 0)
)

dy <- md[md$axis == "emt_score", , drop = FALSE]
dy <- dy[order(dy$coord), , drop = FALSE]
poly_y <- data.frame(
  x = c(0, dy$density, 0),
  y = c(dy$coord[1], dy$coord, dy$coord[nrow(dy)])
)

xlim_c <- c(-1.02, 0.72)
ylim_c <- c(0.00, 1.08)

p_main <- ggplot(pts, aes(x = mbds_score, y = emt_score, colour = cancer_type)) +
  geom_point(size = 0.42, alpha = 0.45, shape = 16, show.legend = FALSE) +
  geom_ribbon(data = ols, aes(x = mbds_score, ymin = ci_low, ymax = ci_high),
              inherit.aes = FALSE, fill = "#90B4FA", alpha = 0.35, colour = NA) +
  geom_line(data = ols, aes(x = mbds_score, y = fit),
            inherit.aes = FALSE, colour = COL_10_OLS, linewidth = 1.15) +
  annotate("text", x = -0.96, y = 1.04, label = stat_lbl,
           hjust = 0, vjust = 1, fontface = "italic", size = 8.0 / ggplot2::.pt, colour = INK_BLACK) +
  scale_colour_manual(values = PAL_TCGA32, guide = "none") +
  scale_x_continuous(limits = xlim_c, breaks = c(-1.0, -0.5, 0.0, 0.5), labels = fmt_num_axis(1), expand = c(0, 0)) +
  scale_y_continuous(limits = ylim_c, breaks = c(0.0, 0.25, 0.50, 0.75, 1.00), labels = fmt_num_axis(2), expand = c(0, 0)) +
  labs(x = "MBDS", y = "EMT") +
  theme_sun_classic() +
  theme(
    axis.line    = element_blank(),
    panel.border = element_blank(),
    panel.background = element_blank(),
    axis.title   = element_text(size = 9.8, colour = INK_BLACK),
    axis.text    = element_text(size = 8.4, colour = INK_BLACK),
    plot.margin  = margin(2, 2, 4, 8)
  )

p_top <- ggplot(poly_x, aes(x = x, y = y)) +
  geom_polygon(fill = "#D4C2EB", colour = "#6C4A9E", linewidth = 0.40, alpha = 0.75) +
  scale_x_continuous(limits = xlim_c, expand = c(0, 0)) +
  scale_y_continuous(expand = c(0, 0)) +
  theme_void() +
  theme(plot.margin = margin(6, 2, 0, 8))

p_right <- ggplot(poly_y, aes(x = x, y = y)) +
  geom_polygon(fill = "#D4C2EB", colour = "#6C4A9E", linewidth = 0.40, alpha = 0.75) +
  scale_x_continuous(expand = c(0, 0)) +
  scale_y_continuous(limits = ylim_c, expand = c(0, 0)) +
  theme_void() +
  theme(plot.margin = margin(2, 4, 4, 0))

gt_m <- ggplot2::ggplotGrob(p_main)
gt_t <- ggplot2::ggplotGrob(p_top)
gt_r <- ggplot2::ggplotGrob(p_right)

im <- which(gt_m$layout$name == "panel")[1]
gt_m$widths[gt_m$layout$l[im]]  <- grid::unit(152.0, "pt")
gt_m$heights[gt_m$layout$t[im]] <- grid::unit(186.0, "pt")

it <- which(gt_t$layout$name == "panel")[1]
gt_t$widths[gt_t$layout$l[it]]  <- grid::unit(152.0, "pt")
gt_t$heights[gt_t$layout$t[it]] <- grid::unit(18.0, "pt")

ir <- which(gt_r$layout$name == "panel")[1]
gt_r$widths[gt_r$layout$l[ir]]  <- grid::unit(18.0, "pt")
gt_r$heights[gt_r$layout$t[ir]] <- grid::unit(186.0, "pt")

# Compute exact left margin of gt_m panel so top marginal aligns to exact pixel
m_left_w <- sum(gt_m$widths[seq_len(gt_m$layout$l[im] - 1L)])
m_bot_h  <- sum(gt_m$heights[(gt_m$layout$t[im] + 1L):length(gt_m$heights)])

draw_fn <- function() {
  # Canvas: 4.58 x 3.68 in = 329.76 x 264.96 pt
  x_box0 <- unit(42.0, "pt")
  y_box0 <- unit(34.0, "pt")

  pushViewport(viewport(
    x = x_box0 - m_left_w + 0.5 * sum(gt_m$widths),
    y = y_box0 - m_bot_h + 0.5 * sum(gt_m$heights),
    width = sum(gt_m$widths), height = sum(gt_m$heights)
  ))
  grid.draw(gt_m)
  popViewport()

  # Draw crisp 4-edge closed scatter box via perimeter segments (avoids interior rect bbox overlap)
  bx0 <- x_box0
  bx1 <- x_box0 + unit(152.0, "pt")
  by0 <- y_box0
  by1 <- y_box0 + unit(186.0, "pt")
  gp_box <- gpar(col = INK_BLACK, lwd = 0.80, lineend = "square")
  grid.segments(x0 = bx0, y0 = by0, x1 = bx1, y1 = by0, gp = gp_box)
  grid.segments(x0 = bx0, y0 = by1, x1 = bx1, y1 = by1, gp = gp_box)
  grid.segments(x0 = bx0, y0 = by0, x1 = bx0, y1 = by1, gp = gp_box)
  grid.segments(x0 = bx1, y0 = by0, x1 = bx1, y1 = by1, gp = gp_box)

  # Top marginal density strip directly aligned above scatter box
  pushViewport(viewport(
    x = x_box0 + unit(76.0, "pt"),
    y = y_box0 + unit(186.0 + 11.5, "pt"),
    width = unit(152.0, "pt"), height = unit(18.0, "pt")
  ))
  grid.draw(gt_t$grobs[[which(gt_t$layout$name == "panel")[1]]])
  popViewport()

  # Right marginal density strip directly aligned beside scatter box
  pushViewport(viewport(
    x = x_box0 + unit(152.0 + 11.0, "pt"),
    y = y_box0 + unit(93.0, "pt"),
    width = unit(18.0, "pt"), height = unit(186.0, "pt")
  ))
  grid.draw(gt_r$grobs[[which(gt_r$layout$name == "panel")[1]]])
  popViewport()

  # Right 2-column x 16-row 32-cancer legend (ACC..LUAD left, LUSC..UVM right)
  # Dot diameter calibrated to ~4.3% of 152pt scatter box width (orig 4.2%-4.4% +/- 20%)
  ys <- seq(244.0, 26.0, length.out = 16)
  for (i in 1:16) {
    c1 <- cancers[i]
    grid.points(x = unit(221.5, "pt"), y = unit(ys[i], "pt"), pch = 16, size = unit(8.8, "pt"),
                gp = gpar(col = PAL_TCGA32[c1]))
    grid.text(c1, x = unit(228.5, "pt"), y = unit(ys[i], "pt"), just = c("left", "center"),
              gp = gpar(fontsize = 7.0, col = INK_BLACK, fontfamily = FONT_FAMILY))
    c2 <- cancers[i + 16L]
    grid.points(x = unit(276.5, "pt"), y = unit(ys[i], "pt"), pch = 16, size = unit(8.8, "pt"),
                gp = gpar(col = PAL_TCGA32[c2]))
    grid.text(c2, x = unit(283.5, "pt"), y = unit(ys[i], "pt"), just = c("left", "center"),
              gp = gpar(fontsize = 7.0, col = INK_BLACK, fontfamily = FONT_FAMILY))
  }
}

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig10", "fig10_C.pdf"), 4.58, 3.68, draw_fn = draw_fn)
