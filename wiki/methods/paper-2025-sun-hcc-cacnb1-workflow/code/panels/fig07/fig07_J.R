# src/panels/fig07/fig07_J.R — Focal & Arm-level CNV load mean +/- SE bar plots (honest ns from frozen Wilcoxon p)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave3.R"))

suppressPackageStartupMessages(library(grid))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig07_cnv_load_focal_arm.tsv"), check.names = FALSE)
df$mbds_group <- factor(df$mbds_group, levels = c("MBDS-low", "MBDS-high"))

make_cnv_bar <- function(col_nm, title_txt, p_val, show_y = TRUE) {
  agg <- df %>%
    group_by(mbds_group) %>%
    summarise(
      mu = mean(.data[[col_nm]], na.rm = TRUE),
      se = sd(.data[[col_nm]], na.rm = TRUE) / sqrt(sum(is.finite(.data[[col_nm]]))),
      .groups = "drop"
    )
  y_top <- max(agg$mu + agg$se) * 1.24
  st_lbl <- p_to_star(p_val, "ns")

  ggplot(agg, aes(x = mbds_group, y = mu, fill = mbds_group)) +
    geom_col(width = 0.62, colour = NA, show.legend = FALSE) +
    geom_errorbar(aes(ymin = mu - se, ymax = mu + se), width = 0.16, colour = INK_BLACK, linewidth = 0.55) +
    annotate("text", x = 1.5, y = max(agg$mu + agg$se) * 1.13, label = st_lbl,
             fontface = "bold", size = 8.4 / ggplot2::.pt, colour = INK_BLACK) +
    scale_fill_manual(values = c("MBDS-low" = "#2B6A99", "MBDS-high" = "#E56B24"), guide = "none") +
    scale_y_continuous(limits = c(0, y_top), breaks = pretty(c(0, y_top), n = 4),
                       labels = fmt_num_axis(), expand = c(0, 0)) +
    labs(title = title_txt, x = NULL, y = if (show_y) "CNV load" else NULL) +
    theme_sun_classic() +
    theme(
      plot.title   = element_text(size = 8.4, colour = INK_BLACK, hjust = 0.5, margin = margin(b = 2)),
      axis.title.y = element_text(size = 8.2, colour = INK_BLACK),
      axis.text.y  = element_text(size = 7.0, colour = INK_BLACK),
      axis.text.x  = element_blank(),
      axis.ticks.x = element_blank(),
      plot.margin  = margin(12, 3, 4, if (show_y) 10 else 2)
    )
}

p1 <- make_cnv_bar("focal_cnv_load", "Focal",     df$focal_wilcox_p[1], show_y = TRUE)
p2 <- make_cnv_bar("arm_cnv_load",   "Arm-level", df$arm_wilcox_p[1],   show_y = FALSE)

draw_fn <- function() {
  pushViewport(viewport(x = 0.28, y = 0.50, width = 0.54, height = 1.00))
  grid.draw(ggplot2::ggplotGrob(p1))
  popViewport()
  pushViewport(viewport(x = 0.77, y = 0.50, width = 0.46, height = 1.00))
  grid.draw(ggplot2::ggplotGrob(p2))
  popViewport()
}

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig07", "fig07_J.pdf"), 2.30, 2.02, draw_fn = draw_fn)
