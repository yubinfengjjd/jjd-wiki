#!/usr/bin/env Rscript
# SFig 7F: Side-by-side native Monocle3 pseudotime + principal graph UMAP (left) & native Slingshot 3-lineage curves UMAP (right)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggrastr)
  library(tidydr)
  library(patchwork)
  library(monocle3)
  library(slingshot)
  library(SingleCellExperiment)
  library(igraph)
})

root <- resolve_paper_root()
mc  <- readRDS(file.path(root, "data_small", "syn_mye_monocle3_cds.rds"))
sds <- readRDS(file.path(root, "data_small", "slingshot_sds.rds"))
pt  <- fread(file.path(root, "data_small", "s10_monocle3_pseudotime.tsv"))
ct  <- fread(file.path(root, "data_small", "s_wave2to4_syn_mye_contract.tsv.gz"),
             select = c("cell", "subcluster", "UMAP_1", "UMAP_2"))

df <- merge(ct, pt[, .(cell, pseudotime = monocle3_pseudotime)], by = "cell", all.x = TRUE)
df <- df[subcluster %in% SYN_MYE_LEVELS & is.finite(UMAP_1) & is.finite(UMAP_2)]
df[, subcluster := factor(subcluster, levels = SYN_MYE_LEVELS)]

# Extract native Monocle3 principal graph segments
pg_edges <- NULL
try({
  g_pr <- monocle3::principal_graph(mc)[["UMAP"]]
  coords <- t(mc@principal_graph_aux[["UMAP"]]$dp_mst)
  el <- igraph::as_edgelist(g_pr, names = TRUE)
  pg_edges <- data.table(
    x    = coords[el[, 1], 1], y    = coords[el[, 1], 2],
    xend = coords[el[, 2], 1], yend = coords[el[, 2], 2]
  )
}, silent = TRUE)

# Extract native Slingshot 3 lineage curves directly via slingshot::slingCurves(sds)
curves <- slingshot::slingCurves(sds)
curve_dt <- rbindlist(lapply(seq_along(curves), function(k) {
  crv <- curves[[k]]
  s_mat <- crv$s[crv$ord, 1:2, drop = FALSE]
  data.table(UMAP_1 = s_mat[, 1], UMAP_2 = s_mat[, 2], lineage = paste0("Lineage", k))
}))

xr <- range(df$UMAP_1, na.rm = TRUE); yr <- range(df$UMAP_2, na.rm = TRUE)
xc <- mean(xr); yc <- mean(yr); hs <- max(diff(xr), diff(yr)) * 0.56
xl <- c(xc - hs, xc + hs); yl <- c(yc - hs, yc + hs)

df_pt <- df[is.finite(pseudotime)]
pt_max <- quantile(df_pt$pseudotime, 0.99, na.rm = TRUE)
df_pt[, pt_plot := pmin(pmax(pseudotime, 0), pt_max)]

p_left <- ggplot(df_pt, aes(x = UMAP_1, y = UMAP_2, colour = pt_plot)) +
  ggrastr::geom_point_rast(size = 0.22, alpha = 0.85, raster.dpi = 300) +
  { if (!is.null(pg_edges) && nrow(pg_edges) > 0L)
      geom_segment(data = pg_edges, aes(x = x, y = y, xend = xend, yend = yend),
                   inherit.aes = FALSE, colour = "#111111", linewidth = 0.45) } +
  scale_colour_gradientn(
    colours = c("#3B528B", "#21918C", "#5EC962", "#FDE725"),
    name = "Pseudotime", limits = c(0, pt_max), breaks = pretty_breaks(n = 4),
    guide = guide_colorbar(direction = "horizontal", title.position = "top",
                           barwidth = unit(18, "mm"), barheight = unit(2.2, "mm"),
                           frame.colour = "#222222", frame.linewidth = 0.3)
  ) +
  coord_fixed(ratio = 1, xlim = xl, ylim = yl, expand = FALSE) +
  labs(x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(xlength = 0.24, ylength = 0.24, arrow = grid::arrow(length = unit(0.08, "inches"), type = "closed")) +
  theme(
    text = element_text(family = JTM_FONT, colour = "#111111"),
    axis.title = element_text(family = JTM_FONT, face = "bold", size = 8.0),
    panel.grid = element_blank(),
    legend.position = c(0.24, 0.90),
    legend.title = element_text(size = 7.4, face = "bold"),
    legend.text  = element_text(size = 6.8, face = "bold"),
    legend.background = element_rect(fill = scales::alpha("white", 0.75), colour = NA),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(6, 4, 4, 8)
  )

lin_cols <- c("Lineage1" = "#C84B4B", "Lineage2" = "#3D73A8", "Lineage3" = "#4B9455")
curve_dt[, lin_col := lin_cols[lineage]]
p_right <- ggplot(df, aes(x = UMAP_1, y = UMAP_2, colour = subcluster)) +
  ggrastr::geom_point_rast(size = 0.22, alpha = 0.72, raster.dpi = 300) +
  scale_colour_manual(values = PAL_SYN_MYE, guide = "none") +
  geom_path(data = curve_dt, aes(x = UMAP_1, y = UMAP_2, group = lineage, colour = I(lin_col)),
            inherit.aes = FALSE, linewidth = 1.05, show.legend = FALSE) +
  coord_fixed(ratio = 1, xlim = xl, ylim = yl, expand = FALSE) +
  labs(x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(xlength = 0.24, ylength = 0.24, arrow = grid::arrow(length = unit(0.08, "inches"), type = "closed")) +
  theme(
    text = element_text(family = JTM_FONT, colour = "#111111"),
    axis.title = element_text(family = JTM_FONT, face = "bold", size = 8.0),
    panel.grid = element_blank(),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(6, 4, 4, 4)
  )

p_all <- (p_left | p_right) + plot_layout(widths = c(1, 1)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig07", "F", width_in = 6.45, height_in = 3.25)
