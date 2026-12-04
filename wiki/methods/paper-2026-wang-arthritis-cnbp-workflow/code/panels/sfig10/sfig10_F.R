#!/usr/bin/env Rscript
# SFig 10F: GSE243917 myeloid subtype x 8 frozen marker genes dotplot (sage-green ramp)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
})

root <- resolve_paper_root()
df <- fread(file.path(root, "data_small", "val_gse243917_thin.tsv.gz"))
expr_cols <- c("expr_CD14", "expr_CD163", "expr_LYZ", "expr_S100A8", "expr_S100A9", "expr_MYC", "expr_ANXA1", "expr_CD86")
genes <- sub("^expr_", "", expr_cols)

# Keep major subtypes with >= 40 cells for crisp legible dotplot
ct_cnt <- df[, .N, by = ct_subtype][N >= 40][order(-N)]
sub <- df[ct_subtype %in% ct_cnt$ct_subtype]
sub[, short_ct := sub("^M-[0-9]+:\\s*", "", ct_subtype)]
ct_ord <- rev(unique(sub[, .N, by = short_ct][order(-N)]$short_ct))

rows <- list()
for (i in seq_along(expr_cols)) {
  col <- expr_cols[i]; g <- genes[i]
  agg <- sub[, .(avg_expr = mean(get(col), na.rm = TRUE), pct_exp = 100 * mean(get(col) > 0, na.rm = TRUE)), by = short_ct]
  agg[, gene := g]
  rows[[i]] <- agg
}
dot_dt <- rbindlist(rows)
dot_dt[, `:=`(
  short_ct = factor(short_ct, levels = ct_ord),
  gene = factor(gene, levels = genes)
)]
# Cap average expression at 98th pct for crisp contrast
cap_v <- quantile(dot_dt$avg_expr, 0.98, na.rm = TRUE)
dot_dt[, avg_cap := pmin(avg_expr, cap_v)]

p <- ggplot(dot_dt, aes(x = gene, y = short_ct, size = pct_exp, colour = avg_cap)) +
  geom_point() +
  scale_size_continuous(range = c(0.8, 4.4), breaks = c(20, 40, 60, 80), name = "Percent expressed") +
  scale_colour_gradientn(
    colours = c("#EFF4E8", "#B7D0A0", "#6B9F5C", "#2E5B29"),
    name = "Average expression",
    guide = guide_colorbar(barwidth = unit(18, "mm"), barheight = unit(2.6, "mm"), title.position = "top")
  ) +
  guides(size = guide_legend(title.position = "top", nrow = 1)) +
  labs(title = "GSE243917", x = NULL, y = NULL) +
  theme_jtm_box(base_size = 7.6) +
  theme(
    plot.title = element_text(size = 9.5, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1, size = 7.4, face = "bold"),
    axis.text.y = element_text(size = 6.8, face = "bold"),
    legend.position = "bottom",
    legend.box = "horizontal",
    legend.title = element_text(size = 7.0, face = "bold"),
    legend.text = element_text(size = 6.8, face = "bold"),
    legend.margin = margin(0, 4, 0, 4),
    plot.margin = margin(4, 6, 2, 4)
  )

save_panel_pdf_png(p, "sfig10", "F", width_in = 4.55, height_in = 3.10)
