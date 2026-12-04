#!/usr/bin/env Rscript
# SFig 12D: Synovium T/NK disease R(o/e) horizontal dotplot across 7 subclusters (frozen roe_tables.rds$Synovium_TNK)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
})

root <- resolve_paper_root()
roe <- readRDS(file.path(root, "data_small", "roe_tables.rds"))$Synovium_TNK$roe
cl_map <- c(
  "SynTNK_0" = "IL7R+ T", "SynTNK_1" = "CD3E+ T", "SynTNK_2" = "RGS10+ T",
  "SynTNK_3" = "Mye-like T", "SynTNK_4" = "CD56+CD16- NK", "SynTNK_5" = "Low-CD3 T/NK", "SynTNK_6" = "CD4+ T"
)
cl_ord <- c("SynTNK_0", "SynTNK_1", "SynTNK_2", "SynTNK_3", "SynTNK_4", "SynTNK_5", "SynTNK_6")
dis_ord <- c("AS", "PsA", "RA", "OA")

dt <- as.data.table(as.table(roe[dis_ord, cl_ord, drop = FALSE]))
setnames(dt, c("disease", "subcluster", "val"))
dt[, val := as.numeric(val)]
dt[, disease := factor(disease, levels = dis_ord)]
dt[, label := factor(unname(cl_map[subcluster]), levels = unname(cl_map[cl_ord]))]

pal_dis <- c("AS" = "#F0B9B3", "PsA" = "#B6CE82", "RA" = "#5D9E6C", "OA" = "#6F8EC0")
y_expr <- make_sup_expr_vec(levels(dt$label), bold_face = TRUE)
names(y_expr) <- levels(dt$label)

p <- ggplot(dt, aes(x = val, y = label, colour = disease)) +
  geom_vline(xintercept = 1, linetype = "dashed", colour = "#B83227", linewidth = 0.65) +
  geom_point(size = 2.8, alpha = 0.90) +
  scale_colour_manual(values = pal_dis, name = NULL) +
  scale_y_discrete(labels = y_expr) +
  scale_x_continuous(limits = c(0, max(dt$val, 5.2) * 1.06), breaks = pretty_breaks(n = 5)) +
  guides(colour = guide_legend(nrow = 1, override.aes = list(size = 3.0))) +
  labs(x = "R(o/e)", y = NULL) +
  theme_jtm_box(base_size = 8.2) +
  theme(
    axis.text.y = element_text(size = 7.6, face = "bold"),
    axis.text.x = element_text(size = 7.8, face = "bold"),
    axis.title.x = element_text(size = 8.4, face = "bold"),
    legend.position = "bottom",
    legend.text = element_text(size = 7.8, face = "bold"),
    legend.margin = margin(0, 0, 0, 0),
    plot.margin = margin(4, 6, 2, 4)
  )

save_panel_pdf_png(p, "sfig12", "D", width_in = 4.10, height_in = 3.15)
