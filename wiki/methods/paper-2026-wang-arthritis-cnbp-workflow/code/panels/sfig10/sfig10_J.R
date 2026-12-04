#!/usr/bin/env Rscript
# SFig 10J: GSE134420 all 15 frozen seurat_clusters (0..14) Cnbp+ inflammatory/glycolytic module violins
# Directly binds val_sc_thin.rds$GSE134420$expr_key (18x15,483) with inner white boxplots, dashed median trendline,
# and blue dotted global median reference line (descriptive, STRICT ZERO inline stat calls!).
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(Matrix)
})

root <- resolve_paper_root()
v <- readRDS(file.path(root, "data_small", "val_sc_thin.rds"))$GSE134420
ek <- v$expr_key
stopifnot(nrow(ek) == 18L, ncol(ek) == 15483L)

cl <- as.character(v$meta$seurat_clusters)
cl_ord <- as.character(sort(unique(as.integer(cl))))
act_genes <- c("Cnbp", "Cd14", "S100a8", "Itgam", "Cd86", "Eno1", "Pkm", "Ldha", "Anxa1")
score <- as.numeric(Matrix::colMeans(ek[act_genes, , drop = FALSE]))

df <- data.table(cluster = factor(cl, levels = cl_ord), score = score)[is.finite(score)]
med_dt <- df[, .(med = median(score, na.rm = TRUE)), by = cluster]
med_dt[, x_num := as.numeric(cluster)]
glob_med <- median(df$score, na.rm = TRUE)

pal_15 <- setNames(c(
  "#E5EE98", "#C8E8A8", "#8AD6B4", "#63C08A", "#3A9B5F",
  "#D2D2EB", "#A9A5D6", "#F7DE84", "#F5B84B", "#E67E35",
  "#F4C6B4", "#F09B7A", "#8ACCE8", "#B5D5E8", "#D7B4DC"
), cl_ord)

p <- ggplot(df, aes(x = cluster, y = score, colour = cluster, fill = cluster)) +
  geom_hline(yintercept = glob_med, linetype = "dotted", colour = "#4B7BB6", linewidth = 0.65) +
  geom_violin(alpha = 0.30, linewidth = 0.48, trim = TRUE, width = 0.84) +
  geom_boxplot(width = 0.28, outlier.shape = NA, fill = "white", linewidth = 0.35) +
  geom_line(data = med_dt, aes(x = x_num, y = med, group = 1), inherit.aes = FALSE,
            linetype = "dashed", colour = "#222222", linewidth = 0.55) +
  scale_colour_manual(values = pal_15, guide = "none") +
  scale_fill_manual(values = pal_15, guide = "none") +
  scale_y_continuous(breaks = pretty_breaks(n = 5)) +
  labs(title = "GSE134420", x = NULL, y = expression(bold("Cnbp"^"+" * " inflam./glycolytic module"))) +
  theme_jtm_box(base_size = 7.8) +
  theme(
    plot.title = element_text(size = 9.5, face = "bold", hjust = 0.5, margin = margin(b = 3)),
    axis.text.x = element_text(size = 6.8, face = "bold"),
    axis.text.y = element_text(size = 7.4, face = "bold"),
    axis.title.y = element_text(size = 7.8, face = "bold"),
    plot.margin = margin(4, 6, 4, 5)
  )

save_panel_pdf_png(p, "sfig10", "J", width_in = 3.88, height_in = 3.12)
