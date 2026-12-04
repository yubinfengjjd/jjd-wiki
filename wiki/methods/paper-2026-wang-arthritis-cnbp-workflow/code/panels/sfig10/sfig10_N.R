#!/usr/bin/env Rscript
# SFig 10N: GSE211584 lineage compartments x all 18 frozen mouse markers dotplot (blue bubble ramp)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(Matrix)
})

root <- resolve_paper_root()
v <- readRDS(file.path(root, "data_small", "val_sc_thin.rds"))$GSE211584
ek <- v$expr_key
cl <- as.character(v$meta$seurat_clusters)
cl_u <- sort(unique(cl))

mye_score <- sapply(cl_u, function(k) mean(Matrix::colMeans(ek[c("Cd68", "Lyz2", "Itgam"), cl == k, drop = FALSE])))
tnk_score <- sapply(cl_u, function(k) mean(Matrix::colMeans(ek[c("Cd3d", "Nkg7"), cl == k, drop = FALSE])))
cnbp_score <- sapply(cl_u, function(k) mean(ek["Cnbp", cl == k]))
s100_score <- sapply(cl_u, function(k) mean(Matrix::colMeans(ek[c("S100a8", "S100a9"), cl == k, drop = FALSE])))

lin_map <- setNames(rep("Stromal/Other", length(cl_u)), cl_u)
for (k in cl_u) {
  if (tnk_score[k] > 0.35 && tnk_score[k] > mye_score[k]) {
    lin_map[k] <- "T/NK (Cd3d/Nkg7+)"
  } else if (mye_score[k] > 0.45 && s100_score[k] > 1.0) {
    lin_map[k] <- "Neutrophil/Mono (S100a8+)"
  } else if (mye_score[k] > 0.45 && cnbp_score[k] > median(cnbp_score)) {
    lin_map[k] <- "Myeloid (Cnbp-hi)"
  } else if (mye_score[k] > 0.45) {
    lin_map[k] <- "Myeloid (Cd68/Lyz2+)"
  } else if (cnbp_score[k] > quantile(cnbp_score, 0.70)) {
    lin_map[k] <- "Stromal (Cnbp-hi)"
  }
}
lin_vec <- unname(lin_map[cl])
ord <- rev(intersect(c("Myeloid (Cnbp-hi)", "Myeloid (Cd68/Lyz2+)", "Neutrophil/Mono (S100a8+)",
                       "T/NK (Cd3d/Nkg7+)", "Stromal (Cnbp-hi)", "Stromal/Other"), unique(lin_vec)))
genes <- rownames(ek)

rows <- list(); idx <- 1L
for (g in genes) {
  x <- as.numeric(ek[g, ])
  for (ln in ord) {
    m <- lin_vec == ln
    rows[[idx]] <- data.table(lineage = ln, gene = g, avg_expr = mean(x[m]), pct_exp = 100 * mean(x[m] > 0))
    idx <- idx + 1L
  }
}
dot_dt <- rbindlist(rows)
dot_dt[, `:=`(lineage = factor(lineage, levels = ord), gene = factor(gene, levels = genes))]
cap_v <- quantile(dot_dt$avg_expr, 0.98, na.rm = TRUE)
dot_dt[, avg_cap := pmin(avg_expr, cap_v)]

p <- ggplot(dot_dt, aes(x = gene, y = lineage, size = pct_exp, colour = avg_cap)) +
  geom_point() +
  scale_size_continuous(range = c(0.9, 4.8), breaks = c(25, 50, 75, 100), name = "Percent expressed") +
  scale_colour_gradientn(
    colours = c("#EEF3FA", "#A7C4E5", "#5B88C4", "#234982"),
    name = "Average expression",
    guide = guide_colorbar(barwidth = unit(24, "mm"), barheight = unit(2.8, "mm"), title.position = "top")
  ) +
  guides(size = guide_legend(title.position = "top", nrow = 1)) +
  labs(title = "GSE211584", x = NULL, y = NULL) +
  theme_jtm_box(base_size = 8.2) +
  theme(
    plot.title = element_text(size = 9.5, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.text.x = element_text(angle = 40, hjust = 1, vjust = 1, size = 8.0, face = "bold"),
    axis.text.y = element_text(size = 7.8, face = "bold"),
    legend.position = "bottom",
    legend.box = "horizontal",
    legend.title = element_text(size = 7.6, face = "bold"),
    legend.text = element_text(size = 7.2, face = "bold"),
    legend.margin = margin(0, 8, 0, 8),
    plot.margin = margin(4, 8, 2, 6)
  )

save_panel_pdf_png(p, "sfig10", "N", width_in = 12.86, height_in = 3.02)
