# Atomic Panel Script: Fig 1C — 3x3 Stromal lineage marker FeaturePlot [Round 2 Visual Polish]
# Native pkg: scCustomize + Seurat (L2); Wiki ref: scrna-feature-umap-grid

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

suppressPackageStartupMessages({
  library(Seurat)
  library(scCustomize)
  library(patchwork)
})

srt <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "seurat_all_stromal_display.rds"))
umap_cache <- file.path(PAPER_ROOT, "runs", "fig01_joint_umap.tsv")
u_df <- read.delim(umap_cache, check.names = FALSE)
u_mat <- as.matrix(u_df[, c("UMAP_1", "UMAP_2")])
rownames(u_mat) <- u_df$cell_id
srt[["joint_umap"]] <- CreateDimReducObject(embeddings = u_mat[colnames(srt), ], key = "UMAP_", assay = DefaultAssay(srt))

markers <- c("COL1A1", "COL1A2", "DCN", "PECAM1", "VWF", "CD34", "ACTA2", "PDGFRB", "MCAM")
pal_red <- colorRampPalette(c("#DCDCDC", "#E8B7BB", "#D95F6A", "#B2182B"))(100)

plots <- lapply(markers, function(g) {
  FeaturePlot_scCustom(
    seurat_object = srt,
    features = g,
    reduction = "joint_umap",
    pt.size = 0.65,
    order = TRUE,
    colors_use = pal_red
  ) +
    NoAxes() +
    labs(title = g) +
    theme(
      plot.title = element_text(hjust = 0.5, size = 11.0, face = "bold", colour = "#111111", margin = margin(b = 2)),
      legend.key.width = unit(0.22, "cm"),
      legend.key.height = unit(0.62, "cm"),
      legend.text = element_text(size = 8.0, colour = "#111111"),
      legend.title = element_blank(),
      legend.margin = margin(0, 2, 0, -2),
      plot.margin = margin(3, 4, 3, 2)
    )
})

p <- wrap_plots(plots, ncol = 3)
save_panel_outputs(plot_obj = p, fig_id = "fig01", panel_id = "C", width_in = 6.70, height_in = 4.05)
cat("[DONE] fig01_C (Round 2)\n")
