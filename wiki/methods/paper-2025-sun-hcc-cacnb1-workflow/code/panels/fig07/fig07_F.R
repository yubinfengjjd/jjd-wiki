# src/panels/fig07/fig07_F.R — Native sigminer::show_sig_profile() consuming frozen fig07_sigminer_nmf.rds
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave3.R"))

suppressPackageStartupMessages({
  library(sigminer)
  library(grid)
})

# Consume native frozen sigminer Signature object directly
sig_obj <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "fig07_sigminer_nmf.rds"))
sig_mat <- sig_obj$sig_res$Signature.norm
sig_ids <- c("Sig1", "Sig2", "Sig3", "Sig4")

aet_map <- c(
  "COSMIC_5"  = "clock-like / unknown aetiology",
  "COSMIC_12" = "unknown aetiology (liver cancer)",
  "COSMIC_6"  = "defective DNA mismatch repair",
  "COSMIC_22" = "exposure to aristolochic acid"
)

sub_classes <- names(PAL_SBS6)
pal6 <- unname(PAL_SBS6)

# Call native sigminer::show_sig_profile() directly per signature (L1/L2)
sub_grobs <- lapply(sig_ids, function(s) {
  cm  <- unname(sig_obj$best_match[s])
  cs  <- unname(sig_obj$best_cos[s])
  ttl <- sprintf("Best match: %s [cosine-similarity: %.3f]\nAetiology: %s", cm, cs, unname(aet_map[cm]))
  p1  <- suppressMessages(suppressWarnings(
    sigminer::show_sig_profile(
      sig_mat[, s, drop = FALSE],
      mode = "SBS",
      style = "default",
      palette = pal6,
      rm_axis_text = TRUE,
      rm_panel_border = TRUE,
      rm_grid_line = TRUE,
      paint_axis_text = FALSE,
      bar_border_color = NA,
      bar_width = 0.74,
      x_lab = NULL,
      y_lab = NULL,
      base_size = 6.5,
      font_scale = 0.65
    )
  )) +
    scale_y_continuous(breaks = NULL, expand = c(0, 0)) +
    labs(title = ttl) +
    theme(
      plot.title       = element_text(size = 5.9, face = "italic", colour = INK_BLACK, hjust = 0.5,
                                      lineheight = 1.04, margin = margin(t = 1, b = 1)),
      strip.text.x     = element_blank(),
      strip.text.y     = element_blank(),
      strip.background = element_blank(),
      axis.title       = element_blank(),
      axis.title.x     = element_blank(),
      axis.title.y     = element_blank(),
      axis.text        = element_blank(),
      axis.text.x      = element_blank(),
      axis.text.y      = element_blank(),
      axis.ticks       = element_blank(),
      axis.ticks.x     = element_blank(),
      axis.ticks.y     = element_blank(),
      axis.line        = element_blank(),
      axis.line.x      = element_blank(),
      axis.line.y      = element_blank(),
      panel.spacing.x  = unit(0.6, "pt"),
      plot.margin      = margin(1, 2, 1, 2)
    )
  ggplot2::ggplotGrob(p1)
})

draw_fn <- function() {
  # Stack 4 native sigminer::show_sig_profile() grobs + 6-color baseline strips
  ys <- c(0.84, 0.61, 0.38, 0.15)
  x_left <- 0.055
  x_w    <- 0.79
  for (i in seq_along(sub_grobs)) {
    pushViewport(viewport(x = x_left + 0.5 * x_w, y = ys[i], width = x_w, height = 0.21))
    grid.draw(sub_grobs[[i]])
    popViewport()
    # Colored 6-substitution base track under each profile matching original Fig 7F
    seg_w <- (x_w - 0.025) / 6
    x0_b  <- x_left + 0.014
    for (k in 1:6) {
      grid.rect(
        x = x0_b + (k - 0.5) * seg_w, y = ys[i] - 0.105,
        width = seg_w * 0.96, height = 0.015,
        gp = gpar(fill = pal6[k], col = NA)
      )
    }
  }
  # Right-side vertical 6-substitution legend
  leg_ys <- seq(0.64, 0.34, length.out = 6)
  for (k in 1:6) {
    grid.rect(x = 0.885, y = leg_ys[k], width = 0.032, height = 0.026,
              gp = gpar(fill = pal6[k], col = NA))
    grid.text(sub_classes[k], x = 0.912, y = leg_ys[k], just = c("left", "center"),
              gp = gpar(fontsize = 6.4, col = INK_BLACK, fontfamily = FONT_FAMILY))
  }
}

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig07", "fig07_F.pdf"), 3.56, 2.45, draw_fn = draw_fn)
