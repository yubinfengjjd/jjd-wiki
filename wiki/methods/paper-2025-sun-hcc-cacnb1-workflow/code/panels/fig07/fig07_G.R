# src/panels/fig07/fig07_G.R — Dual stacked donut charts of 4 COSMIC signatures in MBDS-low vs MBDS-high
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave3.R"))

suppressPackageStartupMessages(library(grid))

st <- read.delim(file.path(PAPER_ROOT, "data_small", "fig07h_cosmic_group_stats.tsv"), check.names = FALSE)
sig_ord <- c("COSMIC_5", "COSMIC_12", "COSMIC_6", "COSMIC_22")
st <- st[match(sig_ord, st$signature), , drop = FALSE]

make_donut <- function(props, center_lbl) {
  d <- data.frame(
    sig = factor(sig_ord, levels = sig_ord),
    val = props / sum(props)
  )
  d$ymax <- cumsum(d$val)
  d$ymin <- c(0, head(d$ymax, -1))
  d$ymid <- 0.5 * (d$ymin + d$ymax)
  d$pct  <- sprintf("%.1f%%", d$val * 100)

  ggplot(d, aes(ymax = ymax, ymin = ymin, xmax = 2.0, xmin = 1.05, fill = sig)) +
    geom_rect(colour = "white", linewidth = 0.45, show.legend = FALSE) +
    geom_text(aes(x = 1.54, y = ymid, label = pct), colour = "white",
              fontface = "bold", size = 5.4 / ggplot2::.pt) +
    annotate("text", x = 0.0, y = 0.0, label = center_lbl,
             size = 6.8 / ggplot2::.pt, fontface = "bold", colour = INK_BLACK, lineheight = 0.95) +
    coord_polar(theta = "y", start = 0) +
    xlim(c(0, 2.05)) +
    scale_fill_manual(values = PAL_COSMIC4, guide = "none") +
    theme_void() +
    theme(plot.margin = margin(0, 0, 0, 0))
}

p_top <- make_donut(st$mean_prop_low,  "MBDS\nlow")
p_bot <- make_donut(st$mean_prop_high, "MBDS\nhigh")

leg_labels <- c(
  "COSMIC_5\n(clock-like)",
  "COSMIC_12\n(unknown)",
  "COSMIC_6\n(dMMR)",
  "COSMIC_22\n(AA exposure)"
)
leg_cols <- unname(PAL_COSMIC4[sig_ord])

draw_fn <- function() {
  pushViewport(viewport(x = 0.32, y = 0.72, width = 0.56, height = 0.48))
  grid.draw(ggplot2::ggplotGrob(p_top))
  popViewport()
  pushViewport(viewport(x = 0.32, y = 0.25, width = 0.56, height = 0.48))
  grid.draw(ggplot2::ggplotGrob(p_bot))
  popViewport()

  # Right vertical 4-signature legend
  ys <- seq(0.76, 0.22, length.out = 4)
  for (i in 1:4) {
    grid.rect(x = 0.62, y = ys[i], width = 0.045, height = 0.045,
              gp = gpar(fill = leg_cols[i], col = NA))
    grid.text(leg_labels[i], x = 0.66, y = ys[i], just = c("left", "center"),
              gp = gpar(fontsize = 6.2, col = INK_BLACK, fontfamily = FONT_FAMILY, lineheight = 1.0))
  }
}

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig07", "fig07_G.pdf"), 2.16, 2.45, draw_fn = draw_fn)
