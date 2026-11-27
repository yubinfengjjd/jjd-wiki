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
  library(patchwork)
  library(grid)
})

cli <- parse_cli()
st <- load_style(cli$style, list(
  width = 8.9, height = 4.9, dpi = 300,
  funnel_title = "Feature Funnel",
  funnel_subtitle = "",
  funnel_counts = numeric(0),
  funnel_labels = character(0),
  max_combos = 14,
  max_callouts = 7,
  font_size = 9.4
))

df <- utils::read.csv(file.path(cli$data, "render-cell-membership.csv"), stringsAsFactors = FALSE, check.names = FALSE)
stopifnot(all(c("cell", "set", "member") %in% colnames(df)))
df$member <- as.integer(df$member > 0)
df <- df[!is.na(df$cell) & !is.na(df$set), , drop = FALSE]

sets_all <- unique(as.character(df$set))
cells_all <- unique(as.character(df$cell))
n_sets <- length(sets_all)
stopifnot(n_sets >= 2L, length(cells_all) >= 1L)

# Build clean binary membership matrix (cells x sets)
mat_bin <- matrix(0L, nrow = length(cells_all), ncol = n_sets, dimnames = list(cells_all, sets_all))
pos <- df[df$member == 1L, , drop = FALSE]
if (nrow(pos) > 0L) {
  r_idx <- match(as.character(pos$cell), cells_all)
  c_idx <- match(as.character(pos$set), sets_all)
  mat_bin[cbind(r_idx, c_idx)] <- 1L
}

# Order sets by descending set size (top-to-bottom)
set_counts <- colSums(mat_bin)
sets_ord <- names(sort(set_counts, decreasing = TRUE))
mat_bin <- mat_bin[, sets_ord, drop = FALSE]
set_counts <- colSums(mat_bin)

# Compute distinct intersections directly (no ComplexHeatmap::make_comb_mat crash on 0/1-member sets!)
combo_keys <- apply(mat_bin, 1, function(r) paste(sets_ord[r == 1L], collapse = ";"))
active_mask <- nzchar(combo_keys)
combo_df_raw <- data.frame(cell = cells_all[active_mask], combo_key = combo_keys[active_mask], stringsAsFactors = FALSE)
stopifnot(nrow(combo_df_raw) >= 1L)

combo_tbl <- combo_df_raw %>%
  dplyr::group_by(combo_key) %>%
  dplyr::summarise(
    n_cells   = dplyr::n(),
    n_algs    = length(strsplit(dplyr::first(combo_key), ";", fixed = TRUE)[[1]]),
    genes_all = paste(sort(cell), collapse = ", "),
    .groups   = "drop"
  ) %>%
  dplyr::arrange(dplyr::desc(n_cells), dplyr::desc(n_algs)) %>%
  head(as.integer(st$max_combos)) %>%
  dplyr::mutate(cid = seq_len(dplyr::n()))

n_comb <- nrow(combo_tbl)
fs <- as.numeric(st$font_size)

# 1. Top-left: Bottom-aligned 2- or 3-layer concentric funnel
f_cnts <- as.numeric(unlist(st$funnel_counts))
f_lbls <- as.character(unlist(st$funnel_labels))
if (length(f_cnts) < 2L) {
  n_tot_feat <- length(cells_all)
  n_sel_feat <- sum(active_mask)
  f_cnts <- c(max(n_tot_feat, n_sel_feat), n_sel_feat)
}
f_cnts <- sort(f_cnts, decreasing = TRUE)
n_layers <- min(length(f_cnts), 3L)
f_cnts <- f_cnts[seq_len(n_layers)]
if (length(f_lbls) < n_layers) {
  def_lbls <- if (n_layers == 3L) c("Candidate pool", "Overlap pool", "Final selected") else c("Input pool", "Selected")
  f_lbls <- def_lbls[seq_len(n_layers)]
}

make_circle <- function(cx, cy, r, n = 160L) {
  th <- seq(0, 2 * pi, length.out = n)
  data.frame(x = cx + r * cos(th), y = cy + r * sin(th))
}
rad_vec <- if (n_layers == 3L) c(1.00, 0.72, 0.43) else c(1.00, 0.58)
fill_vec <- if (n_layers == 3L) c("#94C1D0", "#3B7960", "#D66A35") else c("#94C1D0", "#3B7960")
y_num_vec <- if (n_layers == 3L) c(1.72, 1.15, 0.43) else c(1.58, 0.58)

p_venn <- ggplot2::ggplot()
for (li in seq_len(n_layers)) {
  cc <- make_circle(0, rad_vec[li], rad_vec[li])
  p_venn <- p_venn + ggplot2::geom_polygon(data = cc, ggplot2::aes(x = x, y = y), fill = fill_vec[li], colour = NA) +
    ggplot2::annotate("text", x = 0, y = y_num_vec[li], label = as.character(round(f_cnts[li])),
                      colour = "white", fontface = "bold", size = pt2mm(fs * 1.25))
}
# Leader annotations on right for inner layers
if (n_layers == 3L) {
  p_venn <- p_venn +
    ggplot2::annotate("segment", x = 0.70, xend = 1.08, y = 0.88, yend = 0.98, colour = "#111111", linewidth = 0.65) +
    ggplot2::annotate("segment", x = 0.42, xend = 1.08, y = 0.42, yend = 0.42, colour = "#111111", linewidth = 0.65) +
    ggplot2::annotate("text", x = 1.13, y = 0.99, label = f_lbls[2], hjust = 0, size = pt2mm(fs * 0.94), fontface = "bold", colour = "#111111") +
    ggplot2::annotate("text", x = 1.13, y = 0.42, label = f_lbls[3], hjust = 0, size = pt2mm(fs * 0.92), fontface = "bold", colour = "#111111", lineheight = 0.95)
} else {
  p_venn <- p_venn +
    ggplot2::annotate("segment", x = 0.57, xend = 1.08, y = 0.58, yend = 0.58, colour = "#111111", linewidth = 0.65) +
    ggplot2::annotate("text", x = 1.13, y = 0.58, label = f_lbls[2], hjust = 0, size = pt2mm(fs * 0.94), fontface = "bold", colour = "#111111")
}
p_venn <- p_venn +
  ggplot2::annotate("text", x = 0.25, y = 2.40, label = st$funnel_title, size = pt2mm(fs * 1.08), fontface = "bold", hjust = 0.5, colour = "#111111")
if (nzchar(st$funnel_subtitle)) {
  p_venn <- p_venn +
    ggplot2::annotate("text", x = 0.25, y = 2.13, label = st$funnel_subtitle, size = pt2mm(fs * 0.90), hjust = 0.5, colour = "#111111")
}
p_venn <- p_venn +
  ggplot2::coord_equal(xlim = c(-1.08, 2.45), ylim = c(-0.08, 2.62), clip = "off") +
  ggplot2::theme_void() +
  ggplot2::theme(plot.margin = ggplot2::margin(8, 2, 2, 6))

# 2. Top-right: Intersection barplot + staircase gene callouts (locked X_LIM!)
X_LIM <- c(0.45, n_comb + 0.55)
y_max_bar <- max(combo_tbl$n_cells)
y_lim_top <- y_max_bar * 1.62

fmt_genes <- function(g_str, max_n = 4L) {
  gs <- trimws(strsplit(g_str, ",", fixed = TRUE)[[1]])
  if (length(gs) > max_n) paste0(paste(gs[1:max_n], collapse = ", "), ", ... (", length(gs), ")")
  else paste(gs, collapse = ", ")
}

n_call <- min(as.integer(st$max_callouts), n_comb)
call_idx <- seq_len(n_call)
# Compute safe stem start strictly above bar count label
stem_pad <- y_lim_top * 0.095
y_top_call <- y_lim_top * 0.95
y_bot_call <- max(y_max_bar * 0.34, min(combo_tbl$n_cells[call_idx]) + stem_pad + y_lim_top * 0.05)
call_y <- seq(y_top_call, y_bot_call, length.out = n_call)
call_df <- data.frame(
  cid     = call_idx,
  y_bar   = combo_tbl$n_cells[call_idx],
  y_stem0 = combo_tbl$n_cells[call_idx] + stem_pad,
  y_txt   = call_y,
  lbl     = vapply(call_idx, function(ci) {
    pref <- if (combo_tbl$n_algs[ci] == n_sets) sprintf("[All %d] ", n_sets) else ""
    paste0(pref, fmt_genes(combo_tbl$genes_all[ci], max_n = 4L))
  }, character(1)),
  stringsAsFactors = FALSE
)
# Enforce call_y strictly above y_stem0 and monotonically decreasing with crisp spacing
call_df$y_txt <- pmax(call_df$y_txt, call_df$y_stem0 + y_lim_top * 0.025)
if (nrow(call_df) >= 2L) {
  min_step <- y_lim_top * 0.088
  for (k in seq(nrow(call_df) - 1L, 1L)) {
    if (call_df$y_txt[k] - call_df$y_txt[k + 1L] < min_step) {
      call_df$y_txt[k] <- call_df$y_txt[k + 1L] + min_step
    }
  }
  y_lim_top <- max(y_lim_top, max(call_df$y_txt) + y_lim_top * 0.11)
}

bar_cols <- grDevices::colorRampPalette(c("#2B6A94", "#4D8CB8", "#65A6B8", "#9ACBC2", "#D67A4B"))(n_comb)
p_top <- ggplot2::ggplot(combo_tbl, ggplot2::aes(x = cid, y = n_cells, fill = factor(cid))) +
  ggplot2::geom_col(width = 0.65) +
  ggplot2::geom_text(ggplot2::aes(label = n_cells), vjust = -0.32, size = pt2mm(fs * 0.88), fontface = "bold", colour = "#111111") +
  ggplot2::geom_segment(data = call_df, ggplot2::aes(x = cid, xend = cid, y = y_stem0, yend = y_txt),
                        inherit.aes = FALSE, colour = "#555555", linewidth = 0.35) +
  ggplot2::geom_segment(data = call_df, ggplot2::aes(x = cid, xend = n_comb + 0.35, y = y_txt, yend = y_txt),
                        inherit.aes = FALSE, colour = "#999999", linewidth = 0.30, linetype = "dotted") +
  ggplot2::geom_text(data = call_df, ggplot2::aes(x = n_comb + 0.42, y = y_txt + y_lim_top * 0.008, label = lbl),
                     inherit.aes = FALSE, hjust = 1, vjust = 0, size = pt2mm(fs * 0.70), colour = "#111111",
                     fontface = ifelse(combo_tbl$n_algs[call_df$cid] == n_sets, "bold", "plain")) +
  ggplot2::scale_fill_manual(values = bar_cols) +
  ggplot2::scale_x_continuous(limits = X_LIM, expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = c(0, y_lim_top), expand = c(0, 0)) +
  ggplot2::coord_cartesian(xlim = X_LIM, ylim = c(0, y_lim_top), clip = "off") +
  ggplot2::labs(y = "Intersection size", x = NULL) +
  ggplot2::theme_classic(base_size = fs, base_family = "sans") +
  ggplot2::theme(
    legend.position = "none",
    axis.line       = ggplot2::element_line(colour = "#111111", linewidth = 0.90),
    axis.ticks.y    = ggplot2::element_line(colour = "#111111", linewidth = 0.75),
    axis.text.x     = ggplot2::element_blank(),
    axis.ticks.x    = ggplot2::element_blank(),
    axis.title.y    = ggplot2::element_text(size = fs * 1.12, face = "bold", colour = "#111111", margin = ggplot2::margin(r = 3)),
    axis.text.y     = ggplot2::element_text(size = fs * 0.95, colour = "#111111"),
    plot.margin     = ggplot2::margin(8, 6, 2, 2)
  )

# 3. Bottom-left: Explicit geom_rect reversed Set Size bars (NEVER geom_col + scale_x_reverse!)
set_tbl <- data.frame(
  set_nm = rev(sets_ord),
  y_num  = seq_len(n_sets),
  n_set  = as.integer(rev(set_counts)),
  stringsAsFactors = FALSE
)
max_set_x <- max(set_tbl$n_set, 1L) * 1.12
lbl_fs_left <- if (n_sets > 12L) fs * 0.80 else fs * 0.94

p_left <- ggplot2::ggplot(set_tbl) +
  ggplot2::geom_rect(ggplot2::aes(xmin = 0, xmax = n_set, ymin = y_num - 0.34, ymax = y_num + 0.34),
                     fill = "#3B7960", colour = NA) +
  ggplot2::scale_x_reverse(limits = c(max_set_x, 0), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(breaks = set_tbl$y_num, labels = set_tbl$set_nm, position = "right",
                              limits = c(0.45, n_sets + 0.55), expand = c(0, 0)) +
  ggplot2::labs(x = "Set Size", y = NULL) +
  ggplot2::theme_classic(base_size = fs, base_family = "sans") +
  ggplot2::theme(
    axis.line.y       = ggplot2::element_blank(),
    axis.ticks.y      = ggplot2::element_blank(),
    axis.line.x       = ggplot2::element_line(colour = "#111111", linewidth = 0.90),
    axis.ticks.x      = ggplot2::element_line(colour = "#111111", linewidth = 0.75),
    axis.text.y.right = ggplot2::element_text(size = lbl_fs_left, face = "bold", colour = "#111111", hjust = 0.5, margin = ggplot2::margin(l = 3, r = 3)),
    axis.text.x       = ggplot2::element_text(size = fs * 0.92, colour = "#111111"),
    axis.title.x      = ggplot2::element_text(size = fs * 1.10, face = "bold", colour = "#111111", margin = ggplot2::margin(t = 2)),
    plot.margin       = ggplot2::margin(2, 2, 4, 6)
  )

# 4. Bottom-right: Connected dot matrix with identical X_LIM & Y_LIM (0.000 pt alignment!)
mat_df <- dplyr::bind_rows(lapply(seq_len(n_comb), function(i) {
  mems <- strsplit(combo_tbl$combo_key[i], ";", fixed = TRUE)[[1]]
  data.frame(
    cid    = i,
    y_num  = seq_len(n_sets),
    active = rev(sets_ord) %in% mems
  )
}))
seg_df <- mat_df %>%
  dplyr::filter(active) %>%
  dplyr::group_by(cid) %>%
  dplyr::summarise(ymin = min(y_num), ymax = max(y_num), .groups = "drop") %>%
  dplyr::filter(ymax > ymin)

zebra_df <- data.frame(
  y_num = seq_len(n_sets),
  fill  = rep(c("#EFEFF2", "#FFFFFF"), length.out = n_sets),
  stringsAsFactors = FALSE
)
dot_sz <- if (n_sets > 12L) 2.15 else 2.55

p_mat <- ggplot2::ggplot() +
  ggplot2::geom_rect(data = zebra_df, ggplot2::aes(xmin = X_LIM[1], xmax = X_LIM[2],
                                                   ymin = y_num - 0.46, ymax = y_num + 0.46, fill = I(fill))) +
  ggplot2::geom_segment(data = seg_df, ggplot2::aes(x = cid, xend = cid, y = ymin, yend = ymax),
                        colour = "#111111", linewidth = 0.85) +
  ggplot2::geom_point(data = dplyr::filter(mat_df, !active), ggplot2::aes(x = cid, y = y_num), colour = "#CFD4DC", size = dot_sz * 0.86) +
  ggplot2::geom_point(data = dplyr::filter(mat_df, active),  ggplot2::aes(x = cid, y = y_num), colour = "#111111", size = dot_sz) +
  ggplot2::scale_x_continuous(limits = X_LIM, expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = c(0.45, n_sets + 0.55), expand = c(0, 0)) +
  ggplot2::coord_cartesian(xlim = X_LIM, ylim = c(0.45, n_sets + 0.55), clip = "off") +
  ggplot2::theme_void() +
  ggplot2::theme(plot.margin = ggplot2::margin(2, 6, 4, 2))

p_all <- p_venn + p_top + p_left + p_mat +
  patchwork::plot_layout(ncol = 2, widths = c(0.36, 0.64), heights = c(0.49, 0.51))

h_use <- max(as.numeric(st$height), 2.5 + n_sets * 0.21)
save_ggplot_all(p_all, cli$out, as.numeric(st$width), h_use, as.integer(st$dpi))
