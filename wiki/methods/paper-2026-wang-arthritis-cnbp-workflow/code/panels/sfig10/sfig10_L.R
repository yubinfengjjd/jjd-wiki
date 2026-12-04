#!/usr/bin/env Rscript
# SFig 10L: GSE211584 mouse UMAP colored by factual marker-supported broad lineages from frozen expr_key
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(Matrix)
  library(ggrastr)
  library(tidydr)
})

root <- resolve_paper_root()
v <- readRDS(file.path(root, "data_small", "val_sc_thin.rds"))$GSE211584
ek <- v$expr_key
cl <- as.character(v$meta$seurat_clusters)

# Factually annotate clusters using real frozen mouse lineage markers in expr_key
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

df <- data.table(
  UMAP_1 = as.numeric(v$umap[, 1]),
  UMAP_2 = as.numeric(v$umap[, 2]),
  lineage = unname(lin_map[cl])
)
df <- df[is.finite(UMAP_1) & is.finite(UMAP_2)]
ord <- intersect(c("Myeloid (Cnbp-hi)", "Myeloid (Cd68/Lyz2+)", "Neutrophil/Mono (S100a8+)",
                   "T/NK (Cd3d/Nkg7+)", "Stromal (Cnbp-hi)", "Stromal/Other"), unique(df$lineage))
df[, lineage := factor(lineage, levels = ord)]
pal_l <- c(
  "Myeloid (Cnbp-hi)"          = "#89B5DC",
  "Myeloid (Cd68/Lyz2+)"       = "#B3D6B0",
  "Neutrophil/Mono (S100a8+)"  = "#F0A87A",
  "T/NK (Cd3d/Nkg7+)"          = "#6E9E6B",
  "Stromal (Cnbp-hi)"          = "#F4DF8D",
  "Stromal/Other"              = "#D8CEDF"
)

p <- ggplot(df, aes(x = UMAP_1, y = UMAP_2, colour = lineage)) +
  ggrastr::geom_point_rast(size = 0.28, alpha = 0.80, raster.dpi = 300) +
  scale_colour_manual(values = pal_l[ord], name = NULL) +
  guides(colour = guide_legend(override.aes = list(size = 2.6, alpha = 1))) +
  labs(title = "GSE211584", x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(xlength = 0.22, ylength = 0.22, arrow = grid::arrow(length = unit(2.2, "mm"), type = "closed")) +
  theme(
    text = element_text(family = JTM_FONT, face = "bold", colour = "#111111"),
    plot.title = element_text(size = 9.5, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.title = element_text(size = 8.2, face = "bold"),
    legend.position = "right",
    legend.key.height = unit(3.4, "mm"),
    legend.text = element_text(size = 7.2, face = "bold"),
    panel.grid = element_blank(),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(4, 4, 4, 4)
  )

save_panel_pdf_png(p, "sfig10", "L", width_in = 4.55, height_in = 3.05)
