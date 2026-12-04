#!/usr/bin/env Rscript
# Fig 7H: SynTNK_4 (CD56+CD16- NK, n=1,373) sub-UMAP colored by NCAM1+ / XCL1+KLRD1+ / Other states
# (FCGR3A is absent from the 11,530-gene 8-cohort common intersection of syn_tnk_full.rds; disclosed in runs/fig07_notes.md)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggrastr)
  library(tidydr)
})

root <- resolve_paper_root()
dt <- fread(file.path(root, "data_small", "s_wave2to4_syn_tnk_contract.tsv.gz"),
            select = c("subcluster", "UMAP_1", "UMAP_2", "NCAM1", "KLRD1", "XCL1"))
nk <- dt[subcluster == "SynTNK_4" & is.finite(UMAP_1) & is.finite(UMAP_2)]
nk[, state := ifelse(NCAM1 > 0, "NCAM1+ NK",
              ifelse(XCL1 > 0 & KLRD1 > 0, "XCL1+KLRD1+ NK", "Other NK"))]
st_lvls <- c("NCAM1+ NK", "XCL1+KLRD1+ NK", "Other NK")
nk[, state := factor(state, levels = st_lvls)]

pal_nk <- c("NCAM1+ NK" = "#E4B4B4", "XCL1+KLRD1+ NK" = "#A6D19E", "Other NK" = "#82ABD9")
lbl_nk <- make_sup_expr_vec(st_lvls, bold_face = TRUE)
names(lbl_nk) <- st_lvls

p <- ggplot(nk, aes(x = UMAP_1, y = UMAP_2, colour = state)) +
  ggrastr::geom_point_rast(size = 1.05, alpha = 0.90, raster.dpi = 300) +
  scale_colour_manual(values = pal_nk, labels = lbl_nk, name = NULL) +
  guides(colour = guide_legend(ncol = 1, override.aes = list(size = 2.6, alpha = 1))) +
  square_pad_coord(nk$UMAP_1, nk$UMAP_2, pad_mult = 1.12) +
  labs(x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(
    xlength = 0.24, ylength = 0.24,
    arrow = grid::arrow(length = unit(0.09, "inches"), type = "closed")
  ) +
  theme(
    text = element_text(family = JTM_FONT, colour = "#111111"),
    axis.title = element_text(family = JTM_FONT, face = "bold", size = 8.6, colour = "#111111"),
    panel.grid = element_blank(),
    legend.position = c(0.76, 0.14),
    legend.key.height = unit(3.2, "mm"),
    legend.key.width  = unit(2.8, "mm"),
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 7.4, colour = "#111111"),
    legend.background = element_rect(fill = scales::alpha("white", 0.80), colour = NA),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(8, 6, 6, 8)
  )

save_panel_pdf_png(p, "fig07", "H", width_in = 2.88, height_in = 3.25)
