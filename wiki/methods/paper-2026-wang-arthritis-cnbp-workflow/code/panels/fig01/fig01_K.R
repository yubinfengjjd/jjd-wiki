#!/usr/bin/env Rscript
# Fig 1K: PB vs Synovium major-lineage proportion slope plot + paired top donut rings
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages(library(patchwork))

root <- resolve_paper_root()
pb  <- readRDS(file.path(root, "data_small", "pb_harmony_thin.rds"))
syn <- readRDS(file.path(root, "data_small", "syn_harmony_thin.rds"))

t_pb  <- prop.table(table(pb$meta$cluster))
t_syn <- prop.table(table(syn$meta$cluster))
rm(pb, syn); invisible(gc(FALSE))

cl_all <- intersect(c("B", "Endothelial", "Myeloid", "Stromal", "T/NK", "Other"),
                    union(names(t_pb), names(t_syn)))

df <- rbind(
  data.frame(tissue = "PB",       cluster = names(t_pb),  prop = as.numeric(t_pb),  stringsAsFactors = FALSE),
  data.frame(tissue = "Synovium", cluster = names(t_syn), prop = as.numeric(t_syn), stringsAsFactors = FALSE)
)
df$tissue  <- factor(df$tissue, levels = c("PB", "Synovium"))
df$cluster <- factor(df$cluster, levels = cl_all)

# Shared clusters for slope connecting lines
shared_cl <- intersect(names(t_pb), names(t_syn))
line_df <- df[df$cluster %in% shared_cl, ]

make_donut <- function(t_vec) {
  d <- data.frame(cluster = names(t_vec), prop = as.numeric(t_vec), stringsAsFactors = FALSE)
  d$cluster <- factor(d$cluster, levels = cl_all)
  d <- d[order(d$cluster), ]
  d$ymax <- cumsum(d$prop)
  d$ymin <- c(0, head(d$ymax, -1))
  ggplot(d, aes(xmin = 0.55, xmax = 1.0, ymin = ymin, ymax = ymax, fill = cluster)) +
    geom_rect(colour = NA) +
    coord_polar(theta = "y") +
    xlim(0, 1.05) +
    scale_fill_manual(values = PAL_SYN_MAJOR[cl_all], guide = "none") +
    theme_void() +
    theme(plot.margin = margin(0, 0, 0, 0))
}

p_d1 <- make_donut(t_pb)
p_d2 <- make_donut(t_syn)

p_slope <- ggplot(df, aes(x = tissue, y = prop, colour = cluster)) +
  geom_line(data = line_df, aes(group = cluster), colour = "#444444", linewidth = 0.60) +
  geom_point(size = 4.2) +
  scale_colour_manual(values = PAL_SYN_MAJOR[cl_all], name = NULL) +
  scale_y_continuous(limits = c(0, max(df$prop) * 1.10), breaks = c(0, 0.2, 0.4, 0.6), expand = c(0.03, 0.02)) +
  labs(x = NULL, y = "Proportion") +
  theme_jtm_box(base_size = 10) +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1, size = 9.5),
    legend.position = "left",
    legend.key.height = unit(4.0, "mm"),
    legend.text = element_text(size = 9.2, face = "bold"),
    legend.margin = margin(0, 2, 0, 0),
    plot.margin = margin(2, 6, 4, 4)
  )

# Top donut row aligned right over the PB & Synovium columns of p_slope
p_spacer <- ggplot() + theme_void()
p_top <- (p_spacer | p_d1 | p_d2) + plot_layout(widths = c(0.92, 0.72, 0.72))
p_all <- (p_top / p_slope) + plot_layout(heights = c(0.24, 0.76))

save_panel_pdf_png(p_all, "fig01", "K", width_in = 3.65, height_in = 2.95)
