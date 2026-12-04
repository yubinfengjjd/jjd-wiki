#!/usr/bin/env Rscript
# Fig 7C: 2x4 grid across frozen diseases (AS, OA, PsA, RA): top colored UMAPs + bottom uniform-square black magma KDE density UMAPs
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggrastr)
  library(MASS)
  library(patchwork)
})

root <- resolve_paper_root()
dt <- fread(file.path(root, "data_small", "s_wave2to4_syn_tnk_contract.tsv.gz"),
            select = c("disease", "subcluster", "UMAP_1", "UMAP_2"))
dis_ord <- c("AS", "OA", "PsA", "RA")
dt <- dt[disease %in% dis_ord & subcluster %in% SYN_TNK_LEVELS & is.finite(UMAP_1) & is.finite(UMAP_2)]
dt[, subcluster := factor(subcluster, levels = SYN_TNK_LEVELS)]

# Shared uniform square coordinates across ALL 8 tiles (Iron Law 8A <= 1% variance!)
xr <- range(dt$UMAP_1, na.rm = TRUE)
yr <- range(dt$UMAP_2, na.rm = TRUE)
xc <- mean(xr); yc <- mean(yr)
half_s <- max(diff(xr), diff(yr)) * 0.56
xlim_sq <- c(xc - half_s, xc + half_s)
ylim_sq <- c(yc - half_s, yc + half_s)

# Compute shared cluster contour bands once on full SynTNK manifold
contour_list <- lapply(SYN_TNK_LEVELS, function(cl) {
  s <- dt[subcluster == cl]
  if (nrow(s) < 60L) return(NULL)
  kd <- MASS::kde2d(s$UMAP_1, s$UMAP_2, n = 60, lims = c(xlim_sq, ylim_sq))
  g <- expand.grid(x = kd$x, y = kd$y)
  g$z <- as.vector(kd$z) / max(kd$z, 1e-12)
  g$subcluster <- cl
  as.data.table(g)
})
cont_dt <- rbindlist(contour_list)

make_top_umap <- function(dis_name) {
  s <- dt[disease == dis_name]
  ggplot(s, aes(x = UMAP_1, y = UMAP_2, colour = subcluster)) +
    ggrastr::geom_point_rast(size = 0.22, alpha = 0.85, raster.dpi = 300) +
    scale_colour_manual(values = PAL_SYN_TNK, guide = "none") +
    coord_fixed(ratio = 1, xlim = xlim_sq, ylim = ylim_sq, expand = FALSE) +
    labs(title = dis_name) +
    theme_void(base_family = JTM_FONT) +
    theme(
      plot.title = element_text(family = JTM_FONT, face = "bold", size = 8.8, hjust = 0.5, colour = "#111111", margin = margin(b = 2)),
      plot.background = element_rect(fill = "white", colour = NA),
      plot.margin = margin(2, 2, 2, 2)
    )
}

make_bot_kde <- function(dis_name) {
  s <- dt[disease == dis_name]
  kd <- MASS::kde2d(s$UMAP_1, s$UMAP_2, n = 100, lims = c(xlim_sq, ylim_sq))
  g <- expand.grid(x = kd$x, y = kd$y)
  g$z <- sqrt(as.vector(kd$z) / max(kd$z, 1e-12))

  ggplot() +
    geom_raster(data = g, aes(x = x, y = y, fill = z), interpolate = TRUE) +
    geom_contour(data = cont_dt, aes(x = x, y = y, z = z, colour = subcluster),
                 breaks = 0.42, linewidth = 0.42, linetype = "dashed") +
    scale_fill_gradientn(colours = c("#000004", "#1B0C41", "#51127C", "#B63679", "#FB8861", "#FCFDBF"),
                         limits = c(0, 1), guide = "none") +
    scale_colour_manual(values = PAL_SYN_TNK, guide = "none") +
    coord_fixed(ratio = 1, xlim = xlim_sq, ylim = ylim_sq, expand = FALSE) +
    theme_void() +
    theme(
      panel.background = element_rect(fill = "#000004", colour = "#000004"),
      plot.background = element_rect(fill = "white", colour = NA),
      plot.margin = margin(2, 2, 2, 2)
    )
}

# Slim vertical magma colorbar on left of bottom row
bar_df <- data.frame(x = 1, y = seq(0, 1, length.out = 100))
p_bar <- ggplot(bar_df, aes(x = x, y = y, fill = y)) +
  geom_tile(width = 0.40) +
  scale_fill_gradientn(colours = c("#000004", "#1B0C41", "#51127C", "#B63679", "#FB8861", "#FCFDBF"), guide = "none") +
  annotate("text", x = 0.72, y = 1.15, label = "Cell density", family = JTM_FONT, fontface = "bold", size = 2.05, colour = "#111111") +
  annotate("text", x = 0.68, y = 0.96, label = "High", hjust = 1, family = JTM_FONT, fontface = "bold", size = 2.15, colour = "#111111") +
  annotate("text", x = 0.68, y = 0.04, label = "Low",  hjust = 1, family = JTM_FONT, fontface = "bold", size = 2.15, colour = "#111111") +
  coord_cartesian(xlim = c(-0.35, 1.75), ylim = c(-0.04, 1.26), expand = FALSE) +
  theme_void() +
  theme(plot.margin = margin(2, 0, 2, 0))

p_sp <- ggplot() + theme_void()
tops <- lapply(dis_ord, make_top_umap)
bots <- lapply(dis_ord, make_bot_kde)

p_all <- ((p_sp | tops[[1]] | tops[[2]] | tops[[3]] | tops[[4]]) + plot_layout(widths = c(0.55, 1, 1, 1, 1))) /
         ((p_bar | bots[[1]] | bots[[2]] | bots[[3]] | bots[[4]]) + plot_layout(widths = c(0.55, 1, 1, 1, 1))) +
  plot_layout(heights = c(0.50, 0.50)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "fig07", "C", width_in = 6.25, height_in = 2.90)
