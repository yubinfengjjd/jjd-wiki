#!/usr/bin/env Rscript
# ==============================================================================
# Template: multi-cluster-strip-volcano (Iron Law 7 Gold · Pure Canvas)
# Interface: deg-result-table (gene, group_case, group_ctrl, cell_type, log2FC, p_val, padj)
# Parallel multi-cluster strip volcano with colored badge band + ggrepel top-N labels
# ==============================================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(ggrepel)
  library(readr)
  library(jsonlite)
  library(scales)
})

args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(name, default = NULL) {
  i <- match(name, args)
  if (is.na(i) || i >= length(args)) default else args[i + 1]
}
script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
tpl_root <- dirname(dirname(normalizePath(sub("^--file=", "", script_arg[1]))))
data_dir <- get_arg("--data")
out_dir  <- get_arg("--out")
style_file <- get_arg("--style", NULL)
if (is.null(data_dir) || is.null(out_dir)) {
  stop("Usage: Rscript code/render.R --data <dir> --out <dir> [--style <json>]")
}
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

spec <- jsonlite::fromJSON(file.path(tpl_root, "spec.json"), simplifyVector = FALSE)
style <- if (is.null(spec$style)) list() else spec$style
if (!is.null(style_file) && file.exists(style_file)) {
  override <- jsonlite::fromJSON(style_file, simplifyVector = FALSE)
  for (k in names(override)) if (!is.null(override[[k]])) style[[k]] <- override[[k]]
}

csv_path <- file.path(data_dir, "deg-result-table.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
req_cols <- c("gene", "group_case", "group_ctrl", "log2FC", "p_val", "padj")
if (!all(req_cols %in% colnames(df))) {
  stop("Missing required columns in deg-result-table.csv: ", paste(setdiff(req_cols, colnames(df)), collapse = ", "))
}
if (nrow(df) == 0L) stop("Input deg-result-table.csv has 0 rows.")

df$gene   <- as.character(df$gene)
df$log2FC <- as.numeric(df$log2FC)
df$padj   <- as.numeric(df$padj)
df$cluster <- if ("cell_type" %in% colnames(df) && any(!is.na(df$cell_type) & nzchar(as.character(df$cell_type)))) {
  as.character(df$cell_type)
} else {
  as.character(df$group_case)
}
df <- df[is.finite(df$log2FC) & is.finite(df$padj) & !is.na(df$cluster) & nzchar(df$cluster), , drop = FALSE]
if (nrow(df) == 0L) stop("No finite DEG rows remain after filtering.")

# Deduplicate (cluster, gene) keeping strongest |log2FC|
ord_all <- order(-abs(df$log2FC), df$padj)
df <- df[ord_all, , drop = FALSE]
df <- df[!duplicated(paste(df$cluster, df$gene, sep = "\t")), , drop = FALSE]

clusters <- unique(df$cluster)
nc <- length(clusters)
top_n <- if (!is.null(style$top_n)) max(1L, as.integer(style$top_n)) else 4L
padj_cut <- if (!is.null(style$padj_cutoff)) as.numeric(style$padj_cutoff) else 0.05
max_bg <- if (!is.null(style$max_bg_per_cluster)) max(100L, as.integer(style$max_bg_per_cluster)) else 1500L

df$is_top <- FALSE
for (cl in clusters) {
  idx <- which(df$cluster == cl & df$padj <= padj_cut)
  if (length(idx) == 0L) idx <- which(df$cluster == cl)
  idx <- idx[order(-abs(df$log2FC[idx]), df$padj[idx])]
  df$is_top[head(idx, top_n)] <- TRUE
}

set.seed(42)
keep_list <- lapply(clusters, function(cl) {
  d_top <- df[df$cluster == cl & df$is_top, , drop = FALSE]
  d_bg  <- df[df$cluster == cl & !df$is_top, , drop = FALSE]
  if (nrow(d_bg) > max_bg) d_bg <- d_bg[sample(nrow(d_bg), max_bg), , drop = FALSE]
  rbind(d_bg, d_top)
})
dp <- do.call(rbind, keep_list)
dp$x_idx <- match(dp$cluster, clusters)
dp$x_jit <- dp$x_idx + stats::runif(nrow(dp), -0.37, 0.37)
dp$status <- factor(ifelse(dp$is_top, paste0("Top ", top_n), "Background"), levels = c("Background", paste0("Top ", top_n)))

has_neg <- any(dp$log2FC < 0)
y_max <- max(dp$log2FC, 0.5, na.rm = TRUE)
y_min <- if (has_neg) min(dp$log2FC, -0.5, na.rm = TRUE) else 0
y_span <- max(y_max - y_min, 1.0)
strip_h <- y_span * 0.11

strip_pal_raw <- unlist(style$strip_palette)
if (length(strip_pal_raw) < nc) strip_pal_raw <- grDevices::colorRampPalette(c("#B4D69C", "#F4B4B0", "#9EC1DE", "#F4CA64", "#C8A8D8"))(nc)
strip_df <- data.frame(
  cluster = clusters,
  xmin = seq_len(nc) - 0.43,
  xmax = seq_len(nc) + 0.43,
  ymin = if (has_neg) -strip_h / 2 else -strip_h,
  ymax = if (has_neg)  strip_h / 2 else -y_span * 0.015,
  fill_col = strip_pal_raw[seq_len(nc)],
  stringsAsFactors = FALSE
)
# Shift bidirectional points cleanly outside central badge strip
if (has_neg) {
  dp$y_plot <- ifelse(dp$log2FC >= 0, dp$log2FC + strip_h * 0.55, dp$log2FC - strip_h * 0.55)
  ylim_lo <- min(dp$y_plot, -strip_h) * 1.12
  ylim_hi <- max(dp$y_plot, strip_h) * 1.16
} else {
  dp$y_plot <- dp$log2FC
  ylim_lo <- -strip_h * 1.14
  ylim_hi <- y_max * 1.16
}

font_fam <- if (!is.null(style$font_family)) as.character(style$font_family) else "sans"
bg_col   <- if (!is.null(style$bg_color)) as.character(style$bg_color) else "#8DA8CE"
top_col  <- if (!is.null(style$top_color)) as.character(style$top_color) else "#AD3B46"
y_lab    <- if (!is.null(style$ylab)) as.character(style$ylab) else "Log2 fold change"
title_txt <- if (!is.null(style$title) && nzchar(as.character(style$title))) as.character(style$title) else NULL
max_cl_ch <- max(nchar(clusters))
cl_txt_sz <- max(2.0, min(3.0, 3.1 - max(0, max_cl_ch - 10) * 0.06 - max(0, nc - 5) * 0.08))
fmt_minus <- function(x) gsub("-", "\u2212", format(round(x, 2), trim = TRUE, scientific = FALSE))

top_lbl <- paste0("Top ", top_n)
p <- ggplot2::ggplot() +
  ggplot2::geom_point(data = dp[dp$status == "Background", , drop = FALSE],
                      ggplot2::aes(x = x_jit, y = y_plot, colour = status), size = 0.72, alpha = 0.45) +
  ggplot2::geom_point(data = dp[dp$status == top_lbl, , drop = FALSE],
                      ggplot2::aes(x = x_jit, y = y_plot, colour = status), size = 1.95, alpha = 0.96) +
  ggrepel::geom_text_repel(
    data = dp[dp$status == top_lbl, , drop = FALSE],
    ggplot2::aes(x = x_jit, y = y_plot, label = gene),
    family = font_fam, fontface = "bold", size = 2.55, colour = "#111111",
    box.padding = 0.22, point.padding = 0.14, segment.color = "#555555", segment.size = 0.28,
    min.segment.length = 0.10, max.overlaps = 40, seed = 42
  ) +
  ggplot2::geom_rect(data = strip_df, ggplot2::aes(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax, fill = I(fill_col)),
                     colour = "#222222", linewidth = 0.45) +
  ggplot2::geom_text(data = strip_df, ggplot2::aes(x = (xmin + xmax) / 2, y = (ymin + ymax) / 2, label = cluster),
                     family = font_fam, fontface = "bold", size = cl_txt_sz, colour = "#111111") +
  ggplot2::scale_colour_manual(values = setNames(c(bg_col, top_col), c("Background", top_lbl)), name = NULL) +
  ggplot2::guides(colour = ggplot2::guide_legend(nrow = 1, override.aes = list(size = 2.8, alpha = 1))) +
  ggplot2::scale_x_continuous(limits = c(0.45, nc + 0.55), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = c(ylim_lo, ylim_hi), breaks = scales::pretty_breaks(n = 5), labels = fmt_minus) +
  ggplot2::labs(title = title_txt, x = NULL, y = y_lab) +
  ggplot2::theme_classic(base_size = 9.0, base_family = font_fam) +
  ggplot2::theme(
    plot.title = ggplot2::element_text(size = 9.8, face = "bold", hjust = 0.5, colour = "#111111"),
    axis.text.x = ggplot2::element_blank(),
    axis.ticks.x = ggplot2::element_blank(),
    axis.line.x = ggplot2::element_blank(),
    axis.text.y = ggplot2::element_text(size = 8.2, face = "bold", colour = "#111111"),
    axis.title.y = ggplot2::element_text(size = 9.0, face = "bold", colour = "#111111"),
    legend.position = "top",
    legend.text = ggplot2::element_text(size = 8.2, face = "bold", colour = "#111111"),
    plot.background = ggplot2::element_rect(fill = "white", colour = NA),
    plot.margin = ggplot2::margin(6, 8, 4, 8)
  )

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(4.8, min(11.0, 2.0 + nc * 1.45))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 3.6
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
