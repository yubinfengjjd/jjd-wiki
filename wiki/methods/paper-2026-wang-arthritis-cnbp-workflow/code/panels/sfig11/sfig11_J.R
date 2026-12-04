#!/usr/bin/env Rscript
# SFig 11J: PB NK cytotoxic marker density profiles (GNLY, GZMB, PRF1, NKG7, KLRD1) across real NK subsets
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(Matrix)
})

root <- resolve_paper_root()
pb <- readRDS(file.path(root, "data_small", "pb_tnk_thin.rds"))
is_nk <- pb$meta$subcluster %in% c("PBNK_3", "PBNK_9")
nc <- as.numeric(pb$expr_key["NCAM1", is_nk])
fc <- as.numeric(pb$expr_key["FCGR3A", is_nk])

grp <- ifelse(nc > 0 & fc == 0, "CD56+CD16- NK",
       ifelse(nc == 0 & fc > 0, "CD56-CD16+ NK",
       ifelse(nc > 0 & fc > 0,  "CD56+CD16+ NK", "CD56-CD16- NK")))
ord <- c("CD56+CD16- NK", "CD56-CD16+ NK", "CD56+CD16+ NK", "CD56-CD16- NK")
genes <- c("GNLY", "GZMB", "PRF1", "NKG7", "KLRD1")

rows <- lapply(genes, function(g) {
  data.table(grp = grp, gene = g, expr = as.numeric(pb$expr_key[g, is_nk]))
})
dt <- rbindlist(rows)
dt[, grp := factor(grp, levels = ord)]
dt[, gene := factor(gene, levels = genes)]

pal_nk <- c("CD56+CD16- NK" = "#E69F9A", "CD56-CD16+ NK" = "#8CC884",
            "CD56+CD16+ NK" = "#7AA6D8", "CD56-CD16- NK" = "#B9A2D6")

p <- ggplot(dt, aes(x = expr, fill = grp, colour = grp)) +
  geom_density(alpha = 0.65, linewidth = 0.35, adjust = 1.2) +
  facet_grid(grp ~ gene, scales = "free") +
  scale_fill_manual(values = pal_nk, guide = "none") +
  scale_colour_manual(values = pal_nk, guide = "none") +
  scale_x_continuous(breaks = c(0, 3, 6)) +
  labs(x = "Expression", y = NULL) +
  theme_jtm_open(base_size = 7.2) +
  theme(
    strip.background = element_blank(),
    strip.text.x = element_text(size = 7.4, face = "bold", colour = "#111111"),
    strip.text.y = element_text(size = 5.8, face = "bold", angle = 0, colour = "#111111"),
    axis.text.y = element_blank(),
    axis.ticks.y = element_blank(),
    axis.line.y = element_blank(),
    axis.text.x = element_text(size = 6.4, face = "bold"),
    axis.title.x = element_text(size = 7.8, face = "bold"),
    panel.spacing.x = unit(1.5, "mm"),
    panel.spacing.y = unit(1.2, "mm"),
    plot.margin = margin(3, 4, 3, 2)
  )

save_panel_pdf_png(p, "sfig11", "J", width_in = 3.22, height_in = 2.75)
