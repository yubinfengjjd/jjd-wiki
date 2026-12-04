#!/usr/bin/env Rscript
# Fig 3C: Synovium Myeloid UMAP feature plot of CNBP+ monocyte signature AUCell score (cream-to-forest-green)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(ggrastr)
  library(tidydr)
})

root <- resolve_paper_root()
synm <- readRDS(file.path(root, "data_small", "syn_mye_thin.rds"))
au   <- readRDS(file.path(root, "data_small", "aucell_scores_thin.rds"))
au_s <- au$Synovium_Myeloid
m_idx <- match(rownames(synm$umap), au_s$cell)

df <- data.frame(
  UMAP1 = synm$umap[, 1],
  UMAP2 = synm$umap[, 2],
  score = as.numeric(au_s$CNBP_SIGNATURE[m_idx])
)
rm(synm, au, au_s); invisible(gc(FALSE))
df <- df[is.finite(df$score), ]
df <- df[order(df$score), ]
cap_hi <- quantile(df$score, 0.995)

p <- ggplot(df, aes(x = UMAP1, y = UMAP2, colour = pmin(score, cap_hi))) +
  ggrastr::geom_point_rast(size = 0.28, alpha = 0.90, raster.dpi = 300) +
  scale_colour_gradientn(
    colours = c("#EEF2E6", "#B6D2A8", "#74A869", "#3B6E35"),
    limits = c(0, cap_hi),
    breaks = pretty_breaks(n = 4),
    name = "Signature",
    guide = guide_colorbar(
      barwidth = unit(3.0, "mm"),
      barheight = unit(22, "mm"),
      ticks.colour = "#111111",
      frame.colour = "#333333",
      frame.linewidth = 0.4,
      title.position = "top"
    )
  ) +
  square_pad_coord(df$UMAP1, df$UMAP2, pad_mult = 1.08) +
  labs(title = expression(bold("CNBP"^"+"*" monocyte")), x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(
    xlength = 0.22, ylength = 0.22,
    arrow = grid::arrow(length = unit(0.11, "inches"), type = "closed")
  ) +
  theme(
    text = element_text(family = JTM_FONT, colour = "#111111"),
    plot.title = element_text(family = JTM_FONT, face = "bold", size = 10.5, hjust = 0.55, margin = margin(b = 2)),
    axis.title = element_text(family = JTM_FONT, face = "bold", size = 9.5, colour = "#111111"),
    panel.grid = element_blank(),
    legend.position = "left",
    legend.title = element_text(family = JTM_FONT, face = "bold", size = 8.8),
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 8.2),
    legend.margin = margin(0, -4, 0, 2),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(6, 6, 6, 10)
  )

save_panel_pdf_png(p, "fig03", "C", width_in = 4.15, height_in = 3.55)
