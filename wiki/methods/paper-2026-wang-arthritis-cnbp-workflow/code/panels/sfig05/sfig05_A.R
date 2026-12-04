#!/usr/bin/env Rscript
# SFig 5A: PB myeloid subclusters unique Top-5 GO-BP enrichment (-Log10(P.adjust)) faceted right-strip lollipop
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages(library(data.table))

root <- resolve_paper_root()
go5 <- fread(file.path(root, "data_small", "s7_gobp_unique_top5.tsv"))
go5[, neglog10 := -log10(pmax(p.adjust, 1e-300))]
go5[, cl_short := ifelse(cluster %in% names(PB_MYE_SHORT), sub(" mono$| mac$| DC$", "", PB_MYE_SHORT[cluster]), as.character(cluster))]
cl_ord <- unique(go5$cl_short)
go5[, cl_short := factor(cl_short, levels = cl_ord)]
go5[, desc_short := ifelse(nchar(Description) > 46, paste0(substr(Description, 1, 44), "..."), Description)]
go5[, uid := paste0(cl_short, "||", desc_short)]
setorder(go5, cl_short, neglog10)
go5[, uid := factor(uid, levels = unique(uid))]

pal_c <- setNames(unname(PAL_PB_MYE)[seq_along(cl_ord)], cl_ord)

p <- ggplot(go5, aes(x = neglog10, y = uid, colour = cl_short)) +
  geom_segment(aes(x = 0, xend = neglog10, yend = uid), colour = "#B0B0B0", linewidth = 0.45) +
  geom_point(size = 2.0) +
  facet_grid(cl_short ~ ., scales = "free_y", space = "free_y") +
  scale_colour_manual(values = pal_c, guide = "none") +
  scale_y_discrete(labels = function(x) sub("^.*\\|\\|", "", x)) +
  scale_x_continuous(limits = c(0, max(go5$neglog10, na.rm = TRUE) * 1.10), breaks = pretty_breaks(n = 4), expand = c(0, 0)) +
  labs(title = "Top5 BP", x = "\u2212Log10(P.adjust)", y = NULL) +
  theme_jtm_box(base_size = 7.6) +
  theme(
    plot.title = element_text(size = 8.4, face = "bold", hjust = 0, margin = margin(b = 2)),
    axis.text.y = element_text(size = 6.2, face = "bold", colour = "#111111"),
    axis.text.x = element_text(size = 7.2, face = "bold"),
    axis.title.x = element_text(size = 7.8, face = "bold"),
    strip.background = element_rect(fill = "#D9D9D9", colour = "#222222", linewidth = 0.45),
    strip.text.y = element_text(family = JTM_FONT, face = "bold", size = 6.6, colour = "#111111"),
    panel.spacing = unit(1.6, "mm"),
    plot.margin = margin(8, 6, 4, 10)
  )

save_panel_pdf_png(p, "sfig05", "A", width_in = 5.75, height_in = 8.60)
