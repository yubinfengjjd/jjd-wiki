# Atomic Panel Script: SFig 6C — 8 in-house Visium slices 4-color TLS overlay (CD8A, CD79A, CD19, CD3E) [T3 R2]
# Native pkg: Seurat + ggplot2 + cowplot (L2)
# Unified cross-slice absolute scale across all 8 in-house slices (visium_inhouse/{CAA..LND}.rds, bypassing corrupted visium_rctd/LNB).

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

slices_8 <- c("CAA", "CAB", "CAC", "CAD", "LNA", "LNB", "LNC", "LND")
genes_4  <- c("CD8A", "CD79A", "CD19", "CD3E")
pals_4   <- list(
  CD8A  = c("#FADBD8", "#D73027"),
  CD79A = c("#D5F5E3", "#238B45"),
  CD19  = c("#D6EAF8", "#1F78B4"),
  CD3E  = c("#EBDEF0", "#762A83")
)

# Pass 1: extract lightweight (sx, sy, 4 genes) per slice & compute pooled cross-slice positive q98 upper bounds
slice_data <- lapply(slices_8, function(sid) {
  v <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "visium_inhouse", sprintf("%s.rds", sid)))
  coords <- GetTissueCoordinates(v)
  if (all(c("x", "y") %in% colnames(coords))) {
    cx <- coords$y; cy <- -coords$x
  } else {
    cx <- coords[[2]]; cy <- -coords[[1]]
  }
  bc <- rownames(coords)
  mat <- GetAssayData(v, assay = "Spatial", layer = "data")
  gmat <- sapply(genes_4, function(g) {
    if (g %in% rownames(mat)) as.numeric(mat[g, bc]) else rep(0, length(bc))
  })
  rm(v, mat); gc(FALSE)
  list(sx = as.numeric(cx), sy = as.numeric(cy), gmat = gmat)
})
names(slice_data) <- slices_8

vmax_4 <- sapply(genes_4, function(g) {
  all_v <- unlist(lapply(slice_data, function(sd) sd$gmat[, g]), use.names = FALSE)
  qg <- as.numeric(quantile(all_v[all_v > 0], 0.98, na.rm = TRUE))
  if (is.na(qg) || qg <= 0) qg <- 1.0
  ceiling(max(qg, 1.0) * 10) / 10
})

col_fns <- lapply(genes_4, function(g) scales::col_numeric(pals_4[[g]], domain = c(0, 1)))
names(col_fns) <- genes_4

# Pass 2: render all 8 slices on the EXACT shared cross-slice absolute scale [0, vmax_4[g]]
tiles <- lapply(slices_8, function(sid) {
  sd <- slice_data[[sid]]
  sc_mat <- sapply(genes_4, function(g) pmin(sd$gmat[, g] / vmax_4[g], 1))
  mx_val <- apply(sc_mat, 1, max)
  mx_idx <- apply(sc_mat, 1, which.max)
  cols <- rep("#E5E5E5", nrow(sc_mat))
  for (gi in seq_along(genes_4)) {
    g <- genes_4[gi]
    sel <- which(mx_val > 0 & mx_idx == gi)
    if (length(sel) > 0) cols[sel] <- col_fns[[g]](mx_val[sel])
  }

  d <- data.frame(sx = sd$sx, sy = sd$sy, col = cols, sig = mx_val, stringsAsFactors = FALSE)
  d <- d[order(d$sig), ]
  mx_span <- max(diff(range(d$sx)), diff(range(d$sy))) * 1.06
  cx_m <- mean(range(d$sx)); cy_m <- mean(range(d$sy))
  ggplot(d, aes(sx, sy, colour = col)) +
    geom_point(size = 0.24, shape = 16, stroke = 0) +
    scale_colour_identity() +
    coord_fixed(xlim = cx_m + c(-0.5, 0.5) * mx_span, ylim = cy_m + c(-0.5, 0.5) * mx_span, expand = FALSE) +
    theme_void() +
    theme(
      panel.border = element_rect(colour = "#AAAAAA", fill = NA, linewidth = 0.45),
      plot.margin = margin(2, 2, 2, 2)
    )
})

p_grid <- plot_grid(plotlist = tiles, ncol = 4, nrow = 2)

# Iron Law 8B 4D: 4 sleek slim vertical gradient strips (~8pt wide, ~4.2:1 aspect) matching 400-DPI original SFig 6C 1:1
make_mini_vbar <- function(g) {
  vmax <- vmax_4[g]
  df_b <- data.frame(x = 1.0, y = seq(0, vmax, length.out = 60))
  tk_df <- data.frame(y = c(0, vmax), lbl = sprintf("%.1f", c(0, vmax)))
  ggplot(df_b, aes(x, y, fill = y)) +
    geom_tile(width = 0.62) +
    annotate("rect", xmin = 0.69, xmax = 1.31, ymin = 0, ymax = vmax, fill = NA, colour = "#222222", linewidth = 0.42) +
    geom_text(data = tk_df, aes(x = 1.56, y = y, label = lbl), inherit.aes = FALSE,
              hjust = 0, size = 1.95, colour = "#111111") +
    scale_fill_gradient(low = pals_4[[g]][1], high = pals_4[[g]][2]) +
    labs(title = g) +
    coord_cartesian(xlim = c(0.50, 4.40), ylim = c(-0.06 * vmax, 1.06 * vmax), clip = "off") +
    theme_void() +
    theme(
      legend.position = "none",
      plot.title = element_text(hjust = 0, size = 6.6, colour = "#111111", margin = margin(b = 1)),
      plot.margin = margin(1, 4, 1, 4)
    )
}

# Iron Law 8B: restrain 4 stacked slim colorbars to ~0.87x 2x4 spatial matrix height (strictly <= 0.95x, vertically centered!)
bar_list <- lapply(genes_4, make_mini_vbar)
p_leg <- plot_grid(
  NULL, bar_list[[1]], bar_list[[2]], bar_list[[3]], bar_list[[4]], NULL,
  ncol = 1, rel_heights = c(0.08, 0.21, 0.21, 0.21, 0.21, 0.08)
)
p_all <- plot_grid(p_grid, p_leg, ncol = 2, rel_widths = c(0.87, 0.13))
save_panel_outputs(plot_obj = p_all, fig_id = "sfig06", panel_id = "C", width_in = 6.35, height_in = 3.18)
cat(sprintf("[DONE] sfig06_C (unified global q98 scales: %s)\n",
            paste(sprintf("%s=%.1f", names(vmax_4), vmax_4), collapse = ", ")))
