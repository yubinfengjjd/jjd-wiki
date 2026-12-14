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

csv_path <- file.path(data_dir, "pathway-da-score-table.csv")
if (!file.exists(csv_path)) stop("missing pathway-da-score-table.csv")
req <- c("pathway", "total_count", "diff_count", "up_count", "down_count", "da_score", "p_value")
df <- rwiki_read_table(csv_path, req, c("pathway"))
for (cc in c("total_count", "diff_count", "up_count", "down_count")) df[[cc]] <- rwiki_check_int_order(df[[cc]], cc)
df$da_score <- rwiki_check_finite_range(df$da_score, "da_score", min = -1, max = 1)
df$p_value <- rwiki_check_prob(df$p_value, "p_value")
if ("p_adjust" %in% names(df)) df$p_adjust <- rwiki_check_prob(df$p_adjust, "p_adjust", allow_na = TRUE)
if (anyDuplicated(df$pathway)) stop("pathway must be unique")
if (any(df$total_count < 1)) stop("total_count must be positive")
if (any(df$diff_count < 0 | df$up_count < 0 | df$down_count < 0)) stop("count columns must be nonnegative")
if (any(df$up_count + df$down_count > df$diff_count)) stop("up_count + down_count must be <= diff_count")
if (any(df$diff_count > df$total_count)) stop("diff_count must be <= total_count")
expected_da <- (df$up_count - df$down_count) / df$total_count
if (any(abs(df$da_score - expected_da) > 1e-6)) stop("da_score must equal (up_count - down_count) / total_count")

p_col <- txt(style$p_col, "p_adjust")
if (!p_col %in% c("p_adjust", "p_value")) stop("p_col must be p_adjust or p_value")
if (!p_col %in% names(df)) stop(sprintf("p_col='%s' requires a %s column", p_col, p_col))
puse <- df[[p_col]]
if (anyNA(puse)) stop(sprintf("%s has missing values", p_col))
p_lab <- if (p_col == "p_adjust") "Adjusted p" else "P-value"
sort_by <- txt(style$sort_by, "p")
if (!sort_by %in% c("p", "da_score")) stop("sort_by must be p or da_score")
if (sort_by == "p") ord <- order(puse, -abs(df$da_score), df$pathway) else ord <- order(-df$da_score, puse, df$pathway)
wrap_width <- as.integer(num(style$wrap_width, 34))
if (!is.finite(wrap_width) || wrap_width < 12) stop("wrap_width must be at least 12")
wrap_token <- function(s, width) {
  s <- trimws(as.character(s))
  if (!nzchar(s)) return("")
  toks <- unlist(strsplit(gsub("([_/-])", "\\1 ", s), "\\s+"))
  toks <- toks[nzchar(toks)]
  lines <- character(); cur <- ""
  for (tk in toks) {
    if (nchar(tk) > width) {
      if (nzchar(cur)) { lines <- c(lines, cur); cur <- "" }
      idx <- seq(1L, nchar(tk), by = width)
      chunks <- substring(tk, idx, pmin(idx + width - 1L, nchar(tk)))
      if (length(chunks) > 1L) lines <- c(lines, chunks[-length(chunks)])
      cur <- chunks[length(chunks)]
    } else if (!nzchar(cur)) {
      cur <- tk
    } else {
      sep <- if (grepl("[_/-]$", cur)) "" else " "
      if (nchar(cur) + nchar(sep) + nchar(tk) <= width) cur <- paste0(cur, sep, tk)
      else { lines <- c(lines, cur); cur <- tk }
    }
  }
  paste(c(lines, cur), collapse = "\n")
}
df$ylabel <- vapply(as.character(df$pathway), wrap_token, character(1), width = wrap_width)
if (anyDuplicated(df$ylabel)) df$ylabel <- make.unique(df$ylabel, sep = " ")
df$ylabel <- factor(df$ylabel, levels = df$ylabel[rev(ord)])
df$puse <- puse

numlab <- function(x) gsub("-", "−", scales::number(x))
seg_width <- num(style$segment_linewidth, 1.4)
if (!is.finite(seg_width) || seg_width <= 0) stop("segment_linewidth must be positive")
xmax <- max(abs(df$da_score), 0.05) * 1.12
title_val <- txt(style$title, "")
sub_val <- txt(style$subtitle, "")
p <- ggplot2::ggplot(df, ggplot2::aes(y = ylabel)) +
  ggplot2::geom_vline(xintercept = 0, color = "grey65", linewidth = 0.65, linetype = "dashed") +
  ggplot2::geom_segment(ggplot2::aes(x = 0, xend = da_score, yend = ylabel, color = puse), linewidth = seg_width, lineend = "round") +
  ggplot2::geom_point(ggplot2::aes(x = da_score, size = diff_count, color = puse), shape = 16) +
  ggplot2::scale_color_gradient(low = "#E31A1C", high = "#6A3D9A", name = p_lab, guide = ggplot2::guide_colorbar(order = 2, reverse = TRUE, barheight = 5.2, title.position = "top")) +
  ggplot2::scale_size_continuous(range = c(2.5, 7.5), name = "# Diff metabolites", guide = ggplot2::guide_legend(order = 1, override.aes = list(color = "black"), title.position = "top")) +
  ggplot2::scale_x_continuous(limits = c(-xmax, xmax), labels = numlab, expand = ggplot2::expansion(mult = 0.02)) +
  ggplot2::labs(title = if (nzchar(title_val)) title_val else NULL, subtitle = if (nzchar(sub_val)) sub_val else NULL, x = txt(style$x_lab, "DA Score"), y = NULL) +
  ggplot2::theme_bw(base_size = 11) +
  ggplot2::theme(
    panel.border = ggplot2::element_rect(color = "black", fill = NA, linewidth = 0.8),
    panel.grid.major = ggplot2::element_line(color = "grey90", linewidth = 0.4),
    panel.grid.minor = ggplot2::element_line(color = "grey94", linewidth = 0.22),
    axis.text = ggplot2::element_text(color = "black"),
    axis.text.y = ggplot2::element_text(lineheight = 0.85, size = 8.3),
    axis.title = ggplot2::element_text(face = "bold"),
    plot.title = ggplot2::element_text(face = "bold", hjust = 0.5),
    plot.subtitle = ggplot2::element_text(hjust = 0.5),
    legend.position = "right",
    legend.title = ggplot2::element_text(face = "bold")
  )

measure_in <- function(strings, fs) {
  tf <- tempfile(tmpdir = out_dir, fileext = ".pdf")
  grDevices::cairo_pdf(tf, width = 12, height = 4)
  on.exit({ grDevices::dev.off(); unlink(tf) }, add = TRUE)
  grid::pushViewport(grid::viewport(gp = grid::gpar(fontsize = fs)))
  max(grid::convertWidth(grid::stringWidth(strings), "in", valueOnly = TRUE), 0.3)
}
n_row <- nrow(df)
split_labs <- strsplit(as.character(df$ylabel), "\n", fixed = TRUE)
all_lines <- unlist(split_labs, use.names = FALSE)
line_counts <- lengths(split_labs)
y_lab_in <- measure_in(all_lines, 8.3)
leg_in <- measure_in(c("# Diff metabolites", p_lab), 9.5) + 0.55
if (!is.null(style$width_in)) {
  w_in <- as.numeric(style$width_in); if (!is.finite(w_in) || w_in < 4.8) stop("width_in is too small")
} else w_in <- max(6.4, min(11.5, y_lab_in + 3.8 + leg_in + 0.45))
if (!is.null(style$height_in)) {
  h_in <- as.numeric(style$height_in); if (!is.finite(h_in) || h_in < 4.0) stop("height_in is too small")
} else h_in <- max(4.5, min(10.5, 1.5 + n_row * 0.16 + sum(line_counts) * 0.135))
dpi_val <- as.integer(num(style$dpi, 300))

grDevices::png(file.path(out_dir, "figure.png"), width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white"); print(p); grDevices::dev.off()
grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = w_in, height = h_in, bg = "white"); print(p); grDevices::dev.off()
grDevices::svg(file.path(out_dir, "figure.svg"), width = w_in, height = h_in, bg = "white"); print(p); grDevices::dev.off()
