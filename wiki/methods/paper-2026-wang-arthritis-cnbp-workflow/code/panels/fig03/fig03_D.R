#!/usr/bin/env Rscript
# Fig 3D (Round 2/2): Synovium Myeloid uniform-square black-canvas Magma 2D KDE density UMAPs across 4 frozen diseases (AS, OA, PsA, RA)
# Matches original Fig 3D 2x3 grid rhythm + short bottom-right Cell density colorbar anchor (Iron Laws 8A & 8B)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(MASS)
  library(patchwork)
  library(viridis)
})

root <- resolve_paper_root()
synm <- readRDS(file.path(root, "data_small", "syn_mye_thin.rds"))
df <- data.frame(
  x = synm$umap[, 1],
  y = synm$umap[, 2],
  disease = as.character(synm$meta$disease),
  subcluster = as.character(synm$meta$subcluster),
  stringsAsFactors = FALSE
)
rm(synm); invisible(gc(FALSE))

# Uniform square viewport across all tiles (Iron Law 8A <=1% variance)
xr <- range(df$x); yr <- range(df$y)
span <- max(diff(xr), diff(yr)) * 1.12
cx <- mean(xr); cy <- mean(yr)
xlims <- c(cx - span / 2, cx + span / 2)
ylims <- c(cy - span / 2, cy + span / 2)

cl_contours <- do.call(rbind, lapply(SYN_MYE_LEVELS, function(cl) {
  d_cl <- df[df$subcluster == cl, ]
  if (nrow(d_cl) < 40L) return(NULL)
  k <- MASS::kde2d(d_cl$x, d_cl$y, n = 75, lims = c(xlims, ylims))
  g <- expand.grid(x = k$x, y = k$y)
  g$z <- as.vector(k$z) / max(k$z)
  g$subcluster <- cl
  g
}))

make_tile <- function(dn) {
  sub <- df[df$disease == dn, ]
  k <- MASS::kde2d(sub$x, sub$y, n = 130, lims = c(xlims, ylims))
  gd <- expand.grid(x = k$x, y = k$y)
  gd$z <- sqrt(as.vector(k$z) / max(k$z))

  p <- ggplot() +
    geom_raster(data = gd, aes(x = x, y = y, fill = z), interpolate = TRUE) +
    scale_fill_viridis_c(option = "magma", limits = c(0, 1), guide = "none") +
    coord_fixed(ratio = 1, xlim = xlims, ylim = ylims, expand = FALSE) +
    labs(title = dn) +
    theme_void(base_family = JTM_FONT) +
    theme(
      plot.title = element_text(family = JTM_FONT, face = "bold", size = 9.8, hjust = 0.5, colour = "#111111", margin = margin(b = 2)),
      panel.background = element_rect(fill = "#000004", colour = "#111111", linewidth = 0.4),
      plot.margin = margin(2, 3, 2, 3)
    )
  for (cl in SYN_MYE_LEVELS) {
    cc <- cl_contours[cl_contours$subcluster == cl, ]
    if (!is.null(cc) && nrow(cc) > 0L) {
      p <- p + geom_contour(data = cc, aes(x = x, y = y, z = z), breaks = 0.20,
                            colour = PAL_SYN_MYE[cl], linewidth = 0.40)
    }
  }
  p
}

p_ra  <- make_tile("RA")
p_psa <- make_tile("PsA")
p_as  <- make_tile("AS")
p_oa  <- make_tile("OA")

# Compact short magma colorbar in bottom-right slot (matching original Fig 3D 8B anchor & slenderness)
bar_df <- data.frame(x = seq(0.05, 0.95, length.out = 100), y = 0.46)
p_bar <- ggplot(bar_df, aes(x = x, y = y, fill = x)) +
  geom_tile(width = 0.012, height = 0.14) +
  scale_fill_viridis_c(option = "magma", guide = "none") +
  annotate("text", x = 0.05, y = 0.64, label = "Cell density", hjust = 0, family = JTM_FONT, fontface = "bold", size = 3.1) +
  annotate("text", x = 0.05, y = 0.30, label = "Low", hjust = 0, family = JTM_FONT, fontface = "bold", size = 2.8) +
  annotate("text", x = 0.95, y = 0.30, label = "High", hjust = 1, family = JTM_FONT, fontface = "bold", size = 2.8) +
  coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
  theme_void(base_family = JTM_FONT) +
  theme(plot.margin = margin(6, 4, 6, 4))

# Exact 2-row x 3-col layout (top: RA | PsA | AS; bottom: OA | Cell density | spacer) keeping all 4 tissue boxes 100% equal square
p_sp <- ggplot() + theme_void()
p_top <- (p_ra | p_psa | p_as) + plot_layout(widths = c(1, 1, 1))
p_bot <- (p_oa | p_bar | p_sp) + plot_layout(widths = c(1, 1, 1))
p_all <- (patchwork::wrap_elements(full = p_top) / patchwork::wrap_elements(full = p_bot)) +
  plot_layout(heights = c(1, 1)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "fig03", "D", width_in = 4.65, height_in = 3.55)
