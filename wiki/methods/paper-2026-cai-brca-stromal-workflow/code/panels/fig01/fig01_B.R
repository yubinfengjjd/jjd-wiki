# Atomic Panel Script: Fig 1B — Major stromal cell UMAP (Mural cell / EC / Fib) [Round 2 Visual Polish]
# Native pkg: Seurat + tidydr (L2); Wiki ref: scrna-celltype-umap

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

suppressPackageStartupMessages({
  library(Seurat)
  library(tidydr)
})

srt <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "seurat_all_stromal_display.rds"))
umap_cache <- file.path(PAPER_ROOT, "runs", "fig01_joint_umap.tsv")

# Compute joint 3-lineage UMAP on the 3,000-cell display object so Fib/EC/Mural form true biological islands
set.seed(42)
srt <- FindVariableFeatures(srt, selection.method = "vst", nfeatures = 2000, verbose = FALSE)
srt <- ScaleData(srt, features = VariableFeatures(srt), verbose = FALSE)
srt <- RunPCA(srt, features = VariableFeatures(srt), npcs = 20, verbose = FALSE)
srt <- RunUMAP(srt, dims = 1:15, verbose = FALSE)

emb <- as.data.frame(Embeddings(srt, "umap"))
colnames(emb)[1:2] <- c("UMAP_1", "UMAP_2")
emb$cell_id <- rownames(emb)
write.table(emb, umap_cache, sep = "\t", row.names = FALSE, quote = FALSE)

emb$lineage_raw <- as.character(srt@meta.data[rownames(emb), "lineage"])
emb$major_label <- dplyr::recode(emb$lineage_raw, "Mural" = "1: Mural cell", "EC" = "2: EC", "Fib" = "3: Fib")
emb$major_label <- factor(emb$major_label, levels = c("1: Mural cell", "2: EC", "3: Fib"))
emb$num_id <- as.integer(emb$major_label)

pal_1b <- c("1: Mural cell" = "#9CC4DF", "2: EC" = "#1F6FA8", "3: Fib" = "#A6D482")
cents <- emb %>%
  group_by(major_label, num_id) %>%
  summarise(UMAP_1 = median(UMAP_1), UMAP_2 = median(UMAP_2), .groups = "drop")

xr <- range(emb$UMAP_1, na.rm = TRUE)
yr <- range(emb$UMAP_2, na.rm = TRUE)

p <- ggplot(emb, aes(UMAP_1, UMAP_2, colour = major_label)) +
  geom_point(size = 1.25, alpha = 0.90, stroke = 0) +
  geom_text(data = cents, aes(label = num_id), colour = "#111111", size = 4.6, fontface = "bold", show.legend = FALSE) +
  scale_colour_manual(values = pal_1b, name = "clusters:") +
  theme_void(base_size = 10.5) +
  theme(
    legend.position = c(0.80, 0.14),
    legend.background = element_rect(fill = "transparent", colour = NA),
    legend.title = element_text(size = 10.4, colour = "#111111", face = "plain"),
    legend.text = element_text(size = 9.6, colour = "#111111"),
    legend.key.height = unit(0.36, "cm"),
    plot.margin = margin(6, 6, 8, 8)
  ) +
  guides(colour = guide_legend(override.aes = list(size = 3.8, alpha = 1)))

p <- add_corner_l_axes(p, xr, yr, xlab = "", ylab = "", frac = 0.19, text_size = 3.0, lwd = 0.75)

save_panel_outputs(plot_obj = p, fig_id = "fig01", panel_id = "B", width_in = 4.55, height_in = 4.05)
cat("[DONE] fig01_B (Round 2)\n")
