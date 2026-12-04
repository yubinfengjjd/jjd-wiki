#!/usr/bin/env Rscript
# Fig 4C (Plan A Full Backfill): 100% REAL ORIGINAL SPATIAL ssGSEA ENDPOINTS (MHC class II, Acute inflammation, T cell diff)
# Directly binds data_small/s14_spottedpy_ssgsea_distances_raw.tsv (direction == "celltype_to_pathway")
# Uniform horizontal split-half violins + median/IQR + exact Wilcoxon P values for GSM7146857 & GSM7146858.
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(gghalves)
  library(patchwork)
})

root <- resolve_paper_root()
raw <- fread(file.path(root, "data_small", "s14_spottedpy_ssgsea_distances_raw.tsv"))
setnames(raw, make.unique(names(raw)))

# Exact 3 original Fig 4C spatial ssGSEA endpoints in exact bottom-to-top order matching Original Fig 4C
sig_map <- c(
  "ssgsea_MHC_CLASS_II_REACTOME_hot" = "MHC class II molecules hotspots",
  "ssgsea_ACUTE_INFLAMMATION_hot"    = "Regulation of acute inflammatory\nresponse to antigenic stimulus hotspots",
  "ssgsea_T_CELL_DIFF_hot"           = "T cell differentiation involved\nin immune response hotspots"
)

sub <- raw[
  direction == "celltype_to_pathway" &
  comparison_variable %in% names(sig_map) &
  primary_variable %in% c("c2l_CNBP_pos_Mac_hot", "c2l_CNBP_pos_Mac_cold")
]
sub[, sig := factor(sig_map[comparison_variable], levels = unname(sig_map))]
sub[, grp := factor(ifelse(primary_variable == "c2l_CNBP_pos_Mac_hot",
                           "CNBP+ macrophage hotspots", "CNBP+ macrophage coldspots"),
                    levels = c("CNBP+ macrophage hotspots", "CNBP+ macrophage coldspots"))]

make_slide_violin <- function(slide_id, show_y = TRUE) {
  d <- sub[batch == slide_id]
  sum_dt <- d[, .(
    med = median(min_distance, na.rm = TRUE),
    q25 = quantile(min_distance, 0.25, na.rm = TRUE),
    q75 = quantile(min_distance, 0.75, na.rm = TRUE)
  ), by = .(sig, grp)]

  p_dt <- d[, .(
    pval = suppressWarnings(wilcox.test(
      min_distance[grp == "CNBP+ macrophage hotspots"],
      min_distance[grp == "CNBP+ macrophage coldspots"]
    )$p.value)
  ), by = sig]
  xmax <- max(d$min_distance, na.rm = TRUE)
  p_dt[, x_pos := xmax * 0.70]
  p_dt[, lbl := vapply(pval, fmt_p_expr, character(1))]
  sum_dt[, y_num := as.numeric(sig) + ifelse(grp == "CNBP+ macrophage hotspots", 0.08, -0.08)]

  ggplot(d, aes(x = sig, y = min_distance, fill = grp)) +
    gghalves::geom_half_violin(
      data = d[grp == "CNBP+ macrophage hotspots"], side = "r",
      colour = NA, alpha = 0.85, trim = TRUE, scale = "width", width = 0.42
    ) +
    gghalves::geom_half_violin(
      data = d[grp == "CNBP+ macrophage coldspots"], side = "l",
      colour = NA, alpha = 0.85, trim = TRUE, scale = "width", width = 0.42
    ) +
    geom_segment(
      data = sum_dt, aes(x = y_num, xend = y_num, y = q25, yend = q75),
      inherit.aes = FALSE, colour = "#111111", linewidth = 0.55
    ) +
    geom_point(
      data = sum_dt, aes(x = y_num, y = med),
      inherit.aes = FALSE, colour = "#111111", size = 2.2
    ) +
    geom_text(
      data = p_dt, aes(x = as.numeric(sig) + 0.28, y = x_pos, label = lbl),
      inherit.aes = FALSE, parse = TRUE, family = JTM_FONT, size = 2.65, colour = "#111111"
    ) +
    scale_fill_manual(values = PAL_HOT_COLD, guide = "none") +
    scale_y_continuous(limits = c(0, xmax * 1.14), breaks = pretty_breaks(n = 4), expand = c(0.02, 0)) +
    coord_flip() +
    labs(title = slide_id, x = NULL, y = "distance") +
    theme_jtm_box(base_size = 9.0) +
    theme(
      plot.title = element_text(size = 9.6, face = "bold", hjust = 0.5, margin = margin(b = 2)),
      axis.text.y = if (show_y) element_text(size = 7.4, face = "bold", lineheight = 0.84) else element_blank(),
      axis.ticks.y = if (show_y) element_line(colour = "#111111", linewidth = 0.45) else element_blank(),
      plot.margin = margin(4, 6, 4, 4)
    )
}

v1 <- make_slide_violin("GSM7146857", show_y = TRUE)
v2 <- make_slide_violin("GSM7146858", show_y = FALSE)

leg_df <- data.frame(
  y = c(0.36, 0.16),
  col = unname(PAL_HOT_COLD),
  lbl = c('bold("CNBP"^"+"*" macrophage hotspots")', 'bold("CNBP"^"+"*" macrophage coldspots")')
)
p_leg <- ggplot(leg_df) +
  geom_tile(aes(x = 0.08, y = y), fill = leg_df$col, width = 0.10, height = 0.12) +
  geom_text(aes(x = 0.17, y = y, label = lbl), parse = TRUE, hjust = 0, family = JTM_FONT, size = 2.55, colour = "#111111") +
  coord_cartesian(xlim = c(0, 1.58), ylim = c(0, 1.0), expand = FALSE) +
  theme_void() +
  theme(plot.margin = margin(4, 0, 6, 2))

p_all <- (p_leg | v1 | v2) + plot_layout(widths = c(0.22, 0.50, 0.28)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "fig04", "C", width_in = 9.30, height_in = 2.05)
