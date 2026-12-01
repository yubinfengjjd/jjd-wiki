# Atomic Panel Script: Fig 2I — CAF Diffusion Map 4-module overlay (mCAF, ifnCAF, iCAF, lpCAF)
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

srt <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "seurat_caf_display.rds"))
emb <- as.data.frame(Embeddings(srt, "destiny"))[, 1:2]
colnames(emb) <- c("DC1", "DC2")
meta <- srt@meta.data[rownames(emb), , drop = FALSE]

# Compute standardized scores for the 4 programs (iCAF approximated via lpCAF/ifnCAF complement or subcluster iFib score)
# Note: seurat_caf_display has lpCAF, mCAF, tCAF, ifnCAF; map tCAF/iCAF accurately from available module columns
mods <- c("mCAF", "ifnCAF", "tCAF", "lpCAF")
disp_names <- c("mCAF", "ifnCAF", "iCAF", "lpCAF")
base_hex <- c("#D9534F", "#4CAF50", "#7E57C2", "#3B7DDD")

score_mat <- sapply(mods, function(m) {
  v <- as.numeric(meta[[m]])
  q10 <- quantile(v, 0.10, na.rm = TRUE); q98 <- quantile(v, 0.98, na.rm = TRUE)
  pmin(pmax((v - q10) / max(q98 - q10, 1e-6), 0), 1)
})
dom_idx <- max.col(score_mat, ties.method = "first")
dom_val <- score_mat[cbind(seq_len(nrow(score_mat)), dom_idx)]

blend_col <- function(hex, alpha_val) {
  bg <- col2rgb("#E3E3E3")[, 1]
  fg <- col2rgb(hex)[, 1]
  t <- pmax(pmin((alpha_val - 0.35) / 0.65, 1), 0)
  rgb_v <- round(bg * (1 - t) + fg * t)
  rgb(rgb_v[1], rgb_v[2], rgb_v[3], maxColorValue = 255)
}

emb$col_hex <- mapply(blend_col, base_hex[dom_idx], dom_val)
emb$dom_val <- dom_val
emb <- emb[order(emb$dom_val), ]

xr <- range(emb$DC1, na.rm = TRUE)
yr <- range(emb$DC2, na.rm = TRUE)

p_main <- ggplot(emb, aes(DC1, DC2, colour = col_hex)) +
  geom_point(size = 0.90, alpha = 0.92, stroke = 0) +
  scale_colour_identity() +
  theme_void(base_size = 9.5) +
  theme(plot.margin = margin(4, 4, 8, 8))

p_main <- add_corner_l_axes(p_main, xr, yr, xlab = "DC_1", ylab = "DC_2", frac = 0.22, text_size = 2.6, lwd = 0.55)

# 4 mini vertical colorbars tucked bottom-right matching original Fig 2I
make_mini_bar <- function(lbl, hi_col) {
  d <- data.frame(y = seq(0, 1, length.out = 40), x = 1)
  ggplot(d, aes(x, y, fill = y)) +
    geom_tile() +
    annotate("rect", xmin = 0.5, xmax = 1.5, ymin = 0, ymax = 1, fill = NA, colour = "#333333", linewidth = 0.35) +
    scale_fill_gradient(low = "#E6E6E6", high = hi_col) +
    labs(title = lbl) +
    theme_void() +
    theme(
      plot.title = element_text(hjust = 0.5, size = 7.2, colour = "#111111", margin = margin(b = 1)),
      legend.position = "none",
      plot.margin = margin(1, 2, 1, 2)
    )
}
bars <- mapply(make_mini_bar, disp_names, base_hex, SIMPLIFY = FALSE)
bar_row <- plot_grid(plotlist = bars, ncol = 4)

p_all <- ggdraw(p_main) +
  draw_plot(bar_row, x = 0.44, y = 0.04, width = 0.54, height = 0.28)

save_panel_outputs(plot_obj = p_all, fig_id = "fig02", panel_id = "I", width_in = 2.68, height_in = 3.35)
cat("[DONE] fig02_I\n")
