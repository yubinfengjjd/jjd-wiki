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
  ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = width_in, height = height_in, dpi = dpi, bg = "white")
  grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = width_in, height = height_in, bg = "white")
  print(p)
  grDevices::dev.off()
  grDevices::svg(file.path(out_dir, "figure.svg"), width = width_in, height = height_in, bg = "white")
  print(p)
  grDevices::dev.off()
}

pt2mm <- function(pt) pt / ggplot2::.pt

recycle_pal <- function(pal, n) {
  if (length(pal) >= n) return(pal[seq_len(n)])
  grDevices::colorRampPalette(pal)(n)
}

suppressPackageStartupMessages({
  library(patchwork)
  library(cowplot)
  library(scales)
  library(grid)
})

cli <- parse_cli()
st <- load_style(cli$style, list(
  width_in = 7.4, height_in = 6.2, dpi = 300,
  title = "",
  ncol = 3,
  genes = character(0),
  bg_color = "#EAEAEA",
  pt_size = 0.50,
  exp_palette = c("#EBEBEB", "#E4B2B2", "#C75656", "#9B1D2C"),
  max_cutoff_q = 0.98,
  italic_titles = TRUE,
  font_size = 10.5
))

df <- utils::read.csv(file.path(cli$data, "render-umap-feature-long.csv"), stringsAsFactors = FALSE, check.names = FALSE)
stopifnot(all(c("cell_id", "umap_1", "umap_2", "group", "feature", "value") %in% colnames(df)))
df <- df[is.finite(df$umap_1) & is.finite(df$umap_2) & is.finite(df$value) & !is.na(df$feature), , drop = FALSE]
stopifnot(nrow(df) >= 3L)

obs_feats <- unique(as.character(df$feature))
req_feats <- as.character(unlist(st$genes))
feats <- if (length(req_feats) > 0L && any(req_feats %in% obs_feats)) {
  req_feats[req_feats %in% obs_feats]
} else {
  obs_feats
}
n_f <- length(feats)
stopifnot(n_f >= 1L)

bg_coords <- df %>% dplyr::distinct(cell_id, .keep_all = TRUE) %>% dplyr::select(umap_1, umap_2)
pal_exp <- unlist(st$exp_palette)
q_hi <- as.numeric(st$max_cutoff_q)
pt_sz <- as.numeric(st$pt_size)
if (nrow(bg_coords) > 5000L) pt_sz <- min(pt_sz, 0.25)
fs <- as.numeric(st$font_size)
t_face <- if (isTRUE(st$italic_titles)) "bold.italic" else "bold"

panels <- lapply(feats, function(gn) {
  sub <- df[df$feature == gn, , drop = FALSE]
  pos <- sub[sub$value > 0, , drop = FALSE]
  if (nrow(pos) == 0L || max(pos$value, na.rm = TRUE) <= 0) {
    # All-zero sparse gene: render uniform grey background cleanly without scale collapse!
    ggplot2::ggplot(bg_coords, ggplot2::aes(x = umap_1, y = umap_2)) +
      ggplot2::geom_point(colour = st$bg_color, size = pt_sz, alpha = 0.85, shape = 16, stroke = 0) +
      ggplot2::labs(title = gn) +
      ggplot2::theme_void(base_size = fs, base_family = "sans") +
      ggplot2::theme(
        plot.background = ggplot2::element_rect(fill = "white", colour = NA),
        plot.title      = ggplot2::element_text(hjust = 0.5, face = t_face, size = fs * 1.05, colour = "#111111", margin = ggplot2::margin(b = 2)),
        plot.margin     = ggplot2::margin(3, 3, 3, 3)
      )
  } else {
    cap <- as.numeric(stats::quantile(pos$value, probs = q_hi, na.rm = TRUE))
    if (!is.finite(cap) || cap <= 0) cap <- max(pos$value, na.rm = TRUE)
    pos$val_norm <- pmin(pmax(pos$value / cap, 0), 1)
    pos <- pos[order(pos$val_norm), , drop = FALSE]
    ggplot2::ggplot() +
      ggplot2::geom_point(data = bg_coords, ggplot2::aes(x = umap_1, y = umap_2),
                          colour = st$bg_color, size = pt_sz, alpha = 0.85, shape = 16, stroke = 0) +
      ggplot2::geom_point(data = pos, ggplot2::aes(x = umap_1, y = umap_2, colour = val_norm),
                          size = pt_sz * 1.08, alpha = 0.94, shape = 16, stroke = 0) +
      ggplot2::scale_colour_gradientn(colors = pal_exp, limits = c(0, 1), oob = scales::squish) +
      ggplot2::labs(title = gn) +
      ggplot2::theme_void(base_size = fs, base_family = "sans") +
      ggplot2::theme(
        plot.background = ggplot2::element_rect(fill = "white", colour = NA),
        plot.title      = ggplot2::element_text(hjust = 0.5, face = t_face, size = fs * 1.05, colour = "#111111", margin = ggplot2::margin(b = 2)),
        legend.position = "none",
        plot.margin     = ggplot2::margin(3, 3, 3, 3)
      )
  }
})

ncol_use <- max(1L, min(as.integer(st$ncol), n_f))
nrow_use <- ceiling(n_f / ncol_use)
n_slots <- ncol_use * nrow_use
if (n_f < n_slots) {
  for (k in seq_len(n_slots - n_f)) panels[[length(panels) + 1L]] <- patchwork::plot_spacer()
}

p_grid <- patchwork::wrap_plots(panels, ncol = ncol_use, nrow = nrow_use) +
  patchwork::plot_annotation(
    title = if (nzchar(st$title)) st$title else NULL,
    theme = ggplot2::theme(
      plot.background = ggplot2::element_rect(fill = "white", colour = NA),
      plot.title      = ggplot2::element_text(size = fs * 1.20, face = "bold", hjust = 0.5, colour = "#111111", margin = ggplot2::margin(b = 4)),
      plot.margin     = ggplot2::margin(6, 2, 4, 6)
    )
  )

# Crisp shared vertical Exp. (min / max) colorbar on right (matching Fig. 1C!)
cbar_df <- data.frame(x = 1, y = seq(0.32, 0.78, length.out = 80), val = seq(0, 1, length.out = 80))
p_cbar <- ggplot2::ggplot(cbar_df, ggplot2::aes(x = x, y = y, fill = val)) +
  ggplot2::geom_tile(width = 0.55) +
  ggplot2::annotate("rect", xmin = 0.725, xmax = 1.275, ymin = 0.315, ymax = 0.785,
                    fill = NA, colour = "#111111", linewidth = 0.55) +
  ggplot2::scale_fill_gradientn(colors = pal_exp) +
  ggplot2::scale_y_continuous(limits = c(0, 1), breaks = c(0.33, 0.77), labels = c("min", "max"),
                              position = "right", expand = c(0, 0)) +
  ggplot2::scale_x_continuous(expand = c(0, 0)) +
  ggplot2::coord_cartesian(xlim = c(0.55, 1.45), ylim = c(0, 1), clip = "off") +
  ggplot2::annotate("text", x = 1.0, y = 0.85, label = "Exp.", size = pt2mm(fs * 0.96), fontface = "bold", colour = "#111111") +
  ggplot2::theme_void(base_size = fs, base_family = "sans") +
  ggplot2::theme(
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    legend.position   = "none",
    axis.text.y.right = ggplot2::element_text(size = fs * 0.84, colour = "#111111", margin = ggplot2::margin(l = 3)),
    plot.margin       = ggplot2::margin(8, 16, 4, 2)
  )

p_all <- cowplot::plot_grid(p_grid, p_cbar, nrow = 1, rel_widths = c(0.86, 0.14)) +
  ggplot2::theme(plot.background = ggplot2::element_rect(fill = "white", colour = NA))

w_use <- max(as.numeric(st$width_in), ncol_use * 2.15 + 1.05)
h_use <- max(as.numeric(st$height_in), nrow_use * 2.05 + (if (nzchar(st$title)) 0.45 else 0.15))
save_ggplot_all(p_all, cli$out, w_use, h_use, as.integer(st$dpi))
