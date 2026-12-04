#!/usr/bin/env Rscript
# SFig 11I: PB NK REAL FCGR3A & NCAM1 horizontal stacked violins across real NK subsets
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
ord <- rev(c("CD56+CD16- NK", "CD56-CD16+ NK", "CD56+CD16+ NK", "CD56-CD16- NK"))

dt <- rbind(
  data.table(grp = grp, gene = "FCGR3A", expr = fc),
  data.table(grp = grp, gene = "NCAM1",  expr = nc)
)
dt[, grp := factor(grp, levels = ord)]
dt[, gene := factor(gene, levels = c("FCGR3A", "NCAM1"))]

pal_nk <- c("CD56+CD16- NK" = "#94B9DF", "CD56-CD16+ NK" = "#B4D69C",
            "CD56+CD16+ NK" = "#E0B4B0", "CD56-CD16- NK" = "#C8C2DC")
y_expr <- make_sup_expr_vec(ord, bold_face = TRUE)
names(y_expr) <- ord

p <- ggplot(dt, aes(x = expr, y = grp, fill = grp)) +
  geom_violin(scale = "width", trim = TRUE, colour = "#333333", linewidth = 0.30, alpha = 0.82) +
  facet_wrap(~ gene, ncol = 2, scales = "free_x") +
  scale_fill_manual(values = pal_nk, guide = "none") +
  scale_y_discrete(labels = y_expr) +
  scale_x_continuous(breaks = pretty_breaks(n = 3)) +
  labs(x = "Expression", y = NULL) +
  theme_jtm_open(base_size = 7.6) +
  theme(
    strip.background = element_blank(),
    strip.text = element_text(size = 8.4, face = "bold", colour = "#111111"),
    axis.text.y = element_text(size = 7.0, face = "bold"),
    axis.text.x = element_text(size = 7.0, face = "bold"),
    axis.title.x = element_text(size = 8.0, face = "bold"),
    plot.margin = margin(3, 5, 3, 3)
  )

save_panel_pdf_png(p, "sfig11", "I", width_in = 2.75, height_in = 2.75)
