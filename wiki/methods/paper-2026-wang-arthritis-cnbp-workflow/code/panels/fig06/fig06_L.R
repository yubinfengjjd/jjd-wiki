#!/usr/bin/env Rscript
# Fig 6L: GSE243917 external AMP-RA myeloid UMAP (7,324 cells, 15 subtypes M-0..M-14)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggrastr)
  library(tidydr)
})

root <- resolve_paper_root()
dt <- fread(file.path(root, "data_small", "val_gse243917_thin.tsv.gz"),
            select = c("ct_subtype", "UMAP_1", "UMAP_2"))
dt <- dt[is.finite(UMAP_1) & is.finite(UMAP_2)]
dt[, sid := sub(":.*$", "", ct_subtype)]
s_ord <- paste0("M-", 0:14)
s_ord <- s_ord[s_ord %in% unique(dt$sid)]
dt[, sid := factor(sid, levels = s_ord)]

pal15 <- c("#D9A7AF","#B9D6EE","#F6C8DF","#8DE08D","#5A9A5E","#F8BF87","#E07B20",
           "#9DC5E8","#C7B8DA","#E6B8A8","#A8D5A8","#E68398","#B3DBE8","#C8C8C8","#8F8AC2")[seq_along(s_ord)]
names(pal15) <- s_ord

# Label top 8 largest clusters at centroids to avoid clutter
top_ids <- names(head(sort(table(dt$sid), decreasing = TRUE), 8L))
cents <- dt[sid %in% top_ids, .(x = median(UMAP_1), y = median(UMAP_2)), by = sid]

p <- ggplot(dt, aes(x = UMAP_1, y = UMAP_2, colour = sid)) +
  ggrastr::geom_point_rast(size = 0.42, alpha = 0.85, raster.dpi = 300) +
  geom_text(data = cents, aes(x = x, y = y, label = sid), inherit.aes = FALSE,
            family = JTM_FONT, fontface = "bold", size = 2.6, colour = "#111111") +
  scale_colour_manual(values = pal15, name = NULL) +
  guides(colour = guide_legend(ncol = 2, override.aes = list(size = 2.4, alpha = 1))) +
  square_pad_coord(dt$UMAP_1, dt$UMAP_2, pad_mult = 1.08) +
  labs(x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(xlength = 0.22, ylength = 0.22,
                   arrow = grid::arrow(length = unit(0.09, "inches"), type = "closed")) +
  theme(
    text = element_text(family = JTM_FONT, colour = "#111111"),
    axis.title = element_text(family = JTM_FONT, face = "bold", size = 8.8),
    panel.grid = element_blank(),
    legend.position = "right",
    legend.key.height = unit(2.8, "mm"),
    legend.key.width  = unit(2.6, "mm"),
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 7.0),
    legend.margin = margin(0, 2, 0, 0),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(6, 2, 6, 10)
  )

save_panel_pdf_png(p, "fig06", "L", width_in = 3.75, height_in = 3.65)
