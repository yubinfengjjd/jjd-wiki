# Atomic Panel Script: Fig 4F — EC Blood-Vascular Dual Diffusion Map (C1-C9) + quantitative monocle3 trajectory [T3 R2]
# Native pkg: destiny::DiffusionMap + monocle3 pseudotime (root=Y_18) + Seurat + ggplot2 (L2)
# Uses seurat_ec_unbiased.rds (C1-C9, 100% cell_id matched with endo_monocle3_pseudotime.tsv!).

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

suppressPackageStartupMessages({
  library(Seurat)
  library(destiny)
  library(cowplot)
})

srt <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "seurat_ec_unbiased.rds"))
pt_tab <- read.delim(file.path(PAPER_ROOT, "data_small", "tables", "endo_monocle3_pseudotime.tsv"), check.names = FALSE)

pl <- unname(to_paper_label(srt@meta.data$subclusters))
bv_cells <- intersect(colnames(srt)[pl %in% EC_PAPER_ORDER[1:9]], pt_tab$cell_id[is.finite(pt_tab$pseudotime)])
fm <- Embeddings(srt, "fastMNN")[bv_cells, 1:min(15, ncol(Embeddings(srt, "fastMNN"))), drop = FALSE]

set.seed(42)
dm_bv <- destiny::DiffusionMap(fm, k = 30, n_eigs = 4)
ev <- as.data.frame(destiny::eigenvectors(dm_bv))

pt_idx <- match(bv_cells, pt_tab$cell_id)
df <- data.frame(
  cell_id = bv_cells,
  DC1 = as.numeric(ev$DC1),
  DC2 = as.numeric(ev$DC2),
  monocle_pt = as.numeric(pt_tab$pseudotime[pt_idx]),
  paper_label = factor(pl[match(bv_cells, colnames(srt))], levels = EC_PAPER_ORDER),
  stringsAsFactors = FALSE
)
df$num_id <- as.integer(df$paper_label)
df$pt_sc  <- rank(df$monocle_pt, ties.method = "average") / nrow(df)

# Cache exact unbiased C1-C9 coordinates for Fig 4H parity
write.table(df, file.path(PAPER_ROOT, "runs", "fig04_ec_bv_diffusion.tsv"),
            sep = "\t", row.names = FALSE, quote = FALSE)

# Quantitative trajectory path: smooth LOESS principal curve parameterized strictly by monocle3 pseudotime (root Y_18 -> late)
pt_grid <- seq(quantile(df$monocle_pt, 0.05), quantile(df$monocle_pt, 0.95), length.out = 30)
fit_x <- stats::loess(DC1 ~ monocle_pt, data = df, span = 0.85)
fit_y <- stats::loess(DC2 ~ monocle_pt, data = df, span = 0.85)
traj_df <- data.frame(
  med_pt = pt_grid,
  DC1 = as.numeric(predict(fit_x, newdata = data.frame(monocle_pt = pt_grid))),
  DC2 = as.numeric(predict(fit_y, newdata = data.frame(monocle_pt = pt_grid)))
) %>% filter(is.finite(DC1), is.finite(DC2))

cents <- df %>% group_by(paper_label, num_id) %>%
  summarise(DC1 = median(DC1), DC2 = median(DC2), .groups = "drop")

xr <- range(df$DC1, na.rm = TRUE)
yr <- range(df$DC2, na.rm = TRUE)

p_left <- ggplot(df, aes(DC1, DC2, colour = paper_label)) +
  geom_point(size = 0.85, alpha = 0.86, stroke = 0) +
  geom_path(data = traj_df, aes(DC1, DC2), inherit.aes = FALSE,
            colour = "#C82829", linetype = "dashed", linewidth = 0.85,
            arrow = arrow(length = unit(0.15, "cm"), type = "closed", ends = "last")) +
  geom_text(data = cents, aes(label = num_id), colour = "#111111", size = 2.9, fontface = "bold", show.legend = FALSE) +
  scale_colour_manual(values = PAL_EC, drop = FALSE) +
  theme_void() +
  theme(legend.position = "none", plot.margin = margin(10, 2, 6, 8))
p_left <- add_corner_l_axes(p_left, xr, yr, xlab = "DC1", ylab = "DC2", frac = 0.22, text_size = 2.6, lwd = 0.55)

p_right_main <- ggplot(df, aes(DC1, DC2, colour = pt_sc)) +
  geom_point(size = 0.85, alpha = 0.88, stroke = 0) +
  scale_colour_gradientn(colours = PAL_SPECTRAL_REV, limits = c(0, 1)) +
  labs(title = "Differentiation state (Diffusion Map)") +
  theme_void() +
  theme(
    plot.title = element_text(hjust = 0.5, size = 9.8, colour = "#111111", margin = margin(b = 2)),
    legend.position = "none",
    plot.margin = margin(2, 4, 2, 2)
  )

bar_df <- data.frame(x = seq(0, 1, length.out = 100), y = 1)
p_bar <- ggplot(bar_df, aes(x, y, fill = x)) +
  geom_tile() +
  annotate("rect", xmin = 0, xmax = 1, ymin = 0.5, ymax = 1.5, fill = NA, colour = "#111111", linewidth = 0.65) +
  scale_fill_gradientn(colours = PAL_SPECTRAL_REV) +
  coord_cartesian(xlim = c(-0.2, 1.2), ylim = c(0.35, 1.65)) +
  theme_void() + theme(legend.position = "none")

p_right <- plot_grid(p_right_main, p_bar, ncol = 1, rel_heights = c(0.88, 0.12))
p_all <- plot_grid(p_left, p_right, ncol = 2, rel_widths = c(0.49, 0.51))

save_panel_outputs(plot_obj = p_all, fig_id = "fig04", panel_id = "F", width_in = 5.20, height_in = 3.05)
cat(sprintf("[DONE] fig04_F (T3 R2: n=%d, pt %.2f -> %.2f)\n", nrow(df), min(traj_df$med_pt), max(traj_df$med_pt)))
