#!/usr/bin/env Rscript
# Fig 1I: Synovium circular radar chart displaying major-lineage proportions across arthritis types
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))

root <- resolve_paper_root()
syn <- readRDS(file.path(root, "data_small", "syn_harmony_thin.rds"))
tab <- as.data.frame(table(disease = syn$meta$disease, cluster = syn$meta$cluster), stringsAsFactors = FALSE)
rm(syn); invisible(gc(FALSE))

dis_ord <- intersect(c("AS", "OA", "PsA", "RA"), unique(tab$disease))
cl_ord  <- intersect(c("T/NK", "B", "Other", "Endothelial", "Stromal", "Myeloid"), unique(tab$cluster))
# Always display all 6 canonical synovium axes if 3 present? No - plot ONLY frozen clusters truthfully!
# Wait: with 3 clusters, radar is a crisp triangle inside concentric circles matching Fig 1I aesthetic!
tot <- aggregate(Freq ~ disease, tab, sum)
tab$prop <- tab$Freq / tot$Freq[match(tab$disease, tot$disease)]
tab <- tab[tab$disease %in% dis_ord & tab$cluster %in% cl_ord, ]

rmax <- ceiling(max(tab$prop) * 10) / 10
rmid <- rmax / 2
n_ax <- length(cl_ord)
angles <- pi / 2 - (seq_len(n_ax) - 1) * (2 * pi / n_ax)
names(angles) <- cl_ord

# Concentric grid circles (inner r=0.18 offset like original Fig 1I + mid + outer r=1.0)
r_inner <- 0.18
scale_r <- function(val) r_inner + (1 - r_inner) * (val / rmax)

make_circle <- function(rad, grp) {
  th <- seq(0, 2 * pi, length.out = 180)
  data.frame(x = rad * cos(th), y = rad * sin(th), grp = grp)
}
circ_outer <- make_circle(1.0, "outer")
circ_mid   <- make_circle(scale_r(rmid), "mid")
circ_in    <- make_circle(r_inner, "inner")

spokes <- data.frame(
  cluster = cl_ord,
  x0 = r_inner * cos(angles), y0 = r_inner * sin(angles),
  x1 = 1.0 * cos(angles),     y1 = 1.0 * sin(angles),
  xl = 1.24 * cos(angles),    yl = 1.18 * sin(angles),
  stringsAsFactors = FALSE
)

poly_df <- do.call(rbind, lapply(dis_ord, function(d) {
  sub <- tab[tab$disease == d, ]
  vals <- sub$prop[match(cl_ord, sub$cluster)]
  vals[is.na(vals)] <- 0
  rr <- scale_r(vals)
  # close loop
  ang_c <- c(angles, angles[1])
  rr_c  <- c(rr, rr[1])
  data.frame(disease = d, x = rr_c * cos(ang_c), y = rr_c * sin(ang_c),
             is_pt = c(rep(TRUE, n_ax), FALSE), stringsAsFactors = FALSE)
}))
poly_df$disease <- factor(poly_df$disease, levels = dis_ord)
pal_i <- c("AS" = "#E89FA0", "OA" = "#6A8EC1", "PsA" = "#A9C86E", "RA" = "#5DA56D")[dis_ord]

ticks_df <- data.frame(
  x = c(-0.06, -0.06, -0.06),
  y = c(r_inner + 0.03, scale_r(rmid) + 0.03, 0.96),
  lbl = c("0", sprintf("%.2f", rmid), sprintf("%.2f", rmax))
)

p <- ggplot() +
  geom_polygon(data = circ_outer, aes(x = x, y = y), fill = "#EEF4FA", colour = "#333333", linewidth = 0.50) +
  geom_path(data = circ_mid, aes(x = x, y = y), colour = "#444444", linewidth = 0.42) +
  geom_polygon(data = circ_in, aes(x = x, y = y), fill = "white", colour = "#444444", linewidth = 0.45) +
  geom_segment(data = spokes, aes(x = x0, y = y0, xend = x1, yend = y1), colour = "#444444", linewidth = 0.42) +
  geom_path(data = poly_df, aes(x = x, y = y, colour = disease, group = disease), linewidth = 0.85) +
  geom_point(data = poly_df[poly_df$is_pt, ], aes(x = x, y = y, colour = disease), size = 2.4) +
  geom_text(data = spokes, aes(x = xl, y = yl, label = cluster),
            family = JTM_FONT, fontface = "bold", size = 3.2, colour = "#111111") +
  geom_text(data = ticks_df, aes(x = x, y = y, label = lbl),
            hjust = 1, family = JTM_FONT, fontface = "bold", size = 2.7, colour = "#111111") +
  scale_colour_manual(values = pal_i, name = NULL) +
  guides(colour = guide_legend(nrow = 1, override.aes = list(size = 3.2, linewidth = 0))) +
  coord_fixed(ratio = 1, xlim = c(-1.38, 1.38), ylim = c(-1.32, 1.32), clip = "off") +
  theme_void(base_family = JTM_FONT) +
  theme(
    legend.position = "bottom",
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 9.2, colour = "#111111"),
    legend.key.width = unit(4, "mm"),
    legend.margin = margin(0, 0, 2, 0),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(4, 4, 2, 10)
  )

save_panel_pdf_png(p, "fig01", "I", width_in = 3.45, height_in = 3.20)
