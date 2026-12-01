# Atomic Panel Script: Fig 6H — Dual-color spatial co-expression of CCL14 (red) & CCR1 (blue) on LNA [Iron Law 8A/8B]
# Native pkg: Seurat + ggplot2 (L2); strict square spatial frame + restrained dual vertical colorbars (<= 0.85x frame height, centered!)

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

suppressPackageStartupMessages({
  library(Seurat)
  library(cowplot)
})

v <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "visium_rctd", "seurat_visium_LNA.rds"))
coords <- GetTissueCoordinates(v)
if (all(c("x", "y") %in% colnames(coords))) {
  cx <- coords$y; cy <- -coords$x
} else {
  cx <- coords[[2]]; cy <- -coords[[1]]
}
expr <- GetAssayData(v, assay = "Spatial", layer = "data")
bc <- rownames(coords)
v_ccl14 <- if ("CCL14" %in% rownames(expr)) as.numeric(expr["CCL14", bc]) else rep(0, length(bc))
v_ccr1  <- if ("CCR1"  %in% rownames(expr)) as.numeric(expr["CCR1",  bc]) else rep(0, length(bc))

q1 <- max(quantile(v_ccl14[v_ccl14 > 0], 0.98, na.rm = TRUE), 1)
q2 <- max(quantile(v_ccr1[v_ccr1 > 0],   0.98, na.rm = TRUE), 1)
s1 <- pmin(v_ccl14 / q1, 1)
s2 <- pmin(v_ccr1  / q2, 1)

blend_rb <- function(r, b) {
  bg <- col2rgb("#EAEAEA")[, 1]
  if (r == 0 && b == 0) return("#EAEAEA")
  if (r >= b) {
    fg <- col2rgb("#D7191C")[, 1]; t <- r
  } else {
    fg <- col2rgb("#2C7BB6")[, 1]; t <- b
  }
  v <- round(bg * (1 - t) + fg * t)
  rgb(v[1], v[2], v[3], maxColorValue = 255)
}

df <- data.frame(sx = as.numeric(cx), sy = as.numeric(cy),
                 hex = mapply(blend_rb, s1, s2),
                 ord = pmax(s1, s2), stringsAsFactors = FALSE)
df <- df[order(df$ord), ]

# Iron Law 8A: crisp square frame matching LNA centered with coord_fixed(1)
p_map <- ggplot(df, aes(sx, sy, colour = hex)) +
  geom_point(size = 0.44, shape = 16, stroke = 0) +
  scale_colour_identity() +
  square_pad_coord(df$sx, df$sy, pad_mult = 1.07) +
  labs(title = paste0("CCL14", MINUS_SIGN, "CCR1")) +
  theme_void() +
  theme(
    plot.title = element_text(hjust = 0.5, size = 8.8, colour = "#111111", margin = margin(b = 3)),
    panel.border = element_rect(colour = "#888888", fill = NA, linewidth = 0.55),
    plot.margin = margin(2, 2, 2, 2)
  )

# Iron Law 8B 4D: sleek narrow vertical bars (~6.8pt wide, ~4.2:1 aspect) whose combined height is ~0.80x spatial frame height!
make_bar <- function(lbl, hi_col, mx_val) {
  d <- data.frame(y = seq(0, 1, length.out = 50), x = 1)
  ggplot(d, aes(x, y, fill = y)) +
    geom_tile(width = 0.56) +
    annotate("rect", xmin = 0.72, xmax = 1.28, ymin = 0, ymax = 1, fill = NA, colour = "#222222", linewidth = 0.4) +
    annotate("text", x = 1.54, y = 0.94, label = sprintf("%.1f", mx_val), hjust = 0, size = 2.05, colour = "#111111") +
    annotate("text", x = 1.54, y = 0.06, label = "0.0", hjust = 0, size = 2.05, colour = "#111111") +
    scale_fill_gradient(low = "#EAEAEA", high = hi_col) +
    labs(title = lbl) +
    coord_cartesian(xlim = c(0.45, 3.6), ylim = c(-0.04, 1.04), clip = "off") +
    theme_void() +
    theme(
      plot.title = element_text(hjust = 0, size = 6.6, fontface = "bold", colour = "#111111", margin = margin(b = 1)),
      legend.position = "none",
      plot.margin = margin(0.5, 2, 0.5, 2)
    )
}

# Panel height = 3.28 in (236 pt); square p_map frame ~ 104x104 pt centered vertically around mid-panel (~66..170 pt).
# Place both stacked bars strictly within 35% of panel height (~82 pt total -> ~0.79x body_H, vertically aligned with frame!).
bars <- plot_grid(
  NULL,
  make_bar("CCL14", "#D7191C", q1),
  NULL,
  make_bar("CCR1",  "#2C7BB6", q2),
  NULL,
  ncol = 1, rel_heights = c(0.34, 0.165, 0.025, 0.165, 0.305)
)

p_all <- plot_grid(p_map, bars, ncol = 2, rel_widths = c(0.71, 0.29))
save_panel_outputs(plot_obj = p_all, fig_id = "fig06", panel_id = "H", width_in = 2.12, height_in = 3.28)
cat("[DONE] fig06_H (Iron Law 8A/8B: square frame + restrained dual colorbars <=0.85x frame height)\n")
