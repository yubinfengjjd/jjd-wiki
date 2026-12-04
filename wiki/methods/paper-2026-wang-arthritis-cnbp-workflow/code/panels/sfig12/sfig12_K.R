#!/usr/bin/env Rscript
# SFig 12K: GSE46750 OA (Normal/reactive vs Inflammatory) narrow portrait split half-violin + inner boxplots
# Matches Original SFig 12K portrait proportions (~0.60-0.72 plot-area aspect) & stacked 2-row bottom legend.
# Reads exact frozen Wilcoxon P directly from data_small/s12_group_wilcox.tsv (ZERO inline stat calls!).
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(gghalves)
})

root <- resolve_paper_root()
bk <- fread(file.path(root, "data_small", "s12_bulk_scores.tsv"))
st <- fread(file.path(root, "data_small", "s12_group_wilcox.tsv"))

d <- bk[dataset == "GSE46750" & group %in% c("Normal_Reactive", "Inflammatory") & is.finite(NK_CD56_prov)]
d[, grp := ifelse(group == "Normal_Reactive", "Normal/reactive", "Inflammatory")]
d[, grp := factor(grp, levels = c("Normal/reactive", "Inflammatory"))]

wp <- st[dataset == "GSE46750" & signature == "NK_CD56_prov", p_value][1]
p_lbl <- fmt_p_expr(wp)

kde_max <- max(sapply(levels(d$grp), function(g) {
  vals <- d[grp == g, NK_CD56_prov]
  max(density(vals)$x, max(vals))
}))
kde_min <- min(sapply(levels(d$grp), function(g) {
  vals <- d[grp == g, NK_CD56_prov]
  min(density(vals)$x, min(vals))
}))
kspan <- max(kde_max - kde_min, 0.1)

pal_k <- c("Normal/reactive" = "#D8C4DC", "Inflammatory" = "#B888BA")

p <- ggplot(d, aes(x = 1, y = NK_CD56_prov)) +
  gghalves::geom_half_violin(
    data = d[grp == "Normal/reactive"], aes(fill = grp), side = "l",
    colour = NA, alpha = 0.85, trim = FALSE, scale = "width", width = 0.44
  ) +
  gghalves::geom_half_violin(
    data = d[grp == "Inflammatory"], aes(fill = grp), side = "r",
    colour = NA, alpha = 0.85, trim = FALSE, scale = "width", width = 0.44
  ) +
  geom_boxplot(
    data = d[grp == "Normal/reactive"], aes(x = 0.92, y = NK_CD56_prov, fill = grp),
    width = 0.11, outlier.shape = NA, colour = "#222222", linewidth = 0.45, show.legend = FALSE
  ) +
  geom_boxplot(
    data = d[grp == "Inflammatory"], aes(x = 1.08, y = NK_CD56_prov, fill = grp),
    width = 0.11, outlier.shape = NA, colour = "#222222", linewidth = 0.45, show.legend = FALSE
  ) +
  annotate("text", x = 1.0, y = kde_max + 0.08 * kspan, label = p_lbl, parse = TRUE,
           family = JTM_FONT, size = 3.0, colour = "#111111") +
  scale_fill_manual(values = pal_k, name = NULL) +
  guides(fill = guide_legend(ncol = 1)) +
  scale_x_continuous(limits = c(0.45, 1.55), expand = c(0, 0)) +
  scale_y_continuous(limits = c(kde_min - 0.04 * kspan, kde_max + 0.20 * kspan), breaks = pretty_breaks(n = 5)) +
  labs(title = "GSE46750 OA", x = NULL, y = expression(bold("CD56"^"+" * "CD16"^"\u2212" * " NK"))) +
  theme_jtm_box(base_size = 8.4) +
  theme(
    plot.title = element_text(size = 9.4, face = "bold", hjust = 0.5, margin = margin(b = 3)),
    axis.text.x = element_blank(),
    axis.ticks.x = element_blank(),
    axis.text.y = element_text(size = 8.0, face = "bold"),
    axis.title.y = element_text(size = 8.4, face = "bold"),
    legend.position = "bottom",
    legend.key.size = unit(3.8, "mm"),
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 8.2),
    legend.margin = margin(2, 0, 0, 0),
    plot.margin = margin(4, 8, 2, 6)
  )

save_panel_pdf_png(p, "sfig12", "K", width_in = 2.38, height_in = 3.36)
