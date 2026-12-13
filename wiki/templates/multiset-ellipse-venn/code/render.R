#!/usr/bin/env Rscript
# Template: multiset-ellipse-venn (Iron Law 7/8 Gold)
# Interface: render-cell-membership.csv (complete precomputed entity-by-set membership table)

suppressPackageStartupMessages({
  library(ggplot2)
  library(ggVennDiagram)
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
num_style <- function(name, default, lo = NULL, hi = NULL) {
  v <- suppressWarnings(as.numeric(style_scalar(name, default))[1])
  if (!is.finite(v)) stop("style$", name, " must be a finite number")
  if (!is.null(lo) && v < lo) stop("style$", name, " must be at least ", lo)
  if (!is.null(hi) && v > hi) stop("style$", name, " must be at most ", hi)
  v
}

read_input_csv <- function(path) {
  if (!file.exists(path)) stop("Missing input table: ", basename(path))
  header_line <- readLines(path, n = 1L, warn = FALSE, encoding = "UTF-8")
  if (length(header_line) == 0L || !nzchar(header_line)) stop("Input CSV has no header: ", basename(path))
  header_probe <- utils::read.csv(text = header_line, check.names = FALSE, stringsAsFactors = FALSE,
                                  colClasses = "character", na.strings = character())
  raw_names <- trimws(names(header_probe))
  if (any(!nzchar(raw_names))) stop("Input CSV contains empty column names")
  if (anyDuplicated(raw_names) > 0L) {
    dup <- unique(raw_names[duplicated(raw_names)])
    stop("Duplicate column names detected in input CSV: ", paste(dup, collapse = ", "))
  }
  utils::read.csv(path, check.names = FALSE, stringsAsFactors = FALSE,
                  colClasses = "character", na.strings = "")
}

render_with_device <- function(open_device, path, draw_fn) {
  open_device(path)
  tryCatch(draw_fn(), finally = grDevices::dev.off())
  invisible(TRUE)
}

hard_wrap <- function(line, width) {
  if (nchar(line, type = "chars") <= width) return(line)
  chars <- strsplit(line, "", fixed = TRUE)[[1]]
  starts <- seq(1L, length(chars), by = width)
  vapply(starts, function(i) paste(chars[i:min(length(chars), i + width - 1L)], collapse = ""), character(1))
}
wrap_label <- function(s, width) {
  prep <- gsub("([_/-])", "\\1 ", s)
  first <- strwrap(prep, width = width)
  if (length(first) == 0L) return("")
  first <- gsub("([_/-]) ", "\\1", first)
  hard <- unlist(lapply(first, hard_wrap, width = width), use.names = FALSE)
  paste(hard, collapse = "\n")
}
text_lines <- function(s) strsplit(s, "\n", fixed = TRUE)[[1]]

csv_path <- file.path(data_dir, "render-cell-membership.csv")
table <- read_input_csv(csv_path)
required <- c("cell", "set", "member")
missing_cols <- setdiff(required, colnames(table))
if (length(missing_cols) > 0L) stop("Missing required columns: ", paste(missing_cols, collapse = ", "))
if (nrow(table) == 0L) stop("render-cell-membership.csv must contain at least one data row")

table$cell <- trimws(as.character(table$cell))
table$set <- trimws(as.character(table$set))
table$member <- trimws(as.character(table$member))
if (any(is.na(table$cell) | !nzchar(table$cell))) stop("cell labels must be non-empty")
if (any(is.na(table$set) | !nzchar(table$set))) stop("set labels must be non-empty")
if (any(is.na(table$member) | !table$member %in% c("0", "1"))) stop("member must contain only binary 0/1 values")
if (anyDuplicated(table[c("cell", "set")]) > 0L) stop("Expected exactly one row for every entity and set combination")

sets <- unique(table$set)
entities <- unique(table$cell)
if (!length(sets) %in% 2:4) stop("Expected 2 to 4 named sets")
if (nrow(table) != length(sets) * length(entities)) {
  stop("Expected a complete Cartesian product: one row for every entity and set combination")
}
members <- stats::setNames(lapply(sets, function(label) {
  sort(unique(table$cell[table$set == label & table$member == "1"]))
}), sets)
if (any(lengths(members) == 0L)) stop("Each set must contain at least one member entity")

default_pal_by_n <- list(
  `2` = c("#E64B35", "#0099B4"),
  `3` = c("#F39B7F", "#E64B35", "#0099B4"),
  `4` = c("#E64B35", "#0099B4", "#0099B4", "#F39B7F")
)
default_alpha_by_n <- list(
  `2` = c(0.48, 0.48),
  `3` = c(0.48, 0.48, 0.48),
  `4` = c(0.48, 0.48, 0.424, 0.48)
)
default_order_by_n <- list(
  `2` = c(1L, 2L),
  `3` = c(1L, 2L, 3L),
  `4` = c(4L, 1L, 3L, 2L)
)
n_sets_key <- as.character(length(sets))
palette <- if ("set_palette" %in% user_style_keys) {
  style_vector("set_palette", default_pal_by_n[[n_sets_key]])
} else {
  default_pal_by_n[[n_sets_key]]
}
if (length(palette) < length(sets)) stop("style$set_palette must provide at least one color per set")
palette <- palette[seq_along(sets)]
bad_color <- vapply(palette, function(z) inherits(try(grDevices::col2rgb(z), silent = TRUE), "try-error"), logical(1))
if (any(bad_color)) stop("style$set_palette contains invalid colors: ", paste(palette[bad_color], collapse = ", "))

if ("fill_alpha" %in% user_style_keys && !("set_alphas" %in% user_style_keys)) {
  fa <- num_style("fill_alpha", 0.48, lo = 0, hi = 1)
  set_alphas <- rep(fa, length(sets))
} else if ("set_alphas" %in% user_style_keys) {
  raw_a <- style[["set_alphas"]]
  set_alphas <- suppressWarnings(as.numeric(unlist(raw_a, recursive = FALSE, use.names = FALSE)))
  if (length(set_alphas) < length(sets) || any(!is.finite(set_alphas)) || any(set_alphas < 0 | set_alphas > 1)) {
    stop("style$set_alphas must provide finite values in [0, 1] for each set")
  }
  set_alphas <- set_alphas[seq_along(sets)]
} else {
  set_alphas <- default_alpha_by_n[[n_sets_key]]
}

raw_ord <- style[["layer_order"]]
if (is.null(raw_ord) || length(raw_ord) == 0L || !("layer_order" %in% user_style_keys)) {
  layer_order <- default_order_by_n[[n_sets_key]]
} else {
  layer_order <- suppressWarnings(as.integer(unlist(raw_ord, recursive = FALSE, use.names = FALSE)))
  if (length(layer_order) != length(sets) || !setequal(layer_order, seq_along(sets))) {
    stop("style$layer_order must be a permutation of 1..length(sets)")
  }
}

edge_linewidth <- num_style("edge_linewidth", 1.15, lo = 0.1)
font_family <- as.character(style_scalar("font_family", "serif"))
count_size <- num_style("count_size", 4.4, lo = 1)
set_size <- num_style("set_size", 4.5, lo = 1)
label_wrap_width <- num_style("label_wrap_width", 16, lo = 12, hi = 30)
dpi <- num_style("dpi", 300, lo = 50)
base_width <- num_style("width_in", 6.2, lo = 0.5)
base_height <- num_style("height_in", 5.4, lo = 0.5)

shape_id <- c("201", "301f", "401f")[length(sets) - 1L]
venn <- ggVennDiagram::Venn(members)
pd <- ggVennDiagram::process_data(venn, shape_id = shape_id)
edge_df <- as.data.frame(ggVennDiagram::venn_setedge(pd), stringsAsFactors = FALSE)
region_df <- as.data.frame(ggVennDiagram::venn_regionlabel(pd), stringsAsFactors = FALSE)
set_meta <- as.data.frame(ggVennDiagram::venn_setlabel(pd), stringsAsFactors = FALSE)
if (!all(c("id", "X", "Y") %in% colnames(edge_df)) || !all(c("id", "X", "Y", "count") %in% colnames(region_df))) {
  stop("ggVennDiagram geometry did not provide the required edge and region coordinates")
}
edge_df$id <- as.character(edge_df$id)
set_meta$id <- as.character(set_meta$id)
set_names_by_id <- stats::setNames(as.character(set_meta$name), set_meta$id)
edge_df$set_name <- factor(unname(set_names_by_id[edge_df$id]), levels = sets)

shape_xr <- range(edge_df$X, finite = TRUE)
shape_yr <- range(edge_df$Y, finite = TRUE)
span_x <- diff(shape_xr)
span_y <- diff(shape_yr)
if (!is.finite(span_x) || !is.finite(span_y) || span_x <= 0 || span_y <= 0) {
  stop("ggVennDiagram geometry has a degenerate coordinate bounding box")
}

bbox_by_id <- lapply(split(edge_df, edge_df$id), function(z) {
  list(
    minx = min(z$X), maxx = max(z$X), miny = min(z$Y), maxy = max(z$Y),
    apex_x = z$X[which.max(z$Y)][1], bottom_x = z$X[which.min(z$Y)][1]
  )
})
ids <- as.character(set_meta$id)
if (length(ids) != length(sets) || any(!ids %in% names(bbox_by_id))) stop("Venn set geometry identifiers are inconsistent")

anchors <- vector("list", length(sets))
names(anchors) <- ids
if (length(sets) == 4L) {
  anchors[[ids[1]]] <- list(x = min(bbox_by_id[[ids[1]]]$apex_x, bbox_by_id[[ids[2]]]$minx - 0.022 * span_x),
                            y = bbox_by_id[[ids[1]]]$maxy + 0.025 * span_y,
                            hjust = 1.00, vjust = 0.00)
  anchors[[ids[2]]] <- list(x = bbox_by_id[[ids[2]]]$apex_x + 0.035 * span_x,
                            y = bbox_by_id[[ids[2]]]$maxy + 0.032 * span_y,
                            hjust = 0.58, vjust = 0.00)
  anchors[[ids[3]]] <- list(x = bbox_by_id[[ids[3]]]$apex_x - 0.015 * span_x,
                            y = max(bbox_by_id[[ids[2]]]$maxy, bbox_by_id[[ids[3]]]$maxy) + 0.032 * span_y,
                            hjust = 0.42, vjust = 0.00)
  anchors[[ids[4]]] <- list(x = max(bbox_by_id[[ids[4]]]$apex_x, bbox_by_id[[ids[3]]]$maxx + 0.022 * span_x),
                            y = bbox_by_id[[ids[4]]]$maxy + 0.025 * span_y,
                            hjust = 0.00, vjust = 0.00)
} else if (length(sets) == 3L) {
  centers_x <- vapply(ids, function(z) mean(c(bbox_by_id[[z]]$minx, bbox_by_id[[z]]$maxx)), numeric(1))
  top_ids <- ids[order(vapply(ids, function(z) bbox_by_id[[z]]$maxy, numeric(1)), decreasing = TRUE)][1:2]
  bottom_id <- setdiff(ids, top_ids)[1]
  left_id <- top_ids[which.min(centers_x[top_ids])]
  right_id <- setdiff(top_ids, left_id)[1]
  anchors[[left_id]] <- list(x = bbox_by_id[[left_id]]$minx,
                             y = bbox_by_id[[left_id]]$maxy + 0.04 * span_y,
                             hjust = 0.5, vjust = 0)
  anchors[[right_id]] <- list(x = bbox_by_id[[right_id]]$maxx,
                              y = bbox_by_id[[right_id]]$maxy + 0.04 * span_y,
                              hjust = 0.5, vjust = 0)
  anchors[[bottom_id]] <- list(x = mean(c(bbox_by_id[[bottom_id]]$minx, bbox_by_id[[bottom_id]]$maxx)),
                               y = bbox_by_id[[bottom_id]]$miny - 0.04 * span_y,
                               hjust = 0.5, vjust = 1)
} else {
  centers_x <- vapply(ids, function(z) mean(c(bbox_by_id[[z]]$minx, bbox_by_id[[z]]$maxx)), numeric(1))
  left_id <- ids[which.min(centers_x)]
  right_id <- ids[which.max(centers_x)]
  anchors[[left_id]] <- list(x = mean(c(bbox_by_id[[left_id]]$minx, bbox_by_id[[left_id]]$maxx)),
                             y = bbox_by_id[[left_id]]$maxy + 0.04 * span_y,
                             hjust = 0.5, vjust = 0)
  anchors[[right_id]] <- list(x = mean(c(bbox_by_id[[right_id]]$minx, bbox_by_id[[right_id]]$maxx)),
                              y = bbox_by_id[[right_id]]$maxy + 0.04 * span_y,
                              hjust = 0.5, vjust = 0)
}

raw_set_names <- unname(set_names_by_id[ids])
wrapped <- vapply(raw_set_names, wrap_label, character(1), width = as.integer(label_wrap_width))
set_pt <- set_size / 0.3527777778
measure_line_width_in <- function(line, pt) {
  codes <- utf8ToInt(line)
  chars <- vapply(codes, function(cp) intToUtf8(cp), character(1), USE.NAMES = FALSE)
  n <- length(chars)
  if (n == 0L) return(0.1)
  weights <- rep(0.65, n)
  weights[chars %in% c(" ", "\t")] <- 0.25
  weights[chars %in% c(".", ",", ";", ":", "'", "`", "-", "_", "(", ")", "[", "]", "/", "\\", "+", "=", "<", ">")] <- 0.38
  weights[grepl("^[0-9]$", chars)] <- 0.62
  weights[grepl("^[a-z]$", chars)] <- 0.50
  weights[chars %in% c("f", "i", "j", "l", "r", "t", "I", "1")] <- 0.36
  weights[chars %in% c("m", "w")] <- 0.85
  weights[grepl("^[A-Z]$", chars)] <- 0.75
  weights[chars %in% c("M", "W")] <- 0.95
  weights[utf8ToInt(line) >= 0x2E80] <- 1.00
  width_em <- max(0.60 * nchar(line, type = "chars"), sum(weights))
  width_em * pt / 72
}
label_metrics <- lapply(wrapped, function(s) {
  lines <- text_lines(s)
  widths <- vapply(lines, measure_line_width_in, numeric(1), pt = set_pt)
  list(
    width_in = max(0.1, max(widths)),
    height_in = max(0.12, length(lines) * (set_pt * 1.25 / 72))
  )
})

# Convert inches to data units so 4-ellipse union spans ~70-78% of canvas width
# (matching source VNN.PDF's 80.5% fill while keeping labels strictly outside outlines).
scale_units_per_in <- max(span_x / 4.4, span_y / 3.35)
physical_boxes <- function(scale, cur_anchors) {
  lapply(seq_along(ids), function(i) {
    a <- cur_anchors[[ids[i]]]
    m <- label_metrics[[i]]
    px <- a$x / scale
    py <- a$y / scale
    data.frame(
      xmin = px - a$hjust * m$width_in,
      xmax = px + (1 - a$hjust) * m$width_in,
      ymin = py - a$vjust * m$height_in,
      ymax = py + (1 - a$vjust) * m$height_in
    )
  })
}
overlap_pairs <- function(boxes, gap_x = 0.09, gap_y = 0.04) {
  bad <- 0L
  if (length(boxes) < 2L) return(0L)
  for (i in seq_len(length(boxes) - 1L)) for (j in (i + 1L):length(boxes)) {
    x_overlap <- boxes[[i]]$xmin < boxes[[j]]$xmax + gap_x && boxes[[j]]$xmin < boxes[[i]]$xmax + gap_x
    y_overlap <- boxes[[i]]$ymin < boxes[[j]]$ymax + gap_y && boxes[[j]]$ymin < boxes[[i]]$ymax + gap_y
    if (x_overlap && y_overlap) bad <- bad + 1L
  }
  bad
}
for (iter in seq_len(40L)) {
  if (overlap_pairs(physical_boxes(scale_units_per_in, anchors)) == 0L) break
  if (length(sets) == 4L && iter <= 12L) {
    anchors[[ids[2]]]$y <- anchors[[ids[2]]]$y + 0.020 * span_y
    anchors[[ids[3]]]$y <- anchors[[ids[3]]]$y + 0.020 * span_y
    anchors[[ids[1]]]$x <- anchors[[ids[1]]]$x - 0.015 * span_x
    anchors[[ids[4]]]$x <- anchors[[ids[4]]]$x + 0.015 * span_x
  } else {
    scale_units_per_in <- scale_units_per_in * 0.92
  }
}

label_df <- do.call(rbind, lapply(seq_along(ids), function(i) {
  a <- anchors[[ids[i]]]
  m <- label_metrics[[i]]
  data.frame(
    id = ids[i], label = wrapped[i], x = a$x, y = a$y,
    hjust = a$hjust, vjust = a$vjust,
    w_data = m$width_in * scale_units_per_in,
    h_data = m$height_in * scale_units_per_in,
    stringsAsFactors = FALSE
  )
}))
label_df$xmin <- label_df$x - label_df$hjust * label_df$w_data
label_df$xmax <- label_df$x + (1 - label_df$hjust) * label_df$w_data
label_df$ymin <- label_df$y - label_df$vjust * label_df$h_data
label_df$ymax <- label_df$y + (1 - label_df$vjust) * label_df$h_data

pad_data <- 0.045 * scale_units_per_in
x_lim <- c(min(shape_xr[1], label_df$xmin) - pad_data, max(shape_xr[2], label_df$xmax) + pad_data)
y_lim <- c(min(shape_yr[1], label_df$ymin) - pad_data, max(shape_yr[2], label_df$ymax) + pad_data)
margin_in <- 4 / 72
min_w_in <- diff(x_lim) / scale_units_per_in + 2 * margin_in
min_h_in <- diff(y_lim) / scale_units_per_in + 2 * margin_in

width_explicit <- "width_in" %in% user_style_keys
height_explicit <- "height_in" %in% user_style_keys
width_in <- if (width_explicit) base_width else max(base_width, min_w_in)
height_in <- if (height_explicit) base_height else max(base_height, min_h_in)
if (width_explicit && width_in < min_w_in - 1e-6) {
  stop(sprintf("Explicit width_in %.3f is too small; minimum width_in %.3f is required for the wrapped set labels", width_in, min_w_in))
}
if (height_explicit && height_in < min_h_in - 1e-6) {
  stop(sprintf("Explicit height_in %.3f is too small; minimum height_in %.3f is required for the wrapped set labels", height_in, min_h_in))
}

region_df$count_label <- as.character(as.integer(region_df$count))
plot <- ggplot2::ggplot()
for (k in layer_order) {
  sub_edge <- edge_df[edge_df$id == ids[k], , drop = FALSE]
  plot <- plot + ggplot2::geom_polygon(
    data = sub_edge,
    ggplot2::aes(x = X, y = Y, group = id),
    fill = palette[k], alpha = set_alphas[k], color = NA
  )
}
for (k in layer_order) {
  sub_edge <- edge_df[edge_df$id == ids[k], , drop = FALSE]
  plot <- plot + ggplot2::geom_polygon(
    data = sub_edge,
    ggplot2::aes(x = X, y = Y, group = id),
    fill = NA, color = "#000000", linewidth = edge_linewidth
  )
}
plot <- plot +
  ggplot2::geom_text(
    data = region_df,
    ggplot2::aes(x = X, y = Y, label = count_label),
    family = font_family, size = count_size, color = "#000000"
  ) +
  ggplot2::geom_text(
    data = label_df,
    ggplot2::aes(x = x, y = y, label = label, hjust = hjust, vjust = vjust),
    family = font_family, size = set_size, color = "#000000", lineheight = 0.92
  ) +
  ggplot2::coord_fixed(ratio = 1, xlim = x_lim, ylim = y_lim, expand = FALSE, clip = "on") +
  ggplot2::theme_void() +
  ggplot2::theme(
    plot.background = ggplot2::element_rect(fill = "#FFFFFF", color = NA),
    panel.background = ggplot2::element_rect(fill = "#FFFFFF", color = NA),
    plot.margin = ggplot2::margin(4, 4, 4, 4, unit = "pt")
  )

dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
for (format in c("png", "pdf", "svg")) {
  path <- file.path(out_dir, paste0("figure.", format))
  device <- switch(format,
    png = function(p) grDevices::png(p, width = width_in, height = height_in, units = "in", res = dpi, bg = "white"),
    pdf = function(p) grDevices::cairo_pdf(p, width = width_in, height = height_in, bg = "white"),
    svg = function(p) grDevices::svg(p, width = width_in, height = height_in, bg = "white")
  )
  render_with_device(device, path, function() print(plot))
}
