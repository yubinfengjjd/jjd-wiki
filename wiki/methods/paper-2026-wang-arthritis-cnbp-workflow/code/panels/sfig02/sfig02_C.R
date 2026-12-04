#!/usr/bin/env Rscript
# SFig 2C: PB 4-major-lineage volcano (T/NK, Myeloid, B, Other) from s6_major_cluster_volcano.tsv.gz
# Honestly labels y-axis 'Max subcluster Log2 FC' matching Fig 1J contract (32,800 sampled background rows in PB).
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggrastr)
  library(ggrepel)
})

root <- resolve_paper_root()
vol <- fread(file.path(root, "data_small", "s6_major_cluster_volcano.tsv.gz"))[compartment == "PB"]
pbh <- readRDS(file.path(root, "data_small", "pb_harmony_thin.rds"))
cl_map <- as.data.table(pbh$meta)[, .N, by = .(sub = as.character(RNA_snn_res.0.5), maj = as.character(cluster))]
cl_map <- cl_map[order(-N), .SD[1], by = sub]
rm(pbh); invisible(gc(FALSE))

vol[, sub := as.character(cluster)]
vol <- merge(vol, cl_map[, .(sub, maj)], by = "sub", all.x = FALSE)
maj_ord <- c("T/NK", "Myeloid", "B", "Other")
vol <- vol[maj %in% maj_ord & is.finite(avg_log2FC) & avg_log2FC > 0]

# Max positive subcluster log2FC per gene per major lineage (matching 1J honest aggregation)
agg <- vol[, .(avg_log2FC = max(avg_log2FC, na.rm = TRUE), p_val_adj = min(p_val_adj, na.rm = TRUE)), by = .(maj, gene)]
agg[, maj := factor(maj, levels = maj_ord)]
setorder(agg, maj, -avg_log2FC)
agg[, is_top5 := seq_len(.N) <= 5L, by = maj]

set.seed(42)
agg[, xpos := as.integer(maj) + runif(.N, -0.34, 0.34)]
top_df <- agg[is_top5 == TRUE]
bg_df  <- agg[is_top5 == FALSE]

bar_df <- data.table(
  maj = factor(maj_ord, levels = maj_ord),
  x = seq_along(maj_ord),
  fill = c("#B5D6B2", "#B8CBE5", "#F2C6D4", "#D9D9D9")
)
ymax <- max(agg$avg_log2FC, na.rm = TRUE)

p <- ggplot() +
  geom_rect(data = bar_df, aes(xmin = x - 0.44, xmax = x + 0.44, ymin = 0, ymax = ymax * 1.04),
            fill = "#F5F5F5", colour = NA) +
  ggrastr::geom_point_rast(data = bg_df, aes(x = xpos, y = avg_log2FC),
                           colour = "#7CAAD5", size = 0.50, alpha = 0.28, raster.dpi = 300) +
  geom_point(data = top_df, aes(x = xpos, y = avg_log2FC),
             shape = 21, fill = "#D45C5C", colour = "#8C1D18", size = 1.9, stroke = 0.45) +
  ggrepel::geom_text_repel(
    data = top_df, aes(x = xpos, y = avg_log2FC, label = gene),
    family = JTM_FONT, fontface = "bold", size = 2.15, colour = "#111111",
    box.padding = 0.22, point.padding = 0.14, max.overlaps = 30,
    segment.color = "#666666", segment.size = 0.25, seed = 42
  ) +
  geom_rect(data = bar_df, aes(xmin = x - 0.44, xmax = x + 0.44, ymin = -ymax * 0.085, ymax = 0, fill = I(fill)),
            colour = "#222222", linewidth = 0.35) +
  geom_text(data = bar_df, aes(x = x, y = -ymax * 0.042, label = maj),
            family = JTM_FONT, fontface = "bold", size = 2.55, colour = "#111111") +
  annotate("point", x = 2.7, y = ymax * 1.07, shape = 21, fill = "white", colour = "#6B92BC", size = 2.6, stroke = 0.9) +
  annotate("text",  x = 2.88, y = ymax * 1.07, label = "No top", hjust = 0, family = JTM_FONT, fontface = "bold", size = 2.4) +
  annotate("point", x = 3.65, y = ymax * 1.07, shape = 21, fill = "white", colour = "#C84B4B", size = 2.6, stroke = 0.9) +
  annotate("text",  x = 3.83, y = ymax * 1.07, label = "Top5", hjust = 0, family = JTM_FONT, fontface = "bold", size = 2.4) +
  scale_x_continuous(limits = c(0.45, 4.55), expand = c(0, 0)) +
  scale_y_continuous(limits = c(-ymax * 0.10, ymax * 1.14), breaks = pretty_breaks(n = 4), expand = c(0, 0)) +
  labs(title = "PB", x = NULL, y = "Max subcluster Log2 FC") +
  theme_jtm_open(base_size = 8.4) +
  theme(
    plot.title = element_text(size = 9.0, face = "bold", hjust = 0.5, margin = margin(b = 1)),
    axis.text.x = element_blank(),
    axis.ticks.x = element_blank(),
    axis.line.x = element_blank(),
    axis.title.y = element_text(size = 8.4, face = "bold"),
    plot.margin = margin(8, 6, 6, 10)
  )

save_panel_pdf_png(p, "sfig02", "C", width_in = 4.55, height_in = 3.70)
