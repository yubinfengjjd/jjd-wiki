#!/usr/bin/env Rscript
# SFig 2H: PB myeloid 15-marker x 12-subcluster DotPlot (s_wave2to4_subcluster_markers_summary.tsv, pale-green-to-steel-blue)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages(library(data.table))

root <- resolve_paper_root()
mk <- fread(file.path(root, "data_small", "s_wave2to4_subcluster_markers_summary.tsv"))[compartment == "PB_Myeloid"]
mk <- mk[subcluster %in% PB_MYE_LEVELS]

gene_ord <- c("CD14", "S100A8", "S100A9", "IL1B", "FCGR3A", "CNBP", "MYC", "ENO1", "LDHA", "LDHB", "PKM", "ICAM1", "CSRNP1", "TNFSF14", "HLA-DRA")
gene_ord <- gene_ord[gene_ord %in% unique(mk$gene)]
mk[, gene := factor(gene, levels = gene_ord)]
mk[, subcluster := factor(subcluster, levels = PB_MYE_LEVELS)]
mk[, z_expr := as.numeric(scale(mean_expr)), by = gene]
mk[!is.finite(z_expr), z_expr := 0]
mk[, z_plot := pmin(pmax(z_expr, -1.5), 2.5)]
mk[, pct_plot := pct_exp * 100]

lbl_y <- make_sup_expr_vec(PB_MYE_SHORT[PB_MYE_LEVELS], bold_face = TRUE)

p <- ggplot(mk, aes(x = gene, y = subcluster, size = pct_plot, colour = z_plot)) +
  geom_point() +
  scale_size_continuous(name = "Percent expressed", range = c(0.6, 4.4), breaks = c(25, 50, 75, 100)) +
  scale_colour_gradientn(
    colours = c("#E8F4E2", "#B8DFC0", "#6CA7C9", "#3B70A8"),
    name = "Scaled expression",
    limits = c(-1.5, 2.5),
    breaks = c(-1, 0, 1, 2),
    labels = fmt_minus,
    guide = guide_colorbar(direction = "horizontal", title.position = "top",
                           barwidth = unit(22, "mm"), barheight = unit(2.6, "mm"),
                           frame.colour = "#222222", frame.linewidth = 0.3)
  ) +
  scale_y_discrete(labels = lbl_y) +
  labs(x = NULL, y = NULL) +
  theme_jtm_box(base_size = 8.0) +
  theme(
    axis.text.x = element_text(size = 7.4, face = "bold", angle = 42, hjust = 1),
    axis.text.y = element_text(size = 7.2, face = "bold"),
    legend.position = "bottom",
    legend.box = "horizontal",
    legend.title = element_text(size = 7.4, face = "bold"),
    legend.text  = element_text(size = 7.0, face = "bold"),
    legend.margin = margin(2, 6, 0, 6),
    plot.margin = margin(8, 8, 2, 10)
  )

save_panel_pdf_png(p, "sfig02", "H", width_in = 9.25, height_in = 3.20)
