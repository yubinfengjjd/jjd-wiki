# Atomic Panel Script: SFig 6A — 3 Visium slices (LNA, LNC, CAA) x 9 TME/stromal cell types 27-tile RCTD grid [Iron Law 8A]
# Native pkg: Seurat + ggplot2 + cowplot (L2); strict 27/27 identical square frames via symmetric square_pad_coord + dedicated top header row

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

slices_6a <- c("LNA", "LNC", "CAA")
ct_cols <- c(
  "C8_iFib_CCL19"   = "w_C8_iFib_CCL19",
  "C4_TipEC_PGF"    = "w_C4_TipEC_PGF",
  "Macrophage"      = "w_Macrophage",
  "M2_LAM1_FABP5"   = "w_M2_LAM1_FABP5",
  "CD4_Effector_T"  = "w_CD4_Effector_T",
  "Exhausted_T"     = "w_Exhausted_T",
  "CD8_Cytotoxic_T" = "w_Cytotoxic_T",
  "Treg"            = "w_Regulatory.T",
  "IFIT1_T"         = "w_IFIT1_T"
)

# Dedicated top column-header row so ALL 3 slice rows have 0.00% frame height deviation!
hdr_tiles <- lapply(names(ct_cols), function(disp) {
  ggplot() +
    annotate("text", x = 0.5, y = 0.35, label = disp, size = 2.6, colour = "#111111") +
    coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
    theme_void() +
    theme(plot.margin = margin(0, 2, 0, 2))
})
p_hdr <- plot_grid(plotlist = hdr_tiles, ncol = 9)

row_plots <- lapply(seq_along(slices_6a), function(ri) {
  sid <- slices_6a[ri]
  v <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "visium_rctd", sprintf("seurat_visium_%s.rds", sid)))
  coords <- GetTissueCoordinates(v)
  if (all(c("x", "y") %in% colnames(coords))) {
    cx <- coords$y; cy <- -coords$x
  } else {
    cx <- coords[[2]]; cy <- -coords[[1]]
  }
  base_df <- data.frame(barcode = rownames(coords), sx = as.numeric(cx), sy = as.numeric(cy), stringsAsFactors = FALSE)
  meta <- v@meta.data[base_df$barcode, , drop = FALSE]
  rm(v); gc(FALSE)

  sq_coord <- square_pad_coord(base_df$sx, base_df$sy, pad_mult = 1.07)

  tiles <- lapply(seq_along(ct_cols), function(ci) {
    col_nm <- unname(ct_cols[ci])
    vals <- if (col_nm %in% colnames(meta)) as.numeric(meta[[col_nm]]) else rep(0, nrow(base_df))
    q99 <- as.numeric(quantile(vals, 0.99, na.rm = TRUE))
    if (is.na(q99) || q99 <= 0) q99 <- max(vals, 0.05, na.rm = TRUE)
    d <- data.frame(sx = base_df$sx, sy = base_df$sy, val = pmin(vals / q99, 1))
    d <- d[order(d$val), ]
    ggplot(d, aes(sx, sy, colour = val)) +
      geom_point(size = 0.24, shape = 16, stroke = 0) +
      scale_colour_gradientn(colours = c("#3B4CC0", "#3D7399", "#5AB27C", "#E8E276", "#EE8242", "#D7191C"), limits = c(0, 1)) +
      sq_coord +
      theme_void() +
      theme(
        legend.position = "none",
        panel.border = element_rect(colour = "#111111", fill = NA, linewidth = 0.55),
        plot.margin = margin(2, 2, 2, 2)
      )
  })
  plot_grid(plotlist = tiles, ncol = 9)
})

# Bottom-right horizontal Cell density bar (Iron Law 8B: compact width)
bar_df <- data.frame(x = seq(0, 1, length.out = 100), y = 1)
p_leg <- ggplot(bar_df, aes(x, y, fill = x)) +
  geom_tile() +
  annotate("rect", xmin = 0, xmax = 1, ymin = 0.5, ymax = 1.5, fill = NA, colour = "#111111", linewidth = 0.5) +
  annotate("text", x = -0.08, y = 1.0, label = "Cell density", hjust = 1, size = 2.9, colour = "#111111") +
  scale_fill_gradientn(colours = c("#3B4CC0", "#3D7399", "#5AB27C", "#E8E276", "#EE8242", "#D7191C")) +
  coord_cartesian(xlim = c(-7.2, 1.05), ylim = c(0.3, 1.7)) +
  theme_void() + theme(legend.position = "none")

p_grid <- plot_grid(p_hdr, row_plots[[1]], row_plots[[2]], row_plots[[3]],
                    ncol = 1, rel_heights = c(0.06, 0.3133, 0.3133, 0.3133))
p_all  <- plot_grid(p_grid, p_leg, ncol = 1, rel_heights = c(0.93, 0.07))

save_panel_outputs(plot_obj = p_all, fig_id = "sfig06", panel_id = "A", width_in = 11.88, height_in = 4.72)
cat("[DONE] sfig06_A (Iron Law 8A: 27/27 identical square frames)\n")
