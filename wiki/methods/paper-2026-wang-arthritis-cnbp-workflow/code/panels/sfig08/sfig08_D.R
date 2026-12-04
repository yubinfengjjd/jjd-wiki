#!/usr/bin/env Rscript
# SFig 8D: Proportional borderless ellipse Venn diagram of MYC targets vs Metabolic CNBP+ DEGs
# Directly binds frozen runs/s9_myc_hypergeom.json (320 MYC targets, 28 metabolic CNBP DEGs, 5 overlap, phyper P=0.00093).
# Strict zero inline stat calls; exact JTM SFig 8D olive-yellow & sky-blue palette + vertical callout leader.
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(jsonlite)
})

root <- resolve_paper_root()
hg <- jsonlite::fromJSON(file.path(root, "runs", "s9_myc_hypergeom.json"))

n_myc_only <- as.integer(hg$myc_targets_n) - as.integer(hg$overlap_n)
n_met_only <- as.integer(hg$metabolic_cnbp_degs_n) - as.integer(hg$overlap_n)
n_ov       <- as.integer(hg$overlap_n)
ov_genes   <- paste(hg$overlap_genes, collapse = ", ")
p_lbl      <- fmt_p_expr(as.numeric(hg$phyper_p))

make_ellipse_df <- function(cx, cy, rx, ry, grp, n = 240L) {
  th <- seq(0, 2 * pi, length.out = n)
  data.frame(x = cx + rx * cos(th), y = cy + ry * sin(th), grp = grp)
}

e1 <- make_ellipse_df(cx = -0.85, cy = -0.15, rx = 2.45, ry = 1.25, grp = "MYC")
e2 <- make_ellipse_df(cx =  1.88, cy = -0.15, rx = 0.85, ry = 0.46, grp = "MET")

p <- ggplot() +
  geom_polygon(data = e1, aes(x = x, y = y), fill = "#E5EA99", colour = NA, alpha = 0.86) +
  geom_polygon(data = e2, aes(x = x, y = y), fill = "#B3DDF0", colour = NA, alpha = 0.78) +
  # Vertical callout leader cleanly from intersection center up to open headroom
  annotate("segment", x = 1.32, xend = 1.32, y = -0.15, yend = 0.92, colour = "#111111", linewidth = 0.65) +
  # Set titles
  annotate("text", x = -0.85, y = 1.22, label = "MYC targets", family = JTM_FONT, fontface = "bold", size = 3.4, colour = "#111111") +
  annotate("text", x =  1.95, y = -0.82, label = "Metabolic CNBP\u207A DEGs", family = JTM_FONT, fontface = "bold", size = 3.2, colour = "#111111") +
  # Region counts
  annotate("text", x = -0.95, y = -0.15, label = as.character(n_myc_only), family = JTM_FONT, fontface = "bold", size = 3.5, colour = "#111111") +
  annotate("text", x =  2.12, y = -0.15, label = as.character(n_met_only), family = JTM_FONT, fontface = "bold", size = 3.4, colour = "#111111") +
  # Overlap count, gene list, and hypergeometric P in crisp open headroom
  annotate("text", x = 1.32, y = 1.07, label = as.character(n_ov), family = JTM_FONT, fontface = "bold", size = 3.4, colour = "#111111") +
  annotate("text", x = 1.32, y = 1.62, label = ov_genes, family = JTM_FONT, fontface = "bold", size = 3.1, colour = "#111111", hjust = 0.35) +
  annotate("text", x = 1.32, y = 1.34, label = p_lbl, parse = TRUE, family = JTM_FONT, size = 3.2, colour = "#111111", hjust = 0.35) +
  coord_fixed(ratio = 1, xlim = c(-3.60, 3.60), ylim = c(-1.60, 1.95), expand = FALSE) +
  theme_void(base_family = JTM_FONT) +
  theme(
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(4, 6, 4, 6)
  )

save_panel_pdf_png(p, "sfig08", "D", width_in = 6.46, height_in = 2.78)
