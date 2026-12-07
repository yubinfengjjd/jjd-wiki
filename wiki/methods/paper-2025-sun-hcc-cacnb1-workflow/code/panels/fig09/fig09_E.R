# src/panels/fig09/fig09_E.R — Clinical C-index comparison (TCGA-LIHC & LIRI-JP, frozen Track A cindex +/- SE)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave4.R"))

suppressPackageStartupMessages(library(grid))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig09_clinical_cindex_compare.tsv"), check.names = FALSE)
trA <- df[df$track == "primary_leakage_free", , drop = FALSE]

make_cidx_bar <- function(coh_nm) {
  sub <- trA[trA$cohort == coh_nm, , drop = FALSE]
  sub <- sub[order(-sub$cindex), , drop = FALSE]
  sub$feature <- factor(sub$feature, levels = sub$feature)
  sub$x_idx   <- seq_len(nrow(sub))
  n_b <- nrow(sub)
  sub$fill_col <- PAL_9E_BARS[seq_len(n_b)]

  p <- ggplot(sub, aes(x = x_idx, y = cindex)) +
    geom_rect(aes(xmin = x_idx - 0.31, xmax = x_idx + 0.31, ymin = 0.40, ymax = cindex, fill = feature),
              colour = NA, show.legend = FALSE) +
    geom_errorbar(aes(ymin = pmax(cindex - se, 0.405), ymax = cindex + se),
                  width = 0.18, linewidth = 0.50, colour = INK_BLACK) +
    geom_text(aes(y = cindex + se + 0.012, label = sprintf("%.3f", cindex)),
              size = 6.2 / ggplot2::.pt, vjust = 0,
              fontface = ifelse(sub$feature == "GBM", "bold", "plain"),
              colour = INK_BLACK) +
    scale_fill_manual(values = setNames(sub$fill_col, as.character(sub$feature)), guide = "none") +
    scale_x_continuous(breaks = sub$x_idx, labels = as.character(sub$feature), limits = c(0.45, n_b + 0.55), expand = c(0, 0)) +
    scale_y_continuous(breaks = seq(0.4, 0.8, 0.1), labels = fmt_num_axis(1), expand = c(0, 0)) +
    coord_cartesian(ylim = c(0.40, 0.84), clip = "on") +
    labs(title = coh_nm, x = NULL, y = "C-index") +
    theme_sun_classic() +
    theme(
      plot.title   = element_text(size = 8.4, face = "bold", colour = INK_BLACK, hjust = 0.5, margin = margin(b = 3)),
      axis.title.y = element_text(size = 7.6, colour = INK_BLACK),
      axis.text.y  = element_text(size = 6.8, colour = INK_BLACK),
      axis.text.x  = element_text(size = 6.8, colour = INK_BLACK, angle = 40, hjust = 1, vjust = 1),
      plot.margin  = margin(6, 6, 4, 6)
    )
  gt <- ggplot2::ggplotGrob(p)
  p_idx <- which(gt$layout$name == "panel")[1]
  gt$widths[gt$layout$l[p_idx]]  <- grid::unit(140.0, "pt")
  gt$heights[gt$layout$t[p_idx]] <- grid::unit(90.0, "pt")
  gt
}

gt_tcga <- make_cidx_bar("TCGA-LIHC")
gt_liri <- make_cidx_bar("LIRI-JP")

draw_fn <- function() {
  # Crisp closed outer frame aligned with 9B-D cards above
  grid.rect(x = 0.51, y = 0.455, width = 0.97, height = 0.86,
            gp = gpar(fill = "white", col = INK_BLACK, lwd = 0.80))

  pushViewport(viewport(x = 0.275, y = 0.46, width = 0.46, height = 0.80))
  grid.draw(gt_tcga)
  popViewport()

  pushViewport(viewport(x = 0.745, y = 0.46, width = 0.46, height = 0.80))
  grid.draw(gt_liri)
  popViewport()
}

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig09", "fig09_E.pdf"), 5.64, 2.62, draw_fn = draw_fn)
