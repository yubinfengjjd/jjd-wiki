#!/usr/bin/env Rscript
# SFig 1B: GSE152805 Harmony integration check
# Top: GSE152805 PCA (merge) vs Harmony iLISI density from lisi_cells_thin.tsv (pre-Harmony umap_pre is NULL in frozen syn_harmony_thin.rds; disclosed in sfig01_notes.md)
# Bottom: GSE152805 post-Harmony UMAP across 3 OA samples (GSM4626766/6767/6768, n=13,739 cells, coord_fixed ratio=1)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggrastr)
  library(tidydr)
  library(patchwork)
})

root <- resolve_paper_root()
lc <- fread(file.path(root, "data_small", "lisi_cells_thin.tsv"))[dataset == "GSE152805_Synovium"]
lc[, stage_lbl := factor(ifelse(stage == "merge", "PCA", "Harmony"), levels = c("PCA", "Harmony"))]
wp <- suppressWarnings(wilcox.test(iLISI ~ stage_lbl, data = lc)$p.value)

p_top <- ggplot(lc, aes(x = iLISI, fill = stage_lbl, colour = stage_lbl)) +
  geom_density(aes(y = after_stat(ndensity)), alpha = 0.45, linewidth = 0.65) +
  annotate("text", x = max(lc$iLISI, na.rm = TRUE) * 0.96, y = 1.02, label = fmt_p_expr(wp),
           parse = TRUE, hjust = 1, vjust = 1, family = JTM_FONT, size = 2.65, colour = "#111111") +
  scale_fill_manual(values = c("PCA" = "#1F78B4", "Harmony" = "#E6B800"), name = NULL) +
  scale_colour_manual(values = c("PCA" = "#1F78B4", "Harmony" = "#C99A00"), name = NULL) +
  scale_x_continuous(breaks = pretty_breaks(n = 4)) +
  scale_y_continuous(limits = c(0, 1.08), breaks = c(0, 0.5, 1.0)) +
  labs(title = "GSE152805 iLISI (PCA vs Harmony)", x = "iLISI", y = "Normalized density") +
  theme_jtm_open(base_size = 8.2) +
  theme(
    plot.title = element_text(size = 8.6, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    legend.position = c(0.76, 0.72),
    legend.key.height = unit(3.2, "mm"),
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 7.6),
    plot.margin = margin(8, 8, 6, 8)
  )

syh <- readRDS(file.path(root, "data_small", "syn_harmony_thin.rds"))
idx <- which(syh$meta$dataset == "GSE152805")
gsm <- sub("^GSE152805_(GSM[0-9]+)_.*$", "\\1", as.character(syh$meta$donor_id[idx]))
gsm_lvls <- sort(unique(gsm))
df_har <- data.table(UMAP_1 = syh$umap[idx, 1], UMAP_2 = syh$umap[idx, 2], sample = factor(gsm, levels = gsm_lvls))
rm(syh); invisible(gc(FALSE))

pal_g <- setNames(c("#E09BA8", "#CFE2F8", "#9DD29B")[seq_along(gsm_lvls)], gsm_lvls)

p_bot <- ggplot(df_har, aes(x = UMAP_1, y = UMAP_2, colour = sample)) +
  ggrastr::geom_point_rast(size = 0.25, alpha = 0.78, raster.dpi = 300) +
  scale_colour_manual(values = pal_g, name = NULL) +
  guides(colour = guide_legend(ncol = 1, override.aes = list(size = 2.6, alpha = 1))) +
  square_pad_coord(df_har$UMAP_1, df_har$UMAP_2, pad_mult = 1.10) +
  labs(title = "GSE152805 harmony", x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(xlength = 0.24, ylength = 0.24, arrow = grid::arrow(length = unit(0.09, "inches"), type = "closed")) +
  theme(
    text = element_text(family = JTM_FONT, colour = "#111111"),
    plot.title = element_text(family = JTM_FONT, face = "bold", size = 8.8, hjust = 0.5, colour = "#111111"),
    axis.title = element_text(family = JTM_FONT, face = "bold", size = 8.2, colour = "#111111"),
    panel.grid = element_blank(),
    legend.position = c(0.76, 0.14),
    legend.key.height = unit(3.0, "mm"),
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 7.6),
    legend.background = element_rect(fill = scales::alpha("white", 0.75), colour = NA),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(6, 6, 6, 10)
  )

p_all <- (p_top / p_bot) + plot_layout(heights = c(0.46, 0.54)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig01", "B", width_in = 3.05, height_in = 6.00)
