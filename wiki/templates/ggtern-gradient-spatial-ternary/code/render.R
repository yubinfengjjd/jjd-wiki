#!/usr/bin/env Rscript
# ==============================================================================
# Template: ggtern-gradient-spatial-ternary (Iron Law 7/11 Gold · Pure Canvas)
# Interface: spatial-ternary-table (slice_id, spot_id, axis_a, axis_b, axis_c, group)
# Native ggtern::ggtern() + configurable 3-corner barycentric gradient surface
# ==============================================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(ggtern)
  library(gridExtra)
  library(readr)
  library(jsonlite)
  library(grid)
})

args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(name, default = NULL) {
  i <- match(name, args)
  if (is.na(i) || i >= length(args)) default else args[i + 1]
}
script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
tpl_root <- dirname(dirname(normalizePath(sub("^--file=", "", script_arg[1]))))
data_dir <- get_arg("--data")
out_dir  <- get_arg("--out")
style_file <- get_arg("--style", NULL)
if (is.null(data_dir) || is.null(out_dir)) {
  stop("Usage: Rscript code/render.R --data <dir> --out <dir> [--style <json>]")
}
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

spec <- jsonlite::fromJSON(file.path(tpl_root, "spec.json"), simplifyVector = FALSE)
style <- if (is.null(spec$style)) list() else spec$style
if (!is.null(style_file) && file.exists(style_file)) {
  override <- jsonlite::fromJSON(style_file, simplifyVector = FALSE)
  for (k in names(override)) if (!is.null(override[[k]])) style[[k]] <- override[[k]]
}

csv_path <- file.path(data_dir, "spatial-ternary-table.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
req_cols <- c("slice_id", "spot_id", "axis_a", "axis_b", "axis_c", "group")
if (!all(req_cols %in% colnames(df))) {
  stop("Missing required columns in spatial-ternary-table.csv: ", paste(setdiff(req_cols, colnames(df)), collapse = ", "))
}
if (nrow(df) == 0L) stop("Input spatial-ternary-table.csv has 0 rows.")

df$slice_id <- as.character(df$slice_id)
df$spot_id  <- as.character(df$spot_id)
df$group    <- as.character(df$group)
df$axis_a   <- as.numeric(df$axis_a)
df$axis_b   <- as.numeric(df$axis_b)
df$axis_c   <- as.numeric(df$axis_c)

# Hard contract assertions: unique (slice_id, spot_id), non-negative finite axes, positive row sum
if (any(!is.finite(df$axis_a) | !is.finite(df$axis_b) | !is.finite(df$axis_c))) {
  stop("Non-finite values detected in axis_a/axis_b/axis_c.")
}
if (any(df$axis_a < 0 | df$axis_b < 0 | df$axis_c < 0)) {
  stop("Negative values detected in axis_a/axis_b/axis_c; ternary axes must be >= 0.")
}
row_sum <- df$axis_a + df$axis_b + df$axis_c
if (any(row_sum <= 0)) {
  stop("Zero-sum ternary rows detected (axis_a + axis_b + axis_c <= 0): count=", sum(row_sum <= 0))
}
dup_key <- duplicated(paste(df$slice_id, df$spot_id, sep = "\t"))
if (any(dup_key)) {
  stop("Duplicate (slice_id, spot_id) keys detected: count=", sum(dup_key))
}

df$T_pct <- 100 * df$axis_a / row_sum
df$L_pct <- 100 * df$axis_b / row_sum
df$R_pct <- 100 * df$axis_c / row_sum

slices <- unique(df$slice_id)
groups <- unique(df$group)
df$group <- factor(df$group, levels = groups)

# Configurable style tokens (100% skin decoupled)
font_fam <- if (!is.null(style$font_family)) as.character(style$font_family) else "sans"
ax_lbls <- unlist(style$axis_labels)
if (length(ax_lbls) != 3L) ax_lbls <- c("Axis A", "Axis B", "Axis C")
ax_lbls <- vapply(ax_lbls, function(s) paste(strwrap(s, width = 18), collapse = "\n"), character(1))

vcols <- unlist(style$vertex_colors)
if (length(vcols) != 3L) vcols <- c("#E8A885", "#BCD9A6", "#BCD9A6")
ccol <- if (!is.null(style$center_color)) as.character(style$center_color) else "#FFFFFC"
pal_base <- unlist(style$palette)
if (length(pal_base) < length(groups)) {
  pal_base <- grDevices::colorRampPalette(c("#EDAC8B", "#A6D49F", "#9BC7E6", "#C8A8D8", "#F4CA64"))(length(groups))
}
pal_grp <- setNames(pal_base[seq_along(groups)], groups)

grid_n <- if (!is.null(style$bg_grid_n)) max(8L, min(36L, as.integer(style$bg_grid_n))) else 24L
pt_sz  <- if (!is.null(style$point_size)) as.numeric(style$point_size) else 1.3
pt_alp <- if (!is.null(style$point_alpha)) as.numeric(style$point_alpha) else 0.85

# Barycentric 3-corner gradient mesh
hex_to_rgb <- function(h) as.numeric(grDevices::col2rgb(h)[, 1])
build_bg_mesh <- function(N) {
  c_c <- hex_to_rgb(ccol)
  c_t <- hex_to_rgb(vcols[1]); c_l <- hex_to_rgb(vcols[2]); c_r <- hex_to_rgb(vcols[3])
  blend_hex <- function(t_f, l_f, r_f) {
    wt <- pmax(0, (t_f - 0.36) / 0.64)^1.22
    wl <- pmax(0, (l_f - 0.36) / 0.64)^1.22
    wr <- pmax(0, (r_f - 0.36) / 0.64)^1.22
    rv <- pmin(pmax(round(c_c + wt * (c_t - c_c) + wl * (c_l - c_c) + wr * (c_r - c_c)), 0), 255)
    sprintf("#%02X%02X%02X", rv[1], rv[2], rv[3])
  }
  n_tri <- N * N
  Tv <- numeric(n_tri * 3L); Lv <- numeric(n_tri * 3L); Rv <- numeric(n_tri * 3L)
  tid <- integer(n_tri * 3L); col <- character(n_tri * 3L)
  idx <- 0L
  for (i in 0:(N - 1L)) {
    for (j in 0:(N - 1L - i)) {
      idx <- idx + 1L
      tt <- c(i, i + 1L, i) / N; ll <- c(j, j, j + 1L) / N; rr <- 1 - tt - ll
      rng <- ((idx - 1L) * 3L + 1L):(idx * 3L)
      Tv[rng] <- tt * 100; Lv[rng] <- ll * 100; Rv[rng] <- rr * 100
      tid[rng] <- idx; col[rng] <- blend_hex(mean(tt), mean(ll), mean(rr))
      if (i + j <= N - 2L) {
        idx <- idx + 1L
        tt2 <- c(i + 1L, i + 1L, i) / N; ll2 <- c(j, j + 1L, j + 1L) / N; rr2 <- 1 - tt2 - ll2
        rng2 <- ((idx - 1L) * 3L + 1L):(idx * 3L)
        Tv[rng2] <- tt2 * 100; Lv[rng2] <- ll2 * 100; Rv[rng2] <- rr2 * 100
        tid[rng2] <- idx; col[rng2] <- blend_hex(mean(tt2), mean(ll2), mean(rr2))
      }
    }
  }
  data.frame(T = Tv, L = Lv, R = Rv, tid = tid, col_hex = col, stringsAsFactors = FALSE)
}
bg_mesh <- build_bg_mesh(grid_n)

make_one <- function(sl) {
  d <- df[df$slice_id == sl, , drop = FALSE]
  ggtern::ggtern() +
    geom_polygon(
      data = bg_mesh,
      aes(x = L, y = T, z = R, group = tid, fill = I(col_hex)),
      colour = NA, show.legend = FALSE
    ) +
    geom_point(
      data = d,
      aes(x = L_pct, y = T_pct, z = R_pct, fill = group),
      shape = 21, colour = "#333333", stroke = 0.28, size = pt_sz * 1.45, alpha = pt_alp
    ) +
    scale_fill_manual(values = pal_grp, name = NULL, drop = FALSE) +
    ggtitle(sl) +
    ggtern::Tlab("x") + ggtern::Llab("y") + ggtern::Rlab("z") +
    ggtern::Tarrowlab(ax_lbls[1]) + ggtern::Larrowlab(ax_lbls[2]) + ggtern::Rarrowlab(ax_lbls[3]) +
    ggtern::theme_bw(base_size = 8.4, base_family = font_fam) +
    ggtern::theme_showarrows() +
    ggtern::theme_clockwise() +
    ggtern::theme_gridsontop() +
    ggtern::theme_nomask() +
    theme(
      plot.title = element_text(size = 9.4, face = "bold", hjust = 0.5, colour = "#111111"),
      tern.axis.title = element_text(size = 8.4, face = "bold", colour = "#111111"),
      tern.axis.arrow.text = element_text(size = 7.4, face = "bold", colour = "#111111"),
      tern.axis.text = element_text(size = 7.0, face = "bold", colour = "#222222"),
      tern.axis.arrow.sep = 0.12,
      tern.panel.background = element_rect(fill = "transparent", colour = NA),
      tern.panel.grid.major = element_line(colour = "#A8B4A0", linewidth = 0.35),
      tern.panel.grid.minor = element_blank(),
      legend.position = "none",
      plot.background = element_rect(fill = "white", colour = NA),
      plot.margin = margin(4, 6, 8, 6)
    )
}

plots <- lapply(slices, make_one)
# Build clean bottom legend via ggplot2
leg_df <- data.frame(
  x = seq_along(groups),
  y = 1,
  grp = factor(groups, levels = groups)
)
p_leg_src <- ggplot2::ggplot(leg_df, ggplot2::aes(x = x, y = y, colour = grp)) +
  ggplot2::geom_point(size = 3.0) +
  ggplot2::scale_colour_manual(values = pal_grp, name = NULL) +
  ggplot2::guides(colour = ggplot2::guide_legend(nrow = ceiling(length(groups) / 3), byrow = TRUE)) +
  ggplot2::theme_void(base_family = font_fam) +
  ggplot2::theme(
    legend.position = "bottom",
    legend.text = ggplot2::element_text(size = 8.0, face = "bold", colour = "#111111"),
    legend.key.size = grid::unit(4.0, "mm")
  )
gt <- ggplot2::ggplotGrob(p_leg_src)
leg_grob <- gt$grobs[[which(vapply(gt$grobs, function(x) x$name, character(1)) == "guide-box")[1]]]

ncol_val <- if (!is.null(style$ncol)) min(length(slices), max(1L, as.integer(style$ncol))) else min(length(slices), 2L)
nrow_val <- ceiling(length(slices) / ncol_val)
body_grob <- do.call(gridExtra::arrangeGrob, c(plots, list(ncol = ncol_val)))
final_grob <- gridExtra::arrangeGrob(
  body_grob, leg_grob,
  ncol = 1,
  heights = grid::unit.c(grid::unit(1, "null"), grid::unit(0.45 + 0.22 * ceiling(length(groups) / 3), "in"))
)

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(4.4, ncol_val * 4.1)
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(4.0, nrow_val * 3.7 + 0.65)
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

grDevices::png(file.path(out_dir, "figure.png"), width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white")
grid::grid.newpage(); grid::grid.draw(final_grob)
grDevices::dev.off()

grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = w_in, height = h_in, bg = "white")
grid::grid.newpage(); grid::grid.draw(final_grob)
grDevices::dev.off()

grDevices::svg(file.path(out_dir, "figure.svg"), width = w_in, height = h_in, bg = "white")
grid::grid.newpage(); grid::grid.draw(final_grob)
grDevices::dev.off()
