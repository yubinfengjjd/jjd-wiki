#!/usr/bin/env Rscript
# SFig 2G: PB myeloid 12-subcluster unrooted transcriptomic similarity tree (similarity_trees.rds$PB_Myeloid$hclust)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(ape)
  library(igraph)
  library(ggraph)
  library(ggrepel)
})

root <- resolve_paper_root()
tr_obj <- readRDS(file.path(root, "data_small", "similarity_trees.rds"))$PB_Myeloid
phy <- ape::as.phylo(tr_obj$hclust)
g <- igraph::graph_from_edgelist(phy$edge, directed = FALSE)
igraph::E(g)$weight <- pmax(phy$edge.length, 0.02)

n_tips <- length(phy$tip.label)
n_nodes <- igraph::vcount(g)
node_names <- rep("", n_nodes)
node_names[seq_len(n_tips)] <- gsub("\\+", "\u207a", PB_MYE_SHORT[phy$tip.label])
node_grp <- rep("internal", n_nodes)
for (i in seq_len(n_tips)) {
  nm <- phy$tip.label[i]
  if (grepl("FCGR3A", PB_MYE_SHORT[nm])) {
    node_grp[i] <- "Non-classical monocyte"
  } else if (grepl("DC|HLA-D", PB_MYE_SHORT[nm])) {
    node_grp[i] <- "DC"
  } else {
    node_grp[i] <- "Classical monocyte"
  }
}
igraph::V(g)$label <- node_names
igraph::V(g)$grp   <- node_grp
igraph::V(g)$is_tip <- seq_len(n_nodes) <= n_tips

set.seed(42)
lay <- ggraph::create_layout(g, layout = "kk", weights = igraph::E(g)$weight)
xr <- range(lay$x); yr <- range(lay$y)
cx <- mean(xr); cy <- mean(yr)
tips_df <- lay[lay$is_tip, ]
dx <- tips_df$x - cx; dy <- tips_df$y - cy
dn <- pmax(sqrt(dx^2 + dy^2), 0.1)
tips_df$lx <- tips_df$x + 0.18 * dx / dn
tips_df$ly <- tips_df$y + 0.18 * dy / dn
pal_g <- c("DC" = "#F0A6A6", "Classical monocyte" = "#82B7E0", "Non-classical monocyte" = "#82A84B")

p <- ggraph::ggraph(lay) +
  ggraph::geom_edge_link(colour = "#222222", linewidth = 0.80) +
  geom_point(data = tips_df, aes(x = x, y = y, colour = grp), size = 3.0) +
  ggrepel::geom_text_repel(
    data = tips_df, aes(x = lx, y = ly, label = label, colour = grp),
    family = JTM_FONT, fontface = "bold", size = 2.30,
    box.padding = 0.30, point.padding = 0.22, force = 3.0,
    segment.color = NA, max.overlaps = 20, seed = 42,
    show.legend = FALSE
  ) +
  scale_colour_manual(values = pal_g, name = NULL) +
  guides(colour = guide_legend(ncol = 1, override.aes = list(size = 2.6))) +
  coord_equal(xlim = c(xr[1] - 0.55 * diff(xr), xr[2] + 0.55 * diff(xr)),
              ylim = c(yr[1] - 0.48 * diff(yr), yr[2] + 0.35 * diff(yr)), clip = "off") +
  theme_void(base_family = JTM_FONT) +
  theme(
    legend.position = c(0.22, 0.08),
    legend.key.height = unit(2.8, "mm"),
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 7.2),
    legend.background = element_rect(fill = scales::alpha("white", 0.85), colour = NA),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(10, 14, 10, 14)
  )

save_panel_pdf_png(p, "sfig02", "G", width_in = 3.95, height_in = 3.20)
