# src/panels/fig07/fig07_I.R — Dual genome-wide 5 Mb CNV amp/del proxy tracks (HONEST label, NOT GISTIC2 G-score)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave3.R"))

suppressPackageStartupMessages(library(grid))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig07i_cnv_bin5mb_proxy.tsv"), check.names = FALSE)
df <- df[order(df$mbds_group, df$chr_num, df$bin_mb), , drop = FALSE]

# Build shared genome-wide x coordinate across chr 1..22
chr_lens <- df %>%
  group_by(chr_num) %>%
  summarise(max_mb = max(bin_mb) + 5, .groups = "drop") %>%
  arrange(chr_num) %>%
  mutate(cum_start = c(0, head(cumsum(max_mb), -1)),
         cum_end   = cumsum(max_mb),
         parity    = ifelse(chr_num %% 2 == 1, "odd", "even"))

df <- df %>%
  left_join(chr_lens[, c("chr_num", "cum_start")], by = "chr_num") %>%
  mutate(
    x_pos = cum_start + bin_mb,
    gain_col = ifelse(amp_proxy_score >= 0.15, "CNV Gain", "|Proxy| < 0.15"),
    loss_col = ifelse(del_proxy_score <= -0.15, "CNV Loss", "|Proxy| < 0.15")
  )

y_lim <- max(abs(c(df$amp_proxy_score, df$del_proxy_score)), 0.55, na.rm = TRUE) * 1.08

make_cnv_track <- function(grp_nm, title_txt, show_y = TRUE) {
  sub <- df[df$mbds_group == grp_nm, , drop = FALSE]
  ggplot(sub) +
    geom_col(aes(x = x_pos, y = amp_proxy_score, fill = gain_col), width = 5.0, colour = NA) +
    geom_col(aes(x = x_pos, y = del_proxy_score, fill = loss_col), width = 5.0, colour = NA) +
    geom_rect(data = chr_lens,
              aes(xmin = cum_start, xmax = cum_end, ymin = -0.025, ymax = 0.025, fill = parity),
              inherit.aes = FALSE, show.legend = FALSE) +
    scale_fill_manual(
      values = c("CNV Gain" = "#E31A1C", "CNV Loss" = "#1F5CE6", "|Proxy| < 0.15" = "#BDBDBD",
                 "odd" = "#111111", "even" = "#FFFFFF"),
      breaks = c("CNV Gain", "CNV Loss", "|Proxy| < 0.15"),
      name = NULL
    ) +
    scale_x_continuous(expand = c(0.01, 0.01)) +
    scale_y_continuous(limits = c(-y_lim, y_lim), breaks = pretty(c(-y_lim, y_lim), n = 5),
                       labels = fmt_num_axis(1)) +
    labs(title = title_txt, x = NULL, y = if (show_y) "5 Mb CNV amp/del proxy" else NULL) +
    theme_sun_box() +
    theme(
      plot.title   = element_text(size = 8.4, colour = INK_BLACK, hjust = 0.5, margin = margin(b = 2)),
      axis.title.y = element_text(size = 7.4, colour = INK_BLACK),
      axis.text.y  = if (show_y) element_text(size = 7.0, colour = INK_BLACK) else element_blank(),
      axis.ticks.y = if (show_y) element_line(colour = INK_BLACK, linewidth = 0.45) else element_blank(),
      axis.text.x  = element_blank(),
      axis.ticks.x = element_blank(),
      legend.position = c(0.76, 0.85),
      legend.background = element_rect(fill = alpha("white", 0.92), colour = INK_BLACK, linewidth = 0.35),
      legend.key.height = unit(6.5, "pt"),
      legend.key.width  = unit(6.5, "pt"),
      legend.text = element_text(size = 5.8, colour = INK_BLACK),
      legend.margin = margin(1.5, 2.5, 1.5, 2.5),
      plot.margin = margin(10, 3, 4, if (show_y) 10 else 2)
    )
}

p_lo <- make_cnv_track("MBDS-low",  "MBDS-low HCC",  show_y = TRUE)
p_hi <- make_cnv_track("MBDS-high", "MBDS-high HCC", show_y = FALSE)

draw_fn <- function() {
  gt1 <- ggplot2::ggplotGrob(p_lo)
  gt2 <- ggplot2::ggplotGrob(p_hi)
  # Lock exact identical genomic width across both cohorts
  i1 <- which(gt1$layout$name == "panel")[1]
  i2 <- which(gt2$layout$name == "panel")[1]
  gt1$widths[gt1$layout$l[i1]] <- grid::unit(158.0, "pt")
  gt2$widths[gt2$layout$l[i2]] <- grid::unit(158.0, "pt")

  pushViewport(viewport(x = 0.275, y = 0.50, width = 0.54, height = 1.00))
  grid.draw(gt1)
  popViewport()
  pushViewport(viewport(x = 0.765, y = 0.50, width = 0.46, height = 1.00))
  grid.draw(gt2)
  popViewport()
}

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig07", "fig07_I.pdf"), 5.28, 2.02, draw_fn = draw_fn)
