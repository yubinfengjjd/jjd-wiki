#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(jsonlite)
  library(ggplot2)
  library(patchwork)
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
if (!is.null(style_arg) && nzchar(style_arg)) {
  ov <- jsonlite::fromJSON(style_arg, simplifyVector = FALSE)
  for (nm in names(ov)) if (is.null(ov[[nm]])) style[nm] <- list(NULL) else style[[nm]] <- ov[[nm]]
}
st <- function(nm, default = NULL) {
  x <- style[[nm]]
  if (is.null(x) || length(x) == 0L) default else x
}
stv <- function(nm, default) as.vector(unlist(st(nm, default), use.names = FALSE))

um <- function(x) gsub("-", "\u2212", format(x, trim = TRUE, scientific = FALSE, digits = 4))
wrap_token <- function(x, width = 24) {
  width <- max(8L, as.integer(width))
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
max_lines <- function(x) max(vapply(strsplit(as.character(x), "\n", fixed = TRUE), length, integer(1L)))
measure_text_in <- function(texts, fontsize = 7.65, fontface = "italic") {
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
valid_color <- function(x) {
  if (length(x) != 1L || is.na(x) || !nzchar(x)) return(FALSE)
  !inherits(try(grDevices::col2rgb(x), silent = TRUE), "try-error")
}
luminance01 <- function(x) {
  rgb <- grDevices::col2rgb(x)[, 1L] / 255
  as.numeric(0.299 * rgb[1L] + 0.587 * rgb[2L] + 0.114 * rgb[3L])
}

tab <- spec$tables[[1L]]
table_name <- if (!is.null(tab$filename)) tab$filename else paste0(tab$interface, ".csv")
path <- file.path(data_dir, table_name)
if (!file.exists(path)) stop("Missing input table: ", path)

df <- rwiki_read_table(path, required_cols = c("gene_name", "module", "kME"), char_cols = c("gene_name", "module"))
if (anyDuplicated(paste(df$module, df$gene_name, sep = "\r"))) stop("gene_name must be unique within module")
df$kME <- rwiki_check_finite_range(df$kME, "kME", min = -1, max = 1)
if ("assigned" %in% names(df)) {
  assigned_raw <- df$assigned
  assigned <- if (is.logical(assigned_raw)) assigned_raw else tolower(as.character(assigned_raw)) %in% c("true", "t", "1", "yes")
} else assigned <- rep(TRUE, nrow(df))
grey_or_unassigned <- tolower(df$module) == "grey" | !assigned
exclude_grey <- isTRUE(st("exclude_grey", TRUE))
if (exclude_grey) df <- df[!grey_or_unassigned, , drop = FALSE]
if (!nrow(df)) stop("no assigned non-grey module rows remain")

requested <- as.character(stv("modules", character()))
if (length(requested)) {
  missing <- setdiff(requested, unique(df$module))
  if (length(missing)) stop("style.modules absent from table: ", paste(missing, collapse = ", "))
  modules <- requested
  df <- df[df$module %in% modules, , drop = FALSE]
} else {
  counts <- sort(table(df$module), decreasing = TRUE)
  modules <- names(counts)[seq_len(min(length(counts), as.integer(st("top_modules", 10))))]
}
df$module <- factor(df$module, levels = modules)

fallback <- c("#0072B2", "#E69F00", "#009E73", "#D55E00", "#CC79A7", "#56B4E9", "#F0E442", "#999999", "#1F78B4", "#984EA3")
module_color <- setNames(rep(NA_character_, length(modules)), modules)
for (i in seq_along(modules)) {
  mod <- modules[i]
  raw <- mod
  if ("module_color" %in% names(df)) {
    vals <- unique(as.character(df$module_color[which(as.character(df$module) == mod)]))
    vals <- vals[nzchar(vals) & !is.na(vals)]
    if (length(vals)) raw <- vals[1L]
  }
  module_color[i] <- if (valid_color(raw)) raw else fallback[((i - 1L) %% length(fallback)) + 1L]
}

n_hubs <- as.integer(st("n_hubs", 10))
if (is.na(n_hubs) || n_hubs < 1) stop("n_hubs must be a positive integer")
ncol_grid <- as.integer(st("ncol", 5))
if (is.na(ncol_grid) || ncol_grid < 1) stop("ncol must be a positive integer")
gene_wrap <- as.numeric(st("gene_wrap", 16))
module_wrap <- as.numeric(st("module_wrap", 16))
gene_text_size <- 2.65
gene_pt <- gene_text_size * ggplot2::.pt

mod_data <- lapply(modules, function(mod) {
  sub <- df[which(as.character(df$module) == mod), , drop = FALSE]
  sub <- sub[order(sub$kME, sub$gene_name), , drop = FALSE]
  sub$x <- seq_len(nrow(sub))
  min_rank <- rank(-sub$kME, ties.method = "min")
  hubs <- sub[min_rank <= n_hubs, , drop = FALSE]
  hubs$min_rank <- min_rank[min_rank <= n_hubs]
  hubs <- hubs[order(hubs$min_rank, hubs$gene_name), , drop = FALSE]
  hub_label <- wrap_token(hubs$gene_name, gene_wrap)
  line_counts <- vapply(strsplit(hub_label, "\n", fixed = TRUE), length, integer(1L))
  list(mod = mod, sub = sub, hubs = hubs, hub_label = hub_label, line_counts = line_counts,
       title = wrap_token(mod, module_wrap))
})

all_hub_labels <- unlist(lapply(mod_data, `[[`, "hub_label"), use.names = FALSE)
max_gene_in <- measure_text_in(all_hub_labels, fontsize = gene_pt, fontface = "italic")
max_title_in <- measure_text_in(vapply(mod_data, `[[`, character(1L), "title"), fontsize = 9.2, fontface = "bold")
max_title_lines <- max(vapply(mod_data, function(m) max_lines(m$title), integer(1L)))
max_hub_lines_sum <- max(vapply(mod_data, function(m) sum(m$line_counts), integer(1L)))

right_in <- max(0.95, max_gene_in + 0.26)
left_in <- max(1.42, right_in * 1.35, max_title_in + 0.55)
w_ratio <- c(left_in, right_in)

make_cell <- function(md) {
  sub <- md$sub; hubs <- md$hubs; hub_label <- md$hub_label; lc <- md$line_counts
  fill <- unname(module_color[md$mod])
  border <- if (luminance01(fill) > 0.90) "#4D4D4D" else fill
  ymin <- min(0, min(sub$kME))
  ymax <- max(0.05, max(sub$kME) * 1.04)
  left <- ggplot(sub, aes(x, kME)) +
    geom_col(fill = fill, color = border, linewidth = 0.18, width = 1) +
    scale_y_continuous(labels = um, limits = c(ymin, ymax), expand = expansion(mult = c(0, 0.03))) +
    labs(title = md$title, x = NULL, y = "kME") +
    theme_classic(base_size = 9) +
    theme(
      axis.line.x = element_blank(), axis.text.x = element_blank(), axis.ticks.x = element_blank(),
      axis.line.y = element_line(color = "black", linewidth = 0.55), axis.ticks.y = element_line(color = "black"),
      plot.title = element_text(face = "bold", hjust = 0.5, size = 9.2, lineheight = 0.92),
      plot.margin = margin(3, 2, 2, 4)
    )
  gap <- 0.35
  heights <- lc + gap
  total_h <- sum(heights)
  y_pos <- total_h - (cumsum(heights) - heights / 2)
  hd <- data.frame(x = 0, y = y_pos, label = hub_label)
  right <- ggplot(hd, aes(x, y, label = label)) +
    geom_text(fontface = "italic", size = gene_text_size, lineheight = 0.88, hjust = 0.5) +
    scale_x_continuous(limits = c(-1, 1), expand = c(0, 0)) +
    scale_y_continuous(limits = c(0, total_h), expand = c(0, 0)) +
    coord_cartesian(clip = "off") +
    theme_void(base_size = 9) +
    theme(plot.margin = margin(8, 4, 4, 2))
  (left | right) + plot_layout(widths = w_ratio)
}

cells <- lapply(mod_data, make_cell)
fig <- wrap_plots(cells, ncol = ncol_grid)
rows <- ceiling(length(cells) / ncol_grid)
width_in <- max(as.numeric(st("width_in", 12.0)), ncol_grid * (left_in + right_in + 0.16))
height_in <- as.numeric(st("height_in", max(3.4, 2.75 * rows + 0.35 * (max_title_lines - 1))))
height_in <- max(height_in, rows * (1.85 + 0.185 * max_hub_lines_sum) + 0.32 * (max_title_lines - 1))
dpi <- as.numeric(st("dpi", 300))
save_all(fig, out_dir, width_in, height_in, dpi)
