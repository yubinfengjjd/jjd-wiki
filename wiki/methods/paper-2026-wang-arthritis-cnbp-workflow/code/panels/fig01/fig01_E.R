#!/usr/bin/env Rscript
# Fig 1E: PB 2D Magma KDE density UMAP across Arthritis, Healthy, TNF (uniform square tiles, Iron Law 8A)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(MASS)
  library(patchwork)
  library(viridis)
})

root <- resolve_paper_root()
pb <- readRDS(file.path(root, "data_small", "pb_harmony_thin.rds"))
df <- data.frame(
  x = pb$umap[, 1],
  y = pb$umap[, 2],
  cluster = as.character(pb$meta$cluster),
  disease = as.character(pb$meta$disease),
  stringsAsFactors = FALSE
)
rm(pb); invisible(gc(FALSE))

df$grp <- ifelse(df$disease == "Healthy", "Healthy",
          ifelse(df$disease %in% c("Healthy+TNF", "JIA+TNF"), "TNF", "Arthritis"))

# Uniform square viewport across all 3 tiles (Iron Law 8A <=1% variance)
xr <- range(df$x); yr <- range(df$y)
span <- max(diff(xr), diff(yr)) * 1.12
cx <- mean(xr); cy <- mean(yr)
xlims <- c(cx - span / 2, cx + span / 2)
ylims <- c(cy - span / 2, cy + span / 2)

# Precompute cluster dashed contours on overall PB UMAP
set.seed(42)
sub_c <- df[subsample_idx(nrow(df), 60000L, 42L), ]
cl_contours <- do.call(rbind, lapply(c("B", "Myeloid", "T/NK", "Other"), function(cl) {
  d_cl <- sub_c[sub_c$cluster == cl, ]
  if (nrow(d_cl) < 50L) return(NULL)
  k <- MASS::kde2d(d_cl$x, d_cl$y, n = 80, lims = c(xlims, ylims))
  g <- expand.grid(x = k$x, y = k$y)
  g$z <- as.vector(k$z) / max(k$z)
  g$cluster <- cl
  g
}))

make_density_tile <- function(gname) {
  sub <- df[df$grp == gname, ]
  sub <- sub[subsample_idx(nrow(sub), 60000L, 42L), ]
  k <- MASS::kde2d(sub$x, sub$y, n = 140, lims = c(xlims, ylims))
  gd <- expand.grid(x = k$x, y = k$y)
  gd$z <- sqrt(as.vector(k$z) / max(k$z))

  p <- ggplot() +
    geom_raster(data = gd, aes(x = x, y = y, fill = z), interpolate = TRUE) +
    scale_fill_viridis_c(option = "magma", limits = c(0, 1), guide = "none") +
    coord_fixed(ratio = 1, xlim = xlims, ylim = ylims, expand = FALSE) +
    labs(title = gname) +
    theme_void(base_family = JTM_FONT) +
    theme(
      plot.title = element_text(family = JTM_FONT, face = "bold", size = 10, hjust = 0, colour = "#111111", margin = margin(b = 2)),
      panel.background = element_rect(fill = "#000004", colour = "#111111", linewidth = 0.4),
      plot.margin = margin(2, 3, 3, 3)
    )
  for (cl in c("T/NK", "Myeloid", "B", "Other")) {
    cc <- cl_contours[cl_contours$cluster == cl, ]
    if (!is.null(cc) && nrow(cc) > 0L) {
      p <- p + geom_contour(data = cc, aes(x = x, y = y, z = z), breaks = 0.14,
                            colour = PAL_PB_MAJOR[cl], linetype = "dashed", linewidth = 0.45)
    }
  }
  p
}

p_arth <- make_density_tile("Arthritis")
p_hlth <- make_density_tile("Healthy")
p_tnf  <- make_density_tile("TNF")

# Compact bottom-right legend quadrant matching original Fig 1E (magma bar beside Cluster legend)
leg_df <- data.frame(y = seq(0, 1, length.out = 100), x = 0.22)
cl_leg <- data.frame(
  cl = c("B", "Myeloid", "T/NK", "Other"),
  y  = c(0.68, 0.50, 0.32, 0.14),
  col = unname(PAL_PB_MAJOR[c("B", "Myeloid", "T/NK", "Other")])
)
p_leg <- ggplot() +
  geom_tile(data = leg_df, aes(x = x, y = y * 0.72 + 0.08, fill = y), width = 0.22, height = 0.012) +
  scale_fill_viridis_c(option = "magma", guide = "none") +
  annotate("text", x = 0.08, y = 0.93, label = "Cell density", hjust = 0, family = JTM_FONT, fontface = "bold", size = 3.0) +
  annotate("text", x = 0.36, y = 0.78, label = "High", hjust = 0, family = JTM_FONT, fontface = "bold", size = 2.8) +
  annotate("text", x = 0.36, y = 0.11, label = "Low", hjust = 0, family = JTM_FONT, fontface = "bold", size = 2.8) +
  annotate("text", x = 0.85, y = 0.93, label = "Cluster", hjust = 0, family = JTM_FONT, fontface = "bold", size = 3.0) +
  geom_tile(data = cl_leg, aes(x = 0.92, y = y), fill = cl_leg$col, width = 0.14, height = 0.09) +
  geom_text(data = cl_leg, aes(x = 1.03, y = y, label = cl), hjust = 0, family = JTM_FONT, fontface = "bold", size = 2.8) +
  coord_cartesian(xlim = c(0.05, 1.65), ylim = c(0, 1.05), expand = FALSE) +
  theme_void(base_family = JTM_FONT) +
  theme(plot.margin = margin(10, 2, 2, 2))

p_all <- (p_arth | p_hlth) / (p_tnf | p_leg) +
  plot_layout(widths = c(1, 1), heights = c(1, 1)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "fig01", "E", width_in = 3.55, height_in = 3.20)
