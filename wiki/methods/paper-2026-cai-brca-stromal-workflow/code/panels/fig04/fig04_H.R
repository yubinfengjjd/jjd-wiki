# Atomic Panel Script: Fig 4H — EC Diffusion Map dual Stalk-like (red) & Tip-like (blue) overlay
# Native pkg: destiny + Seurat + ggplot2 (L2)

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

srt <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "seurat_ec_unbiased.rds"))
dm_tab <- read.delim(file.path(PAPER_ROOT, "runs", "fig04_ec_bv_diffusion.tsv"), check.names = FALSE)
meta <- srt@meta.data
meta$cell_id <- rownames(meta)
df <- inner_join(dm_tab, meta[, c("cell_id", "Stalk_like_Score", "Tip_like_Score")], by = "cell_id")

scale01 <- function(v) {
  q10 <- quantile(v, 0.10, na.rm = TRUE); q98 <- quantile(v, 0.98, na.rm = TRUE)
  pmin(pmax((v - q10) / max(q98 - q10, 1e-6), 0), 1)
}
df$s_sc <- scale01(df$Stalk_like_Score)
df$t_sc <- scale01(df$Tip_like_Score)

blend2 <- function(s, t) {
  bg <- col2rgb("#E0E0E0")[, 1]
  if (s >= t) {
    fg <- col2rgb("#D73027")[, 1]
    a <- pmax(pmin((s - 0.25) / 0.75, 1), 0)
  } else {
    fg <- col2rgb("#4575B4")[, 1]
    a <- pmax(pmin((t - 0.25) / 0.75, 1), 0)
  }
  v <- round(bg * (1 - a) + fg * a)
  rgb(v[1], v[2], v[3], maxColorValue = 255)
}
df$hex <- mapply(blend2, df$s_sc, df$t_sc)
df$ord <- pmax(df$s_sc, df$t_sc)
df <- df[order(df$ord), ]

p_main <- ggplot(df, aes(DC1, DC2, colour = hex)) +
  geom_point(size = 0.88, alpha = 0.92, stroke = 0) +
  scale_colour_identity() +
  theme_void() +
  theme(plot.margin = margin(4, 2, 4, 2))

make_vbar <- function(title_txt, hi_col, vals) {
  rng <- round(quantile(vals, c(0.10, 0.98), na.rm = TRUE), 1)
  d <- data.frame(y = seq(0, 1, length.out = 50), x = 1)
  ggplot(d, aes(x, y, fill = y)) +
    geom_tile() +
    annotate("rect", xmin = 0.5, xmax = 1.5, ymin = 0, ymax = 1, fill = NA, colour = "#333333", linewidth = 0.4) +
    annotate("text", x = 1.75, y = 0.95, label = fmt_minus(sprintf("%.1f", rng[2])), hjust = 0, size = 2.5, colour = "#111111") +
    annotate("text", x = 1.75, y = 0.50, label = fmt_minus(sprintf("%.1f", mean(rng))), hjust = 0, size = 2.5, colour = "#111111") +
    annotate("text", x = 1.75, y = 0.05, label = fmt_minus(sprintf("%.1f", rng[1])), hjust = 0, size = 2.5, colour = "#111111") +
    scale_fill_gradient(low = "#E5E5E5", high = hi_col) +
    labs(title = title_txt) +
    coord_cartesian(xlim = c(0.4, 3.6), ylim = c(-0.05, 1.05), clip = "off") +
    theme_void() +
    theme(
      plot.title = element_text(hjust = 0, size = 7.6, colour = "#111111", margin = margin(b = 2)),
      legend.position = "none",
      plot.margin = margin(2, 2, 2, 2)
    )
}

b1 <- make_vbar("Stalk-like score", "#D73027", df$Stalk_like_Score)
b2 <- make_vbar("Tip-like score",   "#4575B4", df$Tip_like_Score)
# Iron Law 8B: restrain stacked dual colorbars to ~0.78x data-body height, vertically centered
bars <- plot_grid(NULL, b1, NULL, b2, NULL, ncol = 1, rel_heights = c(0.11, 0.36, 0.06, 0.36, 0.11))

p_all <- plot_grid(p_main, bars, ncol = 2, rel_widths = c(0.74, 0.26))
save_panel_outputs(plot_obj = p_all, fig_id = "fig04", panel_id = "H", width_in = 3.20, height_in = 3.05)
cat("[DONE] fig04_H\n")
