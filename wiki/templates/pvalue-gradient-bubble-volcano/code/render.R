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

csv_path <- file.path(data_dir, "deg-result-table.csv")
if (!file.exists(csv_path)) stop("missing deg-result-table.csv")
df <- rwiki_read_table(csv_path, c("gene", "group_case", "group_ctrl", "log2FC", "p_val", "padj"), c("gene", "group_case", "group_ctrl"))
df$log2FC <- rwiki_check_finite_range(df$log2FC, "log2FC")
df$p_val <- rwiki_check_prob(df$p_val, "p_val")
df$padj <- rwiki_check_prob(df$padj, "padj")
if ("cell_type" %in% names(df) && length(unique(df$cell_type)) > 1L) stop("one volcano panel requires exactly one cell_type")
if (length(unique(paste(df$group_case, df$group_ctrl, sep = "\r"))) != 1L) stop("one volcano panel requires exactly one group_case/group_ctrl comparison")
if (anyDuplicated(df$gene)) stop("gene must be unique within the comparison")
case_lab <- unique(df$group_case)[1]
ctrl_lab <- unique(df$group_ctrl)[1]

padj_cut <- num(style$padj_cut, 0.05)
fc_cut <- num(style$fc_cut, 1)
top_up <- as.integer(num(style$top_n_up, 8))
top_down <- as.integer(num(style$top_n_down, 8))
y_cap <- if (is.null(style$y_cap)) Inf else num(style$y_cap, Inf)
if (!is.finite(padj_cut) || padj_cut <= 0 || padj_cut > 1) stop("padj_cut must be in (0, 1]")
if (!is.finite(fc_cut) || fc_cut < 0) stop("fc_cut must be nonnegative")
if (y_cap <= 0) stop("y_cap must be positive")

positive_padj <- df$padj[df$padj > 0]
if (!length(positive_padj)) stop("padj has no positive values")
padj_plot <- df$padj
padj_plot[padj_plot == 0] <- min(positive_padj) * 0.5
df$yval_raw <- -log10(padj_plot)
df$yval <- df$yval_raw
capped <- is.finite(y_cap) & df$yval > y_cap
has_capped <- any(capped)
df$yval[capped] <- y_cap
if (has_capped) message(sprintf("Note: %d points capped at y_cap = %s", sum(capped), format(y_cap)))
df$sig_label <- FALSE
up_ix <- which(df$padj < padj_cut & df$log2FC > fc_cut)
dn_ix <- which(df$padj < padj_cut & df$log2FC < -fc_cut)
up_ix <- up_ix[order(-df$yval_raw[up_ix], -abs(df$log2FC[up_ix]))][seq_len(min(length(up_ix), top_up))]
dn_ix <- dn_ix[order(-df$yval_raw[dn_ix], -abs(df$log2FC[dn_ix]))][seq_len(min(length(dn_ix), top_down))]
df$sig_label[c(up_ix, dn_ix)] <- TRUE
df$is_capped <- capped

wrap_token <- function(s, width) {
  s <- gsub("_+", " ", trimws(as.character(s)))
  words <- unlist(strsplit(s, "\\s+"))
  words <- words[nzchar(words)]
  if (!length(words)) return("")
  lines <- character(); cur <- ""
  for (w in words) {
    if (nchar(w) > width) {
      if (nzchar(cur)) { lines <- c(lines, cur); cur <- "" }
      idx <- seq(1L, nchar(w), by = width)
      chunks <- substring(w, idx, pmin(idx + width - 1L, nchar(w)))
      if (length(chunks) > 1L) lines <- c(lines, chunks[-length(chunks)])
      cur <- chunks[length(chunks)]
    } else if (!nzchar(cur)) {
      cur <- w
    } else if (nchar(cur) + 1L + nchar(w) <= width) {
      cur <- paste(cur, w)
    } else {
      lines <- c(lines, cur); cur <- w
    }
  }
  paste(c(lines, cur), collapse = "\n")
}

pal7 <- c("#4575B4", "#74ADD1", "#E0F3F8", "#FFFFBF", "#FEE090", "#FDAE61", "#D73027")
ymax <- max(df$yval, -log10(padj_cut), na.rm = TRUE)
xmax <- max(abs(df$log2FC), fc_cut, na.rm = TRUE) * 1.12
xmax <- ifelse(is.finite(xmax) && xmax > 0, xmax, 1)
cap_lab_df <- df[df$sig_label & df$is_capped, , drop = FALSE]
cap_left_df <- cap_lab_df[cap_lab_df$log2FC < 0, , drop = FALSE]
cap_right_df <- cap_lab_df[cap_lab_df$log2FC >= 0, , drop = FALSE]
n_cap_side <- max(nrow(cap_left_df), nrow(cap_right_df), 0L)
sky_rows <- if (n_cap_side > 0L) ceiling(n_cap_side / 2) else 0L
sky_frac <- if (has_capped && n_cap_side > 0L) min(0.48, max(0.24, 0.10 + sky_rows * 0.088)) else if (has_capped) 0.12 else 0.12
y_top <- ymax * (1 + sky_frac)
numlab <- function(x) gsub("-", "−", scales::number(x))
format_direction_label <- function(lbl) wrap_token(paste("Enriched in", lbl), 24)
ctrl_dir_lab <- format_direction_label(ctrl_lab)
case_dir_lab <- format_direction_label(case_lab)
x_title_lab <- wrap_token(paste0("log2 fold-change (", gsub("_+", " ", case_lab), " vs ", gsub("_+", " ", ctrl_lab), ")"), 54)
dir_lines <- max(vapply(strsplit(c(ctrl_dir_lab, case_dir_lab), "\n", fixed = TRUE), length, integer(1)))
x_title_lines <- length(strsplit(x_title_lab, "\n", fixed = TRUE)[[1]])
dir_size <- ifelse(max(nchar(c(ctrl_lab, case_lab))) > 28, 3.1, 3.5)
dir_top_margin <- 28 + dir_lines * 14

if (has_capped) {
  raw_br <- scales::pretty_breaks(n = 4)(c(0, y_cap))
  raw_br <- raw_br[raw_br >= 0 & raw_br < y_cap * 0.90]
  y_breaks <- sort(unique(c(raw_br, y_cap)))
  y_labels <- ifelse(abs(y_breaks - y_cap) < 1e-9, paste0("≥", numlab(y_cap)), numlab(y_breaks))
  sz_br <- sort(unique(c(raw_br[raw_br > 0], y_cap)))
  if (length(sz_br) > 5L) sz_br <- unique(c(sz_br[seq(1L, length(sz_br) - 1L, length.out = 3L)], y_cap))
  sz_labels <- ifelse(abs(sz_br - y_cap) < 1e-9, paste0("≥", numlab(y_cap)), numlab(sz_br))
  y_scale <- ggplot2::scale_y_continuous(breaks = y_breaks, labels = y_labels, expand = ggplot2::expansion(mult = c(0, 0.01)))
  fill_scale <- ggplot2::scale_fill_gradientn(colors = pal7, limits = c(0, y_cap), breaks = y_breaks, labels = y_labels, name = "−Log10 adjusted p-value", guide = ggplot2::guide_colorbar(order = 1, barwidth = 7.8, barheight = 0.55, title.position = "top"))
  size_scale <- ggplot2::scale_size_continuous(range = c(1.8, 6.8), limits = c(0, y_cap), breaks = sz_br, labels = sz_labels, name = "−Log10 adjusted p-value", guide = ggplot2::guide_legend(order = 2, override.aes = list(fill = "white", color = "black"), title.position = "top"))
} else {
  y_scale <- ggplot2::scale_y_continuous(labels = numlab, expand = ggplot2::expansion(mult = c(0, 0.01)))
  fill_scale <- ggplot2::scale_fill_gradientn(colors = pal7, name = "−Log10 adjusted p-value", guide = ggplot2::guide_colorbar(order = 1, barwidth = 7.5, barheight = 0.55, title.position = "top"))
  size_scale <- ggplot2::scale_size_continuous(range = c(1.8, 6.8), name = "−Log10 adjusted p-value", guide = ggplot2::guide_legend(order = 2, override.aes = list(fill = "white", color = "black"), title.position = "top"))
}

y_rng <- if (has_capped) c(0, y_cap) else range(df$yval, na.rm = TRUE)
df$pt_sz <- if (diff(y_rng) > 0) scales::rescale(df$yval, to = c(1.8, 6.8), from = y_rng) else rep(4.0, nrow(df))
uncap_lab_ix <- which(df$sig_label & !df$is_capped)
uncap_left_ix <- uncap_lab_ix[df$log2FC[uncap_lab_ix] < 0]
uncap_right_ix <- uncap_lab_ix[df$log2FC[uncap_lab_ix] >= 0]
make_side_repel <- function(lab_ix, side) {
  if (!length(lab_ix)) return(NULL)
  near_ceil <- max(df$yval[lab_ix]) > ymax * 0.82
  y_lo_lim <- max(-log10(padj_cut) * 1.15, min(df$yval[lab_ix]) * (if (near_ceil) 0.55 else 0.65))
  y_band_lo <- max(0, y_lo_lim - ymax * 0.06)
  side_mask <- if (side == "left") df$log2FC < 0 else df$log2FC >= 0
  band_ix <- which(side_mask & df$yval >= y_band_lo)
  edge_x <- if (side == "left") min(df$log2FC[band_ix]) else max(df$log2FC[band_ix])
  anchor_x <- if (side == "left") edge_x - xmax * 0.075 else edge_x + xmax * 0.075
  outer_space <- xmax * 0.985 - abs(anchor_x)
  req_space <- xmax * min(0.55, max(0.36, max(nchar(df$gene[lab_ix])) * 0.025))
  if (outer_space >= req_space) {
    sub <- df[lab_ix, , drop = FALSE]
    sub$repel_label <- sub$gene
    sub$nx <- anchor_x - sub$log2FC
    sub$ny <- 0
    sub$repel_ps <- sub$pt_sz * 1.2
    return(list(
      data = sub,
      direction = "y",
      hjust = if (side == "left") 1 else 0,
      ymin = y_lo_lim,
      xlim = if (side == "left") c(-xmax * 0.985, anchor_x) else c(anchor_x, xmax * 0.985),
      box_pad = 0.28,
      pt_pad = 0.25,
      force = 2.0,
      pull = 0.2,
      seed = 42L
    ))
  }
  y_floor <- max(0, y_lo_lim - ymax * 0.15)
  wide_mask <- if (side == "left") df$log2FC <= xmax * 0.10 else df$log2FC >= -xmax * 0.10
  bg_pool <- which(!df$sig_label & df$yval >= y_floor & wide_mask)
  if (length(bg_pool) > 250L) bg_pool <- bg_pool[order(-df$yval[bg_pool])][seq_len(250L)]
  side_labs <- uncap_lab_ix[if (side == "left") df$log2FC[uncap_lab_ix] <= xmax * 0.10 else df$log2FC[uncap_lab_ix] >= -xmax * 0.10]
  keep_ix <- sort(unique(c(lab_ix, side_labs, bg_pool)))
  sub <- df[keep_ix, , drop = FALSE]
  is_me <- keep_ix %in% lab_ix
  sub$repel_label <- ifelse(is_me, sub$gene, "")
  sub$nx <- ifelse(is_me, if (side == "left") -xmax * 0.10 else xmax * 0.10, 0)
  sub$ny <- ifelse(is_me, if (near_ceil) 0 else ymax * 0.03, 0)
  sub$repel_ps <- sub$pt_sz * 1.45
  list(
    data = sub,
    direction = "both",
    hjust = 0.5,
    ymin = y_lo_lim,
    xlim = if (side == "left") c(-xmax * 0.99, -xmax * 0.02) else c(xmax * 0.02, xmax * 0.99),
    box_pad = 0.50,
    pt_pad = 0.50,
    force = 3.5,
    pull = 0.28,
    seed = 42L
  )
}
repel_left <- make_side_repel(uncap_left_ix, "left")
repel_right <- make_side_repel(uncap_right_ix, "right")
add_repel_layer <- function(cfg) {
  if (is.null(cfg)) return(NULL)
  ggrepel::geom_text_repel(
    data = cfg$data, ggplot2::aes(x = log2FC, y = yval, label = repel_label, point.size = repel_ps), inherit.aes = FALSE,
    fontface = "bold", size = 2.75, color = "black", hjust = cfg$hjust,
    segment.color = "grey45", segment.size = 0.3,
    direction = cfg$direction, box.padding = cfg$box_pad, point.padding = cfg$pt_pad,
    force = cfg$force, force_pull = cfg$pull,
    nudge_x = cfg$data$nx, nudge_y = cfg$data$ny,
    xlim = cfg$xlim, ylim = c(cfg$ymin, y_top * 0.975),
    min.segment.length = 0, max.overlaps = Inf, max.time = 5, max.iter = 50000, seed = cfg$seed
  )
}

place_cap_side <- function(sub, side = "left") {
  m <- nrow(sub)
  if (!m) return(NULL)
  sub <- sub[order(sub$log2FC, -sub$yval_raw), , drop = FALSE]
  y_lo <- y_cap + (y_top - y_cap) * 0.22
  y_hi <- y_cap + (y_top - y_cap) * 0.90
  if (m <= 3L) {
    sub$lx <- if (side == "left") -xmax * 0.52 else xmax * 0.52
    sub$ly <- if (m == 1L) mean(c(y_lo, y_hi)) else seq(y_lo, y_hi, length.out = m)
    sub$hj <- 0.5
    sub$seg_x <- sub$lx
  } else {
    n_col1 <- ceiling(m / 2)
    n_col2 <- m - n_col1
    if (side == "left") {
      x1 <- -xmax * 0.975; hj1 <- 0; sx1 <- -xmax * 0.72
      x2 <- -xmax * 0.045; hj2 <- 1; sx2 <- -xmax * 0.28
      y1 <- seq(y_lo, y_hi, length.out = n_col1)
      y2 <- if (n_col2 == 1L) mean(c(y_lo, y_hi)) else seq(y_hi, y_lo, length.out = n_col2)
      sub$lx <- c(rep(x1, n_col1), rep(x2, n_col2))
      sub$ly <- c(y1, y2)
      sub$hj <- c(rep(hj1, n_col1), rep(hj2, n_col2))
      sub$seg_x <- c(rep(sx1, n_col1), rep(sx2, n_col2))
    } else {
      x1 <- xmax * 0.045; hj1 <- 0; sx1 <- xmax * 0.28
      x2 <- xmax * 0.975; hj2 <- 1; sx2 <- xmax * 0.72
      y1 <- if (n_col1 == 1L) mean(c(y_lo, y_hi)) else seq(y_lo, y_hi, length.out = n_col1)
      y2 <- if (n_col2 == 1L) mean(c(y_lo, y_hi)) else seq(y_hi, y_lo, length.out = n_col2)
      sub$lx <- c(rep(x1, n_col1), rep(x2, n_col2))
      sub$ly <- c(y1, y2)
      sub$hj <- c(rep(hj1, n_col1), rep(hj2, n_col2))
      sub$seg_x <- c(rep(sx1, n_col1), rep(sx2, n_col2))
    }
  }
  sub
}
cap_placed <- do.call(rbind, Filter(Negate(is.null), list(place_cap_side(cap_left_df, "left"), place_cap_side(cap_right_df, "right"))))

p <- ggplot2::ggplot(df, ggplot2::aes(x = log2FC, y = yval, fill = yval, size = yval)) +
  ggplot2::geom_hline(yintercept = -log10(padj_cut), linetype = "dashed", color = "grey50", linewidth = 0.55) +
  ggplot2::geom_vline(xintercept = 0, linetype = "dashed", color = "grey55", linewidth = 0.55) +
  (if (fc_cut > 0) ggplot2::geom_vline(xintercept = c(-fc_cut, fc_cut), linetype = "dashed", color = "grey72", linewidth = 0.45) else NULL) +
  ggplot2::geom_point(shape = 21, color = "black", stroke = 0.45, alpha = 0.9) +
  add_repel_layer(repel_left) +
  add_repel_layer(repel_right) +
  (if (!is.null(cap_placed) && nrow(cap_placed)) list(
    ggplot2::geom_segment(data = cap_placed, ggplot2::aes(x = log2FC, y = yval, xend = seg_x, yend = ly - (y_top - y_cap) * 0.03), inherit.aes = FALSE, color = "grey55", linewidth = 0.3),
    ggplot2::geom_text(data = cap_placed, ggplot2::aes(x = lx, y = ly, label = gene, hjust = hj), inherit.aes = FALSE, fontface = "bold", size = 2.55, color = "black")
  ) else NULL) +
  fill_scale + size_scale +
  ggplot2::scale_x_continuous(labels = numlab, expand = ggplot2::expansion(mult = c(0.02, 0.02))) +
  y_scale +
  ggplot2::coord_cartesian(xlim = c(-xmax, xmax), ylim = c(0, y_top), clip = "off") +
  ggplot2::labs(title = if (nzchar(txt(style$title, ""))) txt(style$title, "") else NULL, x = x_title_lab, y = "−Log10 adjusted p-value") +
  ggplot2::annotate("text", x = -xmax * 0.96, y = y_top * 1.022, label = ctrl_dir_lab, color = "#4575B4", fontface = "bold", hjust = 0, vjust = 0, size = dir_size, lineheight = 0.9) +
  ggplot2::annotate("text", x = xmax * 0.96, y = y_top * 1.022, label = case_dir_lab, color = "#D73027", fontface = "bold", hjust = 1, vjust = 0, size = dir_size, lineheight = 0.9) +
  ggplot2::theme_minimal(base_size = 10) +
  ggplot2::theme(
    panel.grid.major = ggplot2::element_line(color = "grey92", linewidth = 0.35),
    panel.grid.minor = ggplot2::element_blank(),
    panel.border = ggplot2::element_rect(color = "black", fill = NA, linewidth = 1.1),
    axis.text = ggplot2::element_text(color = "black", face = "bold"),
    axis.title = ggplot2::element_text(color = "black", face = "bold"),
    axis.title.x = ggplot2::element_text(lineheight = 1.05, margin = ggplot2::margin(t = 6)),
    legend.position = "bottom", legend.box = "horizontal", legend.margin = ggplot2::margin(t = 4),
    plot.title = ggplot2::element_text(face = "bold", hjust = 0.5),
    plot.margin = ggplot2::margin(dir_top_margin, 12, 10, 12)
  )

n_pt <- nrow(df)
max_gene <- max(nchar(df$gene), 8)
if (!is.null(style$width_in)) {
  w_in <- as.numeric(style$width_in); if (!is.finite(w_in) || w_in < 4.8) stop("width_in is too small")
} else w_in <- max(7.0, min(10.5, 6.7 + max(0, n_pt - 1500) / 2500 + max(0, max_gene - 18) * 0.02 + ifelse(has_capped && n_cap_side > 4L, 0.55, 0)))
if (!is.null(style$height_in)) {
  h_in <- as.numeric(style$height_in); if (!is.finite(h_in) || h_in < 4.8) stop("height_in is too small")
} else h_in <- max(6.6, min(9.8, 6.5 + max(0, n_pt - 1500) / 3500 + (dir_lines - 1) * 0.25 + (x_title_lines - 1) * 0.20 + ifelse(has_capped, 0.85, 0)))
dpi_val <- as.integer(num(style$dpi, 300))

export_plot <- function(plot) {
  grDevices::png(file.path(out_dir, "figure.png"), width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white"); print(plot); grDevices::dev.off()
  grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = w_in, height = h_in, bg = "white"); print(plot); grDevices::dev.off()
  grDevices::svg(file.path(out_dir, "figure.svg"), width = w_in, height = h_in, bg = "white"); print(plot); grDevices::dev.off()
}
export_plot(p)
