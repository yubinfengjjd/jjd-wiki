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
if (!is.null(style_arg) && nzchar(style_arg)) {
  ov <- jsonlite::fromJSON(style_arg, simplifyVector = FALSE)
  for (nm in names(ov)) if (is.null(ov[[nm]])) style[nm] <- list(NULL) else style[[nm]] <- ov[[nm]]
}
st <- function(nm, default = NULL) {
  x <- style[[nm]]
  if (is.null(x) || length(x) == 0L) default else x
}

um <- function(x) gsub("-", "\u2212", format(x, trim = TRUE, scientific = FALSE, digits = 4))
fmt_shap <- function(x) gsub("-", "\u2212", prettyNum(signif(x, 3L)))
fmt_feat <- function(x) gsub("-", "\u2212", format(signif(x, 4L), trim = TRUE, scientific = FALSE))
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
max_line_count <- function(x) max(vapply(strsplit(as.character(x), "\n", fixed = TRUE), length, integer(1L)))
measure_text_in <- function(texts, fontsize = 8.5) {
  segs <- unlist(strsplit(as.character(texts), "\n", fixed = TRUE), use.names = FALSE)
  segs <- segs[nzchar(segs)]
  if (!length(segs)) return(0)
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off(), add = TRUE)
  max(vapply(segs, function(s) {
    grid::convertWidth(grid::grobWidth(grid::textGrob(s, gp = grid::gpar(fontsize = fontsize))), "in", valueOnly = TRUE)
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

df <- rwiki_read_table(path, required_cols = c("row_id", "feature", "feature_value", "shap_value", "baseline"),
                       char_cols = c("row_id", "feature"))
df$feature_value <- rwiki_check_finite_range(df$feature_value, "feature_value")
df$shap_value <- rwiki_check_finite_range(df$shap_value, "shap_value")
df$baseline <- rwiki_check_finite_range(df$baseline, "baseline")

all_ids <- unique(df$row_id)
sel_id <- st("row_id", NULL)
if (is.null(sel_id)) {
  sel_id <- all_ids[1L]
} else {
  sel_id <- as.character(sel_id)[1L]
  if (!sel_id %in% all_ids) stop("style.row_id not found in table: ", sel_id)
}
sub <- df[df$row_id == sel_id, , drop = FALSE]
if (anyDuplicated(sub$feature)) stop("Duplicate feature names within selected row_id: ", sel_id)
if (max(abs(sub$baseline - sub$baseline[1L])) > 1e-6) stop("baseline must be constant within row_id: ", sel_id)
base_val <- sub$baseline[1L]

if ("prediction" %in% names(sub)) {
  sub$prediction <- rwiki_check_finite_range(sub$prediction, "prediction")
  if (max(abs(sub$prediction - sub$prediction[1L])) > 1e-6) stop("prediction must be constant within row_id: ", sel_id)
  add_err <- abs(base_val + sum(sub$shap_value) - sub$prediction[1L])
  if (add_err > 1e-4) {
    stop(sprintf("SHAP additivity check failed for %s: |baseline + sum(shap_value) - prediction| = %.6g > 1e-4", sel_id, add_err))
  }
}

max_display <- max(1L, as.integer(st("max_display", 10L)))
feat_wrap <- as.integer(st("feature_wrap", 26L))
wrapped <- wrap_token(sub$feature, feat_wrap)
if (anyDuplicated(wrapped)) wrapped <- sub$feature

S <- matrix(sub$shap_value, nrow = 1L, dimnames = list(sel_id, wrapped))
X <- as.data.frame(as.list(setNames(sub$feature_value, wrapped)), check.names = FALSE)
sv <- shapviz::shapviz(S, X = X, baseline = base_val)

p <- shapviz::sv_waterfall(
  object = sv, row_id = 1L, max_display = max_display,
  fill_colors = c("#F7D13D", "#A52C60"),
  format_shap = fmt_shap, format_feat = fmt_feat,
  contrast = TRUE, show_connection = TRUE, show_annotation = TRUE,
  annotation_size = as.numeric(st("annotation_size", 3.2))
)

dat <- p$data
n_total <- nrow(sub)
n_bars <- nrow(dat)
has_other <- any(grepl(" other features$", dat$label))
n_named <- n_bars - as.integer(has_other)
n_other <- n_total - n_named
if (n_other <= 0L) {
  default_sub <- sprintf("Sample: %s (all %d features shown)", sel_id, n_named)
} else if (n_named <= 0L) {
  default_sub <- sprintf("Sample: %s (all %d features collapsed)", sel_id, n_other)
} else {
  default_sub <- sprintf("Sample: %s (%d named %s + %d other features collapsed)",
                         sel_id, n_named, if (n_named == 1L) "feature" else "features", n_other)
}

y_lab_in <- measure_text_in(dat$label, fontsize = 8.8)
lab_lines <- max_line_count(dat$label)
width_in <- as.numeric(st("width_in", max(9.2, 6.2 + y_lab_in + 0.9)))
height_in <- as.numeric(st("height_in", max(5.8, 2.2 + n_bars * (0.40 + 0.14 * (lab_lines - 1L)))))

# Replace native GeomFitText with guaranteed legible >= 8.5pt inside/outside signed labels
fit_idx <- which(vapply(p$layers, function(ly) inherits(ly$geom, "GeomFitText"), logical(1L)))
if (length(fit_idx)) p$layers <- p$layers[-fit_idx]

plot_w_in <- max(4.2, width_in - y_lab_in - 1.15)
x_vals <- c(dat$from, dat$to)
x_lo_raw <- min(x_vals); x_hi_raw <- max(x_vals)
x_span <- max(x_hi_raw - x_lo_raw, 1e-6)
x_exp_l <- 0.24; x_exp_r <- 0.26
x_full <- x_span * (1 + x_exp_l + x_exp_r)
val_pt <- 8.5
val_size <- val_pt / ggplot2::.pt

dat$val_lab <- paste0(ifelse(dat$S > 0, "+", ""), fmt_shap(dat$S))
txt_w_in <- vapply(dat$val_lab, measure_text_in, numeric(1L), fontsize = val_pt)
bar_w_in <- (abs(dat$to - dat$from) / x_full) * plot_w_in
inside_ok <- bar_w_in >= (txt_w_in + 0.20)
pad_x <- x_span * 0.022

lab_df <- dat
lab_df$tx <- (dat$from + dat$to) / 2
lab_df$hj <- 0.5
lab_df$tcol <- ifelse(dat$S < 0, "white", "#111111")

if (any(!inside_ok)) {
  for (k in which(!inside_ok)) {
    tw_x <- (txt_w_in[k] / plot_w_in) * x_full
    r_edge <- max(dat$from[k], dat$to[k])
    l_edge <- min(dat$from[k], dat$to[k])
    if (dat$S[k] >= 0) {
      # Positive bar: prefer right of arrowhead if within canvas margin, else left of tail
      if (r_edge + pad_x + tw_x <= x_hi_raw + x_span * (x_exp_r - 0.03)) {
        lab_df$tx[k] <- r_edge + pad_x; lab_df$hj[k] <- 0
      } else {
        lab_df$tx[k] <- l_edge - pad_x; lab_df$hj[k] <- 1
      }
    } else {
      # Negative bar: prefer right of tail (clear of left arrowhead) if room, else left of arrowhead
      if (r_edge + pad_x + tw_x <= x_hi_raw + x_span * (x_exp_r - 0.03)) {
        lab_df$tx[k] <- r_edge + pad_x; lab_df$hj[k] <- 0
      } else {
        lab_df$tx[k] <- l_edge - pad_x; lab_df$hj[k] <- 1
      }
    }
    lab_df$tcol[k] <- "#1A1A1A"
  }
}

title_txt <- as.character(st("title", "Prediction Breakdown (Waterfall Plot)"))
subtitle_txt <- st("subtitle", NULL)
if (is.null(subtitle_txt)) subtitle_txt <- default_sub

p <- p +
  geom_text(
    data = lab_df,
    aes(x = tx, y = stats::reorder(label, i), label = val_lab, hjust = hj),
    inherit.aes = FALSE, color = lab_df$tcol, size = val_size
  ) +
  suppressMessages(scale_x_continuous(labels = um, expand = expansion(mult = c(x_exp_l, x_exp_r)))) +
  suppressMessages(scale_y_discrete(expand = expansion(add = 0.55, mult = 0.14))) +
  labs(title = title_txt, subtitle = as.character(subtitle_txt)) +
  theme(
    plot.background = element_rect(fill = "white", color = NA),
    panel.background = element_rect(fill = "white", color = NA),
    plot.title = element_text(face = "bold", hjust = 0, size = 12.5),
    plot.subtitle = element_text(color = "grey35", hjust = 0, size = 9.5),
    axis.text.y = element_text(size = 8.8, color = "#1A1A1A", lineheight = 0.92),
    axis.text.x = element_text(size = 9, color = "#1A1A1A"),
    axis.title.x = element_text(size = 10, margin = margin(t = 6)),
    plot.margin = margin(14, 24, 14, 12)
  )

dpi <- as.numeric(st("dpi", 300))
save_all(p, out_dir, width_in, height_in, dpi)
