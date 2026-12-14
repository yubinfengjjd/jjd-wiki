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
wrap_token <- function(x, width = 22) {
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
line_count <- function(s) length(unlist(strsplit(as.character(s), "\n", fixed = TRUE)))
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

max_display <- max(1L, as.integer(st("max_display", 6L)))
feat_wrap <- as.integer(st("feature_wrap", 22L))
wrapped <- wrap_token(sub$feature, feat_wrap)
if (anyDuplicated(wrapped)) wrapped <- sub$feature

S <- matrix(sub$shap_value, nrow = 1L, dimnames = list(sel_id, wrapped))
X <- as.data.frame(as.list(setNames(sub$feature_value, wrapped)), check.names = FALSE)
sv <- shapviz::shapviz(S, X = X, baseline = base_val)

# Invoke native shapviz::sv_force() to derive exact canonical bar layout and single-net-sum collapse
set.seed(385L)
bar_lab_size <- as.numeric(st("bar_label_size", 3.0))
ann_size <- as.numeric(st("annotation_size", 3.2))
p_native <- shapviz::sv_force(
  object = sv, row_id = 1L, max_display = max_display,
  fill_colors = c("#F7D13D", "#A52C60"),
  format_shap = fmt_shap, format_feat = fmt_feat,
  contrast = TRUE,
  bar_label_size = bar_lab_size,
  show_annotation = TRUE,
  annotation_size = ann_size
)
dat <- p_native$data
pred_val <- base_val + sum(sub$shap_value)

n_total <- nrow(sub)
has_other <- any(grepl(" other features$", dat$label))
n_named <- nrow(dat) - as.integer(has_other)
n_other <- n_total - n_named
if (n_other <= 0L) {
  default_sub <- sprintf("Sample: %s (all %d features shown)", sel_id, n_named)
} else if (n_named <= 0L) {
  default_sub <- sprintf("Sample: %s (all %d features collapsed into 1 net bar)", sel_id, n_other)
} else {
  default_sub <- sprintf("Sample: %s (%d named %s + %d other features collapsed into 1 net bar)",
                         sel_id, n_named, if (n_named == 1L) "feature" else "features", n_other)
}

# Exact physical 1 y-unit = 1 inch layout so multi-line labels never overlap or intrude into arrows
width_in <- as.numeric(st("width_in", max(10.2, 9.4 + 0.35 * max(0L, nrow(dat) - 6L))))
plot_w_in <- max(6.5, width_in - 1.1)

x_all <- c(dat$from, dat$to, base_val, pred_val)
x_min_raw <- min(x_all); x_max_raw <- max(x_all)
x_span <- max(x_max_raw - x_min_raw, 1e-6)
x_lo <- x_min_raw - 0.16 * x_span
x_hi <- x_max_raw + 0.16 * x_span
x_full <- x_hi - x_lo

dat$x_mid <- (dat$from + dat$to) / 2
dat$val_lab <- paste0(ifelse(dat$S > 0, "+", ""), fmt_shap(dat$S))
val_pt <- 8.4
val_size <- val_pt / ggplot2::.pt
val_w_in <- vapply(dat$val_lab, measure_text_in, numeric(1L), fontsize = val_pt)
bar_w_in <- (abs(dat$to - dat$from) / x_full) * plot_w_in
dat$val_inside <- bar_w_in >= (val_w_in + 0.18)

# Build wrapped top callouts; append signed value onto callout for any ultra-narrow bar so 0 values drop
dat$top_lab <- vapply(seq_len(nrow(dat)), function(k) {
  base_l <- wrap_token(dat$label[k], max(feat_wrap, 24L))
  if (dat$val_inside[k]) base_l else paste0(base_l, "\n(", dat$val_lab[k], ")")
}, character(1L))

lab_pt <- bar_lab_size * ggplot2::.pt
dat$lab_w_in <- vapply(dat$top_lab, measure_text_in, numeric(1L), fontsize = lab_pt) + 0.16
dat$lab_lines <- vapply(dat$top_lab, line_count, integer(1L))
line_h_in <- (lab_pt / 72) * 1.24
dat$lab_h_in <- dat$lab_lines * line_h_in + 0.08

# Sort left-to-right by arrow midpoint and assign non-overlapping horizontal tiers above arrow band
ord <- order(dat$x_mid)
dat <- dat[ord, , drop = FALSE]
pad_x_in <- 0.20
tiers <- list()
dat$tier <- integer(nrow(dat))
dat$cx_in <- numeric(nrow(dat))

to_in <- function(x) ((x - x_lo) / x_full) * plot_w_in
to_x <- function(u) x_lo + (u / plot_w_in) * x_full

for (k in seq_len(nrow(dat))) {
  half_w <- dat$lab_w_in[k] / 2
  cx <- max(half_w + 0.06, min(plot_w_in - half_w - 0.06, to_in(dat$x_mid[k])))
  placed <- FALSE
  for (ti in seq_along(tiers)) {
    iv <- tiers[[ti]]
    l_new <- cx - half_w - pad_x_in / 2
    r_new <- cx + half_w + pad_x_in / 2
    collide <- any(vapply(iv, function(b) !(r_new <= b[1] || l_new >= b[2]), logical(1L)))
    if (!collide) {
      tiers[[ti]][[length(iv) + 1L]] <- c(l_new, r_new)
      dat$tier[k] <- ti
      dat$cx_in[k] <- cx
      placed <- TRUE
      break
    }
  }
  if (!placed) {
    ti <- length(tiers) + 1L
    tiers[[ti]] <- list(c(cx - half_w - pad_x_in / 2, cx + half_w + pad_x_in / 2))
    dat$tier[k] <- ti
    dat$cx_in[k] <- cx
  }
}
dat$cx <- to_x(dat$cx_in)

arrow_half_h <- 0.21
n_tiers <- length(tiers)
tier_bot <- numeric(n_tiers)
tier_top <- numeric(n_tiers)
cur_y <- arrow_half_h + 0.30
for (ti in seq_len(n_tiers)) {
  idx <- which(dat$tier == ti)
  th <- max(dat$lab_h_in[idx])
  tier_bot[ti] <- cur_y
  tier_top[ti] <- cur_y + th
  cur_y <- tier_top[ti] + 0.20
}
dat$y_lab <- tier_bot[dat$tier]
dat$y_seg_end <- dat$y_lab - 0.04
dat$y_center <- 0

y_top <- max(tier_top) + 0.22
y_fx_seg <- -0.46; y_fx_txt <- -0.58
y_efx_seg <- -0.80; y_efx_txt <- -0.92
y_bot <- -1.14
panel_h_in <- y_top - y_bot
height_in <- as.numeric(st("height_in", max(4.2, panel_h_in + 1.45)))

# Anchor label horizontal justification to prevent clipping near edges
anchor_hj <- function(xv) {
  frac <- (xv - x_lo) / x_full
  if (frac < 0.14) 0 else if (frac > 0.86) 1 else 0.5
}

title_txt <- as.character(st("title", "Feature Contributions (Force Plot)"))
subtitle_txt <- st("subtitle", NULL)
if (is.null(subtitle_txt)) subtitle_txt <- default_sub

in_df <- dat[dat$val_inside, , drop = FALSE]
p <- ggplot(dat, aes(xmin = from, xmax = to, y = y_center, fill = factor(S < 0, levels = c(FALSE, TRUE)))) +
  gggenes::geom_gene_arrow(
    show.legend = FALSE,
    arrowhead_width = grid::unit(2, "mm"),
    arrow_body_height = grid::unit(arrow_half_h * 2, "in"),
    arrowhead_height = grid::unit(arrow_half_h * 2, "in")
  ) +
  geom_segment(
    aes(x = x_mid, xend = cx, y = arrow_half_h, yend = y_seg_end),
    inherit.aes = FALSE, color = "grey45", linewidth = 0.35
  ) +
  geom_text(
    aes(x = cx, y = y_lab, label = top_lab),
    inherit.aes = FALSE, size = bar_lab_size, lineheight = 0.94, vjust = 0, hjust = 0.5, color = "#1A1A1A"
  ) +
  annotate("segment", x = c(base_val, pred_val), xend = c(base_val, pred_val),
           y = c(y_efx_seg, y_fx_seg), yend = c(-arrow_half_h, -arrow_half_h),
           linewidth = 0.35, linetype = 2, color = "#222222") +
  annotate("text", x = base_val, y = y_efx_txt, label = paste0("E[f(x)]=", fmt_shap(base_val)),
           size = ann_size, hjust = anchor_hj(base_val), vjust = 0.5, color = "#111111") +
  annotate("text", x = pred_val, y = y_fx_txt, label = paste0("f(x)=", fmt_shap(pred_val)),
           size = ann_size, hjust = anchor_hj(pred_val), vjust = 0.5, color = "#111111") +
  scale_fill_manual(values = c("#F7D13D", "#A52C60"), drop = FALSE) +
  scale_x_continuous(labels = um, limits = c(x_lo, x_hi), expand = c(0, 0)) +
  coord_cartesian(ylim = c(y_bot, y_top), clip = "off") +
  labs(title = title_txt, subtitle = as.character(subtitle_txt), y = NULL, x = "Prediction") +
  theme_bw(base_size = 11) +
  theme(
    plot.background = element_rect(fill = "white", color = NA),
    panel.background = element_rect(fill = "white", color = NA),
    panel.border = element_blank(),
    panel.grid.minor = element_blank(),
    panel.grid.major.y = element_blank(),
    axis.line.x = element_line(color = "black"),
    axis.ticks.y = element_blank(),
    axis.text.y = element_blank(),
    axis.text.x = element_text(size = 9, color = "#1A1A1A"),
    axis.title.x = element_text(size = 10, margin = margin(t = 6)),
    plot.title = element_text(face = "bold", hjust = 0, size = 12.5),
    plot.subtitle = element_text(color = "grey35", hjust = 0, size = 9.5),
    plot.margin = margin(12, 18, 12, 18)
  )

if (nrow(in_df)) {
  p <- p + geom_text(
    data = in_df,
    aes(x = x_mid, y = y_center, label = val_lab),
    inherit.aes = FALSE,
    color = ifelse(in_df$S < 0, "white", "#111111"),
    size = val_size
  )
}

dpi <- as.numeric(st("dpi", 300))
save_all(p, out_dir, width_in, height_in, dpi)
