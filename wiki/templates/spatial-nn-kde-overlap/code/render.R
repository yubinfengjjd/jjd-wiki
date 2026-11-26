suppressPackageStartupMessages({
  library(ggplot2)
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
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else 5.6
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 6.6
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
title_txt <- if (!is.null(style$title)) as.character(style$title) else "Visium Cross-Spot NN Common-BW KDE Overlap"

nn_dist <- readr::read_csv(file.path(data_dir, "spatial_nn_distances.csv"), show_col_types = FALSE)
nn_ovlp <- readr::read_csv(file.path(data_dir, "spatial_nn_overlap.csv"), show_col_types = FALSE)
coenr   <- readr::read_csv(file.path(data_dir, "spatial_coenrichment.csv"), show_col_types = FALSE)

nn_cs <- nn_dist %>%
  dplyr::filter(distance_mode == "cross_spot_exclude_self", is.finite(dist_um))
stopifnot(nrow(nn_cs) >= 100, stats::sd(nn_cs$dist_um) > 0)

cohorts <- unique(nn_cs$ln_status)
qtypes  <- sort(unique(nn_cs$query_type))
stopifnot(length(qtypes) == 2)

kde_rows <- list()
ov_ribbon_rows <- list()
ov_summary_rows <- list()

for (st in cohorts) {
  d1 <- nn_cs$dist_um[nn_cs$ln_status == st & nn_cs$query_type == qtypes[1]]
  d2 <- nn_cs$dist_um[nn_cs$ln_status == st & nn_cs$query_type == qtypes[2]]
  all_d <- c(d1, d2)
  bw <- max(1.06 * stats::sd(all_d) * (length(all_d)^(-0.2)), 10)
  lo <- 0
  hi <- max(all_d) + 3 * bw
  n_grid <- 1024L
  k1 <- stats::density(d1, bw = bw, from = lo, to = hi, n = n_grid)
  k2 <- stats::density(d2, bw = bw, from = lo, to = hi, n = n_grid)
  dx <- (hi - lo) / (n_grid - 1)
  f1 <- k1$y / (sum(k1$y) * dx)
  f2 <- k2$y / (sum(k2$y) * dx)
  ov_calc <- sum(pmin(f1, f2)) * dx

  ref_row <- nn_ovlp %>% dplyr::filter(distance_mode == "cross_spot_exclude_self", ln_status == st)
  if (nrow(ref_row) > 0 && is.finite(ref_row$kde_overlap_area[1])) {
    stopifnot(abs(ov_calc - ref_row$kde_overlap_area[1]) < 0.01)
  }

  ln_lbl <- gsub("\\(", " (", st)
  lbl1 <- gsub("_to_", " -> ", qtypes[1])
  lbl2 <- gsub("_to_", " -> ", qtypes[2])

  kde_rows[[paste0(st, "_1")]] <- data.frame(x = k1$x, y = f1, q_lbl = lbl1, ln_lbl = ln_lbl)
  kde_rows[[paste0(st, "_2")]] <- data.frame(x = k2$x, y = f2, q_lbl = lbl2, ln_lbl = ln_lbl)
  ov_ribbon_rows[[st]] <- data.frame(x = k1$x, ymin = 0, ymax = pmin(f1, f2), ln_lbl = ln_lbl)

  co_row <- coenr %>% dplyr::filter(grepl("^POOLED_", sample_id), ln_status == st)
  co_txt <- if (nrow(co_row) > 0 && is.finite(co_row$pct_malig_coenriched_same_spot[1])) {
    sprintf("\nSame-spot co-enrich: %.1f%%", co_row$pct_malig_coenriched_same_spot[1] * 100)
  } else {
    ""
  }
  ov_summary_rows[[st]] <- data.frame(
    ln_lbl = ln_lbl,
    annot = sprintf("%s\nCross-spot Overlap: %.3f%s", ln_lbl, ov_calc, co_txt)
  )
}

kde_df <- dplyr::bind_rows(kde_rows)
rib_df <- dplyr::bind_rows(ov_ribbon_rows)
ov_df  <- dplyr::bind_rows(ov_summary_rows)
q_lvls <- unique(kde_df$q_lbl)
kde_df$q_lbl <- factor(kde_df$q_lbl, levels = q_lvls)

pal_q <- setNames(c("#9E2B38", "#2B5C8F"), q_lvls)
lty_q <- setNames(c("solid", "dashed"), q_lvls)

p <- ggplot2::ggplot(kde_df, ggplot2::aes(x = x, y = y, color = q_lbl, linetype = q_lbl)) +
  ggplot2::geom_ribbon(data = rib_df, ggplot2::aes(x = x, ymin = ymin, ymax = ymax),
                       inherit.aes = FALSE, fill = "#D9DEE5", alpha = 0.55) +
  ggplot2::geom_line(linewidth = 0.85) +
  ggplot2::geom_text(data = ov_df, ggplot2::aes(x = Inf, y = Inf, label = annot),
                     inherit.aes = FALSE, hjust = 1.06, vjust = 1.18, size = 2.6,
                     colour = "#111111", lineheight = 1.08) +
  ggplot2::facet_wrap(~ln_lbl, ncol = 1, scales = "free_y") +
  ggplot2::scale_color_manual(values = pal_q, name = NULL) +
  ggplot2::scale_linetype_manual(values = lty_q, name = NULL) +
  ggplot2::coord_cartesian(xlim = c(0, 420)) +
  ggplot2::labs(
    title = title_txt,
    subtitle = "cross_spot_exclude_self (55 um Visium; Silverman common-BW unit-area KDE)",
    x = "Cross-spot NN distance (um)",
    y = "Probability Density"
  ) +
  ggplot2::theme_classic(base_size = 8.2, base_family = "sans") +
  ggplot2::theme(
    plot.background = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background = ggplot2::element_rect(fill = "white", colour = NA),
    axis.line = ggplot2::element_line(colour = "#222222", linewidth = 0.45),
    strip.background = ggplot2::element_blank(),
    strip.text = ggplot2::element_blank(),
    plot.title = ggplot2::element_text(size = 9.0, face = "bold", hjust = 0.5),
    plot.subtitle = ggplot2::element_text(size = 6.8, colour = "#555555", hjust = 0.5),
    legend.position = "top",
    legend.key.width = grid::unit(14, "pt"),
    legend.text = ggplot2::element_text(size = 6.8),
    plot.margin = ggplot2::margin(8, 10, 6, 8)
  )

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
