#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(jsonlite)
  library(ggplot2)
  library(shapviz)
})

args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(name, default = NULL) {
  i <- match(name, args)
  if (is.na(i) || i >= length(args)) default else args[i + 1L]
}
script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
if (!length(script_arg)) stop("Unable to resolve template root from --file= argument.")
tpl_root <- dirname(dirname(normalizePath(sub("^--file=", "", script_arg[1L]), winslash = "/", mustWork = TRUE)))
source(file.path(tpl_root, "code", "rwiki_table.R"))

data_dir <- get_arg("--data")
out_dir <- get_arg("--out")
style_arg <- get_arg("--style")
if (is.null(data_dir) || is.null(out_dir)) stop("Usage: Rscript code/render.R --data <dir> --out <dir> [--style <json>]")

spec <- jsonlite::fromJSON(file.path(tpl_root, "spec.json"), simplifyVector = FALSE)
style <- if (is.null(spec$style)) list() else spec$style
explicit_null_keys <- character()
if (!is.null(style_arg) && nzchar(style_arg)) {
  ov <- jsonlite::fromJSON(style_arg, simplifyVector = FALSE)
  for (nm in names(ov)) {
    if (is.null(ov[[nm]])) {
      style[nm] <- list(NULL)
      explicit_null_keys <- union(explicit_null_keys, nm)
    } else {
      style[[nm]] <- ov[[nm]]
      explicit_null_keys <- setdiff(explicit_null_keys, nm)
    }
  }
}
st <- function(nm, default = NULL) {
  x <- style[[nm]]
  if (is.null(x) || length(x) == 0L) default else x
}

um <- function(x) gsub("-", "\u2212", format(x, trim = TRUE, scientific = FALSE, digits = 4))
wrap_token <- function(x, width = 26) {
  width <- max(10L, as.integer(width))
  vapply(as.character(x), function(s) {
    if (is.na(s) || nchar(s, type = "chars") <= width) return(s)
    parts <- unlist(strsplit(s, "(?<=[ _/\\-])", perl = TRUE), use.names = FALSE)
    parts <- parts[nzchar(parts)]
    parts <- unlist(lapply(parts, function(z) {
      n <- nchar(z, type = "chars")
      if (n <= width) return(z)
      at <- seq(1L, n, by = width)
      substring(z, at, pmin(at + width - 1L, n))
    }), use.names = FALSE)
    lines <- character(); cur <- ""
    for (z in parts) {
      cand <- if (nzchar(cur)) paste0(cur, z) else z
      if (nchar(cand, type = "chars") <= width) cur <- cand else {
        if (nzchar(cur)) lines <- c(lines, cur)
        cur <- sub("^\\s+", "", z)
      }
    }
    if (nzchar(cur)) lines <- c(lines, cur)
    paste(lines, collapse = "\n")
  }, character(1L))
}
line_count <- function(x) length(unlist(strsplit(as.character(x), "\n", fixed = TRUE)))
measure_text_in <- function(texts, fontsize = 11, fontface = "plain") {
  segs <- unlist(strsplit(as.character(texts), "\n", fixed = TRUE), use.names = FALSE)
  segs <- segs[nzchar(segs)]
  if (!length(segs)) return(0)
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off(), add = TRUE)
  max(vapply(segs, function(s) {
    grid::convertWidth(grid::grobWidth(grid::textGrob(s, gp = grid::gpar(fontsize = fontsize, fontface = fontface))), "in", valueOnly = TRUE)
  }, numeric(1L)))
}
save_all <- function(p, out, width, height, dpi) {
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  grDevices::png(file.path(out, "figure.png"), width = width, height = height, units = "in", res = dpi, bg = "white")
  print(p); grDevices::dev.off()
  grDevices::cairo_pdf(file.path(out, "figure.pdf"), width = width, height = height, bg = "white")
  print(p); grDevices::dev.off()
  grDevices::svg(file.path(out, "figure.svg"), width = width, height = height, bg = "white")
  print(p); grDevices::dev.off()
}

tab <- spec$tables[[1L]]
table_name <- if (!is.null(tab$filename)) tab$filename else paste0(tab$interface, ".csv")
path <- file.path(data_dir, table_name)
if (!file.exists(path)) stop("Missing input table: ", path)

df <- rwiki_read_table(path, required_cols = c("row_id", "feature", "feature_value", "shap_value"),
                       char_cols = c("row_id", "feature"))
df$feature_value <- rwiki_check_finite_range(df$feature_value, "feature_value")
df$shap_value <- rwiki_check_finite_range(df$shap_value, "shap_value")
if (anyDuplicated(paste(df$row_id, df$feature, sep = "\r"))) {
  stop("Duplicate (row_id, feature) pairs found in dependence table")
}

rows <- unique(df$row_id)
feats <- unique(df$feature)
S <- matrix(NA_real_, nrow = length(rows), ncol = length(feats), dimnames = list(rows, feats))
X <- matrix(NA_real_, nrow = length(rows), ncol = length(feats), dimnames = list(rows, feats))
ri <- match(df$row_id, rows)
ci <- match(df$feature, feats)
S[cbind(ri, ci)] <- df$shap_value
X[cbind(ri, ci)] <- df$feature_value
if (anyNA(S) || anyNA(X)) stop("Incomplete (row_id, feature) matrix: every sample must report all features")

sv <- shapviz::shapviz(S, X = as.data.frame(X, check.names = FALSE), baseline = 0)

feat <- st("feature", NULL)
if (is.null(feat)) {
  mean_abs <- colMeans(abs(S))
  feat <- feats[which.max(mean_abs)]
} else {
  feat <- as.character(feat)[1L]
  if (!feat %in% feats) stop("style.feature not found in table: ", feat)
}

# Distinguish omitted color_var ("auto") vs explicit null / "none"
if ("color_var" %in% explicit_null_keys) {
  color_var <- NULL
} else if ("color_var" %in% names(style)) {
  color_var <- style[["color_var"]]
} else {
  color_var <- "auto"
}

if (length(feats) <= 1L || is.null(color_var) || length(color_var) == 0L) {
  color_var <- NULL
} else {
  color_var <- as.character(color_var)[1L]
  if (tolower(color_var) == "none") {
    color_var <- NULL
  } else if (color_var != "auto" && !color_var %in% feats) {
    stop("style.color_var not found in table: ", color_var)
  }
}

jitter_w <- st("jitter_width", NULL)
if (!is.null(jitter_w)) jitter_w <- as.numeric(jitter_w)
viridis_args <- list(begin = 0.25, end = 0.85, option = "inferno")

p <- shapviz::sv_dependence(
  object = sv, v = feat, color_var = color_var,
  color = "#3B528B", viridis_args = viridis_args,
  jitter_width = jitter_w,
  size = as.numeric(st("point_size", 1.5)),
  alpha = as.numeric(st("point_alpha", 1.0)),
  seed = 385L
)

extra_cols <- setdiff(names(p$data), c("shap", feat))
actual_cvar <- if (length(extra_cols)) {
  extra_cols[1L]
} else if (!is.null(color_var) && identical(color_var, feat)) {
  feat
} else {
  NULL
}
title_wrap <- as.integer(st("title_wrap", 32L))
x_wrap <- as.integer(st("x_wrap", 34L))
color_wrap <- as.integer(st("color_wrap", 20L))

wrapped_feat_t <- wrap_token(feat, title_wrap)
title_text <- if (line_count(wrapped_feat_t) == 1L && nchar(feat) <= 18L) {
  paste0("SHAP Dependence Plot: ", feat)
} else {
  paste0("SHAP Dependence Plot:\n", wrapped_feat_t)
}
x_label <- wrap_token(feat, x_wrap)
c_label <- if (!is.null(actual_cvar)) wrap_token(actual_cvar, color_wrap) else NULL

if (isTRUE(st("show_zero_line", FALSE))) {
  p <- p + geom_hline(yintercept = 0, linetype = "dashed", color = "grey45", linewidth = 0.45)
}
p <- p +
  suppressMessages(scale_x_continuous(labels = um)) +
  suppressMessages(scale_y_continuous(labels = um)) +
  labs(title = title_text, x = x_label, y = "SHAP value", color = c_label) +
  theme_grey(base_size = 11) +
  theme(
    plot.background = element_rect(fill = "white", color = NA),
    panel.background = element_rect(fill = "#EBEBEB", color = NA),
    panel.grid.major = element_line(color = "white", linewidth = 0.55),
    panel.grid.minor = element_line(color = "white", linewidth = 0.3),
    plot.title = element_text(face = "plain", hjust = 0, size = 13.0, lineheight = 1.08),
    axis.ticks = element_line(color = "#333333"),
    axis.text = element_text(color = "#222222"),
    axis.title.x = element_text(margin = margin(t = 6), lineheight = 1.05),
    legend.title = element_text(size = 9.2, lineheight = 0.98),
    legend.text = element_text(size = 8.4),
    plot.margin = margin(10, 16, 10, 10)
  )

title_w_in <- measure_text_in(title_text, fontsize = 13.0)
x_w_in <- measure_text_in(x_label, fontsize = 11.0)
c_w_in <- if (!is.null(c_label)) measure_text_in(c_label, fontsize = 9.2) else 0
c_lines <- if (!is.null(c_label)) line_count(c_label) else 0L
t_lines <- line_count(title_text)
x_lines <- line_count(x_label)

c_extra <- if (!is.null(c_label)) max(0.75, c_w_in + 0.42) else 0
base_w <- max(6.0, 4.9 + c_extra, title_w_in + 0.9, x_w_in + 1.2 + c_extra)
base_h <- max(5.8, 5.2 + 0.25 * (t_lines - 1L) + 0.22 * (x_lines - 1L) + 0.16 * max(0L, c_lines - 2L))
width_in <- as.numeric(st("width_in", base_w))
height_in <- as.numeric(st("height_in", base_h))
dpi <- as.numeric(st("dpi", 300))
save_all(p, out_dir, width_in, height_in, dpi)
