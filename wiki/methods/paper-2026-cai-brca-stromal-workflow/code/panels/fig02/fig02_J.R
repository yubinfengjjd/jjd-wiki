# Atomic Panel Script: Fig 2J — 2 slices (CAA, LND) x 14 Fib subcluster signature mean spatial maps [Iron Law 8A]
# Native pkg: Seurat + ggplot2 (L2); strict raw marker-signature mean (NEVER RCTD!)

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

sig <- read.delim(file.path(PAPER_ROOT, "data_small", "tables", "fig2j_fib_signature_means.tsv"),
                  check.names = FALSE)
sig$pl <- to_paper_label(sig$fib_subcluster)

load_coords <- function(sid) {
  v <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "visium_rctd", sprintf("seurat_visium_%s.rds", sid)))
  coords <- GetTissueCoordinates(v)
  if (all(c("x", "y") %in% colnames(coords))) {
    cx <- coords$y; cy <- -coords$x
  } else {
    cx <- coords[[2]]; cy <- -coords[[1]]
  }
  rm(v); gc(FALSE)
  data.frame(slice_id = sid, barcode = rownames(coords), sx = as.numeric(cx), sy = as.numeric(cy), stringsAsFactors = FALSE)
}

coords_all <- bind_rows(load_coords("CAA"), load_coords("LND"))
df <- inner_join(sig, coords_all, by = c("slice_id", "barcode"))

make_slice_14 <- function(sid) {
  sub_s <- df %>% filter(slice_id == sid)
  sq_coord <- square_pad_coord(sub_s$sx, sub_s$sy, pad_mult = 1.06)
  tiles <- lapply(FIB_PAPER_ORDER, function(cl) {
    d <- sub_s %>% filter(pl == cl)
    vals <- as.numeric(d$signature_mean_expr)
    q02 <- quantile(vals, 0.02, na.rm = TRUE); q98 <- quantile(vals, 0.98, na.rm = TRUE)
    d$sc <- if (q98 > q02) pmin(pmax((vals - q02) / (q98 - q02), 0), 1) else 0
    d <- d[order(d$sc), ]
    ggplot(d, aes(sx, sy, colour = sc)) +
      geom_point(size = 0.36, shape = 16, stroke = 0) +
      scale_colour_gradientn(colours = PAL_SPECTRAL_REV, limits = c(0, 1)) +
      sq_coord +
      labs(title = cl) +
      theme_void() +
      theme(
        plot.title = element_text(hjust = 0.5, size = 6.2, colour = "#111111", margin = margin(b = 1)),
        legend.position = "none",
        plot.margin = margin(1, 1, 1, 1)
      )
  })
  plot_grid(plotlist = tiles, ncol = 7, nrow = 2)
}

g_caa <- make_slice_14("CAA")
g_lnd <- make_slice_14("LND")

# Bottom-right horizontal colorbar (Iron Law 8B: 1:1 original bar/grid width ~0.060x, ~28.8 pt)
bar_df <- data.frame(x = seq(0, 1, length.out = 100), y = 1)
p_leg <- ggplot(bar_df, aes(x, y, fill = x)) +
  geom_tile() +
  scale_fill_gradientn(colours = PAL_SPECTRAL_REV) +
  annotate("text", x = -0.15, y = 1, label = "Signature score", hjust = 1, size = 2.8, colour = "#111111") +
  coord_cartesian(xlim = c(-3.10, 1.08), ylim = c(0.30, 1.70), expand = FALSE, clip = "off") +
  theme_void() + theme(legend.position = "none")

leg_row <- plot_grid(NULL, p_leg, ncol = 2, rel_widths = c(0.75, 0.25))
p_all <- plot_grid(g_caa, g_lnd, leg_row, ncol = 1, rel_heights = c(0.47, 0.47, 0.06))

save_panel_outputs(plot_obj = p_all, fig_id = "fig02", panel_id = "J", width_in = 6.62, height_in = 5.66)
cat("[DONE] fig02_J (Iron Law 8A uniform centered square viewports)\n")
