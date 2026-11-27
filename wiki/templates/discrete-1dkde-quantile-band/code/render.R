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
  library(grid)
})

cli <- parse_cli()
st <- load_style(cli$style, list(
  width = 5.0, height = 4.2, dpi = 300,
  title = "Score Distribution (Discrete 1D KDE)",
  ylab = "Gene-Set Score",
  feature = "",
  highlight_group = "",
  font_size = 9.0
))

df <- utils::read.csv(file.path(cli$data, "render-grouped-values.csv"), stringsAsFactors = FALSE, check.names = FALSE)
stopifnot(all(c("celltype", "group", "value") %in% colnames(df)))
df <- df[is.finite(df$value) & !is.na(df$group) & nzchar(trimws(as.character(df$group))), , drop = FALSE]

feat <- as.character(st$feature)
if (nzchar(feat) && feat %in% df$celltype) {
  df <- df[df$celltype == feat, , drop = FALSE]
} else {
  feats <- unique(df$celltype)
  if (length(feats) > 1L) df <- df[df$celltype == feats[1], , drop = FALSE]
}

lvls <- unique(as.character(df$group))
k_grp <- length(lvls)
stopifnot(k_grp >= 2L)
df$grp <- factor(as.character(df$group), levels = lvls)

# Discrete independent vertical 1D KDE per group (ZERO horizontal cross-group interpolation!)
n_y   <- 140L
y_min <- min(df$value, na.rm = TRUE)
y_max <- max(df$value, na.rm = TRUE)
y_rng <- max(y_max - y_min, 1e-6)
dy    <- y_rng / (n_y - 1L)

dens_df <- dplyr::bind_rows(lapply(seq_len(k_grp), function(xi) {
  vals <- df$value[df$grp == lvls[xi]]
  if (length(vals) < 2L || stats::sd(vals) == 0) {
    vals <- c(vals, vals + 1e-5, vals - 1e-5)
  }
  kd <- stats::density(vals, from = y_min, to = y_max, n = n_y)
  data.frame(x_idx = xi, y = kd$x, density = kd$y, stringsAsFactors = FALSE)
}))

q_df <- df %>%
  dplyr::group_by(grp) %>%
  dplyr::summarise(
    q00  = min(value, na.rm = TRUE),
    q25  = stats::quantile(value, 0.25, na.rm = TRUE),
    q50  = stats::quantile(value, 0.50, na.rm = TRUE),
    q75  = stats::quantile(value, 0.75, na.rm = TRUE),
    q100 = max(value, na.rm = TRUE),
    mn   = mean(value, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  dplyr::mutate(x_idx = as.numeric(grp))

q_ext <- dplyr::bind_rows(
  dplyr::mutate(q_df[1, ], x_idx = 0.50),
  q_df,
  dplyr::mutate(q_df[nrow(q_df), ], x_idx = k_grp + 0.50)
)

r_end <- q_df[nrow(q_df), ]
q_lbls <- data.frame(
  y_actual = c(r_end$q00, r_end$q25, r_end$q50, r_end$mn, r_end$q75, r_end$q100),
  lbl      = c("0%", "25%", "50%", "mean", "75%", "100%"),
  col      = c("#333333", "#333333", "#111111", "#B01020", "#333333", "#333333"),
  stringsAsFactors = FALSE
)
q_lbls <- q_lbls[order(q_lbls$y_actual), , drop = FALSE]
q_lbls$y_lbl <- q_lbls$y_actual
min_gap <- y_rng * 0.080
for (iter in 1:6) {
  for (i in 2:nrow(q_lbls)) {
    if (q_lbls$y_lbl[i] - q_lbls$y_lbl[i - 1] < min_gap) {
      q_lbls$y_lbl[i] <- q_lbls$y_lbl[i - 1] + min_gap
    }
  }
  if (max(q_lbls$y_lbl) > y_max + y_rng * 0.02) {
    q_lbls$y_lbl <- q_lbls$y_lbl - (max(q_lbls$y_lbl) - (y_max + y_rng * 0.01))
  }
  if (min(q_lbls$y_lbl) < y_min - y_rng * 0.02) {
    q_lbls$y_lbl <- q_lbls$y_lbl + ((y_min - y_rng * 0.01) - min(q_lbls$y_lbl))
  }
}

hi_g <- as.character(st$highlight_group)
x_cols <- ifelse(nzchar(hi_g) & lvls == hi_g, "#B01020", "#111111")
max_ch <- max(nchar(lvls), 6L)
fs <- as.numeric(st$font_size)
vlines <- if (k_grp >= 2L) seq(1.5, k_grp - 0.5, by = 1.0) else numeric(0)
x_lead_end <- k_grp + 0.50 + max(0.18, k_grp * 0.05)
x_txt_pos  <- x_lead_end + max(0.05, k_grp * 0.015)

p <- ggplot2::ggplot(dens_df, ggplot2::aes(x = x_idx, y = y, fill = density)) +
  ggplot2::geom_tile(width = 1.0, height = dy * 1.06, colour = NA) +
  ggplot2::geom_vline(xintercept = vlines, colour = "#FFFFFF55", linewidth = 0.25) +
  ggplot2::geom_line(data = q_ext, ggplot2::aes(x = x_idx, y = q00),  inherit.aes = FALSE, linetype = "dashed", colour = "#444444", linewidth = 0.40) +
  ggplot2::geom_line(data = q_ext, ggplot2::aes(x = x_idx, y = q25),  inherit.aes = FALSE, linetype = "dashed", colour = "#333333", linewidth = 0.45) +
  ggplot2::geom_line(data = q_ext, ggplot2::aes(x = x_idx, y = q50),  inherit.aes = FALSE, linetype = "dashed", colour = "#111111", linewidth = 0.55) +
  ggplot2::geom_line(data = q_ext, ggplot2::aes(x = x_idx, y = q75),  inherit.aes = FALSE, linetype = "dashed", colour = "#333333", linewidth = 0.45) +
  ggplot2::geom_line(data = q_ext, ggplot2::aes(x = x_idx, y = q100), inherit.aes = FALSE, linetype = "dashed", colour = "#444444", linewidth = 0.40) +
  ggplot2::geom_line(data = q_ext, ggplot2::aes(x = x_idx, y = mn),   inherit.aes = FALSE, linetype = "solid",  colour = "#B01020", linewidth = 0.80) +
  ggplot2::geom_segment(
    data = q_lbls,
    ggplot2::aes(x = k_grp + 0.50, xend = x_lead_end, y = y_actual, yend = y_lbl, colour = I(col)),
    inherit.aes = FALSE, linewidth = 0.45
  ) +
  ggplot2::geom_text(
    data = q_lbls,
    ggplot2::aes(x = x_txt_pos, y = y_lbl, label = lbl, colour = I(col)),
    inherit.aes = FALSE, hjust = 0, vjust = 0.5, size = pt2mm(fs * 0.78), fontface = "bold"
  ) +
  ggplot2::annotate("rect", xmin = 0.50, xmax = k_grp + 0.50, ymin = y_min - y_rng * 0.02, ymax = y_max + y_rng * 0.02,
                    fill = NA, colour = "#111111", linewidth = 0.75) +
  ggplot2::scale_fill_gradientn(
    name   = "Density",
    colors = c("#5E4FA2", "#398CBC", "#62B8AA", "#E2F39A", "#F46D43", "#D53E4F")
  ) +
  ggplot2::scale_x_continuous(breaks = seq_len(k_grp), labels = lvls, expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = c(y_min - y_rng * 0.02, y_max + y_rng * 0.02), expand = c(0, 0)) +
  ggplot2::coord_cartesian(xlim = c(0.50, k_grp + 0.50), clip = "off") +
  ggplot2::labs(title = st$title, x = NULL, y = st$ylab) +
  ggplot2::guides(fill = ggplot2::guide_colorbar(
    barwidth = grid::unit(0.28, "cm"), barheight = grid::unit(1.9, "cm"),
    frame.colour = "#111111", frame.linewidth = 0.45
  )) +
  ggplot2::theme_classic(base_size = fs, base_family = "sans") +
  ggplot2::theme(
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    axis.line         = ggplot2::element_blank(),
    axis.ticks        = ggplot2::element_line(colour = "#111111", linewidth = 0.65),
    axis.ticks.length = grid::unit(3.2, "pt"),
    plot.title        = ggplot2::element_text(size = fs * 1.12, face = "bold", hjust = 0.5, colour = "#111111", margin = ggplot2::margin(b = 5)),
    axis.text.x       = ggplot2::element_text(angle = 36, hjust = 1, size = fs * 0.90, colour = x_cols),
    axis.text.y       = ggplot2::element_text(size = fs * 0.90, colour = "#111111"),
    axis.title.y      = ggplot2::element_text(size = fs * 1.02, face = "bold", colour = "#111111"),
    legend.position   = "right",
    legend.title      = ggplot2::element_text(size = fs * 0.88, face = "bold", colour = "#111111"),
    legend.text       = ggplot2::element_text(size = fs * 0.80, colour = "#111111"),
    legend.box.margin = ggplot2::margin(l = 36),
    plot.margin       = ggplot2::margin(10, 6, 6, max(8, round(max_ch * 1.15)))
  )

w_use <- max(as.numeric(st$width), 3.4 + k_grp * 0.34)
save_ggplot_all(p, cli$out, w_use, as.numeric(st$height), as.integer(st$dpi))
