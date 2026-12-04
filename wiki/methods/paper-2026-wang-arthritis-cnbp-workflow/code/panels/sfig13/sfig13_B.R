#!/usr/bin/env Rscript
# SFig 13B: Native SpottedPy hotspot-vs-coldspot minimum distance split half-violins (GSM7146857 & GSM7146858)
# Directly binds frozen data_small/s14_spottedpy_native_distances_raw.tsv + frozen wilcox_p in
# data_small/s14_spottedpy_distances.tsv (STRICT ZERO inline stat calls!).
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(gghalves)
  library(patchwork)
})

root <- resolve_paper_root()
raw <- fread(file.path(root, "data_small", "s14_spottedpy_native_distances_raw.tsv"))
st  <- fread(file.path(root, "data_small", "s14_spottedpy_distances.tsv"))

# Detect numeric distance column cleanly
dist_col <- setdiff(colnames(raw), c("primary_variable", "comparison_variable", "primary_index", "batch", "hotspot_number"))[1]
stopifnot(!is.na(dist_col))

targets_keep <- c("c2l_CD56pos_CD16neg_NK_hot", "sig_ANXA1_FPR3_hot")
tgt_labels <- c(
  "c2l_CD56pos_CD16neg_NK_hot" = "CD56\u207ACD16\u207B NK hotspots",
  "sig_ANXA1_FPR3_hot"         = "ANXA1_FPR3 hotspots"
)

pal_hc <- c(
  "CNBP+ macrophage hotspots"  = "#F4CA64",
  "CNBP+ macrophage coldspots" = "#9CD4C0"
)
lbl_hc <- make_sup_expr_vec(names(pal_hc), bold_face = TRUE)
names(lbl_hc) <- names(pal_hc)

make_slide_plot <- function(slide_id, show_leg = FALSE) {
  d <- raw[batch == slide_id & comparison_variable %in% targets_keep &
           primary_variable %in% c("c2l_CNBP_pos_Mac_hot", "c2l_CNBP_pos_Mac_cold"),
           .(dist = as.numeric(get(dist_col)), primary_variable, comparison_variable)]
  d <- d[is.finite(dist)]
  d[, grp := ifelse(primary_variable == "c2l_CNBP_pos_Mac_hot",
                    "CNBP+ macrophage hotspots", "CNBP+ macrophage coldspots")]
  d[, grp := factor(grp, levels = names(pal_hc))]
  d[, target := factor(unname(tgt_labels[comparison_variable]), levels = unname(tgt_labels[targets_keep]))]

  # Summary medians & IQR for crisp black point-range overlay
  sum_dt <- d[, .(med = median(dist), q25 = quantile(dist, 0.25), q75 = quantile(dist, 0.75)), by = .(target, grp)]
  sum_dt[, x_pos := as.numeric(target) + ifelse(grp == "CNBP+ macrophage hotspots", -0.05, 0.05)]

  # Exact frozen Wilcoxon P from s14_spottedpy_distances.tsv (0 inline stat tests)
  p_nk   <- st[slide == slide_id & target == "c2l_CD56pos_CD16neg_NK_hot", wilcox_p][1]
  p_anxa <- st[slide == slide_id & target == "sig_ANXA1_FPR3_hot", wilcox_p][1]
  ymax <- max(d$dist, na.rm = TRUE)

  p_ann <- data.table(
    x = c(1.0, 2.0),
    y = c(ymax * 1.13, ymax * 1.13),
    lbl = c(fmt_p_expr(p_nk), fmt_p_expr(p_anxa))
  )

  ggplot(d, aes(x = target, y = dist)) +
    gghalves::geom_half_violin(
      data = d[grp == "CNBP+ macrophage hotspots"], aes(fill = grp), side = "l",
      colour = NA, alpha = 0.84, trim = TRUE, scale = "width", width = 0.42
    ) +
    gghalves::geom_half_violin(
      data = d[grp == "CNBP+ macrophage coldspots"], aes(fill = grp), side = "r",
      colour = NA, alpha = 0.84, trim = TRUE, scale = "width", width = 0.42
    ) +
    geom_segment(
      data = sum_dt, aes(x = x_pos, xend = x_pos, y = q25, yend = q75),
      colour = "#111111", linewidth = 0.72, inherit.aes = FALSE
    ) +
    geom_point(
      data = sum_dt, aes(x = x_pos, y = med),
      colour = "#111111", size = 1.9, shape = 16, inherit.aes = FALSE
    ) +
    geom_text(
      data = p_ann, aes(x = x, y = y, label = lbl), parse = TRUE,
      family = JTM_FONT, size = 3.0, colour = "#111111", inherit.aes = FALSE
    ) +
    scale_fill_manual(values = pal_hc, labels = lbl_hc, name = NULL) +
    scale_y_continuous(limits = c(0, ymax * 1.24), breaks = pretty_breaks(n = 5), expand = c(0.01, 0)) +
    labs(title = slide_id, x = NULL, y = "distance") +
    theme_jtm_box(base_size = 8.8) +
    theme(
      plot.title = element_text(size = 9.6, face = "bold", hjust = 0.5, margin = margin(b = 3)),
      axis.text.x = element_text(angle = 30, hjust = 1, vjust = 1, size = 8.2, face = "bold", colour = "#111111"),
      axis.text.y = element_text(size = 8.2, face = "bold", colour = "#111111"),
      axis.title.y = element_text(size = 9.0, face = "bold", colour = "#111111"),
      legend.position = if (show_leg) "right" else "none",
      legend.key.size = unit(4.0, "mm"),
      legend.text = element_text(family = JTM_FONT, face = "bold", size = 8.6, colour = "#111111"),
      plot.margin = margin(4, 10, 4, 8)
    )
}

p_all <- (make_slide_plot("GSM7146857", FALSE) | make_slide_plot("GSM7146858", TRUE)) +
  plot_layout(widths = c(1, 1), guides = "collect") &
  theme(legend.position = "right", plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig13", "B", width_in = 12.28, height_in = 3.45)
