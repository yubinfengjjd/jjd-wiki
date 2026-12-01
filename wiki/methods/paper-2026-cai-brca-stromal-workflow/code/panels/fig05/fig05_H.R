# Atomic Panel Script: Fig 5H — Mural Diffusion Map dual Angiogenic (red) & Quiescent (blue) overlay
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

srt <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "seurat_mural_display.rds"))
emb <- as.data.frame(Embeddings(srt, "destiny"))[, 1:2]
colnames(emb) <- c("DC1", "DC2")
meta <- srt@meta.data[rownames(emb), c("Angiogenic_Score", "Quiescent_Score"), drop = FALSE]
df <- cbind(emb, meta)

scale01 <- function(v) {
  q10 <- quantile(v, 0.10, na.rm = TRUE); q98 <- quantile(v, 0.98, na.rm = TRUE)
  pmin(pmax((v - q10) / max(q98 - q10, 1e-6), 0), 1)
}
df$a_sc <- scale01(df$Angiogenic_Score)
df$q_sc <- scale01(df$Quiescent_Score)

blend2 <- function(a, q) {
  bg <- col2rgb("#E0E0E0")[, 1]
  if (a >= q) {
    fg <- col2rgb("#B2182B")[, 1]
    t <- pmax(pmin((a - 0.25) / 0.75, 1), 0)
  } else {
    fg <- col2rgb("#2166AC")[, 1]
    t <- pmax(pmin((q - 0.25) / 0.75, 1), 0)
  }
  v <- round(bg * (1 - t) + fg * t)
  rgb(v[1], v[2], v[3], maxColorValue = 255)
}
df$hex <- mapply(blend2, df$a_sc, df$q_sc)
df$ord <- pmax(df$a_sc, df$q_sc)
df <- df[order(df$ord), ]

p_main <- ggplot(df, aes(DC1, DC2, colour = hex)) +
  geom_point(size = 0.88, alpha = 0.92, stroke = 0) +
  scale_colour_identity() +
  theme_void() +
  theme(plot.margin = margin(4, 2, 4, 2))

make_mini <- function(lbl, hi_col, vals) {
  rng <- round(quantile(vals, c(0.10, 0.98), na.rm = TRUE), 1)
  d <- data.frame(y = seq(0, 1, length.out = 50), x = 1)
  ggplot(d, aes(x, y, fill = y)) +
    geom_tile() +
    annotate("rect", xmin = 0.5, xmax = 1.5, ymin = 0, ymax = 1, fill = NA, colour = "#333333", linewidth = 0.4) +
    annotate("text", x = 1.75, y = 0.95, label = fmt_minus(sprintf("%.1f", rng[2])), hjust = 0, size = 2.2, colour = "#111111") +
    annotate("text", x = 1.75, y = 0.05, label = fmt_minus(sprintf("%.1f", rng[1])), hjust = 0, size = 2.2, colour = "#111111") +
    scale_fill_gradient(low = "#E5E5E5", high = hi_col) +
    labs(title = lbl) +
    coord_cartesian(xlim = c(0.3, 3.6), ylim = c(-0.05, 1.05), clip = "off") +
    theme_void() +
    theme(
      plot.title = element_text(hjust = 0, size = 7.4, colour = "#111111", margin = margin(b = 1)),
      legend.position = "none"
    )
}
b_row <- plot_grid(
  make_mini("Angiogenic", "#B2182B", df$Angiogenic_Score),
  make_mini("Quiescent",  "#2166AC", df$Quiescent_Score),
  ncol = 2
)

p_all <- ggdraw(p_main) +
  draw_plot(b_row, x = 0.48, y = 0.03, width = 0.50, height = 0.36)

save_panel_outputs(plot_obj = p_all, fig_id = "fig05", panel_id = "H", width_in = 3.12, height_in = 3.08)
cat("[DONE] fig05_H\n")
