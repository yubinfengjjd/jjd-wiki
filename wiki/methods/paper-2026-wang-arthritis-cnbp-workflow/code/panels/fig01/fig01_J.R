#!/usr/bin/env Rscript
# Fig 1J (Plan A Full Backfill): Genome-wide Synovium major-lineage multi-cluster volcano scatter
# Directly binds data_small/s6_major_cluster_volcano.tsv.gz (88,800 genome-wide rows) mapped to frozen Synovium lineages
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggrepel)
})

root <- resolve_paper_root()
vol <- fread(file.path(root, "data_small", "s6_major_cluster_volcano.tsv.gz"))
syn <- readRDS(file.path(root, "data_small", "syn_harmony_thin.rds"))

# Map numeric Seurat clusters in Synovium to exact majority major_lineage (T/NK, Myeloid, Stromal)
tab_map <- table(as.character(syn$meta$seurat_clusters), as.character(syn$meta$cluster))
cl_to_lin <- setNames(colnames(tab_map)[max.col(tab_map, ties.method = "first")], rownames(tab_map))
rm(syn); invisible(gc(FALSE))

sv <- vol[compartment == "Synovium" & is.finite(avg_log2FC) & avg_log2FC > 0]
sv[, lineage := cl_to_lin[as.character(cluster)]]
sv <- sv[!is.na(lineage)]
rm(vol); invisible(gc(FALSE))

# Deduplicate per (lineage, gene): retain strongest positive avg_log2FC across constituent clusters
agg <- sv[, .(
  avg_log2FC = max(avg_log2FC, na.rm = TRUE),
  p_val_adj  = min(p_val_adj, na.rm = TRUE)
), by = .(lineage, gene)]

lin_ord <- intersect(c("T/NK", "Myeloid", "Stromal"), unique(agg$lineage))
agg <- agg[lineage %in% lin_ord]
# Cap extreme outlier fold-change display only if needed? No — keep 100% real values, filter canonical non-LOC/ENSG for Top5 labels
agg[, is_top := FALSE]
for (cl in lin_ord) {
  sub_idx <- which(agg$lineage == cl & !grepl("^(LINC|AC0|AL0|AP0|ENSG|MT-|RP[SL])", agg$gene))
  if (length(sub_idx) < 5L) sub_idx <- which(agg$lineage == cl)
  ord <- sub_idx[order(agg$avg_log2FC[sub_idx], decreasing = TRUE)]
  agg$is_top[head(ord, 5L)] <- TRUE
}

set.seed(42)
agg[, x_idx := match(lineage, lin_ord)]
# Stratified crisp jitter: keep ALL top points + dense 1,600 background genes per lineage (matching dense JTM Fig 1J cloud)
keep_list <- lapply(lin_ord, function(cl) {
  d_top <- agg[lineage == cl & is_top == TRUE]
  d_bg  <- agg[lineage == cl & is_top == FALSE]
  if (nrow(d_bg) > 1600L) d_bg <- d_bg[sample(.N, 1600L)]
  rbind(d_bg, d_top)
})
df_plot <- rbindlist(keep_list)
df_plot[, x_jit := x_idx + runif(.N, -0.38, 0.38)]
df_plot[, status := factor(ifelse(is_top, "Top5", "No top"), levels = c("No top", "Top5"))]

y_max <- max(df_plot$avg_log2FC, na.rm = TRUE)
strip_h <- y_max * 0.105

strip_df <- data.frame(
  lineage = lin_ord,
  xmin = seq_along(lin_ord) - 0.44,
  xmax = seq_along(lin_ord) + 0.44,
  ymin = -strip_h,
  ymax = -y_max * 0.015,
  fill_col = unname(PAL_SYN_MAJOR[lin_ord]),
  stringsAsFactors = FALSE
)

p <- ggplot() +
  geom_point(data = df_plot[status == "No top"], aes(x = x_jit, y = avg_log2FC, colour = status),
             size = 0.72, alpha = 0.42) +
  geom_point(data = df_plot[status == "Top5"], aes(x = x_jit, y = avg_log2FC, colour = status),
             size = 1.95, alpha = 0.96) +
  ggrepel::geom_text_repel(
    data = df_plot[status == "Top5"],
    aes(x = x_jit, y = avg_log2FC, label = gene),
    family = JTM_FONT, fontface = "bold", size = 2.65, colour = "#111111",
    box.padding = 0.24, point.padding = 0.16, segment.color = "#555555", segment.size = 0.28,
    min.segment.length = 0.10, max.overlaps = 30, seed = 42
  ) +
  geom_rect(data = strip_df, aes(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax, fill = I(fill_col)),
            colour = "#222222", linewidth = 0.45) +
  geom_text(data = strip_df, aes(x = (xmin + xmax) / 2, y = (ymin + ymax) / 2, label = lineage),
            family = JTM_FONT, fontface = "bold", size = 3.05, colour = "#111111") +
  scale_colour_manual(values = c("No top" = "#8DA8CE", "Top5" = "#AD3B46"), name = NULL) +
  guides(colour = guide_legend(nrow = 1, override.aes = list(size = 3.0, alpha = 1, shape = 21, stroke = 0.9, fill = "white"))) +
  scale_x_continuous(limits = c(0.45, length(lin_ord) + 0.55), expand = c(0, 0)) +
  scale_y_continuous(limits = c(-strip_h * 1.12, y_max * 1.14), breaks = pretty_breaks(n = 4), labels = fmt_minus) +
  labs(x = NULL, y = "Max subcluster Log2 FC") +
  theme_jtm_open(base_size = 9.5) +
  theme(
    axis.text.x = element_blank(),
    axis.ticks.x = element_blank(),
    axis.line.x = element_blank(),
    legend.position = c(0.54, 0.95),
    legend.direction = "horizontal",
    legend.text = element_text(size = 8.8, face = "bold"),
    plot.margin = margin(8, 8, 4, 10)
  )

save_panel_pdf_png(p, "fig01", "J", width_in = 6.90, height_in = 2.95)
