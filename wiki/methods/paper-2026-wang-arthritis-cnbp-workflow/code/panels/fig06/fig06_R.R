#!/usr/bin/env Rscript
# Fig 6R: GSE134420 mouse SIA myeloid Cnbp expression (top) & Myc/Eno1/Pkm/Ldha/Ldhb metabolic module (bottom) across 0..9
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(gghalves)
  library(patchwork)
})

root <- resolve_paper_root()
vsc <- readRDS(file.path(root, "data_small", "val_sc_thin.rds"))
g13 <- vsc$GSE134420
ek  <- g13$expr_key
cl_v <- as.character(g13$meta$RNA_snn_res.0.5)
met_genes <- intersect(c("Myc", "Eno1", "Pkm", "Ldha", "Ldhb"), rownames(ek))
dt <- data.table(
  cl   = cl_v,
  cnbp = as.numeric(ek["Cnbp", ]),
  met  = as.numeric(Matrix::colMeans(ek[met_genes, , drop = FALSE]))
)
rm(vsc, g13, ek); invisible(gc(FALSE))

cl_ord <- as.character(sort(as.integer(unique(dt$cl))))
dt[, cl := factor(cl, levels = cl_ord)]
pal10 <- setNames(c("#E4E99C","#C5E0A5","#6BB892","#46995C","#2C7A42",
                    "#B8B8D8","#8A78B8","#F4D484","#EB9A3E","#D65A28")[seq_along(cl_ord)], cl_ord)

kw1 <- kruskal.test(cnbp ~ cl, data = dt)$p.value
kw2 <- kruskal.test(met ~ cl, data = dt)$p.value
q1 <- quantile(dt$cnbp, 0.995, na.rm = TRUE)
q2 <- quantile(dt$met,  0.995, na.rm = TRUE)
med1 <- max(dt[, median(cnbp), by = cl]$V1)
med2 <- max(dt[, median(met),  by = cl]$V1)

set.seed(42)
dt_jit <- dt[, .SD[sample(.N, min(.N, 260L))], by = cl]

p_top <- ggplot(dt, aes(x = cl, y = cnbp, fill = cl)) +
  gghalves::geom_half_violin(side = "l", colour = "#333333", linewidth = 0.30, alpha = 0.72, trim = TRUE, width = 0.72) +
  geom_hline(yintercept = med1, linetype = "dashed", colour = "#555555", linewidth = 0.42) +
  geom_boxplot(width = 0.26, outlier.shape = NA, colour = "#222222", linewidth = 0.38, position = position_nudge(x = 0.14)) +
  annotate("text", x = 3.2, y = q1 * 1.12, label = fmt_p_expr(kw1), parse = TRUE, family = JTM_FONT, size = 2.75) +
  scale_fill_manual(values = pal10, guide = "none") +
  scale_y_continuous(breaks = pretty_breaks(n = 3)) +
  coord_cartesian(ylim = c(0, q1 * 1.22)) +
  labs(x = NULL, y = expression(bolditalic("Cnbp")*bold(" (single-gene proxy)"))) +
  theme_jtm_open(base_size = 8.4) +
  theme(axis.title.y = element_text(size = 7.4, face = "bold"), axis.text.x = element_blank(), axis.ticks.x = element_blank(), plot.margin = margin(6, 6, 2, 10))

p_bot <- ggplot(dt, aes(x = cl, y = met)) +
  geom_jitter(data = dt_jit, aes(colour = cl), width = 0.28, size = 0.35, alpha = 0.28, show.legend = FALSE) +
  geom_hline(yintercept = med2, linetype = "dotted", colour = "#556B8D", linewidth = 0.45) +
  geom_boxplot(width = 0.44, outlier.shape = NA, fill = alpha("white", 0.74), colour = "#222222", linewidth = 0.40) +
  annotate("text", x = 3.6, y = q2 * 1.12, label = fmt_p_expr(kw2), parse = TRUE, family = JTM_FONT, size = 2.75) +
  scale_colour_manual(values = pal10, guide = "none") +
  scale_y_continuous(breaks = pretty_breaks(n = 3)) +
  coord_cartesian(ylim = c(0, q2 * 1.22)) +
  labs(x = NULL, y = "Glycolytic 5-gene proxy\n(Myc/Eno1/Pkm/Ldha/b)") +
  theme_jtm_box(base_size = 8.4) +
  theme(
    axis.title.y = element_text(size = 7.6, face = "bold", lineheight = 0.88),
    axis.text.x  = element_text(size = 8.0, face = "bold"),
    plot.margin  = margin(2, 6, 4, 10)
  )

p_all <- (p_top / p_bot) + plot_layout(heights = c(0.48, 0.52)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "fig06", "R", width_in = 4.45, height_in = 3.55)
