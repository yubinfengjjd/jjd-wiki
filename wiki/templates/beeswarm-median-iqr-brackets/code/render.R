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

pt2mm <- function(pt) pt / ggplot2::.pt

fmt_p_expr <- function(p) {
  if (is.na(p) || !is.finite(p)) return('italic("P") * " = NA"')
  if (p < 2.2e-16) return('italic("P") * " < 2.2e-16"')
  if (p < 0.001)   return(sprintf('italic("P") * " = %.1e"', p))
  if (p < 0.01)    return(sprintf('italic("P") * " = %.4f"', p))
  sprintf('italic("P") * " = %.3f"', p)
}

fmt_p_short <- function(p) {
  if (is.na(p) || !is.finite(p)) return("NA")
  if (p < 0.001) return("<0.001")
  if (p < 0.01)  return(sprintf("%.3f", p))
  sprintf("%.2f", p)
}

recycle_pal <- function(pal, n) {
  if (length(pal) >= n) return(pal[seq_len(n)])
  grDevices::colorRampPalette(pal)(n)
}

suppressPackageStartupMessages({
  library(ggbeeswarm)
  library(grid)
})

cli <- parse_cli()
st <- load_style(cli$style, list(
  width = 4.2, height = 4.4, dpi = 300,
  title = "Group Abundance Comparison",
  ylab = "Signature Abundance",
  feature = "",
  palette = c("#7093B6", "#48698A", "#A8CF87", "#D67A6E", "#8C6BB1", "#E69F00", "#56B4E9", "#009E73"),
  show_n = TRUE,
  max_brackets = 3,
  font_size = 11.0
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
df$grp <- factor(as.character(df$group), levels = lvls)
n_grp <- length(lvls)
n_tot <- nrow(df)
pal <- stats::setNames(recycle_pal(unlist(st$palette), n_grp), lvls)

n_by <- as.integer(table(df$grp)[lvls])
x_lbls <- if (isTRUE(st$show_n)) sprintf("%s (n=%d)", lvls, n_by) else lvls
max_ch <- max(nchar(x_lbls), 6L)

sum_d <- df %>%
  dplyr::group_by(grp) %>%
  dplyr::summarise(
    med = stats::median(value, na.rm = TRUE),
    q25 = stats::quantile(value, 0.25, na.rm = TRUE),
    q75 = stats::quantile(value, 0.75, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  dplyr::mutate(x_num = as.numeric(grp))

yr <- range(df$value, na.rm = TRUE)
ys <- max(diff(yr), 1e-6)

# Select up to max_brackets pairwise Wilcoxon comparisons
pairs_idx <- list()
if (n_grp == 2L) {
  pairs_idx <- list(c(1L, 2L))
} else if (n_grp == 3L) {
  pairs_idx <- list(c(1L, 2L), c(2L, 3L), c(1L, 3L))
} else if (n_grp == 4L) {
  pairs_idx <- list(c(1L, 2L), c(3L, 4L), c(1L, 4L))
} else if (n_grp > 4L) {
  pairs_idx <- list(c(1L, 2L), c(n_grp - 1L, n_grp), c(1L, n_grp))
}
max_br <- max(0L, min(as.integer(st$max_brackets), length(pairs_idx)))
pairs_idx <- if (max_br > 0L) pairs_idx[seq_len(max_br)] else list()

br_rows <- lapply(seq_along(pairs_idx), function(k) {
  pr <- pairs_idx[[k]]
  v1 <- df$value[df$grp == lvls[pr[1]]]
  v2 <- df$value[df$grp == lvls[pr[2]]]
  pv <- if (length(v1) >= 2L && length(v2) >= 2L) {
    suppressWarnings(stats::wilcox.test(v1, v2)$p.value)
  } else {
    NA_real_
  }
  data.frame(
    x1 = pr[1], x2 = pr[2],
    y  = yr[2] + (0.06 + (k - 1) * 0.13) * ys,
    expr = fmt_p_expr(pv),
    stringsAsFactors = FALSE
  )
})
br_df <- if (length(br_rows) > 0L) dplyr::bind_rows(br_rows) else data.frame(x1 = numeric(0), x2 = numeric(0), y = numeric(0), expr = character(0))

pt_sz <- if (n_tot < 40L) 2.25 else if (n_tot < 180L) 1.60 else if (n_tot < 550L) 1.28 else 1.08
top_pad <- if (nrow(br_df) > 0L) max(br_df$y) + 0.12 * ys else yr[2] + 0.08 * ys
fs <- as.numeric(st$font_size)

p <- ggplot2::ggplot(df, ggplot2::aes(x = grp, y = value, colour = grp)) +
  ggbeeswarm::geom_quasirandom(width = 0.30, size = pt_sz, alpha = 0.68, stroke = 0) +
  ggplot2::geom_errorbar(
    data = sum_d, ggplot2::aes(x = grp, ymin = q25, ymax = q75),
    inherit.aes = FALSE, width = 0.30, linewidth = 1.05, colour = "#111111"
  ) +
  ggplot2::geom_segment(
    data = sum_d,
    ggplot2::aes(x = x_num - 0.32, xend = x_num + 0.32, y = med, yend = med),
    inherit.aes = FALSE, linewidth = 2.30, colour = "#111111"
  )

if (nrow(br_df) > 0L) {
  p <- p +
    ggplot2::geom_segment(
      data = br_df, ggplot2::aes(x = x1, xend = x2, y = y, yend = y),
      inherit.aes = FALSE, linewidth = 0.78, colour = "#111111"
    ) +
    ggplot2::geom_text(
      data = br_df, ggplot2::aes(x = (x1 + x2) / 2, y = y + 0.024 * ys, label = expr),
      parse = TRUE, inherit.aes = FALSE, size = pt2mm(fs * 0.90), vjust = 0, colour = "#111111"
    )
}

p <- p +
  ggplot2::scale_colour_manual(values = pal) +
  ggplot2::scale_x_discrete(labels = x_lbls) +
  ggplot2::scale_y_continuous(limits = c(yr[1] - 0.05 * ys, top_pad), expand = c(0.01, 0)) +
  ggplot2::labs(title = st$title, x = NULL, y = st$ylab) +
  ggplot2::theme_classic(base_size = fs, base_family = "sans") +
  ggplot2::theme(
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    axis.line         = ggplot2::element_line(colour = "#111111", linewidth = 0.95),
    axis.ticks        = ggplot2::element_line(colour = "#111111", linewidth = 0.80),
    axis.ticks.length = grid::unit(4.0, "pt"),
    axis.text.y       = ggplot2::element_text(size = fs * 0.95, colour = "#111111"),
    axis.text.x       = ggplot2::element_text(size = fs * 0.88, angle = 40, hjust = 1, vjust = 1, colour = "#111111"),
    axis.title.y      = ggplot2::element_text(size = fs * 1.12, colour = "#111111", margin = ggplot2::margin(r = 5)),
    plot.title        = ggplot2::element_text(size = fs * 1.24, face = "bold.italic", hjust = 0.5, colour = "#111111", margin = ggplot2::margin(b = 6)),
    legend.position   = "none",
    plot.margin       = ggplot2::margin(10, 8, 6, max(10, round(max_ch * 1.25)))
  )

save_ggplot_all(p, cli$out, as.numeric(st$width), as.numeric(st$height), as.integer(st$dpi))
