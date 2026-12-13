#!/usr/bin/env Rscript
# Template: consensus-cdf-curve (Iron Law 7/8 Gold)
# Interface: consensus-cdf-table.csv (precomputed ConsensusClusterPlus empirical CDF curves)

suppressPackageStartupMessages({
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
if (!is.null(style_file) && file.exists(style_file)) {
  ov <- jsonlite::fromJSON(style_file, simplifyVector = FALSE)
  for (k in names(ov)) if (!is.null(ov[[k]])) style[[k]] <- ov[[k]]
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
  if (!file.exists(path)) stop("Missing input table: consensus-cdf-table.csv")
  header_line <- readLines(path, n = 1L, warn = FALSE, encoding = "UTF-8")
  if (length(header_line) == 0L || !nzchar(header_line)) stop("Input CSV has no header")
  header_probe <- utils::read.csv(text = header_line, check.names = FALSE, stringsAsFactors = FALSE, colClasses = "character", na.strings = character())
  raw_names <- trimws(names(header_probe))
  if (any(!nzchar(raw_names))) stop("Input CSV contains empty column names")
  if (anyDuplicated(raw_names) > 0L) {
    dup <- unique(raw_names[duplicated(raw_names)])
    stop("Duplicate column names are not allowed: ", paste(dup, collapse = ", "))
  }
  utils::read.csv(path, check.names = FALSE, stringsAsFactors = FALSE, colClasses = "character", na.strings = character())
}

is_blank <- function(x) is.na(x) | !nzchar(trimws(as.character(x)))
parse_required_numeric <- function(x, col) {
  raw <- trimws(as.character(x))
  if (any(is_blank(raw))) stop(col, " must be non-blank finite numeric values")
  val <- suppressWarnings(as.numeric(raw))
  if (any(is.na(val) | !is.finite(val))) stop(col, " must contain only finite numeric values")
  val
}

csv_path <- file.path(data_dir, "consensus-cdf-table.csv")
df <- read_input_csv(csv_path)
required_cols <- c("k", "consensus_index", "cdf")
missing_cols <- setdiff(required_cols, colnames(df))
if (length(missing_cols) > 0L) stop("Missing required columns: ", paste(missing_cols, collapse = ", "))
if (nrow(df) == 0L) stop("Input table contains zero data rows")

k_num <- parse_required_numeric(df$k, "k")
if (any(k_num < 1 | abs(k_num - round(k_num)) >= 1e-8)) {
  stop("k must be strictly positive integer values; decimals, zero, negative and non-numeric values are not allowed")
}
df$k <- as.integer(round(k_num))
df$consensus_index <- parse_required_numeric(df$consensus_index, "consensus_index")
df$cdf <- parse_required_numeric(df$cdf, "cdf")
if (any(df$consensus_index < 0 | df$consensus_index > 1)) stop("consensus_index must be finite numeric values inside [0, 1]")
if (any(df$cdf < 0 | df$cdf > 1)) stop("cdf must be finite numeric values inside [0, 1]")

delta_values <- NULL
if ("delta_area" %in% colnames(df)) {
  delta_raw <- trimws(as.character(df$delta_area))
  delta_nonblank <- !is_blank(delta_raw)
  delta_num <- rep(NA_real_, length(delta_raw))
  if (any(delta_nonblank)) {
    parsed <- suppressWarnings(as.numeric(delta_raw[delta_nonblank]))
    if (any(is.na(parsed) | !is.finite(parsed))) {
      stop("delta_area must contain only finite numeric values when non-blank")
    }
    delta_num[delta_nonblank] <- parsed
  }
  df$delta_area_numeric <- delta_num
  delta_values <- list(nonblank = delta_nonblank, value = delta_num)
}

k_values <- sort(unique(df$k))
if (length(k_values) == 0L) stop("At least one distinct k value is required")
for (kk in k_values) {
  idx <- which(df$k == kk)
  if (length(idx) < 2L) stop("each k requires at least 2 consensus_index/cdf points to draw a CDF curve")
  xvals <- df$consensus_index[idx]
  if (anyDuplicated(xvals) > 0L) {
    stop("consensus_index values must be unique within each k; duplicate x-grid points are not allowed")
  }
  ord <- order(df$consensus_index[idx])
  idx <- idx[ord]
  cdf_ord <- df$cdf[idx]
  if (any(diff(cdf_ord) < -1e-9)) {
    stop("cdf must be monotonic non-decreasing within each k after sorting by consensus_index")
  }
  if (!is.null(delta_values)) {
    vals <- delta_values$value[idx][delta_values$nonblank[idx]]
    if (length(vals) > 0L && length(unique(round(vals, 12))) > 1L) {
      stop("delta_area conflict within k ", kk, ": each k must have one unique valid delta_area value")
    }
  }
}

delta_by_k <- NULL
if (!is.null(delta_values)) {
  delta_by_k <- vapply(k_values, function(kk) {
    idx <- which(df$k == kk)
    vals <- df$delta_area_numeric[idx][!is.na(df$delta_area_numeric[idx])]
    if (length(vals) == 0L) NA_real_ else vals[1]
  }, numeric(1))
}

show_delta_area <- as_logical(style_scalar("show_delta_area", FALSE), FALSE)
legend_labels <- vapply(seq_along(k_values), function(i) {
  lab <- as.character(k_values[i])
  if (show_delta_area && !is.null(delta_by_k) && is.finite(delta_by_k[i])) {
    lab <- paste0(lab, " (\u0394=", sprintf("%.2f", delta_by_k[i]), ")")
  }
  lab
}, character(1))

n_k <- length(k_values)
default_palette <- c("#E41A1C", "#4DAF4A", "#377EB8", "#984EA3", "#FF7F00", "#A65628", "#F781BF", "#4D4D4D")
pal <- style_vector("palette", default_palette)
if (length(pal) == 0L) stop("style$palette must contain at least one color")
if (n_k > length(pal)) {
  pal <- c(pal, grDevices::hcl.colors(n_k - length(pal), palette = "Dark 3"))
}
line_cols <- pal[seq_len(n_k)]
line_type_redundant <- as_logical(style_scalar("line_type_redundant", FALSE), FALSE)
line_ltys <- if (line_type_redundant) {
  rep(c("solid", "dashed", "dotted", "dotdash", "longdash", "twodash"), length.out = n_k)
} else {
  rep("solid", n_k)
}
base_linewidth <- as.numeric(style_scalar("linewidth", 2.0))
highlight_linewidth <- as.numeric(style_scalar("highlight_linewidth", 3.0))
if (!is.finite(base_linewidth) || base_linewidth <= 0) stop("style$linewidth must be a positive finite number")
if (!is.finite(highlight_linewidth) || highlight_linewidth <= 0) stop("style$highlight_linewidth must be a positive finite number")
highlight_k <- style_scalar("highlight_k", NULL)
highlight_k_num <- if (is.null(highlight_k)) NA_real_ else suppressWarnings(as.numeric(highlight_k))
line_lwds <- rep(base_linewidth, n_k)
if (is.finite(highlight_k_num)) {
  hit <- which(abs(k_values - highlight_k_num) < 1e-8)
  if (length(hit) > 0L) line_lwds[hit[1]] <- highlight_linewidth
}

title_text <- as.character(style_scalar("title", "consensus CDF"))
x_lab <- as.character(style_scalar("x_lab", "consensus index"))
y_lab <- as.character(style_scalar("y_lab", "CDF"))
legend_position <- tolower(as.character(style_scalar("legend_position", "inside")))
if (n_k > 8L && !identical(legend_position, "none")) legend_position <- "right"
w_in <- as.numeric(style_scalar("width_in", 6.0))
h_in <- as.numeric(style_scalar("height_in", 5.0))
dpi_val <- as.integer(style_scalar("dpi", 300))
if (!is.finite(w_in) || w_in <= 0) stop("style$width_in must be a positive finite number")
if (!is.finite(h_in) || h_in <= 0) stop("style$height_in must be a positive finite number")
if (!is.finite(dpi_val) || dpi_val < 72) stop("style$dpi must be a finite integer >= 72")

draw_fn <- function() {
  right_mode <- identical(legend_position, "right")
  right_mar <- if (right_mode) max(6.5, 3.0 + max(nchar(legend_labels)) * 0.35) else 1.2
  graphics::par(family = "serif", mar = c(5, 4.8, 3.8, right_mar), bg = "white")
  graphics::plot(
    NA,
    xlim = c(0, 1),
    ylim = c(0, 1),
    xaxs = "r",
    yaxs = "r",
    axes = FALSE,
    xlab = "",
    ylab = "",
    main = "",
    bty = "n"
  )
  tick_at <- seq(0, 1, by = 0.2)
  tick_labels <- sprintf("%.1f", tick_at)
  graphics::axis(1, at = tick_at, labels = tick_labels, las = 0, col = "black", col.axis = "black")
  graphics::axis(2, at = tick_at, labels = tick_labels, las = 0, col = "black", col.axis = "black")
  graphics::title(main = title_text, xlab = x_lab, ylab = y_lab, cex.main = 1.35, font.main = 2, cex.lab = 1.1)
  graphics::box(lwd = 1.0, col = "black", bty = "o")

  for (i in seq_along(k_values)) {
    sub <- df[df$k == k_values[i], , drop = FALSE]
    sub <- sub[order(sub$consensus_index), , drop = FALSE]
    graphics::lines(
      x = sub$consensus_index,
      y = sub$cdf,
      col = line_cols[i],
      lty = line_ltys[i],
      lwd = base_linewidth,
      lend = "round",
      ljoin = "round"
    )
  }
  if (any(line_lwds != base_linewidth)) {
    for (i in which(line_lwds != base_linewidth)) {
      sub <- df[df$k == k_values[i], , drop = FALSE]
      sub <- sub[order(sub$consensus_index), , drop = FALSE]
      graphics::lines(
        x = sub$consensus_index,
        y = sub$cdf,
        col = line_cols[i],
        lty = line_ltys[i],
        lwd = line_lwds[i],
        lend = "round",
        ljoin = "round"
      )
    }
  }

  if (!identical(legend_position, "none")) {
    if (right_mode) {
      graphics::par(xpd = TRUE)
      graphics::legend(
        x = 1.06,
        y = 0.5,
        legend = legend_labels,
        col = line_cols,
        lty = line_ltys,
        lwd = line_lwds,
        bty = "n",
        title = "K",
        cex = 1.0,
        seg.len = 2.2,
        xjust = 0,
        yjust = 0.5,
        xpd = TRUE
      )
    } else {
      graphics::legend(
        "bottomright",
        legend = legend_labels,
        col = line_cols,
        lty = line_ltys,
        lwd = line_lwds,
        bty = "n",
        title = "K",
        cex = 1.0,
        seg.len = 2.2,
        inset = c(0.02, 0.02)
      )
    }
  }
}

render_with_device(
  function(path) grDevices::png(path, width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white"),
  file.path(out_dir, "figure.png"), draw_fn
)
render_with_device(
  function(path) grDevices::cairo_pdf(path, width = w_in, height = h_in, bg = "white"),
  file.path(out_dir, "figure.pdf"), draw_fn
)
render_with_device(
  function(path) grDevices::svg(path, width = w_in, height = h_in, bg = "white"),
  file.path(out_dir, "figure.svg"), draw_fn
)
