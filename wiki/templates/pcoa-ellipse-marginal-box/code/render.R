#!/usr/bin/env Rscript
# Template: pcoa-ellipse-marginal-box (Iron Law 7/8 Gold)
# Interface: ordination-scatter-table.csv (precomputed ordination coordinates and optional precomputed group statistics)

suppressPackageStartupMessages({
  library(ggplot2)
  library(patchwork)
  library(scales)
  library(jsonlite)
})

args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(name, default = NULL) {
  i <- match(name, args)
  if (is.na(i) || i >= length(args)) default else args[i + 1]
}
script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
if (length(script_arg) == 0L) stop("Cannot resolve template root: run with Rscript code/render.R")
tpl_root <- dirname(dirname(normalizePath(sub("^--file=", "", script_arg[1]))))
data_dir <- get_arg("--data")
out_dir <- get_arg("--out")
style_file <- get_arg("--style", NULL)
if (is.null(data_dir) || is.null(out_dir)) {
  stop("Usage: Rscript code/render.R --data <dir> --out <dir> [--style <json>]")
}
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

spec <- jsonlite::fromJSON(file.path(tpl_root, "spec.json"), simplifyVector = FALSE)
style <- if (is.null(spec$style)) list() else spec$style
user_style_keys <- character(0)
if (!is.null(style_file) && file.exists(style_file)) {
  ov <- jsonlite::fromJSON(style_file, simplifyVector = FALSE)
  for (k in names(ov)) if (!is.null(ov[[k]])) { style[[k]] <- ov[[k]]; user_style_keys <- c(user_style_keys, k) }
}

style_scalar <- function(name, default) {
  v <- style[[name]]
  if (is.null(v) || length(v) == 0L) return(default)
  v <- unlist(v, recursive = FALSE, use.names = FALSE)
  if (length(v) == 0L || is.null(v[1])) default else v[1]
}
style_vector <- function(name, default) {
  v <- style[[name]]
  if (is.null(v) || length(v) == 0L) return(default)
  as.character(unlist(v, recursive = FALSE, use.names = FALSE))
}
as_logical <- function(x, default = FALSE) {
  if (is.null(x) || length(x) == 0L) return(default)
  x <- x[1]
  if (is.logical(x)) return(isTRUE(x))
  if (is.character(x)) return(tolower(x) %in% c("true", "t", "1", "yes"))
  if (is.numeric(x)) return(x != 0)
  default
}

render_with_device <- function(open_device, path, draw_fn) {
  open_device(path)
  tryCatch(draw_fn(), finally = grDevices::dev.off())
  invisible(TRUE)
}

read_input_csv <- function(path) {
  if (!file.exists(path)) stop("Missing input table: ", basename(path))
  header_line <- readLines(path, n = 1L, warn = FALSE, encoding = "UTF-8")
  if (length(header_line) == 0L || !nzchar(header_line)) stop("Input CSV has no header: ", basename(path))
  header_probe <- utils::read.csv(text = header_line, check.names = FALSE, stringsAsFactors = FALSE, colClasses = "character", na.strings = character())
  raw_names <- trimws(names(header_probe))
  if (any(!nzchar(raw_names))) stop("Input CSV contains empty column names")
  if (anyDuplicated(raw_names) > 0L) {
    dup <- unique(raw_names[duplicated(raw_names)])
    stop("Duplicate column names are not allowed: ", paste(dup, collapse = ", "))
  }
  utils::read.csv(path, check.names = FALSE, stringsAsFactors = FALSE, colClasses = "character", na.strings = character())
}

parse_numeric_strict <- function(raw, col) {
  raw <- as.character(raw)
  nonblank <- !is.na(raw) & nzchar(trimws(raw))
  out <- rep(NA_real_, length(raw))
  if (any(nonblank)) {
    vals <- suppressWarnings(as.numeric(trimws(raw[nonblank])))
    if (any(is.na(vals) | !is.finite(vals))) {
      stop(col, " must contain only finite numeric values; non-blank non-numeric, NaN or infinite cells are not allowed")
    }
    out[nonblank] <- vals
  }
  list(value = out, nonblank = nonblank)
}

single_numeric_meta <- function(df, col, lo = NULL, hi = NULL) {
  if (!(col %in% colnames(df))) return(NULL)
  z <- parse_numeric_strict(df[[col]], col)
  vals <- z$value[z$nonblank]
  if (length(vals) == 0L) return(NULL)
  if (!is.null(lo) && any(vals < lo)) stop(col, " must be inside [", lo, ", ", hi, "]")
  if (!is.null(hi) && any(vals > hi)) stop(col, " must be inside [", lo, ", ", hi, "]")
  u <- unique(vals)
  if (length(u) > 1L) stop(col, " contains multiple distinct non-blank values; provide one panel-level value or leave it blank")
  u[1]
}
single_text_meta <- function(df, col) {
  if (!(col %in% colnames(df))) return(NULL)
  vals <- trimws(as.character(df[[col]]))
  vals <- vals[!is.na(vals) & nzchar(vals)]
  u <- unique(vals)
  if (length(u) > 1L) stop(col, " contains multiple distinct non-blank values; provide one panel-level value or leave it blank")
  if (length(u) == 0L) NULL else u[1]
}

csv_path <- file.path(data_dir, "ordination-scatter-table.csv")
df <- read_input_csv(csv_path)
required_cols <- c("entity_id", "dim1", "dim2", "group")
missing_cols <- setdiff(required_cols, colnames(df))
if (length(missing_cols) > 0L) stop("Missing required columns: ", paste(missing_cols, collapse = ", "))

dim1 <- parse_numeric_strict(df$dim1, "dim1")
dim2 <- parse_numeric_strict(df$dim2, "dim2")
if (any(!dim1$nonblank)) stop("dim1 must be non-blank finite numeric values")
if (any(!dim2$nonblank)) stop("dim2 must be non-blank finite numeric values")
df$dim1 <- dim1$value
df$dim2 <- dim2$value
df$entity_id <- trimws(as.character(df$entity_id))
df$group <- trimws(as.character(df$group))
if (anyNA(df$entity_id) || any(!nzchar(df$entity_id))) stop("entity_id must be non-empty")
if (anyDuplicated(df$entity_id) > 0L) stop("entity_id values must be unique")
if (anyNA(df$group) || any(!nzchar(df$group))) stop("group must be non-empty")

var_exp_1 <- single_numeric_meta(df, "var_exp_1", lo = 0, hi = 100)
var_exp_2 <- single_numeric_meta(df, "var_exp_2", lo = 0, hi = 100)
stat_r2 <- single_numeric_meta(df, "stat_r2", lo = 0, hi = 1)
stat_p <- single_numeric_meta(df, "stat_p", lo = 0, hi = 1)
ordination_method <- single_text_meta(df, "ordination_method")
stat_label <- single_text_meta(df, "stat_label")

natural_group_levels <- function(x) {
  ux <- unique(x)
  digit_pos <- regexpr("[0-9]+", ux)
  nums <- rep(NA_real_, length(ux))
  has_digit <- digit_pos > 0L
  match_len <- attr(digit_pos, "match.length")
  nums[has_digit] <- suppressWarnings(as.numeric(substr(
    ux[has_digit], digit_pos[has_digit], digit_pos[has_digit] + match_len[has_digit] - 1L
  )))
  if (all(is.finite(nums))) ux[order(nums, ux)] else sort(ux)
}
group_levels <- natural_group_levels(df$group)
if (length(group_levels) < 2L) stop("At least two non-empty groups are required")
df$group <- factor(df$group, levels = group_levels)
n_groups <- length(group_levels)

format_percent <- function(v) {
  s <- sprintf("%.2f", as.numeric(v))
  s <- sub("0+$", "", s)
  if (endsWith(s, ".")) s <- substr(s, 1L, nchar(s) - 1L)
  s
}
method_base <- NULL
if (!is.null(ordination_method)) {
  method_base <- trimws(strsplit(ordination_method, "(", fixed = TRUE)[[1]][1])
  if (!nzchar(method_base)) method_base <- NULL
}
axis_word <- function(i) paste0("axis", i)
default_x_lab <- if (!is.null(var_exp_1)) {
  paste0(if (!is.null(method_base)) paste0(method_base, " ") else "Axis ", if (!is.null(method_base)) axis_word(1) else "1", " (", format_percent(var_exp_1), "%)")
} else {
  if (!is.null(method_base)) paste0(method_base, " axis1") else "Axis 1"
}
default_y_lab <- if (!is.null(var_exp_2)) {
  paste0(if (!is.null(method_base)) paste0(method_base, " ") else "Axis ", if (!is.null(method_base)) axis_word(2) else "2", " (", format_percent(var_exp_2), "%)")
} else {
  if (!is.null(method_base)) paste0(method_base, " axis2") else "Axis 2"
}
x_lab <- as.character(style_scalar("x_lab", default_x_lab))
y_lab <- as.character(style_scalar("y_lab", default_y_lab))

ellipse_level <- as.numeric(style_scalar("ellipse_level", 0.95))
if (!is.finite(ellipse_level) || ellipse_level <= 0 || ellipse_level >= 1) stop("style$ellipse_level must be inside (0, 1)")
ellipse_linetype <- as.character(style_scalar("ellipse_linetype", "solid"))
ellipse_eligible <- vapply(group_levels, function(grp) {
  sub <- df[df$group == grp, , drop = FALSE]
  if (nrow(sub) < 4L) return(FALSE)
  xy <- cbind(sub$dim1, sub$dim2)
  xy_centered <- scale(xy, center = TRUE, scale = FALSE)
  qr(xy_centered)$rank >= 2L
}, logical(1))
eligible_groups <- group_levels[ellipse_eligible]
ellipse_data <- df[df$group %in% eligible_groups, , drop = FALSE]

ellipse_ranges <- list(x = numeric(0), y = numeric(0))
if (nrow(ellipse_data) > 0L) {
  calc_ellipse <- tryCatch(getFromNamespace("calculate_ellipse", "ggplot2"), error = function(e) NULL)
  if (!is.null(calc_ellipse)) {
    for (grp in eligible_groups) {
      sub <- ellipse_data[ellipse_data$group == grp, , drop = FALSE]
      xy <- data.frame(x = sub$dim1, y = sub$dim2)
      ell <- tryCatch(
        calc_ellipse(data = xy, vars = c("x", "y"), type = "t", level = ellipse_level, segments = 101),
        error = function(e) NULL
      )
      if (!is.null(ell) && all(c("x", "y") %in% colnames(ell))) {
        ellipse_ranges$x <- c(ellipse_ranges$x, ell$x[is.finite(ell$x)])
        ellipse_ranges$y <- c(ellipse_ranges$y, ell$y[is.finite(ell$y)])
      }
    }
  }
}

pad_limits <- function(x, frac = 0.08) {
  x <- x[is.finite(x)]
  if (length(x) == 0L) stop("Cannot compute axis limits from non-finite coordinates")
  r <- range(x)
  span <- diff(r)
  pad <- if (span > 0) span * frac else max(abs(r[1]) * frac, 0.01)
  c(r[1] - pad, r[2] + pad)
}
x_limits <- pad_limits(c(df$dim1, ellipse_ranges$x), 0.08)
y_limits <- pad_limits(c(df$dim2, ellipse_ranges$y), 0.08)

make_axis_breaks <- function(limits, n = 5L) {
  br <- tryCatch(scales::extended_breaks(n = n)(limits), error = function(e) pretty(limits, n = n))
  br <- br[is.finite(br) & br >= min(limits) - 1e-10 & br <= max(limits) + 1e-10]
  br <- sort(unique(br))
  if (length(br) < 2L) br <- seq(min(limits), max(limits), length.out = 3L)
  br
}
x_breaks <- make_axis_breaks(x_limits)
y_breaks <- make_axis_breaks(y_limits)

unicode_axis_labels <- function(x) {
  out <- rep("", length(x))
  finite <- is.finite(x)
  xf <- x[finite]
  if (length(xf) == 0L) return(out)
  ux <- unique(xf)
  scale_ref <- max(1, max(abs(ux)))
  chosen <- 6L
  for (d in 0:6) {
    rounded <- round(ux, d)
    labels <- sprintf(paste0("%.", d, "f"), ux)
    if (max(abs(ux - rounded)) <= 1e-8 * scale_ref && length(unique(labels)) == length(ux)) {
      chosen <- d
      break
    }
  }
  labels <- sprintf(paste0("%.", chosen, "f"), xf)
  zero_label <- sprintf(paste0("%.", chosen, "f"), 0)
  labels[grepl("^-0+(\\.0+)?$", labels)] <- zero_label
  labels <- gsub("-", "\u2212", labels, fixed = TRUE)
  out[finite] <- labels
  out
}

default_palette <- c("#B2182B", "#E69F00", "#56B4E9", "#009E73", "#F0E442", "#0072B2", "#D55E00", "#CC79A7", "#CC6666", "#9999CC", "#66CC99", "#999999", "#ADD1E5")
pal <- style_vector("palette", default_palette)
if (length(group_levels) > length(pal)) {
  pal <- grDevices::hcl.colors(length(group_levels), palette = "Dark 3")
}
group_colors <- stats::setNames(pal[seq_along(group_levels)], group_levels)
default_shapes <- c(16, 17, 15, 18, 3, 4, 8, 7, 9, 10)
shape_values <- suppressWarnings(as.integer(style_vector("shapes", as.character(default_shapes))))
if (any(!is.finite(shape_values))) shape_values <- default_shapes
shape_values <- rep(shape_values, length.out = n_groups)
group_shapes <- stats::setNames(shape_values, group_levels)

legend_wrap_width <- as.integer(style_scalar("legend_wrap_width", 18))
wrap_group_label <- function(s) {
  if (!is.finite(legend_wrap_width) || legend_wrap_width <= 0L || nchar(s) <= legend_wrap_width) return(s)
  paste(strwrap(s, width = legend_wrap_width), collapse = "\n")
}
legend_labels <- stats::setNames(vapply(group_levels, wrap_group_label, character(1)), group_levels)

p_main <- ggplot2::ggplot(df, ggplot2::aes(x = dim1, y = dim2))
if (x_limits[1] < 0 && x_limits[2] > 0) {
  p_main <- p_main + ggplot2::geom_vline(xintercept = 0, linetype = "dotted", color = "black", linewidth = 0.45)
}
if (y_limits[1] < 0 && y_limits[2] > 0) {
  p_main <- p_main + ggplot2::geom_hline(yintercept = 0, linetype = "dotted", color = "black", linewidth = 0.45)
}
if (nrow(ellipse_data) > 0L) {
  p_main <- p_main + ggplot2::stat_ellipse(
    data = ellipse_data,
    mapping = ggplot2::aes(x = dim1, y = dim2, color = group),
    type = "t",
    level = ellipse_level,
    linetype = ellipse_linetype,
    linewidth = 0.7,
    show.legend = TRUE,
    inherit.aes = FALSE
  )
}
p_main <- p_main +
  ggplot2::geom_point(ggplot2::aes(colour = group, shape = group), size = 2.2)
show_centroids <- as_logical(style_scalar("show_centroids", FALSE), FALSE)
if (show_centroids) {
  centroid_df <- stats::aggregate(cbind(dim1, dim2) ~ group, data = df, FUN = mean)
  p_main <- p_main + ggplot2::geom_point(
    data = centroid_df,
    mapping = ggplot2::aes(x = dim1, y = dim2, colour = group),
    shape = 18,
    size = 2.8,
    show.legend = FALSE,
    inherit.aes = FALSE
  )
}
p_main <- p_main +
  ggplot2::scale_color_manual(values = group_colors, labels = legend_labels, name = NULL) +
  ggplot2::scale_shape_manual(values = group_shapes, labels = legend_labels, name = NULL) +
  ggplot2::scale_x_continuous(limits = x_limits, breaks = x_breaks, labels = unicode_axis_labels, expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = y_limits, breaks = y_breaks, labels = unicode_axis_labels, expand = c(0, 0)) +
  ggplot2::labs(x = x_lab, y = y_lab) +
  ggplot2::theme_bw(base_size = 11) +
  ggplot2::theme(
    panel.background = ggplot2::element_rect(fill = "white", colour = "black", linewidth = 0.7),
    panel.border = ggplot2::element_rect(color = "black", fill = NA, linewidth = 0.7),
    panel.grid = ggplot2::element_blank(),
    axis.ticks = ggplot2::element_line(color = "black", linewidth = 0.5),
    axis.ticks.length = grid::unit(0.32, "lines"),
    axis.text = ggplot2::element_text(colour = "black", size = 11),
    axis.title = ggplot2::element_text(colour = "black", size = 13.5, face = "bold"),
    legend.title = ggplot2::element_blank(),
    legend.key = ggplot2::element_blank(),
    legend.text = ggplot2::element_text(size = 9.5, colour = "black"),
    legend.background = ggplot2::element_rect(fill = "white", colour = "black", linewidth = 0.55),
    legend.key.height = grid::unit(12, "pt"),
    plot.margin = ggplot2::margin(5, 5, 5, 5)
  )

legend_position <- tolower(as.character(style_scalar("legend_position", "inside")))
if (identical(legend_position, "auto")) {
  legend_position <- if (n_groups > 6L || max(nchar(group_levels)) > 24L) "right" else "inside"
}
if (identical(legend_position, "inside")) {
  p_main <- p_main + ggplot2::theme(
    legend.position = "inside",
    legend.position.inside = c(0.97, 0.03),
    legend.justification = c(1, 0)
  )
} else if (identical(legend_position, "none")) {
  p_main <- p_main + ggplot2::theme(legend.position = "none")
} else {
  p_main <- p_main + ggplot2::theme(legend.position = "right")
}

marginal_theme <- ggplot2::theme_bw(base_size = 10.5) +
  ggplot2::theme(
    panel.background = ggplot2::element_rect(fill = "white"),
    panel.border = ggplot2::element_rect(color = "black", fill = NA, linewidth = 0.65),
    panel.grid = ggplot2::element_blank(),
    axis.ticks = ggplot2::element_line(color = "black", linewidth = 0.5),
    axis.ticks.length = grid::unit(0.32, "lines"),
    axis.title = ggplot2::element_blank(),
    legend.position = "none",
    plot.margin = ggplot2::margin(2, 2, 2, 2)
  )

p_top <- ggplot2::ggplot(df, ggplot2::aes(x = group, y = dim1, fill = group)) +
  ggplot2::stat_boxplot(geom = "errorbar", width = 0.16, linewidth = 0.5, color = "#222222") +
  ggplot2::geom_boxplot(
    width = 0.55,
    color = "#222222",
    linewidth = 0.5,
    outlier.shape = 16,
    outlier.size = 1.1,
    show.legend = FALSE
  ) +
  ggplot2::scale_fill_manual(values = group_colors) +
  ggplot2::scale_x_discrete(limits = group_levels) +
  ggplot2::scale_y_continuous(limits = x_limits, breaks = x_breaks, labels = unicode_axis_labels, expand = c(0, 0)) +
  ggplot2::coord_flip(ylim = x_limits, expand = FALSE) +
  marginal_theme +
  ggplot2::theme(
    axis.text.x = ggplot2::element_blank(),
    axis.text.y = ggplot2::element_text(colour = "black", size = 10.5)
  )

p_right <- ggplot2::ggplot(df, ggplot2::aes(x = group, y = dim2, fill = group)) +
  ggplot2::stat_boxplot(geom = "errorbar", width = 0.16, linewidth = 0.5, color = "#222222") +
  ggplot2::geom_boxplot(
    width = 0.55,
    color = "#222222",
    linewidth = 0.5,
    outlier.shape = 16,
    outlier.size = 1.1,
    show.legend = FALSE
  ) +
  ggplot2::scale_fill_manual(values = group_colors) +
  ggplot2::scale_x_discrete(limits = group_levels) +
  ggplot2::scale_y_continuous(limits = y_limits, breaks = y_breaks, labels = unicode_axis_labels, expand = c(0, 0)) +
  ggplot2::coord_cartesian(ylim = y_limits, expand = FALSE) +
  marginal_theme +
  ggplot2::theme(
    axis.text.y = ggplot2::element_blank(),
    axis.text.x = ggplot2::element_text(colour = "black", size = 10.5, angle = 45, vjust = 1, hjust = 1)
  )

format_p_value <- function(p) {
  if (!is.finite(p)) return(NULL)
  if (p < 0.001) "P-value < 0.001" else paste0("P-value = ", sprintf("%.3f", p))
}
make_stat_text <- function(label, r2, p) {
  if (!is.null(label)) {
    body <- trimws(label)
    header <- as.character(style_scalar("stat_title", "Group test"))
    colon_pos <- regexpr(":", body, fixed = TRUE)[1]
    if (is.finite(colon_pos) && colon_pos > 0L) {
      explicit_header <- trimws(substr(body, 1L, colon_pos - 1L))
      if (nzchar(explicit_header)) header <- explicit_header
      body <- trimws(substr(body, colon_pos + 1L, nchar(body)))
    }
    pieces <- trimws(unlist(strsplit(body, ",|\n", perl = TRUE)))
    pieces <- pieces[nzchar(pieces)]
    pieces <- gsub("R2", "R²", pieces, fixed = TRUE)
    if (length(pieces) == 0L) return(NULL)
    return(list(header = header, lines = pieces))
  }
  lines <- character(0)
  if (!is.null(r2) && is.finite(r2)) lines <- c(lines, paste0("R\u00B2 = ", sprintf("%.4f", r2)))
  if (!is.null(p) && is.finite(p)) lines <- c(lines, format_p_value(p))
  lines <- lines[nzchar(lines)]
  if (length(lines) == 0L) return(NULL)
  list(header = as.character(style_scalar("stat_title", "Group test")), lines = lines)
}
stat_text <- make_stat_text(stat_label, stat_r2, stat_p)

measure_text_in <- function(s, pt) {
  lines <- unlist(strsplit(as.character(s), "\n", fixed = TRUE))
  lines <- lines[nzchar(lines)]
  if (length(lines) == 0L) return(0.1)
  max(vapply(lines, function(line) {
    codes <- utf8ToInt(line)
    chars <- vapply(codes, intToUtf8, character(1), USE.NAMES = FALSE)
    w <- rep(0.60, length(chars))
    w[chars %in% c(" ", "\t")] <- 0.28
    w[chars %in% c(".", ",", ";", ":", "'", "`", "-", "_", "(", ")", "[", "]", "/", "\\", "+", "=", "<", ">")] <- 0.38
    w[grepl("^[0-9]$", chars)] <- 0.60
    w[grepl("^[a-z]$", chars)] <- 0.52
    w[chars %in% c("f", "i", "j", "l", "r", "t", "I", "1")] <- 0.34
    w[chars %in% c("m", "w")] <- 0.84
    w[grepl("^[A-Z]$", chars)] <- 0.72
    w[chars %in% c("M", "W")] <- 0.92
    w[codes >= 0x2E80] <- 1.00
    max(0.56 * length(chars), sum(w)) * pt / 72
  }, numeric(1)))
}

make_stat_panel <- function(txt) {
  if (is.null(txt)) return(list(plot = patchwork::plot_spacer(), req_w = 0, req_h = 0))
  max_chars <- max(nchar(c(txt$header, txt$lines)))
  n_lines <- length(txt$lines) + 1L
  scale_factor <- min(1, 22 / max(1, max_chars), 4.5 / max(1, n_lines))
  header_size <- max(2.1, 3.1 * scale_factor)
  body_size <- max(1.9, 2.85 * scale_factor)
  header_pt <- header_size * 72 / 25.4
  body_pt <- body_size * 72 / 25.4
  req_w <- max(measure_text_in(txt$header, header_pt * 1.12),
               max(vapply(txt$lines, measure_text_in, numeric(1), pt = body_pt * 1.05))) + 0.36
  req_h <- (1.15 * header_pt + length(txt$lines) * 1.25 * body_pt) / 72 + 0.32
  body <- paste(txt$lines, collapse = "\n")
  plt <- ggplot2::ggplot() +
    ggplot2::annotate("text", x = 0.5, y = 0.69, label = txt$header,
                      fontface = "bold", size = header_size, color = "black", lineheight = 0.95) +
    ggplot2::annotate("text", x = 0.5, y = 0.39, label = body,
                      size = body_size, color = "black", lineheight = 1.02) +
    ggplot2::coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
    ggplot2::theme_bw() +
    ggplot2::theme(
      panel.border = ggplot2::element_rect(color = "black", fill = NA, linewidth = 0.65),
      panel.background = ggplot2::element_rect(fill = "white"),
      panel.grid = ggplot2::element_blank(),
      axis.title = ggplot2::element_blank(),
      axis.text = ggplot2::element_blank(),
      axis.ticks = ggplot2::element_blank(),
      plot.margin = ggplot2::margin(2, 2, 2, 2)
    )
  list(plot = plt, req_w = req_w, req_h = req_h)
}
stat_bundle <- make_stat_panel(stat_text)
p_stat <- stat_bundle$plot

base_w <- as.numeric(style_scalar("width_in", 6.2))
base_h <- as.numeric(style_scalar("height_in", 6.0))
dpi_val <- as.integer(style_scalar("dpi", 300))
if (!is.finite(base_w) || base_w <= 0) stop("style$width_in must be a positive finite number")
if (!is.finite(base_h) || base_h <= 0) stop("style$height_in must be a positive finite number")
if (!is.finite(dpi_val) || dpi_val < 72) stop("style$dpi must be a finite integer >= 72")

max_group_chars <- max(nchar(group_levels))
top_grp_w <- max(vapply(group_levels, measure_text_in, numeric(1), pt = 10.5))
ytick_w <- max(vapply(unicode_axis_labels(y_breaks), measure_text_in, numeric(1), pt = 11))
left_in <- max(0.95, top_grp_w + 0.30, ytick_w + 0.58)
bottom_in <- max(0.80, top_grp_w * 0.74 + 0.34)
right_box_w <- max(0.95, 0.30 * n_groups + 0.34)
col2_min_w <- max(right_box_w, stat_bundle$req_w)
top_min_h <- max(0.85, 0.28 * n_groups + 0.32, stat_bundle$req_h)

is_external_legend <- identical(legend_position, "right")
ext_leg_w <- if (is_external_legend) {
  max(1.25, max(vapply(unname(legend_labels), measure_text_in, numeric(1), pt = 9.5)) + 0.72)
} else {
  0
}

min_main_w <- 3.2
min_main_h <- 3.2
min_w_in <- left_in + min_main_w + col2_min_w + ext_leg_w + 0.35
min_h_in <- top_min_h + min_main_h + bottom_in + 0.30

w_explicit <- "width_in" %in% user_style_keys
h_explicit <- "height_in" %in% user_style_keys
if (is_external_legend) {
  target_w <- max(base_w, left_in + max(3.9, 3.6 * col2_min_w * 0.85) + col2_min_w + ext_leg_w + 0.40)
  target_h <- max(base_h, top_min_h + 3.9 + bottom_in + 0.35)
  w_in <- if (w_explicit) base_w else target_w
  h_in <- if (h_explicit) base_h else target_h
  if (w_explicit && w_in < min_w_in - 1e-6) {
    stop(sprintf("Explicit width_in %.2f is too small for external legend and stat card; minimum width_in %.2f is required", w_in, min_w_in))
  }
  if (h_explicit && h_in < min_h_in - 1e-6) {
    stop(sprintf("Explicit height_in %.2f is too small for marginal plots and stat card; minimum height_in %.2f is required", h_in, min_h_in))
  }
  avail_grid_w <- max(min_main_w + col2_min_w, w_in - left_in - ext_leg_w - 0.35)
  col2_alloc <- max(col2_min_w, avail_grid_w * 0.22)
  main_w_alloc <- max(min_main_w, avail_grid_w - col2_alloc)
  avail_grid_h <- max(min_main_h + top_min_h, h_in - bottom_in - 0.30)
  top_h_alloc <- max(top_min_h, avail_grid_h * 0.20)
  main_h_alloc <- max(min_main_h, avail_grid_h - top_h_alloc)
  combined <- p_top + p_stat + p_main + p_right +
    patchwork::plot_layout(
      ncol = 2,
      nrow = 2,
      widths = c(main_w_alloc, col2_alloc),
      heights = c(top_h_alloc, main_h_alloc),
      guides = "collect"
    ) &
    ggplot2::theme(legend.box.margin = ggplot2::margin(0, 4, 0, 6))
} else {
  w_in <- if (w_explicit) base_w else max(base_w, base_w + max(0, n_groups - 4L) * 0.12 + max(0, max_group_chars - 14L) * 0.018, min_w_in)
  h_in <- if (h_explicit) base_h else max(base_h, base_h + max(0, n_groups - 5L) * 0.10 + max(0, max_group_chars - 14L) * 0.012, min_h_in)
  if (w_explicit && w_in < min_w_in - 1e-6) {
    stop(sprintf("Explicit width_in %.2f is too small; minimum width_in %.2f is required for marginal plots and stat card", w_in, min_w_in))
  }
  if (h_explicit && h_in < min_h_in - 1e-6) {
    stop(sprintf("Explicit height_in %.2f is too small; minimum height_in %.2f is required for marginal plots and stat card", h_in, min_h_in))
  }
  col2_ratio <- max(1, 4 * col2_min_w / max(3.6, w_in - left_in - col2_min_w - 0.25))
  top_ratio <- max(1, 4 * top_min_h / max(3.6, h_in - bottom_in - top_min_h - 0.25))
  combined <- p_top + p_stat + p_main + p_right +
    patchwork::plot_layout(
      ncol = 2,
      nrow = 2,
      widths = c(4, col2_ratio),
      heights = c(top_ratio, 4)
    )
}
draw_fn <- function() print(combined)

render_with_device(
  function(path) grDevices::png(path, width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white"),
  file.path(out_dir, "figure.png"), draw_fn
)
render_with_device(
  function(path) grDevices::cairo_pdf(path, width = w_in, height = h_in, bg = "white"),
  file.path(out_dir, "figure.pdf"), draw_fn
)
render_with_device(
  function(path) svglite::svglite(path, width = w_in, height = h_in, bg = "white"),
  file.path(out_dir, "figure.svg"), draw_fn
)
