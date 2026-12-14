#!/usr/bin/env Rscript

args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(name, default = NULL) {
  i <- match(name, args)
  if (is.na(i) || i >= length(args)) default else args[i + 1]
}
script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
tpl_root <- dirname(dirname(normalizePath(sub("^--file=", "", script_arg[1]))))
source(file.path(tpl_root, "code", "rwiki_table.R"))
data_dir <- get_arg("--data")
out_dir <- get_arg("--out")
style_file <- get_arg("--style", NULL)
if (is.null(data_dir) || is.null(out_dir)) stop("Usage: Rscript code/render.R --data <dir> --out <dir> [--style <json>]")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

spec <- jsonlite::fromJSON(file.path(tpl_root, "spec.json"), simplifyVector = FALSE)
style <- if (is.null(spec$style)) list() else spec$style
if (!is.null(style_file) && file.exists(style_file)) {
  ov <- jsonlite::fromJSON(style_file, simplifyVector = FALSE)
  for (k in names(ov)) if (!is.null(ov[[k]])) style[[k]] <- ov[[k]]
}
num <- function(x, default) if (is.null(x)) default else as.numeric(x)
txt <- function(x, default = "") if (is.null(x)) default else as.character(x)
bool <- function(x, default) if (is.null(x)) default else isTRUE(x)

csv_path <- file.path(data_dir, "metabolite-vip-de-table.csv")
if (!file.exists(csv_path)) stop("missing metabolite-vip-de-table.csv")
req <- c("metabolite", "log2FC", "p_val", "vip")
df <- rwiki_read_table(csv_path, req, c("metabolite"))
df$log2FC <- rwiki_check_finite_range(df$log2FC, "log2FC")
df$p_val <- rwiki_check_prob(df$p_val, "p_val")
df$vip <- rwiki_check_finite_range(df$vip, "vip", min = 0)
if ("padj" %in% names(df)) df$padj <- rwiki_check_prob(df$padj, "padj", allow_na = TRUE)
if (anyDuplicated(df$metabolite)) stop("metabolite must be unique")
if ("group_case" %in% names(df) && length(unique(df$group_case)) != 1L) stop("group_case must be constant within one panel")
if ("group_ctrl" %in% names(df) && length(unique(df$group_ctrl)) != 1L) stop("group_ctrl must be constant within one panel")

p_col <- txt(style$p_col, "p_val")
if (!p_col %in% c("p_val", "padj")) stop("p_col must be p_val or padj")
if (p_col == "padj" && !"padj" %in% names(df)) stop("p_col='padj' requires a padj column")
p_metric <- df[[p_col]]
if (anyNA(p_metric)) stop(sprintf("%s has missing values", p_col))
vip_cut <- num(style$vip_cutoff, 1)
p_cut <- num(style$p_cutoff, 0.05)
fc_cut <- num(style$fc_cutoff, 0)
if (!is.finite(vip_cut) || vip_cut < 0) stop("vip_cutoff must be nonnegative")
if (!is.finite(p_cut) || p_cut <= 0 || p_cut > 1) stop("p_cutoff must be in (0, 1]")
if (!is.finite(fc_cut) || fc_cut < 0) stop("fc_cutoff must be nonnegative")

pass <- df$vip > vip_cut & p_metric < p_cut & abs(df$log2FC) >= fc_cut
calc_dir <- ifelse(pass & df$log2FC > 0, "Up", ifelse(pass & df$log2FC < 0, "Down", "Not"))
want_upstream <- bool(style$prefer_upstream_direction, FALSE)
if (want_upstream) {
  if (!"direction" %in% names(df) || !all(df$direction %in% c("Up", "Down", "Not"))) {
    stop("prefer_upstream_direction=true requires a valid direction column (Up/Down/Not)")
  }
  if (!identical(as.character(df$direction), calc_dir)) {
    stop("upstream direction column conflicts with active vip_cutoff/p_cutoff/fc_cutoff/p_col thresholds")
  }
  final_dir <- as.character(df$direction)
} else {
  final_dir <- calc_dir
}
df$significant <- factor(final_dir, levels = c("Up", "Not", "Down"))
df$yval <- -log10(pmax(p_metric, .Machine$double.xmin))

top_up <- as.integer(num(style$top_n_up, 5))
top_down <- as.integer(num(style$top_n_down, 5))
label_len <- as.integer(num(style$label_width, 34))
rank_ix <- which(df$significant %in% c("Up", "Down"))
up_ix <- rank_ix[df$significant[rank_ix] == "Up"]
dn_ix <- rank_ix[df$significant[rank_ix] == "Down"]
up_ix <- up_ix[order(p_metric[up_ix], -df$vip[up_ix])][seq_len(min(length(up_ix), top_up))]
dn_ix <- dn_ix[order(p_metric[dn_ix], -df$vip[dn_ix])][seq_len(min(length(dn_ix), top_down))]
hl_ix <- c(up_ix, dn_ix)
hl <- df[hl_ix, , drop = FALSE]
trunc_one <- function(x, n) ifelse(nchar(x) > n, paste0(substr(x, 1, max(1, n - 1)), "…"), x)
hl$label <- trunc_one(as.character(hl$metabolite), label_len)

cols <- c("Up" = "#EFC000", "Not" = "#838B8B", "Down" = "#0073C2")
p_name <- if (p_col == "padj") "adjusted p-value" else "p-value"
default_title <- paste0("VIP > ", format(vip_cut, digits = 3), " & ", p_name, " < ", format(p_cut, digits = 3), if (fc_cut > 0) paste0(" & |log2FC| ≥ ", format(fc_cut, digits = 3)) else "")
numlab <- function(x) gsub("-", "−", scales::number(x))

p <- ggplot2::ggplot(df, ggplot2::aes(x = log2FC, y = yval, color = significant)) +
  ggplot2::geom_hline(yintercept = -log10(p_cut), colour = "grey55", linetype = "twodash", linewidth = 0.85) +
  ggplot2::geom_vline(xintercept = if (fc_cut > 0) c(-fc_cut, fc_cut) else 0, colour = "grey55", linetype = "twodash", linewidth = 0.85) +
  ggplot2::geom_point(size = 2.8, alpha = 1.0) +
  ggplot2::geom_point(data = hl, shape = 1, color = "black", size = 4.2, stroke = 0.8) +
  ggrepel::geom_label_repel(data = hl, ggplot2::aes(label = label), size = 2.7, color = "black", fill = "white", label.size = 0.25,
    box.padding = 0.45, point.padding = 0.28, label.padding = 0.16, segment.color = "grey45", segment.size = 0.3, max.overlaps = Inf, min.segment.length = 0.1) +
  ggplot2::scale_color_manual(values = cols, breaks = c("Up", "Not", "Down"), name = "Significant") +
  ggplot2::scale_x_continuous(labels = numlab) +
  ggplot2::scale_y_continuous(labels = numlab) +
  ggplot2::labs(title = txt(style$title, default_title), x = txt(style$x_lab, "log2 fold-change"), y = paste0("−Log10 ", p_name), color = "Significant") +
  ggplot2::theme_grey(base_size = 10) +
  ggplot2::theme(
    panel.background = ggplot2::element_rect(fill = "#EBEBEB", color = NA),
    panel.grid.major = ggplot2::element_line(color = "white", linewidth = 0.55),
    panel.grid.minor = ggplot2::element_line(color = "white", linewidth = 0.28),
    axis.text = ggplot2::element_text(color = "black"),
    axis.title = ggplot2::element_text(face = "bold"),
    plot.title = ggplot2::element_text(face = "bold", hjust = 0.5, size = 11),
    legend.position = "right",
    legend.title = ggplot2::element_text(face = "bold"),
    legend.key = ggplot2::element_rect(fill = "#EBEBEB", color = "white")
  )

max_name <- max(nchar(df$metabolite), 8)
if (!is.null(style$width_in)) {
  w_in <- as.numeric(style$width_in); if (!is.finite(w_in) || w_in < 4.6) stop("width_in is too small")
} else w_in <- max(6.5, min(8.8, 6.5 + max(0, max_name - 32) * 0.018))
if (!is.null(style$height_in)) {
  h_in <- as.numeric(style$height_in); if (!is.finite(h_in) || h_in < 4.4) stop("height_in is too small")
} else h_in <- 6.0
dpi_val <- as.integer(num(style$dpi, 300))

grDevices::png(file.path(out_dir, "figure.png"), width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white"); print(p); grDevices::dev.off()
grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = w_in, height = h_in, bg = "white"); print(p); grDevices::dev.off()
grDevices::svg(file.path(out_dir, "figure.svg"), width = w_in, height = h_in, bg = "white"); print(p); grDevices::dev.off()
