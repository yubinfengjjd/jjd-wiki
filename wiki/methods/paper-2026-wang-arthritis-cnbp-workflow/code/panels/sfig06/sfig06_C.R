#!/usr/bin/env Rscript
# SFig 6C: Synovium myeloid 17-marker x 8-subcluster DotPlot (s_wave2to4_subcluster_markers_summary.tsv, pale-pink-to-crimson)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages(library(data.table))

root <- resolve_paper_root()
mk <- fread(file.path(root, "data_small", "s_wave2to4_subcluster_markers_summary.tsv"))[compartment == "Synovium_Myeloid"]
mk <- mk[subcluster %in% SYN_MYE_LEVELS]

gene_ord <- c("C1QB", "CD163", "CD68", "SPP1", "IL1B", "TNF", "ANXA1", "CNBP", "MYC", "ENO1", "LDHA", "LDHB", "PKM", "EML4", "TNFSF14", "HLA-DRA", "HLA-DRB1")
gene_ord <- gene_ord[gene_ord %in% unique(mk$gene)]
mk[, gene := factor(gene, levels = gene_ord)]
mk[, subcluster := factor(subcluster, levels = SYN_MYE_LEVELS)]
mk[, z_expr := as.numeric(scale(mean_expr)), by = gene]
mk[!is.finite(z_expr), z_expr := 0]
mk[, z_plot := pmin(pmax(z_expr, -1.5), 2.5)]
mk[, pct_plot := pct_exp * 100]

lbl_y <- make_sup_expr_vec(SYN_MYE_SHORT[SYN_MYE_LEVELS], bold_face = TRUE)

p <- ggplot(mk, aes(x = gene, y = subcluster, size = pct_plot, colour = z_plot)) +
  geom_point() +
  scale_size_continuous(name = "Percent expressed", range = c(0.8, 4.6), breaks = c(25, 50, 75, 100)) +
  scale_colour_gradientn(
    colours = c("#F8EBEB", "#EBA8A8", "#D96B6E", "#B8292F"),
    name = "Scaled expression",
    limits = c(-1.5, 2.5), breaks = c(-1, 0, 1, 2), labels = fmt_minus,
    guide = guide_colorbar(direction = "horizontal", title.position = "top",
                           barwidth = unit(24, "mm"), barheight = unit(2.6, "mm"),
                           frame.colour = "#222222", frame.linewidth = 0.3)
  ) +
  scale_y_discrete(labels = lbl_y) +
  labs(x = NULL, y = NULL) +
  theme_jtm_box(base_size = 8.2) +
  theme(
    axis.text.x = element_text(size = 7.6, face = "bold", angle = 38, hjust = 1),
    axis.text.y = element_text(size = 7.6, face = "bold"),
    legend.position = "bottom",
    legend.box = "horizontal",
    legend.title = element_text(size = 7.6, face = "bold"),
    legend.text  = element_text(size = 7.2, face = "bold"),
    plot.margin = margin(8, 10, 2, 12)
  )

save_panel_pdf_png(p, "sfig06", "C", width_in = 13.10, height_in = 2.85)
