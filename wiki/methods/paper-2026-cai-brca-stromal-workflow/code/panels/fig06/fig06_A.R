# Atomic Panel Script: Fig 6A — Full TME + Stromal UMAP (49 cell types, corner L-axes + 3-col legend)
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
  library(cowplot)
})

srt <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "seurat_tme_stromal_merged.rds"))
if (!("umap" %in% Reductions(srt))) {
  set.seed(42)
  srt <- RunUMAP(srt, reduction = "pca", dims = 1:20, verbose = FALSE)
}
emb <- as.data.frame(Embeddings(srt, "umap"))[, 1:2]
colnames(emb) <- c("UMAP_1", "UMAP_2")
emb$pl <- to_paper_label(srt@meta.data[rownames(emb), "paper_label"])

stromal_ord <- c(FIB_PAPER_ORDER, EC_PAPER_ORDER, MURAL_PAPER_ORDER)
tme_extra <- sort(setdiff(unique(emb$pl), stromal_ord))
all_levels <- c(intersect(stromal_ord, unique(emb$pl)), tme_extra)
emb$pl <- factor(emb$pl, levels = all_levels)

# Distinct palette for TME groups complementing Stromal palettes
tme_cols_base <- c("#E6AB02", "#A6761D", "#66A61E", "#E7298A", "#7570B3", "#D95F02", "#1B9E77",
                   "#666666", "#8DA0CB", "#FC8D62", "#66C2A5", "#E78AC3", "#A6D854", "#FFD92F", "#E5C494")
pal_tme <- setNames(rep_len(tme_cols_base, length(tme_extra)), tme_extra)
pal_all <- c(PAL_FIB, PAL_EC, PAL_MURAL, pal_tme)[all_levels]

xr <- range(emb$UMAP_1, na.rm = TRUE)
yr <- range(emb$UMAP_2, na.rm = TRUE)

p_umap <- ggplot(emb, aes(UMAP_1, UMAP_2, colour = pl)) +
  geom_point(size = 0.65, alpha = 0.88, stroke = 0) +
  scale_colour_manual(values = pal_all, drop = FALSE) +
  theme_void() +
  theme(legend.position = "none", plot.margin = margin(4, 4, 8, 10))
p_umap <- add_corner_l_axes(p_umap, xr, yr, xlab = "UMAP_1", ylab = "UMAP_2", frac = 0.22, text_size = 2.6, lwd = 0.6)

# Bulletproof direct-ggplot 3-column legend below matching original Fig 6A
n_cl <- length(all_levels)
n_per_col <- ceiling(n_cl / 3)
leg_df <- data.frame(
  pl = all_levels,
  col_hex = unname(pal_all[all_levels]),
  col_idx = (seq_len(n_cl) - 1L) %/% n_per_col,
  row_idx = n_per_col - ((seq_len(n_cl) - 1L) %% n_per_col),
  stringsAsFactors = FALSE
)
p_leg <- ggplot(leg_df, aes(x = col_idx, y = row_idx)) +
  geom_point(aes(colour = col_hex), size = 2.0, shape = 16) +
  scale_colour_identity() +
  geom_text(aes(x = col_idx + 0.08, label = pl), hjust = 0, size = 1.85, colour = "#111111") +
  coord_cartesian(xlim = c(-0.06, 3.05), ylim = c(0.3, n_per_col + 0.7), clip = "off") +
  theme_void() +
  theme(plot.margin = margin(1, 2, 1, 4))

p_all <- plot_grid(p_umap, p_leg, ncol = 1, rel_heights = c(0.55, 0.45))
save_panel_outputs(plot_obj = p_all, fig_id = "fig06", panel_id = "A", width_in = 4.10, height_in = 5.36)
cat("[DONE] fig06_A\n")
