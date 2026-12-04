#!/usr/bin/env Rscript
# Fig 1H (Round 2/2): Synovium disease 2D KDE filled contour UMAP with distinct per-disease layered shading
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages(library(tidydr))

root <- resolve_paper_root()
syn <- readRDS(file.path(root, "data_small", "syn_harmony_thin.rds"))
df_all <- data.frame(
  UMAP1   = syn$umap[, 1],
  UMAP2   = syn$umap[, 2],
  disease = as.character(syn$meta$disease),
  stringsAsFactors = FALSE
)
rm(syn); invisible(gc(FALSE))

# Plot largest diffuse diseases first so crisp colored fill levels layer distinctly without muddying
dis_ord <- intersect(c("AS", "OA", "PsA", "RA"), unique(df_all$disease))
pal_h <- c("AS" = "#E89396", "OA" = "#5B84BF", "PsA" = "#9EC461", "RA" = "#499B5E")[dis_ord]

set.seed(42)
sub_list <- lapply(dis_ord, function(d) {
  s <- df_all[df_all$disease == d, ]
  s[subsample_idx(nrow(s), 12000L, 42L), ]
})
names(sub_list) <- dis_ord

# Dummy data for clean boxed legend swatches matching Fig 1H
leg_df <- data.frame(
  UMAP1 = rep(mean(df_all$UMAP1), length(dis_ord)),
  UMAP2 = rep(mean(df_all$UMAP2), length(dis_ord)),
  disease = factor(dis_ord, levels = dis_ord)
)

p <- ggplot() +
  geom_point(data = leg_df, aes(x = UMAP1, y = UMAP2, fill = disease, colour = disease),
             shape = 22, size = 0, alpha = 0)
for (d in c("PsA", "AS", "RA", "OA")) {
  if (!d %in% dis_ord) next
  p <- p +
    stat_density_2d(
      data = sub_list[[d]],
      aes(x = UMAP1, y = UMAP2, alpha = after_stat(level)),
      geom = "polygon", fill = pal_h[[d]], colour = pal_h[[d]],
      bins = 7, linewidth = 0.45, show.legend = FALSE
    )
}

p <- p +
  scale_fill_manual(values = pal_h, name = NULL) +
  scale_colour_manual(values = pal_h, name = NULL) +
  scale_alpha_continuous(range = c(0.10, 0.44), guide = "none") +
  guides(
    fill = guide_legend(override.aes = list(size = 4.2, alpha = 0.45, stroke = 0.8)),
    colour = "none"
  ) +
  square_pad_coord(df_all$UMAP1, df_all$UMAP2, pad_mult = 1.08) +
  labs(x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(
    xlength = 0.22, ylength = 0.22,
    arrow = grid::arrow(length = unit(0.11, "inches"), type = "closed")
  ) +
  theme(
    text = element_text(family = JTM_FONT, colour = "#111111"),
    axis.title = element_text(family = JTM_FONT, face = "bold", size = 10, colour = "#111111"),
    panel.grid = element_blank(),
    legend.position = c(0.88, 0.22),
    legend.key.size = unit(3.8, "mm"),
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 9.5, colour = "#111111"),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(6, 6, 6, 12)
  )

save_panel_pdf_png(p, "fig01", "H", width_in = 3.55, height_in = 3.20)
