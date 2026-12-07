# src/panels/fig04/fig04_D.R — Native CellChat::netVisual_circle with zero-overlap outer labels (0 ghost spans)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave2.R"))

suppressPackageStartupMessages(library(CellChat))

cc <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "fig04_cellchat_gm.rds"))
grp_size <- as.numeric(table(cc@idents))
mat_w <- cc@net$weight
lbls  <- rownames(mat_w)
n_v   <- length(lbls)

# Blank vertex names prevent igraph from emitting hidden overlapping ghost PDF text spans
mat_nolab <- mat_w
rownames(mat_nolab) <- rep("", n_v)
colnames(mat_nolab) <- rep("", n_v)

angles <- seq(0, 2 * pi, length.out = n_v + 1L)[seq_len(n_v)]

draw_fn <- function() {
  par(mar = c(0.15, 0.15, 0.25, 0.15), xpd = TRUE)
  CellChat::netVisual_circle(
    mat_nolab,
    vertex.weight = grp_size,
    weight.scale = TRUE,
    label.edge = FALSE,
    vertex.label.color = NA,
    vertex.label.cex = 0.01,
    edge.width.max = 4.6,
    vertex.size.max = 7.4,
    margin = 0.50,
    title.name = ""
  )

  cx <- cos(angles)
  cy <- sin(angles)
  for (i in seq_len(n_v)) {
    if (abs(cy[i]) > 0.98) {
      # Exact top (90 deg) and bottom (270 deg) pole vertices: lift cleanly clear of neighbors (>8pt gap)
      lx <- cx[i] * 1.00
      ly <- cy[i] * 1.42
      adj_x <- 0.5
    } else if (abs(cy[i]) > 0.88) {
      # 72, 108, 252, 288 deg neighbors (|sin|=0.951): fan horizontally outward below pole line
      lx <- cx[i] * 1.48
      ly <- cy[i] * 1.13
      adj_x <- if (cx[i] > 0) 0.0 else 1.0
    } else if (abs(cy[i]) > 0.65) {
      lx <- cx[i] * 1.22
      ly <- cy[i] * 1.13
      adj_x <- if (cx[i] > 0) 0.0 else 1.0
    } else {
      lx <- cx[i] * 1.14
      ly <- cy[i] * 1.13
      adj_x <- if (cx[i] >= 0) 0.0 else 1.0
    }
    text(lx, ly, labels = lbls[i], cex = 0.36, col = INK_BLACK, adj = c(adj_x, 0.5), family = FONT_FAMILY)
  }
}

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig04", "fig04_D.pdf"), 2.46, 2.45, draw_fn = draw_fn)
