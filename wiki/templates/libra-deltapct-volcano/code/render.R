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
  library(grid)
})

cli <- parse_cli()
st <- load_style(cli$style, list(
  width = 5.2, height = 4.9, dpi = 300,
  title = "Differential Expression (Delta Pct vs Log2FC)",
  fc_cut = 0.5,
  delta_cut = 0.08,
  padj_cut = 0.05,
  win_cap = 3.6,
  n_label_up = 9,
  n_label_down = 8,
  highlight_genes = character(0),
  font_size = 9.5
))

deg <- utils::read.csv(file.path(cli$data, "render-de-results.csv"), stringsAsFactors = FALSE, check.names = FALSE)
stopifnot(all(c("gene", "avg_log2FC", "pct_1", "pct_2", "p_val_adj") %in% colnames(deg)))
deg$delta_pct <- as.numeric(deg$pct_1) - as.numeric(deg$pct_2)
deg <- deg[is.finite(deg$delta_pct) & is.finite(deg$avg_log2FC) & is.finite(deg$p_val_adj), , drop = FALSE]

win_cap <- as.numeric(st$win_cap)
fc_cut  <- as.numeric(st$fc_cut)
d_cut   <- as.numeric(st$delta_cut)
p_cut   <- as.numeric(st$padj_cut)

deg <- deg %>%
  dplyr::mutate(
    fc_plot = pmin(pmax(avg_log2FC, -win_cap), win_cap),
    pt_type = factor(ifelse(abs(avg_log2FC) > win_cap, "winsor", "inrange"), levels = c("inrange", "winsor")),
    status  = dplyr::case_when(
      p_val_adj < p_cut & avg_log2FC >= fc_cut  & delta_pct >= d_cut  ~ "up",
      p_val_adj < p_cut & avg_log2FC <= -fc_cut & delta_pct <= -d_cut ~ "down",
      TRUE ~ "ns"
    )
  )

n_up <- sum(deg$status == "up")
n_dn <- sum(deg$status == "down")
n_win <- sum(deg$pt_type == "winsor")
deg$status <- factor(deg$status, levels = c("down", "ns", "up"))
deg <- deg[order(deg$status == "ns", decreasing = TRUE), , drop = FALSE]

hi_genes <- as.character(unlist(st$highlight_genes))
lab_up <- deg %>%
  dplyr::filter(status == "up") %>%
  dplyr::mutate(is_key = gene %in% hi_genes) %>%
  dplyr::arrange(dplyr::desc(is_key), dplyr::desc(delta_pct * abs(avg_log2FC))) %>%
  head(as.integer(st$n_label_up))
lab_dn <- deg %>%
  dplyr::filter(status == "down") %>%
  dplyr::mutate(is_key = gene %in% hi_genes) %>%
  dplyr::arrange(dplyr::desc(is_key), dplyr::desc(abs(delta_pct) * abs(avg_log2FC))) %>%
  head(as.integer(st$n_label_down))
lab_df <- dplyr::bind_rows(lab_up, lab_dn)

leg_lbls <- c(down = sprintf("down (%d)", n_dn), ns = "ns", up = sprintf("up (%d)", n_up))
pt_mult <- if (nrow(deg) < 300L) 1.35 else if (nrow(deg) > 3500L) 0.85 else 1.0
fs <- as.numeric(st$font_size)

p <- ggplot2::ggplot(deg, ggplot2::aes(x = delta_pct, y = fc_plot, color = status)) +
  ggplot2::geom_hline(yintercept = c(-fc_cut, fc_cut), linetype = "dashed", colour = "#888888", linewidth = 0.48) +
  ggplot2::geom_vline(xintercept = 0, linetype = "dashed", colour = "#888888", linewidth = 0.48) +
  ggplot2::geom_point(ggplot2::aes(size = status, shape = pt_type), alpha = 0.85, stroke = 0)

if (nrow(lab_df) > 0L) {
  p <- p + ggrepel::geom_label_repel(
    data = lab_df, ggplot2::aes(x = delta_pct, y = fc_plot, label = gene),
    inherit.aes = FALSE,
    fill = "white", colour = "#111111",
    size = pt2mm(fs * 0.78), fontface = "bold.italic",
    label.size = 0.35, label.padding = grid::unit(0.13, "lines"), label.r = grid::unit(0.12, "lines"),
    box.padding = 0.22, point.padding = 0.14,
    segment.size = 0.35, segment.colour = "#333333",
    max.overlaps = 40, seed = 42L
  )
}

p <- p +
  ggplot2::scale_color_manual(
    values = c(down = "#2B5B8F", ns = "#C9CFD6", up = "#C8372D"),
    labels = leg_lbls, name = "Change", drop = FALSE
  ) +
  ggplot2::scale_shape_manual(
    values = c(inrange = 16, winsor = 17),
    labels = c(inrange = "in-range", winsor = sprintf("winsorized (%s%.1f)", intToUtf8(0x00B1L), win_cap)),
    name = NULL,
    guide = if (n_win > 0L) ggplot2::guide_legend(order = 2, override.aes = list(size = 2.2, colour = "#333333", alpha = 1)) else "none"
  ) +
  ggplot2::scale_size_manual(values = c(down = 1.65, ns = 0.85, up = 1.65) * pt_mult, guide = "none") +
  ggplot2::scale_y_continuous(expand = ggplot2::expansion(mult = c(0.06, 0.12))) +
  ggplot2::scale_x_continuous(expand = ggplot2::expansion(mult = c(0.06, 0.06))) +
  ggplot2::labs(
    title = st$title,
    x = paste0(intToUtf8(0x0394L), " Percentage difference"),
    y = "Log2 Fold Change"
  ) +
  ggplot2::guides(
    color = ggplot2::guide_legend(order = 1, override.aes = list(size = 2.6, alpha = 1))
  ) +
  ggplot2::theme_classic(base_size = fs, base_family = "sans") +
  ggplot2::theme(
    plot.background      = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background     = ggplot2::element_rect(fill = "white", colour = NA),
    axis.line            = ggplot2::element_blank(),
    panel.border         = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 0.90),
    axis.ticks           = ggplot2::element_line(colour = "#111111", linewidth = 0.72),
    axis.ticks.length    = grid::unit(3.6, "pt"),
    axis.text            = ggplot2::element_text(size = fs * 0.92, colour = "#111111"),
    axis.title           = ggplot2::element_text(size = fs * 1.05, face = "bold", colour = "#111111"),
    plot.title           = ggplot2::element_text(size = fs * 1.10, face = "bold", hjust = 0.5, colour = "#111111", margin = ggplot2::margin(b = 5)),
    legend.position      = c(0.97, 0.04),
    legend.justification = c(1, 0),
    legend.background    = ggplot2::element_rect(fill = "white", colour = "#111111", linewidth = 0.45),
    legend.title         = ggplot2::element_text(size = fs * 0.80, face = "bold", colour = "#111111"),
    legend.text          = ggplot2::element_text(size = fs * 0.74, colour = "#111111"),
    legend.key.height    = grid::unit(9, "pt"),
    legend.spacing.y     = grid::unit(1, "pt"),
    legend.margin        = ggplot2::margin(3, 5, 3, 5),
    plot.margin          = ggplot2::margin(10, 8, 6, 6)
  )

save_ggplot_all(p, cli$out, as.numeric(st$width), as.numeric(st$height), as.integer(st$dpi))
