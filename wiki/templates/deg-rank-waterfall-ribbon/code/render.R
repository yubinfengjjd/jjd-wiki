#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(jsonlite)
  library(ggplot2)
  library(dplyr)
})

parse_cli <- function() {
  args <- commandArgs(trailingOnly = TRUE)
  res <- list(data = NULL, out = NULL, style = NULL)
  i <- 1L
  while (i <= length(args)) {
    k <- args[i]
    if (k == "--data"  && i < length(args)) { res$data  <- args[i + 1L]; i <- i + 2L; next }
    if (k == "--out"   && i < length(args)) { res$out   <- args[i + 1L]; i <- i + 2L; next }
    if (k == "--style" && i < length(args)) { res$style <- args[i + 1L]; i <- i + 2L; next }
    i <- i + 1L
  }
  stopifnot(!is.null(res$data), !is.null(res$out))
  res
}

load_style <- function(style_path, defaults) {
  st <- defaults
  script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
  if (length(script_arg) > 0L) {
    tpl_root <- dirname(dirname(normalizePath(sub("^--file=", "", script_arg[1]), mustWork = FALSE)))
    sp_file <- file.path(tpl_root, "spec.json")
    if (file.exists(sp_file)) {
      sp <- jsonlite::fromJSON(sp_file, simplifyVector = TRUE)
      if (is.list(sp$style)) {
        for (nm in names(sp$style)) if (!is.null(sp$style[[nm]])) st[[nm]] <- sp$style[[nm]]
      }
    }
  }
  if (!is.null(style_path) && nzchar(style_path) && file.exists(style_path)) {
    ov <- jsonlite::fromJSON(style_path, simplifyVector = TRUE)
    if (is.list(ov)) {
      for (nm in names(ov)) if (!is.null(ov[[nm]])) st[[nm]] <- ov[[nm]]
    }
  }
  st
}

save_ggplot_all <- function(p, out_dir, width_in, height_in, dpi = 300L) {
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  png_p <- file.path(out_dir, "figure.png")
  pdf_p <- file.path(out_dir, "figure.pdf")
  svg_p <- file.path(out_dir, "figure.svg")
  ggplot2::ggsave(png_p, plot = p, width = width_in, height = height_in, dpi = dpi, bg = "white")
  grDevices::cairo_pdf(pdf_p, width = width_in, height = height_in, bg = "white")
  print(p)
  grDevices::dev.off()
  grDevices::svg(svg_p, width = width_in, height = height_in, bg = "white")
  print(p)
  grDevices::dev.off()
}

save_base_all <- function(draw_fn, out_dir, width_in, height_in, dpi = 300L) {
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  grDevices::png(file.path(out_dir, "figure.png"), width = width_in, height = height_in, units = "in", res = dpi, bg = "white")
  draw_fn()
  grDevices::dev.off()
  grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = width_in, height = height_in, bg = "white")
  draw_fn()
  grDevices::dev.off()
  grDevices::svg(file.path(out_dir, "figure.svg"), width = width_in, height = height_in, bg = "white")
  draw_fn()
  grDevices::dev.off()
}

pt2mm <- function(pt) pt / ggplot2::.pt

fmt_p_expr <- function(p) {
  if (is.na(p) || !is.finite(p)) return('italic("P") * " = NA"')
  if (p < 2.2e-16) return('italic("P") * " < 2.2e-16"')
  if (p < 0.001)   return(sprintf('italic("P") * " = %.1e"', p))
  if (p < 0.01)    return(sprintf('italic("P") * " = %.4f"', p))
  sprintf('italic("P") * " = %.3f"', p)
}

recycle_pal <- function(pal, n) {
  if (length(pal) >= n) return(pal[seq_len(n)])
  grDevices::colorRampPalette(pal)(n)
}

suppressPackageStartupMessages({
  library(ggrepel)
  library(scales)
  library(grid)
})

cli <- parse_cli()
st <- load_style(cli$style, list(
  width = 3.8, height = 5.0, dpi = 300,
  title = "Ranked Differential Expression",
  xlab = "Genes",
  ylab = "avg_log2FC",
  n_label_up = 8,
  n_label_down = 8,
  highlight_up = character(0),
  highlight_down = character(0),
  p_cap = 100,
  font_size = 9.4
))

rk <- utils::read.csv(file.path(cli$data, "render-de-results.csv"), stringsAsFactors = FALSE, check.names = FALSE)
stopifnot(all(c("gene", "avg_log2FC", "p_val_adj") %in% colnames(rk)))
rk <- rk[is.finite(rk$avg_log2FC) & is.finite(rk$p_val_adj), , drop = FALSE]
stopifnot(nrow(rk) >= 10L)

p_cap <- as.numeric(st$p_cap)
rk <- rk %>%
  dplyr::arrange(dplyr::desc(avg_log2FC), p_val_adj) %>%
  dplyr::mutate(
    rank     = seq_len(dplyr::n()),
    neglog_p = pmin(-log10(pmax(p_val_adj, 10^(-p_cap))), p_cap)
  )

n_tot <- nrow(rk)
if (n_tot > 3600L) {
  stride <- max(2L, as.integer(floor((n_tot - 1800L) / 1800L)))
  keep_idx <- sort(unique(c(seq_len(900L), seq(901L, n_tot - 900L, by = stride), seq(n_tot - 899L, n_tot))))
  rk_plot <- rk[keep_idx, , drop = FALSE]
} else {
  rk_plot <- rk
}

hi_up <- as.character(unlist(st$highlight_up))
hi_dn <- as.character(unlist(st$highlight_down))

pos_pool <- rk[rk$avg_log2FC > 0, , drop = FALSE]
neg_pool <- rk[rk$avg_log2FC < 0, , drop = FALSE]

lab_pos <- if (length(hi_up) > 0L && any(pos_pool$gene %in% hi_up)) {
  pos_pool[pos_pool$gene %in% hi_up, , drop = FALSE] %>% head(as.integer(st$n_label_up))
} else {
  head(pos_pool, as.integer(st$n_label_up))
}
lab_neg <- if (length(hi_dn) > 0L && any(neg_pool$gene %in% hi_dn)) {
  neg_pool[neg_pool$gene %in% hi_dn, , drop = FALSE] %>% tail(as.integer(st$n_label_down))
} else {
  tail(neg_pool, as.integer(st$n_label_down))
}

nudge_amt <- max(20, round(n_tot * 0.27))
fs <- as.numeric(st$font_size)
max_nl <- max(rk$neglog_p, na.rm = TRUE)
col_lim_hi <- max(10, ceiling(max_nl / 10) * 10)

p <- ggplot2::ggplot(rk_plot, ggplot2::aes(x = rank, y = avg_log2FC, colour = neglog_p)) +
  ggplot2::geom_point(size = 1.85, shape = 16, stroke = 0, alpha = 0.96)

if (nrow(lab_pos) > 0L) {
  p <- p + ggrepel::geom_text_repel(
    data = lab_pos, ggplot2::aes(x = rank, y = avg_log2FC, label = gene),
    inherit.aes = FALSE,
    size = pt2mm(fs * 0.80), fontface = "plain", colour = "#111111", family = "sans",
    nudge_x = nudge_amt, direction = "y", hjust = 0,
    box.padding = 0.14, point.padding = 0.08,
    min.segment.length = 0, segment.size = 0.38, segment.colour = "#222222",
    max.overlaps = 50, seed = 42L
  )
}
if (nrow(lab_neg) > 0L) {
  p <- p + ggrepel::geom_text_repel(
    data = lab_neg, ggplot2::aes(x = rank, y = avg_log2FC, label = gene),
    inherit.aes = FALSE,
    size = pt2mm(fs * 0.80), fontface = "plain", colour = "#111111", family = "sans",
    nudge_x = -nudge_amt, direction = "y", hjust = 1,
    box.padding = 0.14, point.padding = 0.08,
    min.segment.length = 0, segment.size = 0.38, segment.colour = "#222222",
    max.overlaps = 50, seed = 42L
  )
}

p <- p +
  ggplot2::scale_colour_gradientn(
    colors = c("#E6EAEF", "#C6DDD9", "#8BC2C0", "#5388A8", "#224A72"),
    values = scales::rescale(c(0, 0.15, 0.35, 0.65, 1.0)),
    limits = c(0, col_lim_hi),
    name   = paste0(intToUtf8(0x2212L), "log10\n(padj)")
  ) +
  ggplot2::scale_x_continuous(expand = ggplot2::expansion(mult = c(0.05, 0.06))) +
  ggplot2::scale_y_continuous(expand = ggplot2::expansion(mult = c(0.06, 0.06))) +
  ggplot2::guides(colour = ggplot2::guide_colorbar(
    barwidth = grid::unit(0.32, "cm"), barheight = grid::unit(1.60, "cm"),
    frame.colour = "#111111", frame.linewidth = 0.42, ticks.colour = "#111111"
  )) +
  ggplot2::labs(title = st$title, x = st$xlab, y = st$ylab) +
  ggplot2::theme_bw(base_size = fs, base_family = "sans") +
  ggplot2::theme(
    panel.grid.major     = ggplot2::element_line(colour = "#E6E8EC", linewidth = 0.35),
    panel.grid.minor     = ggplot2::element_blank(),
    panel.border         = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 0.85),
    plot.background      = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background     = ggplot2::element_rect(fill = "white", colour = NA),
    plot.title           = ggplot2::element_text(size = fs * 1.08, face = "bold", hjust = 0.5, colour = "#111111", lineheight = 1.05, margin = ggplot2::margin(b = 4)),
    axis.text            = ggplot2::element_text(colour = "#111111", size = fs * 0.88),
    axis.title           = ggplot2::element_text(colour = "#111111", size = fs * 1.00, face = "bold"),
    axis.ticks           = ggplot2::element_line(colour = "#111111", linewidth = 0.48),
    legend.position      = c(0.95, 0.95),
    legend.justification = c(1, 1),
    legend.background    = ggplot2::element_rect(fill = "white", colour = "#111111", linewidth = 0.45),
    legend.title         = ggplot2::element_text(size = fs * 0.78, face = "plain", colour = "#111111", lineheight = 0.95),
    legend.text          = ggplot2::element_text(size = fs * 0.74, colour = "#111111"),
    legend.margin        = ggplot2::margin(3, 5, 3, 5),
    plot.margin          = ggplot2::margin(8, 6, 6, 6)
  )

save_ggplot_all(p, cli$out, as.numeric(st$width), as.numeric(st$height), as.integer(st$dpi))
