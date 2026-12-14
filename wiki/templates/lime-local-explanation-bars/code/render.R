#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(jsonlite)
  library(ggplot2)
  library(lime)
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
stv <- function(nm, default = NULL) {
  x <- st(nm, default)
  if (is.null(x)) NULL else as.vector(unlist(x, use.names = FALSE))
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
max_line_chars <- function(x) {
  segs <- unlist(strsplit(as.character(x), "\n", fixed = TRUE), use.names = FALSE)
  if (!length(segs)) 0L else max(nchar(segs, type = "chars"))
}
max_line_count <- function(x) max(vapply(strsplit(as.character(x), "\n", fixed = TRUE), length, integer(1L)))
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

req_cols <- c("row_id", "model_type", "model_r2", "feature", "feature_value", "feature_weight", "feature_desc")
char_cols <- c("row_id", "model_type", "feature", "feature_desc")
df <- rwiki_read_table(path, required_cols = req_cols, char_cols = char_cols)
df$feature_value <- rwiki_check_finite_range(df$feature_value, "feature_value")
df$feature_weight <- rwiki_check_finite_range(df$feature_weight, "feature_weight")
df$model_r2 <- rwiki_check_finite_range(df$model_r2, "model_r2")

mtypes <- unique(tolower(trimws(df$model_type)))
if (length(mtypes) != 1L || !mtypes %in% c("classification", "regression")) {
  stop("model_type must be a single value: 'classification' or 'regression'")
}
df$model_type <- mtypes
if (mtypes == "classification") {
  if (!"label" %in% names(df)) stop("classification LIME table requires non-blank label column")
  df$label <- trimws(as.character(df$label))
  if (anyNA(df$label) || any(!nzchar(df$label))) stop("classification LIME table contains blank or missing label")
  if (!"label_prob" %in% names(df)) stop("classification LIME table requires label_prob column")
  df$label_prob <- rwiki_check_prob(df$label_prob, "label_prob")
} else {
  if (!"label" %in% names(df)) {
    df$label <- rep("", nrow(df))
  } else {
    raw_lbl <- as.character(df$label)
    raw_lbl[is.na(raw_lbl)] <- ""
    df$label <- trimws(raw_lbl)
  }
  if ("prediction" %in% names(df)) {
    df$prediction <- rwiki_check_finite_range(df$prediction, "prediction")
  } else if ("model_prediction" %in% names(df)) {
    df$prediction <- rwiki_check_finite_range(df$model_prediction, "model_prediction")
  } else {
    stop("regression LIME table requires model_prediction or prediction column")
  }
}
if ("model_prediction" %in% names(df)) df$model_prediction <- rwiki_check_finite_range(df$model_prediction, "model_prediction")

# Compute exact plotted values matching lime 0.5.5 plot_features() semantics
calc_plotted_w <- function(d, mtype) {
  w <- d$feature_weight
  if (mtype == "regression") {
    unbinned <- !grepl("=|>|<", d$feature_desc)
    w[unbinned] <- as.numeric(d$feature_value[unbinned]) * d$feature_weight[unbinned]
  }
  w
}

all_ids <- unique(df$row_id)
req_cases <- stv("cases", NULL)
max_cases <- max(1L, as.integer(st("max_cases", 2L)))
pw_all <- calc_plotted_w(df, mtypes)
if (is.null(req_cases)) {
  if (length(all_ids) <= max_cases) {
    sel_ids <- all_ids
  } else {
    has_pos <- vapply(all_ids, function(id) any(pw_all[df$row_id == id] > 0), logical(1L))
    has_neg <- vapply(all_ids, function(id) any(pw_all[df$row_id == id] < 0), logical(1L))
    bi_ids <- all_ids[has_pos & has_neg]
    one_ids <- all_ids[!(has_pos & has_neg)]
    sel_ids <- unique(c(head(bi_ids, 1L), head(one_ids, 1L), all_ids))[seq_len(min(max_cases, length(all_ids)))]
  }
} else if (length(req_cases) == 1L && tolower(as.character(req_cases)) == "all") {
  sel_ids <- all_ids
} else {
  sel_ids <- as.character(req_cases)
  missing_ids <- setdiff(sel_ids, all_ids)
  if (length(missing_ids)) stop("Requested cases absent from row_id: ", paste(missing_ids, collapse = ", "))
}
df <- df[df$row_id %in% sel_ids, , drop = FALSE]
df$case <- factor(df$row_id, levels = sel_ids)
plotted_w <- calc_plotted_w(df, mtypes)
ord <- order(df$case, -abs(plotted_w), df$feature)
df <- df[ord, , drop = FALSE]
plotted_w <- plotted_w[ord]
df$case <- as.character(df$case)

desc_wrap <- as.integer(st("desc_wrap", 26L))
df$feature_desc <- wrap_token(df$feature_desc, desc_wrap)
if (anyDuplicated(paste(df$case, df$label, df$feature_desc, sep = "\r"))) {
  stop("Duplicate (row_id, label, feature_desc) rows within a case")
}

n_panels <- nrow(unique(df[, c("case", "label"), drop = FALSE]))
ncol_grid <- max(1L, min(as.integer(st("ncol", 2L)), n_panels))
nrow_grid <- ceiling(n_panels / ncol_grid)

p <- suppressWarnings(lime::plot_features(df, ncol = ncol_grid))
if (length(p$layers) >= 1L) p$layers[[1L]]$show.legend <- TRUE

w_min <- min(plotted_w)
w_max <- max(plotted_w)
w_abs <- max(abs(c(w_min, w_max)), 1e-6)
ylo <- if (w_min >= 0) -0.12 * w_abs else w_min * 1.10
yhi <- if (w_max <= 0) 0.12 * w_abs else w_max * 1.10
fill_vals <- if (mtypes == "classification") {
  c(Supports = "#4682B4", Contradicts = "#B22222")
} else {
  c(Positive = "#4682B4", Negative = "#B22222")
}

p <- p +
  geom_hline(yintercept = 0, color = "grey45", linewidth = 0.45) +
  suppressMessages(scale_y_continuous(limits = c(ylo, yhi), labels = um, expand = expansion(mult = c(0.02, 0.02)))) +
  suppressMessages(scale_fill_manual(values = fill_vals, limits = names(fill_vals), drop = FALSE)) +
  guides(fill = guide_legend(override.aes = list(fill = unname(fill_vals)))) +
  theme(
    plot.background = element_rect(fill = "white", color = NA),
    panel.background = element_rect(fill = "white", color = NA),
    panel.border = element_blank(),
    panel.grid.major.x = element_line(color = "grey88", linewidth = 0.4),
    panel.grid.minor = element_blank(),
    panel.grid.major.y = element_blank(),
    strip.background = element_rect(fill = "white", color = NA),
    strip.text = element_text(face = "bold", hjust = 0, size = 9.5, lineheight = 1.08),
    axis.text.y = element_text(size = 8.6, color = "#1A1A1A", lineheight = 0.92),
    axis.text.x = element_text(size = 8.8, color = "#1A1A1A"),
    axis.title = element_text(size = 10, color = "#111111"),
    legend.position = "bottom",
    legend.title = element_blank(),
    legend.key = element_rect(fill = "white", color = NA),
    panel.spacing = grid::unit(1.1, "lines"),
    plot.margin = margin(10, 14, 10, 12)
  )

max_chars <- max_line_chars(df$feature_desc)
max_lns <- max_line_count(df$feature_desc)
max_feat_case <- max(as.integer(table(paste(df$case, df$label, sep = "\r"))))
width_in <- as.numeric(st("width_in", max(6.4, ncol_grid * (4.1 + max_chars * 0.072))))
height_in <- as.numeric(st("height_in", max(4.8, nrow_grid * (2.3 + max_feat_case * (0.34 + 0.14 * (max_lns - 1L))))))
dpi <- as.numeric(st("dpi", 300))
save_all(p, out_dir, width_in, height_in, dpi)
