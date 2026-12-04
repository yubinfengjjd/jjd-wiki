#!/usr/bin/env Rscript
# SFig 6E: Macrophage-subset 9-marker blue DotPlot across macrophage subclusters (SynMye_0,2,4,5)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages(library(data.table))

root <- resolve_paper_root()
ct <- fread(file.path(root, "data_small", "s_wave2to4_syn_mye_contract.tsv.gz"),
            select = c("subcluster", "CD68", "C1QB", "CD163", "SPP1", "CNBP", "ANXA1", "IL1B", "TNF", "HLA-DRA"))
mac_cl <- c("SynMye_0", "SynMye_2", "SynMye_4", "SynMye_5")
ct <- ct[subcluster %in% mac_cl]
genes <- c("CD68", "C1QB", "CD163", "SPP1", "CNBP", "ANXA1", "IL1B", "TNF", "HLA-DRA")

rows <- rbindlist(lapply(genes, function(g) {
  ct[, .(gene = g, mean_expr = mean(get(g), na.rm = TRUE), pct_exp = mean(get(g) > 0, na.rm = TRUE) * 100), by = subcluster]
}))
rows[, subcluster := factor(subcluster, levels = mac_cl)]
rows[, gene := factor(gene, levels = rev(genes))]
lbl_x <- make_sup_expr_vec(SYN_MYE_SHORT[mac_cl], bold_face = TRUE)

p <- ggplot(rows, aes(x = subcluster, y = gene, size = pct_exp, colour = mean_expr)) +
  geom_point() +
  scale_size_continuous(name = "Percent expressed", range = c(1.0, 5.2), breaks = c(20, 40, 60, 80)) +
  scale_colour_gradientn(
    colours = c("#E8EEF5", "#A7C4E2", "#5A89BF", "#2B568E"),
    name = "Average expression",
    guide = guide_colorbar(direction = "horizontal", title.position = "top",
                           barwidth = unit(18, "mm"), barheight = unit(2.6, "mm"),
                           frame.colour = "#222222", frame.linewidth = 0.3)
  ) +
  scale_x_discrete(labels = lbl_x) +
  labs(x = NULL, y = NULL) +
  theme_jtm_open(base_size = 8.0) +
  theme(
    axis.text.x = element_text(size = 7.4, face = "bold", angle = 40, hjust = 1),
    axis.text.y = element_text(size = 7.6, face = "bold"),
    legend.position = "right",
    legend.title = element_text(size = 7.2, face = "bold"),
    legend.text  = element_text(size = 6.8, face = "bold"),
    plot.margin = margin(8, 4, 4, 8)
  )

save_panel_pdf_png(p, "sfig06", "E", width_in = 3.95, height_in = 3.45)
