# Atomic Panel Script: Fig 6D — Surrogate TLS Slice 1 (LNA, rank #1 z4=1.846) 2x4 spatial grid
# Native pkg: Seurat + ggplot2 (L2); GC.B missing in public reference -> honest NA silhouette (zero fabrication!)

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

build_tls_2x4 <- function(slice_id) {
  v <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "visium_rctd", sprintf("seurat_visium_%s.rds", slice_id)))
  coords <- GetTissueCoordinates(v)
  if (all(c("x", "y") %in% colnames(coords))) {
    cx <- coords$y; cy <- -coords$x
  } else {
    cx <- coords[[2]]; cy <- -coords[[1]]
  }
  base_df <- data.frame(barcode = rownames(coords), sx = as.numeric(cx), sy = as.numeric(cy), stringsAsFactors = FALSE)
  meta <- v@meta.data[base_df$barcode, , drop = FALSE]
  expr <- GetAssayData(v, assay = "Spatial", layer = "data")

  make_tile_hdr <- function(title_txt, vals, is_na = FALSE) {
    bar_df <- data.frame(x = seq(0, 1, length.out = 60), y = 1)
    p_hdr <- ggplot(bar_df, aes(x, y, fill = x)) +
      geom_tile(alpha = if (is_na) 0.15 else 1) +
      scale_fill_gradientn(colours = PAL_SPECTRAL_REV) +
      annotate("text", x = -0.06, y = 1.0, label = title_txt, hjust = 1, size = 2.75, colour = "#111111") +
      annotate("text", x = 0, y = 1.85, label = if (is_na) "" else "Min", hjust = 0, size = 2.2, colour = "#111111") +
      annotate("text", x = 1, y = 1.85, label = if (is_na) "" else "Max", hjust = 1, size = 2.2, colour = "#111111") +
      coord_cartesian(xlim = c(-1.45, 1.05), ylim = c(0.4, 2.3), clip = "off") +
      theme_void() + theme(legend.position = "none", plot.margin = margin(1, 2, 0, 2))

    if (is_na) {
      p_map <- ggplot(base_df, aes(sx, sy)) +
        geom_point(colour = "#D8D8D8", size = 0.25, shape = 16) +
        annotate("text", x = mean(range(base_df$sx)), y = mean(range(base_df$sy)),
                 label = "NA", size = 4.2, fontface = "bold", colour = "#555555") +
        coord_fixed(expand = TRUE) + theme_void() + theme(plot.margin = margin(0, 2, 1, 2))
    } else {
      vals <- as.numeric(vals); vals[is.na(vals)] <- 0
      q99 <- as.numeric(quantile(vals, 0.99, na.rm = TRUE))
      mx <- if (q99 > 0) q99 else max(vals, 1e-6)
      d <- data.frame(sx = base_df$sx, sy = base_df$sy, val = pmin(vals / mx, 1))
      d <- d[order(d$val), ]
      p_map <- ggplot(d, aes(sx, sy, colour = val)) +
        geom_point(size = 0.45, shape = 16, stroke = 0) +
        scale_colour_gradientn(colours = PAL_SPECTRAL_REV, limits = c(0, 1)) +
        coord_fixed(expand = TRUE) + theme_void() +
        theme(legend.position = "none", plot.margin = margin(0, 2, 1, 2))
    }
    plot_grid(p_hdr, p_map, ncol = 1, rel_heights = c(0.16, 0.84))
  }

  r1 <- list(
    make_tile_hdr("C8_iFib_CCL19",   meta$w_C8_iFib_CCL19),
    make_tile_hdr("CD8_Cytotoxic_T", meta$w_Cytotoxic_T),
    make_tile_hdr("GC.B (NA)",       NULL, is_na = TRUE),
    make_tile_hdr("Memory.B",        meta$w_Memory.B)
  )
  r2 <- lapply(c("CD19", "CD79A", "CCL19", "CXCL13"), function(g) {
    vals <- if (g %in% rownames(expr)) as.numeric(expr[g, base_df$barcode]) else rep(0, nrow(base_df))
    make_tile_hdr(g, vals)
  })
  rm(v); gc(FALSE)
  plot_grid(plotlist = c(r1, r2), ncol = 4, nrow = 2)
}

p_all <- build_tls_2x4("LNA")
save_panel_outputs(plot_obj = p_all, fig_id = "fig06", panel_id = "D", width_in = 7.50, height_in = 3.32)
cat("[DONE] fig06_D\n")
