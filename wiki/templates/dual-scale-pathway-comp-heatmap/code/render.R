suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(readr)
  library(jsonlite)
  library(scales)
  library(patchwork)
  library(cowplot)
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
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else 11.4
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 3.4
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
title_txt <- if (!is.null(style$title)) as.character(style$title) else ""

mhm_df <- readr::read_csv(file.path(data_dir, "macro_pathway_summary.csv"), show_col_types = FALSE)
pol_df <- readr::read_csv(file.path(data_dir, "macro_cell_metadata.csv"), show_col_types = FALSE)

g_m12  <- mhm_df %>% dplyr::filter(category == "M1M2")
g_csea <- mhm_df %>% dplyr::filter(category == "CancerSEA")
stopifnot(
  nrow(g_m12) >= 4, nrow(g_csea) >= 8, nrow(pol_df) >= 20,
  all(is.finite(g_m12$mean)), stats::sd(g_m12$mean) > 0,
  all(is.finite(g_csea$mean)), stats::sd(g_csea$mean) > 0
)

mac_y_ord <- c("APOC1+ TAM", "C1Q+ TAM", "Cycling Mye", "SPP1+ TAM")
mac_y_ord <- intersect(mac_y_ord, unique(g_m12$subtype))
if (length(mac_y_ord) == 0) mac_y_ord <- sort(unique(g_m12$subtype))

g_m12  <- g_m12 %>% dplyr::mutate(subtype = factor(subtype, levels = mac_y_ord))
g_csea <- g_csea %>% dplyr::mutate(subtype = factor(subtype, levels = mac_y_ord))

theme_npj_base <- function(base_size = 6.6) {
  ggplot2::theme_classic(base_size = base_size, base_family = "sans") +
    ggplot2::theme(
      plot.background  = ggplot2::element_rect(fill = "white", colour = NA),
      panel.background = ggplot2::element_rect(fill = "white", colour = NA),
      axis.line        = ggplot2::element_line(colour = "#222222", linewidth = 0.4),
      axis.ticks       = ggplot2::element_line(colour = "#222222", linewidth = 0.35),
      axis.text        = ggplot2::element_text(colour = "#1A1A1A"),
      legend.background = ggplot2::element_blank()
    )
}

p_G1 <- ggplot2::ggplot(g_m12, ggplot2::aes(x = signature, y = subtype, fill = mean)) +
  ggplot2::geom_tile(colour = "white", linewidth = 0.55) +
  ggplot2::geom_text(ggplot2::aes(label = sprintf("%.3f", mean)), size = 1.9, colour = "white", fontface = "bold") +
  ggplot2::scale_fill_gradientn(colors = c("#4E9A84", "#A4C97A", "#DFD95B", "#DF7E4D", "#BF3B33"),
                                name = "M1/M2", breaks = scales::pretty_breaks(n = 3)) +
  ggplot2::scale_x_discrete(expand = c(0, 0)) + ggplot2::scale_y_discrete(expand = c(0, 0)) +
  ggplot2::guides(fill = ggplot2::guide_colorbar(barwidth = grid::unit(1.3, "cm"), barheight = grid::unit(0.18, "cm"),
                                                 title.position = "top", title.hjust = 0.5)) +
  theme_npj_base(6.6) +
  ggplot2::theme(axis.line = ggplot2::element_blank(), axis.ticks = ggplot2::element_blank(), axis.title = ggplot2::element_blank(),
                 axis.text.y = ggplot2::element_text(size = 6.5, face = "italic"),
                 axis.text.x = ggplot2::element_text(angle = 40, hjust = 1, size = 6.0),
                 legend.position = "top", legend.title = ggplot2::element_text(size = 5.6, face = "bold"),
                 legend.text = ggplot2::element_text(size = 5.0), legend.margin = ggplot2::margin(0, 0, -2, 0),
                 plot.margin = ggplot2::margin(4, 2, 2, 4))

p_G2 <- ggplot2::ggplot(g_csea, ggplot2::aes(x = signature, y = subtype, fill = mean)) +
  ggplot2::geom_tile(colour = "white", linewidth = 0.55) +
  ggplot2::geom_text(ggplot2::aes(label = sprintf("%.3f", mean)), size = 1.7, colour = "white", fontface = "bold") +
  ggplot2::scale_fill_gradientn(colors = c("#F2E08C", "#F2B03F", "#E5854B", "#BE4469", "#67001E"),
                                name = "CancerSEA UCell", breaks = scales::pretty_breaks(n = 4)) +
  ggplot2::scale_x_discrete(expand = c(0, 0)) + ggplot2::scale_y_discrete(expand = c(0, 0)) +
  ggplot2::guides(fill = ggplot2::guide_colorbar(barwidth = grid::unit(3.0, "cm"), barheight = grid::unit(0.18, "cm"),
                                                 title.position = "left", title.vjust = 0.8)) +
  theme_npj_base(6.6) +
  ggplot2::theme(axis.line = ggplot2::element_blank(), axis.ticks = ggplot2::element_blank(), axis.title = ggplot2::element_blank(),
                 axis.text.y = ggplot2::element_blank(),
                 axis.text.x = ggplot2::element_text(angle = 42, hjust = 1, size = 5.8),
                 legend.position = "top", legend.title = ggplot2::element_text(size = 5.6, face = "bold"),
                 legend.text = ggplot2::element_text(size = 5.0), legend.margin = ggplot2::margin(0, 0, -2, 0),
                 plot.margin = ggplot2::margin(4, 5, 2, 2))

g_tiss <- pol_df %>%
  dplyr::count(mye_subtype, tissue_group) %>%
  dplyr::group_by(mye_subtype) %>%
  dplyr::mutate(prop = n / sum(n),
                mye_subtype = factor(mye_subtype, levels = mac_y_ord),
                tissue_group = factor(tissue_group, levels = c("ANT", "Tumor(LN-)", "Tumor(LN+)")))

p_G3 <- ggplot2::ggplot(g_tiss, ggplot2::aes(x = prop, y = mye_subtype, fill = tissue_group)) +
  ggplot2::geom_col(width = 0.68, position = "fill") +
  ggplot2::scale_fill_manual(values = c("ANT" = "#92B9DA", "Tumor(LN-)" = "#486D87", "Tumor(LN+)" = "#B1DB87"), name = "Tissue") +
  ggplot2::scale_x_continuous(breaks = c(0, 0.5, 1), labels = c("0", ".5", "1"), expand = c(0.03, 0.03)) +
  ggplot2::labs(x = "Tissue", y = NULL) +
  theme_npj_base(6.6) +
  ggplot2::theme(axis.text.y = ggplot2::element_blank(), axis.ticks.y = ggplot2::element_blank(),
                 axis.text.x = ggplot2::element_text(size = 5.4),
                 legend.position = "none", plot.margin = ggplot2::margin(20, 6, 2, 5))

PAL_SAMPLES5 <- c(
  "Patient 01# ANT"        = "#5A7EA3",
  "Patient 01# Tumor(LN-)" = "#94C1D0",
  "Patient 02# Tumor(LN+)" = "#E5854B",
  "Patient 03# ANT"        = "#A8CF87",
  "Patient 03# Tumor(LN-)" = "#D65A5A"
)
g_samp <- pol_df %>%
  dplyr::count(mye_subtype, sample_id) %>%
  dplyr::group_by(mye_subtype) %>%
  dplyr::mutate(prop = n / sum(n), mye_subtype = factor(mye_subtype, levels = mac_y_ord))

p_G4 <- ggplot2::ggplot(g_samp, ggplot2::aes(x = prop, y = mye_subtype, fill = sample_id)) +
  ggplot2::geom_col(width = 0.68, position = "fill") +
  ggplot2::scale_fill_manual(values = PAL_SAMPLES5, name = "Sample") +
  ggplot2::scale_x_continuous(breaks = c(0, 0.5, 1), labels = c("0", ".5", "1"), expand = c(0.03, 0.03)) +
  ggplot2::labs(x = "Sample", y = NULL) +
  theme_npj_base(6.6) +
  ggplot2::theme(axis.text.y = ggplot2::element_blank(), axis.ticks.y = ggplot2::element_blank(),
                 axis.text.x = ggplot2::element_text(size = 5.4),
                 legend.position = "none", plot.margin = ggplot2::margin(20, 6, 2, 5))

g_cnt <- pol_df %>%
  dplyr::count(mye_subtype, name = "cnt") %>%
  dplyr::mutate(mye_subtype = factor(mye_subtype, levels = mac_y_ord))

p_G5 <- ggplot2::ggplot(g_cnt, ggplot2::aes(x = cnt, y = mye_subtype)) +
  ggplot2::geom_col(width = 0.68, fill = "#B1DB87", colour = "#444444", linewidth = 0.25) +
  ggplot2::geom_text(ggplot2::aes(label = cnt), hjust = -0.15, size = 2.1, colour = "#222222") +
  ggplot2::scale_x_continuous(breaks = c(0, 300, 600), expand = ggplot2::expansion(mult = c(0.02, 0.30))) +
  ggplot2::labs(x = "Count", y = NULL) +
  theme_npj_base(6.6) +
  ggplot2::theme(axis.text.y = ggplot2::element_blank(), axis.ticks.y = ggplot2::element_blank(),
                 axis.text.x = ggplot2::element_text(size = 5.4),
                 plot.margin = ggplot2::margin(20, 4, 2, 5))

key_g_df <- data.frame(
  y = c(10.2, 9.2, 8.2, 7.2, 5.8, 4.8, 3.8, 2.8, 1.8, 0.8),
  lbl = c("Tissue", "ANT", "Tumor(LN-)", "Tumor(LN+)",
          "Sample", "P01 ANT", "P01 T(LN-)", "P02 T(LN+)", "P03 ANT", "P03 T(LN-)"),
  col = c(NA, "#92B9DA", "#486D87", "#B1DB87", NA, unname(PAL_SAMPLES5)),
  is_hdr = c(TRUE, FALSE, FALSE, FALSE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE),
  stringsAsFactors = FALSE
)
p_G_key <- ggplot2::ggplot(key_g_df, ggplot2::aes(y = y)) +
  ggplot2::geom_tile(data = dplyr::filter(key_g_df, !is_hdr), ggplot2::aes(x = 0.14, fill = I(col)),
                     width = 0.18, height = 0.68, colour = "#444444", linewidth = 0.2) +
  ggplot2::geom_text(data = dplyr::filter(key_g_df, is_hdr), ggplot2::aes(x = 0.04, label = lbl),
                     hjust = 0, size = 2.1, fontface = "bold", colour = "#111111") +
  ggplot2::geom_text(data = dplyr::filter(key_g_df, !is_hdr), ggplot2::aes(x = 0.28, label = lbl),
                     hjust = 0, size = 1.9, colour = "#222222") +
  ggplot2::scale_x_continuous(limits = c(0, 1.15), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = c(0, 11), expand = c(0, 0)) +
  ggplot2::theme_void() + ggplot2::theme(plot.margin = ggplot2::margin(6, 2, 6, 0))

body <- (p_G1 | p_G2 | p_G3 | p_G4 | p_G5 | p_G_key) +
  patchwork::plot_layout(widths = c(0.13, 0.45, 0.10, 0.10, 0.10, 0.12))

if (nzchar(title_txt)) {
  hdr <- ggplot2::ggplot() +
    ggplot2::annotate("text", x = 0.5, y = 0.5, label = title_txt, size = 3.0, fontface = "bold", colour = "#111111") +
    ggplot2::theme_void()
  p_final <- cowplot::plot_grid(hdr, body, ncol = 1, rel_heights = c(0.09, 0.91))
} else {
  p_final <- body
}

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p_final, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p_final, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p_final, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
