# Atomic Panel Script: SFig 3A — All 8 in-house Visium slices x 3 Fib markers (COL1A1, COL1A2, DCN) [Iron Law 8A]
# Native pkg: Seurat + ggplot2 + cowplot (L2); strict 24/24 identical square frames via symmetric square_pad_coord + dedicated top headers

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

slices_left  <- c("CAA", "CAB", "CAC", "CAD")
slices_right <- c("LNA", "LNB", "LNC", "LND")
genes_3a     <- c("COL1A1", "COL1A2", "DCN")

make_slice_row <- function(sid, row_label) {
  v <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "visium_inhouse", sprintf("%s.rds", sid)))
  coords <- GetTissueCoordinates(v)
  if (all(c("x", "y") %in% colnames(coords))) {
    cx <- coords$y; cy <- -coords$x
  } else {
    cx <- coords[[2]]; cy <- -coords[[1]]
  }
  base_df <- data.frame(barcode = rownames(coords), sx = as.numeric(cx), sy = as.numeric(cy), stringsAsFactors = FALSE)
  mat_expr <- GetAssayData(v, assay = "Spatial", layer = "data")
  rm(v); gc(FALSE)

  sq_coord <- square_pad_coord(base_df$sx, base_df$sy, pad_mult = 1.07)

  tiles <- lapply(seq_along(genes_3a), function(gi) {
    g <- genes_3a[gi]
    vals <- if (g %in% rownames(mat_expr)) as.numeric(mat_expr[g, base_df$barcode]) else rep(0, nrow(base_df))
    ql <- as.numeric(quantile(vals, 0.02, na.rm = TRUE))
    qh <- as.numeric(quantile(vals, 0.98, na.rm = TRUE))
    if (is.na(qh) || qh <= ql) { ql <- 0; qh <- max(vals, 1) }
    sc <- pmin(pmax((vals - ql) / (qh - ql), 0), 1)
    d <- data.frame(sx = base_df$sx, sy = base_df$sy, val = sc)
    ggplot(d, aes(sx, sy, colour = val)) +
      geom_point(size = 0.25, shape = 16, stroke = 0) +
      scale_colour_gradientn(colours = PAL_SPECTRAL_REV, limits = c(0, 1)) +
      sq_coord +
      theme_void() +
      theme(
        legend.position = "none",
        panel.border = element_rect(colour = "#111111", fill = NA, linewidth = 0.55),
        plot.margin = margin(2, 2, 2, 2)
      )
  })

  p_lbl <- ggplot() +
    annotate("text", x = 0.5, y = 0.5, label = row_label, angle = 90, size = 3.2, colour = "#111111") +
    theme_void()

  plot_grid(p_lbl, tiles[[1]], tiles[[2]], tiles[[3]], ncol = 4, rel_widths = c(0.14, 1, 1, 1))
}

make_gene_hdr <- function() {
  hdrs <- lapply(genes_3a, function(g) {
    ggplot() +
      annotate("text", x = 0.5, y = 0.35, label = g, size = 3.4, colour = "#111111") +
      coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
      theme_void() +
      theme(plot.margin = margin(0, 2, 0, 2))
  })
  plot_grid(NULL, hdrs[[1]], hdrs[[2]], hdrs[[3]], ncol = 4, rel_widths = c(0.14, 1, 1, 1))
}

rows_L <- lapply(seq_along(slices_left), function(i) make_slice_row(slices_left[i], sprintf("Sample%d", i)))
rows_R <- lapply(seq_along(slices_right), function(i) make_slice_row(slices_right[i], sprintf("Sample%d", i + 4)))

# Identical rel_heights = c(1,1,1,1) for all 4 rows under dedicated header => 24/24 frames 0.00% deviation!
col_L <- plot_grid(make_gene_hdr(), rows_L[[1]], rows_L[[2]], rows_L[[3]], rows_L[[4]],
                   ncol = 1, rel_heights = c(0.055, 0.23625, 0.23625, 0.23625, 0.23625))
col_R <- plot_grid(make_gene_hdr(), rows_R[[1]], rows_R[[2]], rows_R[[3]], rows_R[[4]],
                   ncol = 1, rel_heights = c(0.055, 0.23625, 0.23625, 0.23625, 0.23625))

bar_df <- data.frame(x = seq(0, 1, length.out = 100), y = 1)
p_bar <- ggplot(bar_df, aes(x, y, fill = x)) +
  geom_tile() +
  annotate("rect", xmin = 0, xmax = 1, ymin = 0.5, ymax = 1.5, fill = NA, colour = "#111111", linewidth = 0.55) +
  scale_fill_gradientn(colours = PAL_SPECTRAL_REV) +
  coord_cartesian(xlim = c(-5.2, 6.2), ylim = c(0.3, 1.7)) +
  theme_void() + theme(legend.position = "none")

p_body <- plot_grid(col_L, col_R, ncol = 2, rel_widths = c(1, 1))
p_all  <- plot_grid(p_bar, p_body, ncol = 1, rel_heights = c(0.036, 0.964))

save_panel_outputs(plot_obj = p_all, fig_id = "sfig03", panel_id = "A", width_in = 11.88, height_in = 7.82)
cat("[DONE] sfig03_A (Iron Law 8A: 24/24 identical square frames)\n")
