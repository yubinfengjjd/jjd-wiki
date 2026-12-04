#!/usr/bin/env Rscript
# Fig 3E (Plan A Full Backfill): 1:1 Single-cell 10 HLA-* genes x 8 Synovium myeloid subclusters bubble dotplot
# Directly binds data_small/s6_syn_mye_hla_dotplot.tsv (exact mean_expr, zscore_expr, pct_exp across 42,634 cells)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages(library(data.table))

root <- resolve_paper_root()
dt <- fread(file.path(root, "data_small", "s6_syn_mye_hla_dotplot.tsv"))

hla_genes <- c("HLA-DPB1", "HLA-DPA1", "HLA-DRB1", "HLA-DQA1", "HLA-DQB1",
               "HLA-DRA", "HLA-C", "HLA-B", "HLA-A", "HLA-E")
stopifnot(all(hla_genes %in% dt$gene), all(SYN_MYE_LEVELS %in% dt$subcluster))

dt <- dt[gene %in% hla_genes & subcluster %in% SYN_MYE_LEVELS]
dt[, gene := factor(gene, levels = hla_genes)]
dt[, subcluster := factor(subcluster, levels = SYN_MYE_LEVELS)]
dt[, pct_frac := pmin(pmax(pct_exp / 100, 0), 1)]
# Cap z-score visual ramp symmetrically at [-1.8, 1.8] while preserving real values in source table
dt[, z_plot := pmin(pmax(zscore_expr, -1.8), 1.8)]

lbl_y <- make_sup_expr_vec(SYN_MYE_SHORT[SYN_MYE_LEVELS], bold_face = TRUE)

p <- ggplot(dt, aes(x = gene, y = subcluster)) +
  geom_point(aes(size = pct_frac, fill = z_plot), shape = 21, colour = "#222222", stroke = 0.48) +
  scale_fill_gradient2(
    low = "#FFFFFF", mid = "#F5DFD7", high = "#C84B31", midpoint = 0,
    limits = c(-1.8, 1.8),
    breaks = c(-1, 0, 1),
    labels = fmt_minus(c("-1", "0", "1")),
    name = "Z-score expression",
    guide = guide_colorbar(
      direction = "horizontal",
      title.position = "top",
      barwidth = unit(24, "mm"),
      barheight = unit(2.6, "mm"),
      ticks.colour = "#111111",
      frame.colour = "#222222",
      frame.linewidth = 0.40
    )
  ) +
  scale_size_area(
    max_size = 5.4,
    limits = c(0, 1),
    breaks = c(0.25, 0.50, 0.75),
    labels = c("0.25", "0.50", "0.75"),
    name = "Percent",
    guide = guide_legend(
      direction = "horizontal",
      title.position = "top",
      override.aes = list(fill = "#222222", colour = "#222222")
    )
  ) +
  scale_y_discrete(labels = lbl_y) +
  labs(x = NULL, y = NULL) +
  theme_jtm_box(base_size = 9.0) +
  theme(
    axis.text.x = element_text(size = 7.6, face = "bold", angle = 45, hjust = 1, vjust = 1),
    axis.text.y = element_text(size = 8.0, face = "bold"),
    legend.position = "bottom",
    legend.box = "horizontal",
    legend.box.spacing = unit(2, "mm"),
    legend.title = element_text(size = 7.6, face = "bold"),
    legend.text  = element_text(size = 7.2, face = "bold"),
    plot.margin = margin(8, 8, 4, 10)
  )

save_panel_pdf_png(p, "fig03", "E", width_in = 4.65, height_in = 3.55)
