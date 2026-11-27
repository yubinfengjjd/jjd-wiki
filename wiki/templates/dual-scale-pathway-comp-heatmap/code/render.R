suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(readr)
  library(jsonlite)
  library(scales)
  library(patchwork)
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

if (file.exists(file.path(data_dir, "pathway-score-table.csv"))) {
  pw_raw <- as.data.frame(readr::read_csv(file.path(data_dir, "pathway-score-table.csv"), show_col_types = FALSE))
  mhm_df <- data.frame(
    subtype   = as.character(if ("cell_type" %in% colnames(pw_raw)) pw_raw$cell_type else pw_raw$entity_id),
    category  = as.character(if ("category" %in% colnames(pw_raw)) pw_raw$category else pw_raw$group),
    signature = as.character(pw_raw$pathway),
    mean      = as.numeric(if ("score_ucell" %in% colnames(pw_raw)) pw_raw$score_ucell else if ("score_aucell" %in% colnames(pw_raw)) pw_raw$score_aucell else pw_raw$score_ssgsea),
    stringsAsFactors = FALSE
  )
} else {
  mhm_df <- as.data.frame(readr::read_csv(file.path(data_dir, "macro_pathway_summary.csv"), show_col_types = FALSE))
}

use_prop_table <- file.exists(file.path(data_dir, "render-cell-proportions.csv"))
if (use_prop_table) {
  prop_df <- as.data.frame(readr::read_csv(file.path(data_dir, "render-cell-proportions.csv"), show_col_types = FALSE))
  pol_df <- NULL
} else {
  pol_df <- as.data.frame(readr::read_csv(file.path(data_dir, "macro_cell_metadata.csv"), show_col_types = FALSE))
  prop_df <- NULL
}

cats <- unique(as.character(mhm_df$category))
stopifnot(length(cats) >= 2L)
cat1 <- if ("M1M2" %in% cats) "M1M2" else cats[1]
cat2 <- if ("CancerSEA" %in% cats) "CancerSEA" else setdiff(cats, cat1)[1]

g1 <- mhm_df %>% dplyr::filter(category == cat1)
g2 <- mhm_df %>% dplyr::filter(category == cat2)
stopifnot(nrow(g1) >= 2L, nrow(g2) >= 2L, all(is.finite(g1$mean)), all(is.finite(g2$mean)))

pref_ord <- c("APOC1+ TAM", "C1Q+ TAM", "Cycling Mye", "SPP1+ TAM")
sub_u <- unique(as.character(g1$subtype))
y_ord <- if (all(sub_u %in% pref_ord)) intersect(pref_ord, sub_u) else sort(sub_u)

g1 <- g1 %>% dplyr::mutate(
  subtype = factor(subtype, levels = y_ord),
  sig_lbl = ifelse(signature == "M1_Signature", "M1 Sig.", ifelse(signature == "M2_Signature", "M2 Sig.", as.character(signature)))
)
g2 <- g2 %>% dplyr::mutate(subtype = factor(subtype, levels = y_ord), signature = as.character(signature))

theme_gold <- function(base_size = 7.6) {
  ggplot2::theme_classic(base_size = base_size, base_family = "sans") +
    ggplot2::theme(
      plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
      panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
      axis.line         = ggplot2::element_line(colour = "#111111", linewidth = 0.70),
      axis.ticks        = ggplot2::element_line(colour = "#111111", linewidth = 0.55),
      axis.text         = ggplot2::element_text(colour = "#111111"),
      axis.title        = ggplot2::element_text(colour = "#111111"),
      legend.background = ggplot2::element_blank()
    )
}

y_cols <- ifelse(y_ord == "SPP1+ TAM", "#A61C28", "#111111")
p_G1 <- ggplot2::ggplot(g1, ggplot2::aes(x = sig_lbl, y = subtype, fill = mean)) +
  ggplot2::geom_tile(colour = "white", linewidth = 1.0) +
  ggplot2::geom_text(ggplot2::aes(label = sprintf("%.3f", mean)), size = 2.4, colour = "white", fontface = "bold") +
  ggplot2::scale_fill_gradientn(
    colors = c("#4A9981", "#A3C875", "#E4DB5A", "#DF7A47", "#B82E28"),
    name = if (cat1 == "M1M2") "M1/M2" else cat1,
    breaks = scales::pretty_breaks(n = 3)
  ) +
  ggplot2::scale_x_discrete(expand = c(0, 0)) +
  ggplot2::scale_y_discrete(expand = c(0, 0)) +
  ggplot2::guides(fill = ggplot2::guide_colorbar(
    barwidth = grid::unit(1.4, "cm"), barheight = grid::unit(0.22, "cm"),
    title.position = "top", title.hjust = 0.5,
    frame.colour = "#111111", frame.linewidth = 0.5
  )) +
  theme_gold(7.6) +
  ggplot2::theme(
    panel.border    = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 0.85),
    axis.line       = ggplot2::element_blank(), axis.ticks = ggplot2::element_blank(), axis.title = ggplot2::element_blank(),
    axis.text.y     = ggplot2::element_text(size = 8.2, face = "bold.italic", colour = y_cols),
    axis.text.x     = ggplot2::element_text(angle = 40, hjust = 1, size = 7.2),
    legend.position = "top", legend.title = ggplot2::element_text(size = 6.8, face = "bold"),
    legend.text     = ggplot2::element_text(size = 6.0), legend.margin = ggplot2::margin(0, 0, -2, 0),
    plot.margin     = ggplot2::margin(4, 2, 2, 4)
  )

p_G2 <- ggplot2::ggplot(g2, ggplot2::aes(x = signature, y = subtype, fill = mean)) +
  ggplot2::geom_tile(colour = "white", linewidth = 1.0) +
  ggplot2::geom_text(ggplot2::aes(label = sprintf("%.3f", mean)), size = 2.15, colour = "white", fontface = "bold") +
  ggplot2::scale_fill_gradientn(
    colors = c("#F4E186", "#F0AE39", "#E27D44", "#B83B64", "#4E052A"),
    name = if (cat2 == "CancerSEA") "CancerSEA UCell" else cat2,
    breaks = scales::pretty_breaks(n = 4)
  ) +
  ggplot2::scale_x_discrete(expand = c(0, 0)) +
  ggplot2::scale_y_discrete(expand = c(0, 0)) +
  ggplot2::guides(fill = ggplot2::guide_colorbar(
    barwidth = grid::unit(3.6, "cm"), barheight = grid::unit(0.22, "cm"),
    title.position = "left", title.vjust = 0.8,
    frame.colour = "#111111", frame.linewidth = 0.5
  )) +
  theme_gold(7.6) +
  ggplot2::theme(
    panel.border    = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 0.85),
    axis.line       = ggplot2::element_blank(), axis.ticks = ggplot2::element_blank(), axis.title = ggplot2::element_blank(),
    axis.text.y     = ggplot2::element_blank(),
    axis.text.x     = ggplot2::element_text(angle = 42, hjust = 1, size = 6.9),
    legend.position = "top", legend.title = ggplot2::element_text(size = 7.0, face = "bold"),
    legend.text     = ggplot2::element_text(size = 6.0), legend.margin = ggplot2::margin(0, 0, -2, 0),
    plot.margin     = ggplot2::margin(4, 4, 2, 2)
  )

if (use_prop_table) {
  prop_df$.sub <- factor(as.character(prop_df$group), levels = y_ord)
  prop_df <- prop_df[!is.na(prop_df$.sub), , drop = FALSE]
  has_track <- "track" %in% colnames(prop_df)
  g_tiss <- prop_df %>%
    dplyr::filter(!has_track | track == "Tissue") %>%
    dplyr::transmute(.sub = .sub, tissue_group = as.character(celltype), prop = as.numeric(proportion))
  tiss_lvls <- unique(g_tiss$tissue_group)
  if (all(c("ANT", "Tumor(LN-)", "Tumor(LN+)") %in% tiss_lvls)) tiss_lvls <- c("ANT", "Tumor(LN-)", "Tumor(LN+)")
  g_tiss$tissue_group <- factor(g_tiss$tissue_group, levels = tiss_lvls)

  g_samp <- prop_df %>%
    dplyr::filter(has_track & track == "Sample") %>%
    dplyr::transmute(.sub = .sub, sample_id = as.character(celltype), prop = as.numeric(proportion))
  if (nrow(g_samp) == 0L) g_samp <- g_tiss %>% dplyr::transmute(.sub = .sub, sample_id = as.character(tissue_group), prop = prop)
  samp_lvls <- sort(unique(g_samp$sample_id))
  g_samp$sample_id <- factor(g_samp$sample_id, levels = samp_lvls)

  g_cnt <- prop_df %>%
    dplyr::group_by(.sub) %>%
    dplyr::summarise(cnt = if ("cell_count" %in% colnames(prop_df)) as.integer(round(max(cell_count, na.rm = TRUE))) else 100L, .groups = "drop")
} else {
  sub_col <- if ("mye_subtype" %in% colnames(pol_df)) "mye_subtype" else "subtype"
  pol_df$.sub <- factor(as.character(pol_df[[sub_col]]), levels = y_ord)
  pol_df <- pol_df[!is.na(pol_df$.sub), , drop = FALSE]

  tiss_lvls <- unique(as.character(pol_df$tissue_group))
  if (all(c("ANT", "Tumor(LN-)", "Tumor(LN+)") %in% tiss_lvls)) tiss_lvls <- c("ANT", "Tumor(LN-)", "Tumor(LN+)")
  g_tiss <- pol_df %>%
    dplyr::count(.sub, tissue_group) %>%
    dplyr::group_by(.sub) %>%
    dplyr::mutate(prop = n / sum(n), tissue_group = factor(tissue_group, levels = tiss_lvls))

  samp_lvls <- sort(unique(as.character(pol_df$sample_id)))
  g_samp <- pol_df %>%
    dplyr::count(.sub, sample_id) %>%
    dplyr::group_by(.sub) %>%
    dplyr::mutate(prop = n / sum(n), sample_id = factor(sample_id, levels = samp_lvls))

  g_cnt <- pol_df %>% dplyr::count(.sub, name = "cnt")
}

pal_tiss_base <- c("#92B9DA", "#296098", "#B1DB87", "#E5854B", "#8C6BB1", "#D65A5A")
pal_tiss <- setNames(rep(pal_tiss_base, length.out = length(tiss_lvls)), tiss_lvls)

p_G3 <- ggplot2::ggplot(g_tiss, ggplot2::aes(x = prop, y = .sub, fill = tissue_group)) +
  ggplot2::geom_col(width = 0.72, position = "fill", colour = "white", linewidth = 0.35) +
  ggplot2::scale_fill_manual(values = pal_tiss) +
  ggplot2::scale_x_continuous(breaks = c(0, 0.5, 1), labels = c("0", ".5", "1"), expand = c(0.03, 0.03)) +
  ggplot2::labs(x = "Tissue", y = NULL) +
  theme_gold(7.4) +
  ggplot2::theme(
    panel.border = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 0.80),
    axis.line = ggplot2::element_blank(), axis.text.y = ggplot2::element_blank(), axis.ticks.y = ggplot2::element_blank(),
    axis.text.x = ggplot2::element_text(size = 6.5),
    legend.position = "none", plot.margin = ggplot2::margin(22, 5, 2, 4)
  )

pal_samp_base <- c("#4D78A8", "#89B7D6", "#E5854B", "#85B86E", "#C75240", "#8C6BB1", "#D9A84E", "#409079")
pal_samp <- setNames(rep(pal_samp_base, length.out = length(samp_lvls)), samp_lvls)

p_G4 <- ggplot2::ggplot(g_samp, ggplot2::aes(x = prop, y = .sub, fill = sample_id)) +
  ggplot2::geom_col(width = 0.72, position = "fill", colour = "white", linewidth = 0.35) +
  ggplot2::scale_fill_manual(values = pal_samp) +
  ggplot2::scale_x_continuous(breaks = c(0, 0.5, 1), labels = c("0", ".5", "1"), expand = c(0.03, 0.03)) +
  ggplot2::labs(x = "Sample", y = NULL) +
  theme_gold(7.4) +
  ggplot2::theme(
    panel.border = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 0.80),
    axis.line = ggplot2::element_blank(), axis.text.y = ggplot2::element_blank(), axis.ticks.y = ggplot2::element_blank(),
    axis.text.x = ggplot2::element_text(size = 6.5),
    legend.position = "none", plot.margin = ggplot2::margin(22, 5, 2, 4)
  )
cnt_brks <- pretty(c(0, max(g_cnt$cnt)), n = 3)
p_G5 <- ggplot2::ggplot(g_cnt, ggplot2::aes(x = cnt, y = .sub)) +
  ggplot2::geom_col(width = 0.72, fill = "#A9D37E", colour = "#222222", linewidth = 0.40) +
  ggplot2::geom_text(ggplot2::aes(label = cnt), hjust = -0.18, size = 2.4, colour = "#111111") +
  ggplot2::scale_x_continuous(breaks = cnt_brks, expand = ggplot2::expansion(mult = c(0.02, 0.34))) +
  ggplot2::labs(x = "Count", y = NULL) +
  theme_gold(7.4) +
  ggplot2::theme(
    panel.border = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 0.80),
    axis.line = ggplot2::element_blank(), axis.text.y = ggplot2::element_blank(), axis.ticks.y = ggplot2::element_blank(),
    axis.text.x = ggplot2::element_text(size = 6.5),
    plot.margin = ggplot2::margin(22, 4, 2, 4)
  )

# Dynamic adaptive key for Tissue + Sample
lbls_t <- gsub("-", "\u2212", tiss_lvls)
lbls_s <- gsub("Patient 0", "P0", gsub("Tumor", "T", gsub("# ", " ", gsub("-", "\u2212", samp_lvls))))
n_rows_k <- length(tiss_lvls) + length(samp_lvls) + 2L
ys <- rev(seq_len(n_rows_k))
key_df <- data.frame(
  y      = ys,
  lbl    = c("Tissue", lbls_t, "Sample", lbls_s),
  col    = c(NA, unname(pal_tiss[tiss_lvls]), NA, unname(pal_samp[samp_lvls])),
  is_hdr = c(TRUE, rep(FALSE, length(tiss_lvls)), TRUE, rep(FALSE, length(samp_lvls))),
  stringsAsFactors = FALSE
)
p_G_key <- ggplot2::ggplot(key_df, ggplot2::aes(y = y)) +
  ggplot2::geom_tile(data = dplyr::filter(key_df, !is_hdr), ggplot2::aes(x = 0.14, fill = I(col)),
                     width = 0.20, height = 0.68, colour = "#333333", linewidth = 0.30) +
  ggplot2::geom_text(data = dplyr::filter(key_df, is_hdr), ggplot2::aes(x = 0.04, label = lbl),
                     hjust = 0, size = 2.4, fontface = "bold", colour = "#111111") +
  ggplot2::geom_text(data = dplyr::filter(key_df, !is_hdr), ggplot2::aes(x = 0.30, label = lbl),
                     hjust = 0, size = 2.15, colour = "#111111") +
  ggplot2::coord_cartesian(xlim = c(0, 1.55), ylim = c(0.2, n_rows_k + 0.8), clip = "off") +
  ggplot2::theme_void() +
  ggplot2::theme(plot.margin = ggplot2::margin(10, 4, 2, 2))

w_g1 <- max(1.1, length(unique(g1$sig_lbl)) * 0.65)
w_g2 <- max(4.0, length(unique(g2$signature)) * 0.48)
p_final <- p_G1 + p_G2 + p_G3 + p_G4 + p_G5 + p_G_key +
  patchwork::plot_layout(widths = c(w_g1, w_g2, 1.15, 1.15, 1.25, 1.65))

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p_final, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p_final, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p_final, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
