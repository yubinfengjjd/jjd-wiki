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
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else 4.2
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 6.2
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

nn_path <- if (file.exists(file.path(data_dir, "spatial-nn-distance-table.csv"))) {
  file.path(data_dir, "spatial-nn-distance-table.csv")
} else {
  file.path(data_dir, "spatial_nn_distances.csv")
}
nn_dist <- as.data.frame(readr::read_csv(nn_path, show_col_types = FALSE))
grp_col <- if ("group" %in% colnames(nn_dist)) "group" else "ln_status"
nn_dist$.grp <- as.character(nn_dist[[grp_col]])

co_path <- file.path(data_dir, "spatial_coenrichment.csv")
coenr <- if (file.exists(co_path)) as.data.frame(readr::read_csv(co_path, show_col_types = FALSE)) else NULL

nn_cs <- nn_dist %>%
  dplyr::filter(distance_mode == "cross_spot_exclude_self", is.finite(dist_um))
stopifnot(nrow(nn_cs) >= 30L, stats::sd(nn_cs$dist_um) > 0)

cohorts <- unique(nn_cs$.grp)
qtypes  <- sort(unique(as.character(nn_cs$query_type)))
stopifnot(length(qtypes) == 2L, length(cohorts) >= 1L)

min_sym <- "\u2212"
mu_sym  <- "\u03BC"

fmt_grp <- function(s) gsub("-", min_sym, gsub("\\(", " (", s))
fmt_q   <- function(s) {
  if (s == "SPP1TAM_to_SPP1TAM") return("SPP1+TAM")
  if (s == "TM4SF1Malig_to_SPP1TAM") return("TM4SF1+Malig")
  gsub("_to_", " -> ", s)
}

kde_rows <- list()
rib_rows <- list()
ov_rows  <- list()

for (st in cohorts) {
  d1 <- nn_cs$dist_um[nn_cs$.grp == st & nn_cs$query_type == qtypes[1]]
  d2 <- nn_cs$dist_um[nn_cs$.grp == st & nn_cs$query_type == qtypes[2]]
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
  stopifnot(is.finite(ov_calc), ov_calc >= 0, ov_calc <= 1.05)

  ln_lbl <- fmt_grp(st)
  lbl1 <- fmt_q(qtypes[1])
  lbl2 <- fmt_q(qtypes[2])

  kde_rows[[paste0(st, "_1")]] <- data.frame(x = k1$x, y = f1, q_lbl = lbl1, ln_lbl = ln_lbl, stringsAsFactors = FALSE)
  kde_rows[[paste0(st, "_2")]] <- data.frame(x = k2$x, y = f2, q_lbl = lbl2, ln_lbl = ln_lbl, stringsAsFactors = FALSE)
  rib_rows[[st]] <- data.frame(x = k1$x, ymin = 0, ymax = pmin(f1, f2), ln_lbl = ln_lbl, stringsAsFactors = FALSE)

  co_txt <- ""
  if (!is.null(coenr)) {
    cg_col <- if ("group" %in% colnames(coenr)) "group" else "ln_status"
    co_row <- coenr[grepl("^POOLED_", as.character(coenr$sample_id)) & as.character(coenr[[cg_col]]) == st, , drop = FALSE]
    if (nrow(co_row) > 0L && is.finite(co_row$pct_malig_coenriched_same_spot[1])) {
      co_txt <- sprintf("\nSame-spot co-enrich: %.1f%%", co_row$pct_malig_coenriched_same_spot[1] * 100)
    }
  }
  ov_rows[[st]] <- data.frame(
    ln_lbl = ln_lbl,
    hdr    = ln_lbl,
    annot  = sprintf("Cross-spot Overlap: %.3f%s", ov_calc, co_txt),
    stringsAsFactors = FALSE
  )
}

ln_lvls <- unique(vapply(cohorts, fmt_grp, character(1)))
q_lvls  <- c(fmt_q(qtypes[1]), fmt_q(qtypes[2]))
kde_df  <- dplyr::bind_rows(kde_rows) %>%
  dplyr::mutate(q_lbl = factor(q_lbl, levels = q_lvls), ln_lbl = factor(ln_lbl, levels = ln_lvls))
rib_df  <- dplyr::bind_rows(rib_rows) %>% dplyr::mutate(ln_lbl = factor(ln_lbl, levels = ln_lvls))
ov_df   <- dplyr::bind_rows(ov_rows)  %>% dplyr::mutate(ln_lbl = factor(ln_lbl, levels = ln_lvls))

x_hi <- max(420, ceiling(stats::quantile(nn_cs$dist_um, 0.995, na.rm = TRUE) / 50) * 50)
x_brks <- pretty(c(0, x_hi), n = 4)

pal_q <- setNames(c("#9E2B38", "#3D4652"), q_lvls)
lty_q <- setNames(c("solid", "dashed"), q_lvls)

h_out <- if (length(cohorts) > 2L) max(h_in, length(cohorts) * 2.55) else h_in

p <- ggplot2::ggplot(kde_df, ggplot2::aes(x = x, y = y, colour = q_lbl, fill = q_lbl, linetype = q_lbl)) +
  ggplot2::geom_ribbon(data = rib_df, ggplot2::aes(x = x, ymin = ymin, ymax = ymax),
                       inherit.aes = FALSE, fill = "#DCE1E8", alpha = 0.60) +
  ggplot2::geom_area(alpha = 0.14, position = "identity", colour = NA) +
  ggplot2::geom_line(linewidth = 0.85) +
  ggplot2::geom_text(data = ov_df, ggplot2::aes(x = x_hi * 0.985, y = Inf, label = hdr),
                     inherit.aes = FALSE, hjust = 1, vjust = 1.35, size = 3.2, fontface = "bold", colour = "#111111") +
  ggplot2::geom_text(data = ov_df, ggplot2::aes(x = x_hi * 0.985, y = Inf, label = annot),
                     inherit.aes = FALSE, hjust = 1, vjust = 2.05, size = 2.6, colour = "#222222", lineheight = 1.08) +
  ggplot2::facet_wrap(~ln_lbl, ncol = 1, scales = "free_y") +
  ggplot2::scale_colour_manual(values = pal_q, name = NULL) +
  ggplot2::scale_fill_manual(values = pal_q, name = NULL) +
  ggplot2::scale_linetype_manual(values = lty_q, name = NULL) +
  ggplot2::coord_cartesian(xlim = c(0, x_hi)) +
  ggplot2::scale_x_continuous(breaks = x_brks, expand = c(0.01, 0)) +
  ggplot2::scale_y_continuous(expand = ggplot2::expansion(mult = c(0, 0.22))) +
  ggplot2::labs(x = paste0("Cross-spot Nearest-Neighbor Distance (", mu_sym, "m)"), y = "Probability Density") +
  ggplot2::theme_classic(base_size = 9.5, base_family = "sans") +
  ggplot2::theme(
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    axis.line         = ggplot2::element_line(colour = "#111111", linewidth = 0.72),
    axis.ticks        = ggplot2::element_line(colour = "#111111", linewidth = 0.60),
    strip.background  = ggplot2::element_blank(),
    strip.text        = ggplot2::element_blank(),
    legend.position   = "top",
    legend.key.width  = grid::unit(16, "pt"),
    legend.text       = ggplot2::element_text(size = 8.6, colour = "#111111"),
    legend.margin     = ggplot2::margin(2, 0, 0, 0),
    panel.spacing     = grid::unit(12, "pt"),
    axis.title        = ggplot2::element_text(size = 9.4, colour = "#111111"),
    axis.text         = ggplot2::element_text(size = 8.4, colour = "#111111"),
    plot.margin       = ggplot2::margin(10, 10, 6, 8)
  )

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_out, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_out, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_out, device = grDevices::svg, bg = "white")
