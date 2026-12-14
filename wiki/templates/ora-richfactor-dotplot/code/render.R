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

csv_path <- file.path(data_dir, "ora-enrichment-table.csv")
if (!file.exists(csv_path)) stop("missing ora-enrichment-table.csv")
req <- c("cluster", "pathway_id", "description", "count", "p_value", "p_adjust")
df <- rwiki_read_table(csv_path, req, c("cluster", "pathway_id", "description"))
df$count <- rwiki_check_int_order(df$count, "count")
df$p_value <- rwiki_check_prob(df$p_value, "p_value")
df$p_adjust <- rwiki_check_prob(df$p_adjust, "p_adjust")
if (any(df$count < 1)) stop("count must be positive")
if (length(unique(df$cluster)) != 1L) stop("one dotplot panel requires exactly one cluster")
if (anyDuplicated(df$pathway_id)) stop("pathway_id must be unique within one cluster")
if (!"gene_ratio" %in% names(df) || !"bg_ratio" %in% names(df)) stop("gene_ratio and bg_ratio are required for continuous enrichment metrics")

parse_ratio <- function(z, name) {
  z <- trimws(as.character(z))
  out <- matrix(NA_real_, nrow = length(z), ncol = 2, dimnames = list(NULL, c("num", "den")))
  slash <- grepl("/", z, fixed = TRUE)
  if (any(slash)) {
    parts <- strsplit(z[slash], "/", fixed = TRUE)
    if (any(lengths(parts) != 2L)) stop(sprintf("%s must be formatted as numerator/denominator", name))
    out[slash, ] <- t(vapply(parts, function(x) as.numeric(x[1:2]), numeric(2)))
  }
  if (any(!slash)) {
    val <- suppressWarnings(as.numeric(z[!slash]))
    if (anyNA(val)) stop(sprintf("%s has invalid ratio text", name))
    out[!slash, 1] <- val
  }
  if (any(!is.finite(out[, 1]) | (!is.na(out[, 2]) & (!is.finite(out[, 2]) | out[, 2] <= 0)))) stop(sprintf("%s has invalid finite ratios", name))
  out
}
gr <- parse_ratio(df$gene_ratio, "gene_ratio")
br <- parse_ratio(df$bg_ratio, "bg_ratio")
gene_frac <- ifelse(is.na(gr[, 2]), gr[, 1], gr[, 1] / gr[, 2])
bg_frac <- ifelse(is.na(br[, 2]), br[, 1], br[, 1] / br[, 2])
if (any(!is.finite(gene_frac) | gene_frac <= 0 | gene_frac > 1)) stop("gene_ratio fractions must be in (0, 1]")
if (any(!is.finite(bg_frac) | bg_frac <= 0 | bg_frac > 1)) stop("bg_ratio fractions must be in (0, 1]")
bg_num <- br[, 1]
if (any(!is.na(gr[, 2]) & abs(gr[, 1] - df$count) > 1e-6)) stop("gene_ratio numerator must equal count")

x_metric <- txt(style$x_metric, "enrichment_factor")
if (!x_metric %in% c("enrichment_factor", "rich_factor", "gene_ratio")) stop("x_metric must be enrichment_factor, rich_factor, or gene_ratio")
if (x_metric == "enrichment_factor") {
  xval <- gene_frac / bg_frac
  x_lab <- "Enrichment factor"
  baseline <- TRUE
} else if (x_metric == "rich_factor") {
  if (any(is.na(br[, 2])) || anyNA(bg_num) || any(bg_num <= 0)) stop("rich_factor requires bg_ratio as numerator/denominator")
  xval <- df$count / bg_num
  x_lab <- "Rich factor"
  baseline <- FALSE
} else {
  xval <- gene_frac
  x_lab <- "Gene ratio"
  baseline <- FALSE
}
if (any(!is.finite(xval) | xval <= 0)) stop("computed x metric must be positive and finite")
df$xval <- xval
df$neglog_fdr <- -log10(pmax(df$p_adjust, .Machine$double.xmin))

wrap_width <- as.integer(num(style$wrap_width, 40))
if (!is.finite(wrap_width) || wrap_width < 12) stop("wrap_width must be at least 12")
desc <- as.character(df$description)
if (anyDuplicated(desc)) desc <- paste0(desc, " [", df$pathway_id, "]")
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
df$ylabel <- vapply(desc, wrap_token, character(1), width = wrap_width)
if (anyDuplicated(df$ylabel)) df$ylabel <- make.unique(df$ylabel, sep = " ")
ord <- order(df$xval, df$neglog_fdr, df$description)
df$ylabel <- factor(df$ylabel, levels = df$ylabel[ord])
df$count_plot <- as.numeric(df$count)

spectral <- rev(RColorBrewer::brewer.pal(11, "Spectral"))
numlab <- function(x) gsub("-", "−", scales::number(x))
count_label <- txt(style$count_label, "Gene Count")
p <- ggplot2::ggplot(df, ggplot2::aes(x = xval, y = ylabel)) +
  {if (baseline) ggplot2::geom_vline(xintercept = 1, linetype = "dashed", color = "#E31A1C", alpha = 0.6, linewidth = 0.65)} +
  ggplot2::geom_point(ggplot2::aes(size = count_plot, color = neglog_fdr), alpha = 1.0) +
  ggplot2::scale_color_gradientn(colors = spectral, name = "−log10(FDR)", guide = ggplot2::guide_colorbar(order = 1, barheight = 5.5, title.position = "top")) +
  ggplot2::scale_size_continuous(range = c(3, 8.5), name = count_label, guide = ggplot2::guide_legend(order = 2, override.aes = list(color = "black"), title.position = "top")) +
  ggplot2::scale_x_continuous(labels = numlab, expand = ggplot2::expansion(mult = c(0.05, 0.07))) +
  ggplot2::labs(title = if (nzchar(txt(style$title, ""))) txt(style$title, "") else NULL, x = x_lab, y = NULL) +
  ggplot2::theme_minimal(base_size = 10) +
  ggplot2::theme(
    panel.border = ggplot2::element_rect(color = "black", fill = NA, linewidth = 0.95),
    panel.grid.major = ggplot2::element_line(color = "grey90", linewidth = 0.35),
    panel.grid.minor = ggplot2::element_blank(),
    axis.text = ggplot2::element_text(color = "black"),
    axis.text.y = ggplot2::element_text(lineheight = 0.85, size = 8.1),
    axis.title = ggplot2::element_text(face = "bold"),
    plot.title = ggplot2::element_text(face = "bold", hjust = 0.5),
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
y_lab_in <- measure_in(all_lines, 8.1)
leg_in <- measure_in(c("−log10(FDR)", count_label), 9.5) + 0.55
if (!is.null(style$width_in)) {
  w_in <- as.numeric(style$width_in); if (!is.finite(w_in) || w_in < 4.8) stop("width_in is too small")
} else w_in <- max(6.4, min(11.5, y_lab_in + 3.8 + leg_in + 0.45))
if (!is.null(style$height_in)) {
  h_in <- as.numeric(style$height_in); if (!is.finite(h_in) || h_in < 4.2) stop("height_in is too small")
} else h_in <- max(4.6, min(11.0, 1.55 + n_row * 0.16 + sum(line_counts) * 0.125))
dpi_val <- as.integer(num(style$dpi, 300))

grDevices::png(file.path(out_dir, "figure.png"), width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white"); print(p); grDevices::dev.off()
grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = w_in, height = h_in, bg = "white"); print(p); grDevices::dev.off()
grDevices::svg(file.path(out_dir, "figure.svg"), width = w_in, height = h_in, bg = "white"); print(p); grDevices::dev.off()
