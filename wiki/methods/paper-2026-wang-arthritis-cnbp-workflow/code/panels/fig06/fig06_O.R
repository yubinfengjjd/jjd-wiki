#!/usr/bin/env Rscript
# Fig 6O: GSE243917 CD14/CD163/S100A8/S100A9 inflammatory module spectral-gradient ridges across top 7 subtypes
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggridges)
})

root <- resolve_paper_root()
dt <- fread(file.path(root, "data_small", "val_gse243917_thin.tsv.gz"),
            select = c("ct_subtype", "expr_CD14", "expr_CD163", "expr_S100A8", "expr_S100A9"))
dt[, sid := sub(":.*$", "", ct_subtype)]
top7 <- names(head(sort(table(dt$sid), decreasing = TRUE), 7L))
dt <- dt[sid %in% top7]
dt[, score := (expr_CD14 + expr_CD163 + expr_S100A8 + expr_S100A9) / 4]
dt[, sid := factor(sid, levels = rev(top7))]

kw_p <- kruskal.test(score ~ sid, data = dt)$p.value
q_hi <- quantile(dt$score, 0.995, na.rm = TRUE)

p <- ggplot(dt, aes(x = score, y = sid, fill = after_stat(density))) +
  ggridges::geom_density_ridges_gradient(scale = 1.35, rel_min_height = 0.01, colour = "#222222", linewidth = 0.35) +
  annotate("text", x = q_hi * 0.03, y = 8.45, label = fmt_p_expr(kw_p), parse = TRUE,
           family = JTM_FONT, size = 2.85, hjust = 0, colour = "#111111") +
  scale_fill_gradientn(
    colours = c("#2B5B84", "#54A4A6", "#E5DF76", "#E07B39", "#C52A2A"),
    name = "Cell density",
    breaks = range,
    guide = guide_colorbar(
      direction = "horizontal",
      title.position = "top",
      barwidth = unit(15, "mm"),
      barheight = unit(2.0, "mm"),
      ticks = FALSE,
      frame.colour = "#222222",
      frame.linewidth = 0.35
    )
  ) +
  scale_x_continuous(limits = c(0, q_hi * 1.05), breaks = pretty_breaks(n = 4)) +
  scale_y_discrete(expand = expansion(mult = c(0.05, 0.44))) +
  labs(title = "CD14/CD163/S100A8/9 (4-gene proxy)", x = "Mean gene expression", y = NULL) +
  theme_jtm_open(base_size = 8.6) +
  theme(
    plot.title = element_text(size = 8.6, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.text.y = element_text(size = 7.8, face = "bold"),
    legend.position = c(0.76, 0.93),
    legend.title = element_text(size = 7.2, face = "bold"),
    legend.text = element_blank(),
    plot.margin = margin(8, 8, 4, 8)
  )

save_panel_pdf_png(p, "fig06", "O", width_in = 3.26, height_in = 3.65)
