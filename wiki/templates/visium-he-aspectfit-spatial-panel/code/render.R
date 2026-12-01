#!/usr/bin/env Rscript
# Template: visium-he-aspectfit-spatial-panel (Iron Law 8A Gold)
# Interface: spatial-spot-feature-table.csv (+ slice-level H&E raster path `he_image_path`)
# Explicitly distinguishes layout_mode="overlay_grid" (Fig 3E: registered H&E + crimson joint-high spots + right 2x2 framed gene maps)
# vs "side_by_side_triplet" (SFig 3B: multi-slice H&E + 2 RCTD spatial maps), enforcing 0.0% H&E pixel aspect distortion!

suppressPackageStartupMessages({
  library(ggplot2)
  library(cowplot)
  library(png)
  library(dplyr)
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
if (is.null(data_dir) || is.null(out_dir)) stop("Usage: Rscript code/render.R --data <dir> --out <dir> [--style <json>]")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

spec <- jsonlite::fromJSON(file.path(tpl_root, "spec.json"), simplifyVector = FALSE)
style <- if (is.null(spec$style)) list() else spec$style
if (!is.null(style_file) && file.exists(style_file)) {
  ov <- jsonlite::fromJSON(style_file, simplifyVector = FALSE)
  for (k in names(ov)) if (!is.null(ov[[k]])) style[[k]] <- ov[[k]]
}

csv_path <- file.path(data_dir, "spatial-spot-feature-table.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("slice_id", "spot_id", "x", "y", "feature", "value") %in% colnames(df)))
df$slice_id <- as.character(df$slice_id); df$feature <- as.character(df$feature)
df$x <- as.numeric(df$x); df$y <- as.numeric(df$y); df$value <- suppressWarnings(as.numeric(df$value))
for (cc in c("he_px_x", "he_px_y")) if (cc %in% colnames(df)) df[[cc]] <- suppressWarnings(as.numeric(df[[cc]]))
df$is_joint_high <- if ("is_joint_high" %in% colnames(df)) tolower(as.character(df$is_joint_high)) %in% c("true","1","yes","t") else FALSE

layout_mode <- if (!is.null(style$layout_mode)) tolower(as.character(style$layout_mode)) else "overlay_grid"
stopifnot(layout_mode %in% c("overlay_grid", "side_by_side_triplet"))

slices <- unique(df$slice_id)
feats  <- unique(df$feature)

# Per-slice registration validator: overlay_grid renders `target_slice` (`slices[1]`), so registration MUST be
# validated on THAT specific slice (readable H&E PNG + paired finite (he_px_x, he_px_y) on the same spot row,
# including at least one finite pair among joint-high spots if any exist) -- NEVER across the whole table.
validate_slice_registration <- function(sub_s, data_dir) {
  if (!all(c("he_px_x", "he_px_y", "he_image_path") %in% colnames(sub_s))) {
    return(list(ok = FALSE, reason = "missing required columns (he_px_x, he_px_y, he_image_path)"))
  }
  img_rel <- na.omit(unique(as.character(sub_s$he_image_path)))
  img_rel <- img_rel[nzchar(img_rel)]
  if (length(img_rel) == 0L) {
    return(list(ok = FALSE, reason = "empty he_image_path on target slice"))
  }
  img_path <- file.path(data_dir, img_rel[1])
  if (!file.exists(img_path)) {
    return(list(ok = FALSE, reason = paste0("H&E image file not found: ", img_rel[1])))
  }
  img_ok <- tryCatch({
    im <- png::readPNG(img_path)
    is.array(im) && length(dim(im)) >= 2L && dim(im)[1] > 0L && dim(im)[2] > 0L
  }, error = function(e) FALSE)
  if (!isTRUE(img_ok)) {
    return(list(ok = FALSE, reason = paste0("unreadable H&E PNG: ", img_rel[1])))
  }
  paired_ok <- is.finite(sub_s$he_px_x) & is.finite(sub_s$he_px_y)
  if (!any(paired_ok)) {
    return(list(ok = FALSE, reason = "no spot row with paired finite (he_px_x, he_px_y) on target slice"))
  }
  if (any(sub_s$is_joint_high) && !any(paired_ok & sub_s$is_joint_high)) {
    return(list(ok = FALSE, reason = "joint-high spots lack paired finite (he_px_x, he_px_y) on target slice"))
  }
  list(ok = TRUE, reason = "")
}

if (layout_mode == "overlay_grid") {
  target_slice <- slices[1]
  sub_target <- df[df$slice_id == target_slice, , drop = FALSE]
  reg_chk <- validate_slice_registration(sub_target, data_dir)
  if (!isTRUE(reg_chk$ok)) {
    message(sprintf("visium-he-aspectfit-spatial-panel: target slice '%s' lacks valid registration (%s) -> overlay_grid is not allowed; falling back to side_by_side_triplet.",
                    target_slice, reg_chk$reason))
    layout_mode <- "side_by_side_triplet"
  }
}

pal_spec <- c("#3B4CC0", "#3D7399", "#5AB27C", "#E8E276", "#EE8242", "#D7191C")
square_pad_coord <- function(xv, yv, pad_mult = 1.07) {
  xr <- range(xv, na.rm = TRUE); yr <- range(yv, na.rm = TRUE)
  span <- max(diff(xr), diff(yr), 1e-6) * pad_mult
  cx <- mean(xr); cy <- mean(yr)
  ggplot2::coord_fixed(ratio = 1, xlim = c(cx - span / 2, cx + span / 2), ylim = c(cy - span / 2, cy + span / 2), expand = FALSE)
}

# Aspect-preserving H&E panel: EXACT 0.000% pixel distortion inside [0,1]x[0,1] square!
make_he_panel <- function(sub_s, overlay_joint = FALSE) {
  img_rel <- if ("he_image_path" %in% colnames(sub_s)) na.omit(unique(as.character(sub_s$he_image_path)))[1] else NA_character_
  img_path <- if (!is.na(img_rel) && nzchar(img_rel)) file.path(data_dir, img_rel) else ""
  if (nzchar(img_path) && file.exists(img_path)) {
    img <- png::readPNG(img_path)
    ch <- dim(img)[1]; cw <- dim(img)[2]
    asp <- cw / ch
    if (asp >= 1) {
      x0 <- 0; x1 <- 1; hh <- 0.5 / asp; y0 <- 0.5 - hh; y1 <- 0.5 + hh
    } else {
      y0 <- 0; y1 <- 1; hw <- 0.5 * asp; x0 <- 0.5 - hw; x1 <- 0.5 + hw
    }
    p <- ggplot2::ggplot() +
      ggplot2::annotation_raster(img, xmin = x0, xmax = x1, ymin = y0, ymax = y1, interpolate = TRUE) +
      ggplot2::coord_fixed(ratio = 1, xlim = c(0, 1), ylim = c(0, 1), expand = FALSE)
    if (overlay_joint) {
      # Registration contract: he_px_x = column, he_px_y = row of the spot centre in the ORIGINAL full-resolution H&E
      # (origin = top-left pixel, x to the right, y DOWNWARD); he_crop_x0 / he_crop_y0 = pixel offset of the raster actually
      # supplied (cropped region) inside the original image. ONE transform places points on the drawn raster.
      pts <- sub_s %>% dplyr::distinct(spot_id, he_px_x, he_px_y, is_joint_high)
      cx0 <- if ("he_crop_x0" %in% colnames(sub_s)) suppressWarnings(as.numeric(na.omit(sub_s$he_crop_x0)[1])) else 0
      cy0 <- if ("he_crop_y0" %in% colnames(sub_s)) suppressWarnings(as.numeric(na.omit(sub_s$he_crop_y0)[1])) else 0
      if (!is.finite(cx0)) cx0 <- 0
      if (!is.finite(cy0)) cy0 <- 0
      pts$nx <- x0 + ((pts$he_px_x - cx0) + 0.5) / cw * (x1 - x0)
      pts$ny <- y1 - ((pts$he_px_y - cy0) + 0.5) / ch * (y1 - y0)
      p <- p + ggplot2::geom_point(data = pts[pts$is_joint_high, , drop = FALSE], ggplot2::aes(nx, ny), colour = "#D7191C", size = 0.85, shape = 16)
    }
    p + ggplot2::theme_void() + ggplot2::theme(plot.margin = ggplot2::margin(6, 4, 4, 4))
  } else {
    pts <- sub_s %>% dplyr::distinct(spot_id, x, y, is_joint_high)
    ggplot2::ggplot(pts, ggplot2::aes(x, y, colour = is_joint_high)) +
      ggplot2::geom_point(size = 0.85) +
      ggplot2::scale_colour_manual(values = c("FALSE" = "#D9D9D9", "TRUE" = "#D7191C")) +
      square_pad_coord(pts$x, pts$y) + ggplot2::theme_void() + ggplot2::theme(legend.position = "none")
  }
}

if (layout_mode == "overlay_grid") {
  sub_s <- df[df$slice_id == slices[1], , drop = FALSE]
  p_left <- make_he_panel(sub_s, overlay_joint = TRUE) +
    ggplot2::labs(title = if (!is.null(style$left_title)) as.character(style$left_title) else paste0(slices[1], " H&E + Joint-High")) +
    ggplot2::theme(plot.title = ggplot2::element_text(hjust = 0.5, size = 8.4, face = "bold", colour = "#111111"))
  sq <- square_pad_coord(sub_s$x, sub_s$y)
  r_tiles <- lapply(feats[seq_len(min(4L, length(feats)))], function(ft) {
    d <- sub_s[sub_s$feature == ft, , drop = FALSE]
    q99 <- as.numeric(quantile(d$value, 0.99, na.rm = TRUE)); mx <- if (q99 > 0) q99 else max(d$value, 1e-6)
    d$sc <- pmin(pmax(d$value / mx, 0), 1); d <- d[order(d$sc), , drop = FALSE]
    ggplot2::ggplot(d, ggplot2::aes(x, y, colour = sc)) +
      ggplot2::geom_point(size = 0.72, shape = 16, stroke = 0) +
      ggplot2::scale_colour_gradientn(colours = pal_spec, limits = c(0, 1)) +
      sq + ggplot2::labs(title = ft) + ggplot2::theme_void() +
      ggplot2::theme(plot.title = ggplot2::element_text(hjust = 0.5, size = 7.8, face = "bold", colour = "#111111", margin = ggplot2::margin(b = 2)),
                     panel.border = ggplot2::element_rect(colour = "#111111", fill = NA, linewidth = 0.6),
                     legend.position = "none", plot.margin = ggplot2::margin(3, 3, 3, 3))
  })
  p_right <- cowplot::plot_grid(plotlist = r_tiles, ncol = 2)
  p_out <- cowplot::plot_grid(p_left, p_right, ncol = 2, rel_widths = c(0.46, 0.54))
  w_def <- 7.4; h_def <- 3.9
} else {
  trips <- lapply(slices, function(sid) {
    sub_s <- df[df$slice_id == sid, , drop = FALSE]
    sq <- square_pad_coord(sub_s$x, sub_s$y)
    p_he <- make_he_panel(sub_s, overlay_joint = FALSE)
    f_tiles <- lapply(feats[seq_len(min(2L, length(feats)))], function(ft) {
      d <- sub_s[sub_s$feature == ft, , drop = FALSE]
      q99 <- as.numeric(quantile(d$value, 0.99, na.rm = TRUE)); mx <- if (q99 > 0) q99 else max(d$value, 1e-6)
      d$sc <- pmin(pmax(d$value, 0), mx); d <- d[order(d$sc), , drop = FALSE]
      ggplot2::ggplot(d, ggplot2::aes(x, y, colour = sc)) +
        ggplot2::geom_point(size = 0.62, shape = 16, stroke = 0) +
        ggplot2::scale_colour_gradientn(colours = pal_spec, limits = c(0, mx), name = ft) +
        sq + ggplot2::theme_void() +
        ggplot2::theme(legend.position = "top", legend.title = ggplot2::element_text(size = 7.0, face = "bold"),
                       legend.text = ggplot2::element_text(size = 6.0), plot.margin = ggplot2::margin(2, 3, 2, 3)) +
        ggplot2::guides(colour = ggplot2::guide_colorbar(direction = "horizontal", title.position = "left", barwidth = grid::unit(1.4, "cm"), barheight = grid::unit(0.18, "cm")))
    })
    cowplot::plot_grid(plotlist = c(list(p_he), f_tiles), ncol = 1 + length(f_tiles), rel_widths = c(0.95, rep(1.02, length(f_tiles))))
  })
  ncol_t <- if (length(slices) >= 2L) 2L else 1L
  p_out <- cowplot::plot_grid(plotlist = trips, ncol = ncol_t)
  w_def <- if (ncol_t == 2L) 10.2 else 6.2
  h_def <- max(2.8, ceiling(length(slices) / ncol_t) * 2.2)
}

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else w_def
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else h_def
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p_out, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p_out, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p_out, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
