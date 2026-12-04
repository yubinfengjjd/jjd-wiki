#!/usr/bin/env Rscript
# Fig 3B: Unrooted transcriptomic similarity tree (similarity_trees.rds$Synovium_Myeloid$hclust) with soft clade hulls
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(ape)
  library(ggtree)
  library(ggrepel)
})

root <- resolve_paper_root()
sim <- readRDS(file.path(root, "data_small", "similarity_trees.rds"))
hc  <- sim$Synovium_Myeloid$hclust
phy <- ape::as.phylo(hc)

# Map each SynMye cluster to its biological lineage group (Macrophage / Monocyte / Dendritic cell)
lineage_map <- c(
  "SynMye_0" = "Macrophage",
  "SynMye_1" = "Monocyte",
  "SynMye_2" = "Macrophage",
  "SynMye_3" = "Monocyte",
  "SynMye_4" = "Macrophage",
  "SynMye_5" = "Macrophage",
  "SynMye_6" = "Monocyte",
  "SynMye_7" = "Dendritic cell"
)
clade_cuts <- cutree(hc, k = 3)
clade_cols <- c("1" = "#C5B4D8", "2" = "#95CE98", "3" = "#F3C79E")
tip_cols   <- c("Dendritic cell" = "#E69A9A", "Macrophage" = "#6A8E5F", "Monocyte" = "#9FA0CE")

p_base <- ggtree::ggtree(phy, layout = "equal_angle", colour = "#6E7B8B", linewidth = 0.85)
td <- p_base$data
tips <- td[td$isTip, , drop = FALSE]
tips$lineage <- lineage_map[tips$label]
tips$clade   <- as.character(clade_cuts[tips$label])
tips$disp    <- SYN_MYE_SHORT[tips$label]

# Build soft circular/oval clade halo polygons around each cutree clade matching Fig 3B blobs
pad_r <- max(diff(range(td$x)), diff(range(td$y))) * 0.14
hull_polys <- do.call(rbind, lapply(unique(tips$clade), function(cid) {
  sub <- tips[tips$clade == cid, ]
  cx <- mean(sub$x); cy <- mean(sub$y)
  rx <- max(abs(sub$x - cx), 0) + pad_r
  ry <- max(abs(sub$y - cy), 0) + pad_r
  th <- seq(0, 2 * pi, length.out = 90)
  data.frame(clade = cid, x = cx + rx * cos(th), y = cy + ry * sin(th), stringsAsFactors = FALSE)
}))

# Format superscript plotmath strings for tip labels
tips$lbl_pm <- vapply(tips$disp, function(s) {
  if (grepl("\\+", s)) {
    p1 <- strsplit(s, "\\+")[[1]][1]
    p2 <- paste(strsplit(s, "\\+")[[1]][-1], collapse = "+")
    sprintf('bold("%s"^"+"*"%s")', p1, p2)
  } else {
    sprintf('bold("%s")', s)
  }
}, character(1))

xr <- range(td$x); yr <- range(td$y)
mx <- diff(xr) * 0.42; my <- diff(yr) * 0.34

p <- ggplot() +
  geom_polygon(data = hull_polys, aes(x = x, y = y, group = clade, fill = clade), alpha = 0.30, colour = NA) +
  geom_segment(
    data = td[!is.na(td$parent) & td$node != td$parent, ],
    aes(x = x, y = y, xend = td$x[match(parent, td$node)], yend = td$y[match(parent, td$node)]),
    colour = "#5F7896", linewidth = 0.90
  ) +
  geom_point(data = tips, aes(x = x, y = y, colour = lineage), size = 3.2) +
  ggrepel::geom_text_repel(
    data = tips, aes(x = x, y = y, label = lbl_pm), parse = TRUE,
    family = JTM_FONT, size = 2.9, colour = "#111111",
    box.padding = 0.32, point.padding = 0.25, force = 3.0,
    segment.colour = "#666666", segment.size = 0.32, min.segment.length = 0.2, seed = 42
  ) +
  scale_fill_manual(values = clade_cols, guide = "none") +
  scale_colour_manual(values = tip_cols, name = NULL) +
  guides(colour = guide_legend(override.aes = list(size = 3.6))) +
  coord_fixed(ratio = 1, xlim = c(xr[1] - mx, xr[2] + mx), ylim = c(yr[1] - my, yr[2] + my), clip = "off") +
  theme_void(base_family = JTM_FONT) +
  theme(
    legend.position = c(0.86, 0.86),
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 8.8, colour = "#111111"),
    legend.key.height = unit(4.0, "mm"),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(6, 8, 6, 10)
  )

save_panel_pdf_png(p, "fig03", "B", width_in = 4.65, height_in = 3.55)
