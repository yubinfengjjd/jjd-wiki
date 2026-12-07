# src/panels/fig07/fig07_L.R — CIBERSORT 22 circular correlation network (all 253 frozen edges, zero label overlap)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave3.R"))

suppressPackageStartupMessages(library(grid))

edges <- read.delim(file.path(PAPER_ROOT, "data_small", "fig07l_cibersort22_network_edges.tsv"), check.names = FALSE)

# Canonical 23-node circular order (MBDS at exact top 90 deg, 22 cells grouped by 8 families clockwise)
node_meta <- data.frame(
  id = c(
    "MBDS",
    "Neutrophils",
    "Eosinophils",
    "Mast_cells_resting", "Mast_cells_activated",
    "Dendritic_cells_resting", "Dendritic_cells_activated",
    "Monocytes", "Macrophages_M2", "Macrophages_M1", "Macrophages_M0",
    "NK_cells_resting", "NK_cells_activated",
    "T_cells_regulatory_(Tregs)", "T_cells_gamma_delta", "T_cells_follicular_helper",
    "T_cells_CD8", "T_cells_CD4_naive", "T_cells_CD4_memory_resting", "T_cells_CD4_memory_activated",
    "Plasma_cells", "B_cells_naive", "B_cells_memory"
  ),
  short_lbl = c(
    "MBDS",
    "Neutrophil", "Eosinophil",
    "Mast rest.", "Mast act.",
    "DC rest.", "DC act.",
    "Monocyte", "M2", "M1", "M0",
    "NK rest.", "NK act.",
    "Treg", "\u03b3\u03b4T", "Tfh",
    "CD8+", "CD4+ naive", "CD4+ mem. rest.", "CD4+ mem. act.",
    "Plasma", "B naive", "B memory"
  ),
  family = c(
    "MBDS",
    "Neutro", "Eosino",
    "Mast cell", "Mast cell",
    "MDC", "MDC",
    "Mono/Macro", "Mono/Macro", "Mono/Macro", "Mono/Macro",
    "NK", "NK",
    "T cell", "T cell", "T cell", "T cell", "T cell", "T cell", "T cell",
    "B cell", "B cell", "B cell"
  ),
  stringsAsFactors = FALSE
)

n_nodes <- nrow(node_meta)
# Start at top (pi/2) going clockwise so MBDS sits dead top-center matching original Fig 7L
angles <- pi / 2 - seq(0, 2 * pi, length.out = n_nodes + 1L)[seq_len(n_nodes)]
node_meta$x <- cos(angles)
node_meta$y <- sin(angles)

# Consume ALL 253 frozen edges; scale opacity & linewidth smoothly by |r| and significance
edges$x    <- node_meta$x[match(edges$source, node_meta$id)]
edges$y    <- node_meta$y[match(edges$source, node_meta$id)]
edges$xend <- node_meta$x[match(edges$target, node_meta$id)]
edges$yend <- node_meta$y[match(edges$target, node_meta$id)]
edges$sign <- ifelse(edges$r >= 0, "Positive cor", "Negative cor")
edges$abs_r <- abs(edges$r)
edges$is_sig <- !is.na(edges$q) & edges$q < 0.05
# Order weak edges behind strong/significant edges
edges <- edges[order(edges$is_sig, edges$abs_r), , drop = FALSE]

# Compute collision-free label positions (radial outward + staggered top/bottom pole neighbors -> 0 overlaps)
node_meta$lx <- node_meta$x * 1.18
node_meta$ly <- node_meta$y * 1.18
node_meta$hjust <- ifelse(node_meta$x > 0.10, 0.0, ifelse(node_meta$x < -0.10, 1.0, 0.5))
for (i in seq_len(n_nodes)) {
  if (node_meta$id[i] == "MBDS") {
    node_meta$lx[i] <- 0.0
    node_meta$ly[i] <- 1.32
    node_meta$hjust[i] <- 0.5
  } else if (node_meta$y[i] > 0.90) {
    # Neutrophil (top-right) & B memory (top-left): lift cleanly above Eosinophil / B naive
    node_meta$lx[i] <- node_meta$x[i] * 1.26
    node_meta$ly[i] <- node_meta$y[i] * 1.24
    node_meta$hjust[i] <- if (node_meta$x[i] >= 0) 0.0 else 1.0
  } else if (node_meta$y[i] > 0.78) {
    # Eosinophil & B naive: fan outward slightly lower
    node_meta$lx[i] <- node_meta$x[i] * 1.24
    node_meta$ly[i] <- node_meta$y[i] * 1.12
    node_meta$hjust[i] <- if (node_meta$x[i] >= 0) 0.0 else 1.0
  } else if (node_meta$y[i] < -0.94) {
    # Bottom-most pair (NK rest., NK act.): drop lower and spread outward
    node_meta$lx[i] <- node_meta$x[i] * 1.35
    node_meta$ly[i] <- node_meta$y[i] * 1.27
    node_meta$hjust[i] <- if (node_meta$x[i] >= 0) 0.0 else 1.0
  } else if (node_meta$y[i] < -0.82) {
    # M0 & Treg: fan horizontally outward away from NK rest./NK act.
    node_meta$lx[i] <- node_meta$x[i] * 1.32
    node_meta$ly[i] <- node_meta$y[i] * 1.12
    node_meta$hjust[i] <- if (node_meta$x[i] >= 0) 0.0 else 1.0
  }
}

pal_nodes <- c(MBDS = "#FFFFFF", PAL_7L_FAMILY)

p_net <- ggplot() +
  geom_segment(
    data = edges,
    aes(x = x, y = y, xend = xend, yend = yend, colour = sign,
        linewidth = ifelse(is_sig, 0.35 + 1.1 * abs_r, 0.12),
        alpha     = ifelse(is_sig, pmin(0.85, 0.25 + 1.4 * abs_r), 0.07)),
    show.legend = FALSE
  ) +
  geom_point(
    data = node_meta[node_meta$id != "MBDS", ],
    aes(x = x, y = y, fill = family),
    shape = 21, size = 3.1, colour = "#222222", stroke = 0.35, show.legend = FALSE
  ) +
  geom_point(
    data = node_meta[node_meta$id == "MBDS", ],
    aes(x = x, y = y),
    shape = 21, size = 3.6, fill = "white", colour = INK_BLACK, stroke = 0.85, show.legend = FALSE
  ) +
  geom_point(
    data = node_meta[node_meta$id == "MBDS", ],
    aes(x = x, y = y),
    shape = 16, size = 1.1, colour = INK_BLACK, show.legend = FALSE
  ) +
  geom_text(
    data = node_meta,
    aes(x = lx, y = ly, label = short_lbl, hjust = hjust),
    size = 4.6 / ggplot2::.pt, colour = INK_BLACK
  ) +
  scale_colour_manual(values = c("Positive cor" = "#E35D5D", "Negative cor" = "#5B9BD5"), guide = "none") +
  scale_fill_manual(values = pal_nodes, guide = "none") +
  scale_linewidth_identity() +
  scale_alpha_identity() +
  coord_equal(xlim = c(-1.88, 1.78), ylim = c(-1.40, 1.44), clip = "off") +
  theme_void() +
  theme(plot.margin = margin(6, 2, 0, 4))

draw_fn <- function() {
  pushViewport(viewport(x = 0.50, y = 0.61, width = 0.98, height = 0.77))
  grid.draw(ggplot2::ggplotGrob(p_net))
  popViewport()

  # Bottom boxed 8-family + Positive/Negative edge legend
  pushViewport(viewport(x = 0.50, y = 0.115, width = 0.94, height = 0.20))
  grid.rect(gp = gpar(fill = "white", col = INK_BLACK, lwd = 0.55))
  fams <- names(PAL_7L_FAMILY)
  xs4 <- c(0.05, 0.29, 0.53, 0.75)
  for (i in 1:4) {
    grid.points(x = unit(xs4[i], "npc"), y = unit(0.77, "npc"), pch = 16, size = unit(4.0, "pt"),
                gp = gpar(col = PAL_7L_FAMILY[fams[i]]))
    grid.text(fams[i], x = xs4[i] + 0.035, y = 0.77, just = c("left", "center"),
              gp = gpar(fontsize = 5.2, col = INK_BLACK, fontfamily = FONT_FAMILY))
  }
  for (i in 5:8) {
    j <- i - 4L
    grid.points(x = unit(xs4[j], "npc"), y = unit(0.47, "npc"), pch = 16, size = unit(4.0, "pt"),
                gp = gpar(col = PAL_7L_FAMILY[fams[i]]))
    grid.text(fams[i], x = xs4[j] + 0.035, y = 0.47, just = c("left", "center"),
              gp = gpar(fontsize = 5.2, col = INK_BLACK, fontfamily = FONT_FAMILY))
  }
  grid.lines(x = c(0.14, 0.21), y = c(0.18, 0.18), gp = gpar(col = "#E35D5D", lwd = 1.2))
  grid.text("Positive cor", x = 0.23, y = 0.18, just = c("left", "center"),
            gp = gpar(fontsize = 5.4, col = INK_BLACK, fontfamily = FONT_FAMILY))
  grid.lines(x = c(0.55, 0.62), y = c(0.18, 0.18), gp = gpar(col = "#5B9BD5", lwd = 1.2))
  grid.text("Negative cor", x = 0.64, y = 0.18, just = c("left", "center"),
            gp = gpar(fontsize = 5.4, col = INK_BLACK, fontfamily = FONT_FAMILY))
  popViewport()
}

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig07", "fig07_L.pdf"), 2.76, 2.56, draw_fn = draw_fn)
