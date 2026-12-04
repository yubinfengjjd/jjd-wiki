#!/usr/bin/env Rscript
# SFig 11F: PB T/NK disease R(o/e) horizontal dotplot across PBNK_0..9 (frozen roe_tables.rds$PB_TNK)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
})

root <- resolve_paper_root()
roe <- readRDS(file.path(root, "data_small", "roe_tables.rds"))$PB_TNK$roe
cl_map <- c(
  "PBNK_0" = "IL7R+RGS10+ T", "PBNK_1" = "CD4+IL7R+ T", "PBNK_2" = "CD8A+NKG7+ T",
  "PBNK_3" = "FCGR3A+NCAM1+ NK", "PBNK_4" = "CD8A+GZMB+ T", "PBNK_5" = "CD3D+IL7R+ T",
  "PBNK_6" = "CD4+CD28+ T", "PBNK_7" = "NKG7+GZMB+ T/NK", "PBNK_8" = "Low-CD3 T/NK", "PBNK_9" = "FCGR3A+GNLY+ NK"
)
ord <- paste0("PBNK_", 0:9)
dt <- as.data.table(as.table(roe))
setnames(dt, c("disease", "subcluster", "val"))
dt[, val := as.numeric(val)]
dt[, label := factor(unname(cl_map[subcluster]), levels = unname(cl_map[ord]))]

dis_ord <- c("AS", "PsA", "RA", "Healthy", "Healthy+TNF", "JIA", "JIA+TNF", "GA")
dt[, disease := factor(disease, levels = dis_ord)]
pal_dis <- c("AS" = "#F4B4B0", "PsA" = "#B6CE82", "RA" = "#5D9E6C", "Healthy" = "#9EC1DE",
             "Healthy+TNF" = "#8858A8", "JIA" = "#C6A8D8", "JIA+TNF" = "#D97C42", "GA" = "#C5DE9A")
y_expr <- make_sup_expr_vec(levels(dt$label), bold_face = TRUE)
names(y_expr) <- levels(dt$label)

cap_x <- 4.5
dt_in  <- dt[val <= cap_x]
dt_cap <- dt[val > cap_x]

p <- ggplot(dt_in, aes(x = val, y = label, colour = disease)) +
  geom_vline(xintercept = 1, linetype = "dashed", colour = "#B83227", linewidth = 0.60) +
  geom_point(size = 2.4, alpha = 0.88) +
  geom_segment(
    data = dt_cap,
    aes(x = cap_x - 0.34, xend = cap_x - 0.11, y = label, yend = label),
    colour = "#B83227", linewidth = 0.55,
    arrow = grid::arrow(length = unit(1.5, "mm"), type = "closed"),
    inherit.aes = FALSE
  ) +
  geom_point(
    data = dt_cap,
    aes(x = cap_x, y = label, fill = disease),
    shape = 24, colour = "#B83227", size = 2.9, stroke = 0.75,
    inherit.aes = FALSE, show.legend = FALSE
  ) +
  geom_text(
    data = dt_cap,
    aes(x = cap_x - 0.40, y = label, label = sprintf("%.2f", val)),
    hjust = 1, family = JTM_FONT, fontface = "bold", size = 2.65, colour = "#B83227",
    inherit.aes = FALSE
  ) +
  scale_colour_manual(values = pal_dis, name = NULL, drop = FALSE) +
  scale_fill_manual(values = pal_dis, guide = "none", drop = FALSE) +
  scale_y_discrete(labels = y_expr) +
  scale_x_continuous(limits = c(0, 4.70), breaks = c(0, 1, 2, 3, 4)) +
  guides(colour = guide_legend(ncol = 1, override.aes = list(size = 2.6))) +
  labs(x = "R(o/e)", y = NULL) +
  theme_jtm_box(base_size = 7.6) +
  theme(
    axis.text.y = element_text(size = 6.6, face = "bold"),
    axis.text.x = element_text(size = 7.4, face = "bold"),
    axis.title.x = element_text(size = 8.0, face = "bold"),
    legend.position = "right",
    legend.key.height = unit(2.8, "mm"),
    legend.text = element_text(size = 7.0, face = "bold"),
    plot.margin = margin(3, 3, 2, 3)
  )

save_panel_pdf_png(p, "sfig11", "F", width_in = 4.48, height_in = 2.40)
