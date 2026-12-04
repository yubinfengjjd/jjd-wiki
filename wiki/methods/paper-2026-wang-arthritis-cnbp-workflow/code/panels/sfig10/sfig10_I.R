#!/usr/bin/env Rscript
# SFig 10I: GSE134420 all 15 frozen seurat_clusters (0..14) x all 18 frozen mouse markers in expr_key (18x15,483)
# Exact JTM SFig 10I warm terracotta bubble dotplot (STRICT ZERO inline stat calls!).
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
genes <- rownames(ek)

rows <- list(); idx <- 1L
for (g in genes) {
  x <- as.numeric(ek[g, ])
  for (k in cl_ord) {
    m <- cl == k
    rows[[idx]] <- data.table(cluster = k, gene = g, avg_expr = mean(x[m]), pct_exp = 100 * mean(x[m] > 0))
    idx <- idx + 1L
  }
}
dot_dt <- rbindlist(rows)
dot_dt[, `:=`(cluster = factor(cluster, levels = cl_ord), gene = factor(gene, levels = genes))]
cap_v <- quantile(dot_dt$avg_expr, 0.96, na.rm = TRUE)
dot_dt[, avg_cap := pmin(avg_expr, cap_v)]

p <- ggplot(dot_dt, aes(x = gene, y = cluster, size = pct_exp, colour = avg_cap)) +
  geom_point() +
  scale_size_continuous(range = c(0.5, 3.2), breaks = c(25, 50, 75, 100), name = "Percent expressed") +
  scale_colour_gradientn(
    colours = c("#FBF2ED", "#ECC6B3", "#D88E70", "#B95A3A"),
    name = "Average expression",
    guide = guide_colorbar(barwidth = unit(18, "mm"), barheight = unit(2.5, "mm"), title.position = "top")
  ) +
  guides(size = guide_legend(title.position = "top", nrow = 1)) +
  labs(title = "GSE134420", x = NULL, y = NULL) +
  theme_jtm_box(base_size = 7.4) +
  theme(
    plot.title = element_text(size = 9.5, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1, size = 7.0, face = "bold"),
    axis.text.y = element_text(size = 6.8, face = "bold"),
    legend.position = "bottom",
    legend.box = "horizontal",
    legend.title = element_text(size = 6.8, face = "bold"),
    legend.text = element_text(size = 6.6, face = "bold"),
    legend.margin = margin(0, 4, 0, 4),
    plot.margin = margin(4, 5, 2, 4)
  )

save_panel_pdf_png(p, "sfig10", "I", width_in = 5.20, height_in = 3.12)
