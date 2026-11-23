suppressPackageStartupMessages({
  library(ggplot2); library(dplyr); library(readr); library(jsonlite)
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
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else 6.0
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 5.2
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

df <- readr::read_csv(file.path(data_dir, "sample_proportion_corr.csv"), show_col_types = FALSE) %>%
  dplyr::arrange(cnbp_prop) %>%
  dplyr::mutate(track_idx = dplyr::row_number(), val_norm = cnbp_prop / max(cnbp_prop, 1e-6))

n_tr <- nrow(df)
r_inner <- 1.0
r_step  <- 0.34
bar_w   <- 0.24
cond_pal <- c("AS" = "#F0B7B7", "OA" = "#7D95C4", "PsA" = "#A9D18E", "RA" = "#4E9A51")

poly_rows <- list()
bg_rows <- list()
for (i in seq_len(n_tr)) {
  r0 <- r_inner + (i - 1) * r_step
  r1 <- r0 + bar_w
  # Background grey 90-degree track
  th_bg <- seq(pi / 2, 0, length.out = 50)
  bg_rows[[i]] <- data.frame(
    id = i,
    x = c(r0 * cos(th_bg), r1 * cos(rev(th_bg))),
    y = c(r0 * sin(th_bg), r1 * sin(rev(th_bg)))
  )
  # Filled arc proportional to value (90 deg -> 90*(1 - 0.85*val_norm))
  ang_end <- (pi / 2) * (1 - 0.88 * df$val_norm[i])
  th_fg <- seq(pi / 2, ang_end, length.out = 50)
  poly_rows[[i]] <- data.frame(
    id = i, condition = df$condition[i],
    x = c(r0 * cos(th_fg), r1 * cos(rev(th_fg))),
    y = c(r0 * sin(th_fg), r1 * sin(rev(th_fg)))
  )
}
bg_df <- dplyr::bind_rows(bg_rows)
fg_df <- dplyr::bind_rows(poly_rows)
lbl_df <- df %>%
  dplyr::mutate(r_mid = r_inner + (track_idx - 1) * r_step + bar_w / 2,
                lbl = sprintf("%s (%.1f%%)", orig.ident, 100 * cnbp_prop))
r_max <- r_inner + n_tr * r_step + 0.3

p <- ggplot2::ggplot() +
  ggplot2::geom_polygon(data = bg_df, ggplot2::aes(x = x, y = y, group = id), fill = "#EDF2F7", color = NA) +
  ggplot2::geom_polygon(data = fg_df, ggplot2::aes(x = x, y = y, group = id, fill = condition), color = "white", linewidth = 0.25) +
  ggplot2::geom_text(data = lbl_df, ggplot2::aes(x = -0.08, y = r_mid, label = lbl), hjust = 1, size = 2.8, fontface = "bold", color = "#111111") +
  ggplot2::scale_fill_manual(values = cond_pal, name = "Condition") +
  ggplot2::coord_fixed(xlim = c(-r_max * 0.72, r_max * 1.05), ylim = c(-0.15, r_max * 1.05), clip = "off") +
  ggplot2::labs(title = if (!is.null(style$title)) style$title else "Radial Arc Track") +
  ggplot2::theme_void() +
  ggplot2::theme(plot.title = ggplot2::element_text(size = 10.5, face = "bold", hjust = 0.5),
                 legend.position = "bottom", plot.background = ggplot2::element_rect(fill = "white", color = NA))

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
