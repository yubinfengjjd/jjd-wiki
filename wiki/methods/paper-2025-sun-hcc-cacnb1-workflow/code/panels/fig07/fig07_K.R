# src/panels/fig07/fig07_K.R — 4-row comprehensive summary card table (verbatim frozen fig07_summary_card_table.tsv)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave3.R"))

suppressPackageStartupMessages(library(grid))

tbl <- read.delim(file.path(PAPER_ROOT, "data_small", "fig07_summary_card_table.tsv"), check.names = FALSE)

wrap_str <- function(s, w = 22) {
  paste(strwrap(fmt_minus(as.character(s)), width = w), collapse = "\n")
}

draw_fn <- function() {
  # Offset slightly right/down so panel letter K never collides with top-left rule
  x_left <- 0.04
  x_c1   <- 0.28
  x_c2   <- 0.635
  x_right <- 0.99

  # Top header badges
  grid.rect(x = 0.5 * (x_c1 + x_c2), y = 0.915, width = (x_c2 - x_c1) - 0.02, height = 0.11,
            gp = gpar(fill = "#2B6A99", col = NA))
  grid.text("Low MBDS", x = 0.5 * (x_c1 + x_c2), y = 0.915,
            gp = gpar(fontsize = 7.6, fontface = "bold", col = "white", fontfamily = FONT_FAMILY))

  grid.rect(x = 0.5 * (x_c2 + x_right), y = 0.915, width = (x_right - x_c2) - 0.02, height = 0.11,
            gp = gpar(fill = "#E56B24", col = NA))
  grid.text("High MBDS", x = 0.5 * (x_c2 + x_right), y = 0.915,
            gp = gpar(fontsize = 7.6, fontface = "bold", col = "white", fontfamily = FONT_FAMILY))

  y_top <- 0.84
  y_bot <- 0.04
  n_r   <- nrow(tbl)
  rh    <- (y_top - y_bot) / n_r

  # Clean white table cells with crisp colored top accent bars & dividers (zero text-on-filled-rect overlap)
  grid.lines(x = c(x_c1, x_c1), y = c(y_bot, y_top), gp = gpar(col = "#CCCCCC", lwd = 0.65))
  grid.lines(x = c(x_c2, x_c2), y = c(y_bot, y_top), gp = gpar(col = "#CCCCCC", lwd = 0.65))

  # Outer frame & row dividers
  grid.rect(x = 0.5 * (x_left + x_right), y = 0.5 * (y_top + y_bot),
            width = x_right - x_left, height = y_top - y_bot, gp = gpar(fill = NA, col = INK_BLACK, lwd = 0.95))
  for (i in seq_len(n_r - 1L)) {
    yi <- y_top - i * rh
    grid.lines(x = c(x_left, x_right), y = c(yi, yi), gp = gpar(col = INK_BLACK, lwd = 0.80))
  }

  for (i in seq_len(n_r)) {
    yc <- y_top - (i - 0.5) * rh
    grid.text(wrap_str(tbl$category[i], 12), x = 0.5 * (x_left + x_c1), y = yc,
              gp = gpar(fontsize = 6.2, fontface = "bold", col = INK_BLACK, fontfamily = FONT_FAMILY, lineheight = 1.02))
    grid.text(wrap_str(tbl$low_mbds[i], 20), x = 0.5 * (x_c1 + x_c2), y = yc,
              gp = gpar(fontsize = 5.4, col = INK_BLACK, fontfamily = FONT_FAMILY, lineheight = 1.02))
    grid.text(wrap_str(tbl$high_mbds[i], 20), x = 0.5 * (x_c2 + x_right), y = yc,
              gp = gpar(fontsize = 5.4, col = INK_BLACK, fontfamily = FONT_FAMILY, lineheight = 1.02))
  }
}

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig07", "fig07_K.pdf"), 2.64, 2.02, draw_fn = draw_fn)
