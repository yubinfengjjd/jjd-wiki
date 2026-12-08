#!/usr/bin/env Rscript
# Template: virtual-ko-gene-rank-lollipop (craft_tier: gold)
# Interface: virtual-ko-gene-rank-table.csv
#   Required: perturbation_gene, gene, distance, z_score, p_value, p_adj, rank
#   Optional: fc, cell_type, method_id
# Zero inline hypothesis testing; pure presentation of upstream virtual-KO results.

suppressPackageStartupMessages({
  library(ggplot2)
  library(ggrepel)
  library(patchwork)
  library(dplyr)
  library(readr)
  library(jsonlite)
  library(scales)
  library(grid)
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
    stop(sprintf("Unknown or incomplete CLI argument: %s", k))
  }
  if (is.null(res$data) || is.null(res$out)) {
    stop("Usage: Rscript code/render.R --data <dir> --out <dir> [--style <json>]")
  }
  res
}

fmt_minus <- function(x) {
  gsub("-", "\u2212", x, fixed = TRUE)
}

fmt_num_minus <- function(x, digits = 2L) {
  fmt_minus(formatC(x, format = "f", digits = digits))
}

truncate_label <- function(s, max_chars = 24L) {
  s <- as.character(s)
  out <- ifelse(
    nchar(s) > max_chars,
    paste0(substr(s, 1L, max_chars - 7L), "\u2026", substr(s, nchar(s) - 5L, nchar(s))),
    s
  )
  make.unique(out, sep = "#")
}

script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
tpl_root <- if (length(script_arg) > 0L) {
  dirname(dirname(normalizePath(sub("^--file=", "", script_arg[1]), mustWork = FALSE)))
} else {
  getwd()
}

cli <- parse_cli()
spec_path <- file.path(tpl_root, "spec.json")
spec <- jsonlite::fromJSON(spec_path, simplifyVector = TRUE)
defaults <- spec$style

style <- defaults
if (!is.null(cli$style) && nzchar(cli$style)) {
  if (!file.exists(cli$style)) stop(sprintf("Style file not found: %s", cli$style))
  ov <- jsonlite::fromJSON(cli$style, simplifyVector = TRUE)
  if (!is.list(ov)) stop("Style override JSON must be an object.")
  unknown_keys <- setdiff(names(ov), names(defaults))
  if (length(unknown_keys) > 0L) {
    stop(sprintf("Unknown style key(s): %s", paste(unknown_keys, collapse = ", ")))
  }
  for (nm in names(ov)) {
    if (!is.null(ov[[nm]])) style[[nm]] <- ov[[nm]]
  }
}

# Validate style parameters
width_in      <- as.numeric(style$width_in)
height_in     <- as.numeric(style$height_in)
dpi_val       <- as.integer(style$dpi)
rank_metric   <- as.character(style$rank_metric)
fdr_threshold <- as.numeric(style$fdr_threshold)
top_k_label   <- as.integer(style$top_k_label)
top_k_bar     <- as.integer(style$top_k_bar)
base_size     <- as.numeric(style$base_size)
frame_style   <- as.character(style$frame_style)
legend_pos    <- as.character(style$legend_position)
font_family   <- as.character(style$font_family)
show_fc_badge <- isTRUE(style$show_fc_badge)

if (!is.finite(width_in) || width_in < 5 || width_in > 24) stop("Invalid width_in (must be in [5, 24]).")
if (!is.finite(height_in) || height_in < 3 || height_in > 20) stop("Invalid height_in (must be in [3, 20]).")
if (is.na(dpi_val) || dpi_val < 72L || dpi_val > 1200L) stop("Invalid dpi (must be in [72, 1200]).")
if (!rank_metric %in% c("z_score", "distance")) stop("Invalid rank_metric (must be 'z_score' or 'distance').")
if (!is.finite(fdr_threshold) || fdr_threshold <= 0 || fdr_threshold >= 1) stop("Invalid fdr_threshold (must be in (0, 1)).")
if (is.na(top_k_label) || top_k_label < 1L) stop("Invalid top_k_label (must be >= 1).")
if (is.na(top_k_bar) || top_k_bar < 1L) stop("Invalid top_k_bar (must be >= 1).")
if (!frame_style %in% c("box", "classic")) stop("Invalid frame_style (must be 'box' or 'classic').")
if (!legend_pos %in% c("top", "bottom", "none")) stop("Invalid legend_position (must be 'top', 'bottom', or 'none').")

csv_path <- file.path(cli$data, "virtual-ko-gene-rank-table.csv")
if (!file.exists(csv_path)) stop(sprintf("Required input table not found: %s", basename(csv_path)))

df_raw <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE, progress = FALSE))
req_cols <- c("perturbation_gene", "gene", "distance", "z_score", "p_value", "p_adj", "rank")
missing_cols <- setdiff(req_cols, colnames(df_raw))
if (length(missing_cols) > 0L) {
  stop(sprintf("Missing required column(s) in virtual-ko-gene-rank-table.csv: %s", paste(missing_cols, collapse = ", ")))
}
if (nrow(df_raw) < 2L) stop("Input table must contain at least 2 genes.")

df <- df_raw %>%
  dplyr::mutate(
    perturbation_gene = trimws(as.character(perturbation_gene)),
    gene              = trimws(as.character(gene)),
    distance          = suppressWarnings(as.numeric(distance)),
    z_score           = suppressWarnings(as.numeric(z_score)),
    p_value           = suppressWarnings(as.numeric(p_value)),
    p_adj             = suppressWarnings(as.numeric(p_adj)),
    rank              = suppressWarnings(as.numeric(rank)),
    fc                = if ("fc" %in% colnames(df_raw)) suppressWarnings(as.numeric(fc)) else NA_real_,
    cell_type         = if ("cell_type" %in% colnames(df_raw)) trimws(as.character(cell_type)) else NA_character_,
    method_id         = if ("method_id" %in% colnames(df_raw)) trimws(as.character(method_id)) else NA_character_
  )

if (any(!is.finite(df$distance)) || any(!is.finite(df$z_score)) || any(!is.finite(df$p_adj)) || any(!is.finite(df$rank))) {
  stop("Non-finite values detected in required numeric columns (distance, z_score, p_adj, rank).")
}

# Deterministic ordering: sorted target list + rank tie-break by descending z_score then gene symbol
ko_targets <- sort(unique(df$perturbation_gene[nzchar(df$perturbation_gene)]))
primary_target <- ko_targets[1L]
df <- df %>%
  dplyr::filter(perturbation_gene == primary_target) %>%
  dplyr::arrange(rank, dplyr::desc(z_score), gene) %>%
  dplyr::distinct(gene, .keep_all = TRUE)

n_genes <- nrow(df)
if (n_genes < 2L) stop("Filtered table for primary perturbation_gene has fewer than 2 unique genes.")

df <- df %>%
  dplyr::mutate(
    plot_rank    = seq_len(n_genes),
    metric_val   = if (rank_metric == "z_score") z_score else distance,
    p_adj_safe   = pmax(p_adj, 1e-300),
    neg_log10fdr = -log10(p_adj_safe),
    is_target    = (gene == primary_target),
    is_sig       = (p_adj < fdr_threshold),
    tier         = dplyr::case_when(
      is_target ~ "KO target",
      is_sig    ~ sprintf("FDR < %s", format(fdr_threshold, trim = TRUE)),
      TRUE      ~ "Not significant"
    ),
    gene_short   = truncate_label(gene, 22L)
  )

sig_label <- sprintf("FDR < %s", format(fdr_threshold, trim = TRUE))
df$tier <- factor(df$tier, levels = c("KO target", sig_label, "Not significant"))

n_sig <- sum(df$is_sig)
n_target_present <- sum(df$is_target)

# Compute empirical threshold horizontal guide on Panel A without any re-testing
sig_non_target <- df %>% dplyr::filter(is_sig & !is_target)
cutoff_y <- if (nrow(sig_non_target) > 0L) {
  min(sig_non_target$metric_val)
} else if (n_sig > 0L) {
  min(df$metric_val[df$is_sig])
} else {
  NA_real_
}

# Select top-K genes to label on Panel A (always include KO target if present)
k_lbl <- min(top_k_label, n_genes)
lbl_df <- df %>%
  dplyr::slice_head(n = k_lbl)
if (any(df$is_target) && !any(lbl_df$is_target)) {
  lbl_df <- dplyr::bind_rows(df %>% dplyr::filter(is_target), lbl_df) %>%
    dplyr::distinct(gene, .keep_all = TRUE)
}
lbl_df <- lbl_df %>%
  dplyr::mutate(
    callout_txt = ifelse(is_target, paste0(gene_short, " [KO]"), gene_short)
  )

# Color mapping for Panel A significant downstream genes
df$pt_fill <- ifelse(
  df$is_target, as.character(style$target_color),
  ifelse(df$is_sig, as.character(style$sig_high_color), as.character(style$ns_color))
)
sig_idx <- which(df$is_sig & !df$is_target)
if (length(sig_idx) >= 2L && diff(range(df$metric_val[sig_idx])) > 1e-12) {
  pal_fn <- scales::col_numeric(
    palette = c(as.character(style$sig_low_color), as.character(style$sig_high_color)),
    domain = range(df$metric_val[sig_idx])
  )
  df$pt_fill[sig_idx] <- pal_fn(df$metric_val[sig_idx])
}

# Adaptive sizing for point/stem visibility across 8 to 200+ genes
pt_base <- if (n_genes <= 20L) 3.4 else if (n_genes <= 60L) 2.9 else 2.2
stem_lwd <- if (n_genes <= 20L) 0.85 else if (n_genes <= 60L) 0.65 else 0.45

base_theme <- function(frame = frame_style) {
  th <- ggplot2::theme_classic(base_size = base_size, base_family = font_family) +
    ggplot2::theme(
      plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
      panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
      axis.text         = ggplot2::element_text(colour = "#111111", size = base_size * 0.88),
      axis.title        = ggplot2::element_text(colour = "#111111", size = base_size * 0.96, face = "bold"),
      plot.title        = ggplot2::element_text(colour = "#111111", size = base_size * 1.08, face = "bold", hjust = 0, margin = ggplot2::margin(b = 5)),
      axis.ticks        = ggplot2::element_line(colour = "#111111", linewidth = 0.55),
      axis.ticks.length = grid::unit(1.5, "mm"),
      panel.grid.major.y = ggplot2::element_line(colour = "#EAECEF", linewidth = 0.35),
      panel.grid.major.x = ggplot2::element_blank(),
      panel.grid.minor   = ggplot2::element_blank(),
      legend.background  = ggplot2::element_rect(fill = "white", colour = NA),
      legend.key         = ggplot2::element_rect(fill = "white", colour = NA),
      legend.text        = ggplot2::element_text(colour = "#111111", size = base_size * 0.84),
      legend.title       = ggplot2::element_text(colour = "#111111", size = base_size * 0.86, face = "bold")
    )
  if (frame == "box") {
    th <- th + ggplot2::theme(
      axis.line    = ggplot2::element_blank(),
      panel.border = ggplot2::element_rect(colour = "#111111", fill = NA, linewidth = 0.72)
    )
  } else {
    th <- th + ggplot2::theme(
      axis.line    = ggplot2::element_line(colour = "#111111", linewidth = 0.65),
      panel.border = ggplot2::element_blank()
    )
  }
  th
}

y_baseline <- if (rank_metric == "z_score") 0 else 0
y_lab_a <- if (rank_metric == "z_score") "Perturbation Z-score" else "Manifold Alignment Distance"
ctx_tag <- if (!all(is.na(df$cell_type)) && nzchar(df$cell_type[1L])) paste0(" (", df$cell_type[1L], ")") else ""
panel_a_title <- if (nzchar(as.character(style$panel_a_title))) {
  sprintf("%s: %s KO%s", as.character(style$panel_a_title), primary_target, ctx_tag)
} else {
  sprintf("%s Virtual KO Rank%s", primary_target, ctx_tag)
}

tier_cols <- c(
  "KO target" = as.character(style$target_color),
  setNames(as.character(style$sig_high_color), sig_label),
  "Not significant" = as.character(style$ns_color)
)

y_rng <- range(c(df$metric_val, y_baseline), finite = TRUE)
y_span <- max(diff(y_rng), 1e-6)
y_lim_a <- c(y_rng[1L] - 0.08 * y_span, y_rng[2L] + 0.16 * y_span)

p_a <- ggplot2::ggplot(df, ggplot2::aes(x = plot_rank, y = metric_val)) +
  ggplot2::geom_hline(yintercept = y_baseline, colour = "#333333", linewidth = 0.45) +
  ggplot2::geom_segment(
    ggplot2::aes(xend = plot_rank, y = y_baseline, yend = metric_val),
    colour = df$pt_fill, linewidth = stem_lwd, alpha = 0.88
  ) +
  ggplot2::geom_point(
    ggplot2::aes(fill = tier),
    shape = 21, colour = "#1A1A1A", size = pt_base, stroke = 0.45, show.legend = TRUE
  ) +
  # Overlay exact gradient fills for significant downstream points so both legend & gradient stay crisp
  ggplot2::geom_point(
    data = df %>% dplyr::filter(is_sig & !is_target),
    ggplot2::aes(x = plot_rank, y = metric_val),
    shape = 21, fill = df$pt_fill[df$is_sig & !df$is_target],
    colour = "#1A1A1A", size = pt_base, stroke = 0.48, inherit.aes = FALSE
  ) +
  ggplot2::geom_point(
    data = df %>% dplyr::filter(is_target),
    ggplot2::aes(x = plot_rank, y = metric_val),
    shape = 23, fill = as.character(style$target_color),
    colour = "#111111", size = pt_base * 1.28, stroke = 0.65, inherit.aes = FALSE
  )

if (is.finite(cutoff_y)) {
  p_a <- p_a +
    ggplot2::geom_hline(
      yintercept = cutoff_y, linetype = "dashed",
      colour = as.character(style$target_color), linewidth = 0.55, alpha = 0.85
    ) +
    ggplot2::annotate(
      "text",
      x = n_genes * 0.99, y = cutoff_y + 0.032 * y_span,
      label = sprintf("FDR < %s (n = %d)", format(fdr_threshold, trim = TRUE), n_sig),
      hjust = 1, vjust = 0, size = base_size * 0.28, fontface = "bold",
      colour = as.character(style$target_color), family = font_family
    )
}

set.seed(42L)
p_a <- p_a +
  ggrepel::geom_label_repel(
    data = lbl_df,
    ggplot2::aes(
      x = plot_rank, y = metric_val, label = callout_txt,
      colour = is_target
    ),
    fill = "white",
    label.size = 0.34,
    label.r = grid::unit(0.10, "lines"),
    label.padding = grid::unit(0.16, "lines"),
    fontface = "bold.italic",
    size = base_size * 0.26,
    family = font_family,
    nudge_x = max(1.4, n_genes * 0.045),
    nudge_y = 0.045 * y_span,
    force = 2.6,
    box.padding = 0.38,
    point.padding = 0.28,
    min.segment.length = 0.05,
    segment.colour = "#333333",
    segment.size = 0.35,
    max.overlaps = 40L,
    seed = 42L,
    show.legend = FALSE
  ) +
  ggplot2::scale_colour_manual(values = c("TRUE" = as.character(style$target_color), "FALSE" = "#111111"), guide = "none") +
  ggplot2::scale_fill_manual(
    values = tier_cols,
    name = NULL,
    drop = FALSE,
    guide = ggplot2::guide_legend(
      override.aes = list(size = 3.0, shape = c(23, 21, 21), colour = "#1A1A1A", stroke = 0.45)
    )
  ) +
  ggplot2::scale_x_continuous(
    expand = ggplot2::expansion(mult = c(0.03, 0.04)),
    breaks = scales::pretty_breaks(n = 5)
  ) +
  ggplot2::scale_y_continuous(
    limits = y_lim_a,
    labels = function(v) fmt_minus(format(v, trim = TRUE, scientific = FALSE)),
    expand = ggplot2::expansion(mult = c(0.01, 0.02))
  ) +
  ggplot2::labs(
    title = panel_a_title,
    x = sprintf("Perturbation Rank (1 to %d genes)", n_genes),
    y = y_lab_a
  ) +
  base_theme(frame_style) +
  ggplot2::theme(
    legend.position = if (legend_pos == "none") "none" else legend_pos,
    legend.direction = "horizontal",
    legend.margin = ggplot2::margin(t = 0, b = 2, l = 0, r = 0),
    legend.box.margin = ggplot2::margin(t = 0, b = 0)
  )

# Panel B: Top-K Perturbed Genes -log10(FDR) Horizontal Bars + Z-score gradient
k_bar <- min(top_k_bar, n_genes)
bar_df <- df %>%
  dplyr::slice_head(n = k_bar) %>%
  dplyr::mutate(
    gene_lbl  = ifelse(is_target, paste0(gene_short, " [KO]"), gene_short),
    gene_disp = factor(gene_lbl, levels = rev(gene_lbl)),
    val_badge = if (show_fc_badge) {
      sprintf("Z = %s", fmt_num_minus(z_score, 2L))
    } else {
      ""
    }
  )

max_nlog <- max(c(bar_df$neg_log10fdr, -log10(fdr_threshold)), na.rm = TRUE)
if (!is.finite(max_nlog) || max_nlog <= 0) max_nlog <- 2.0
x_max_b <- max_nlog * if (show_fc_badge) 1.28 else 1.12
fdr_line_x <- -log10(fdr_threshold)

# Colorbar limits anchored cleanly to displayed genes' z_score
z_rng_b <- range(bar_df$z_score, finite = TRUE)
if (diff(z_rng_b) < 1e-9) z_rng_b <- z_rng_b + c(-0.5, 0.5)

bar_y_fs    <- max(6.8, min(base_size * 0.86, 11.2 - max(0, k_bar - 14) * 0.16))

p_b <- ggplot2::ggplot(bar_df, ggplot2::aes(x = neg_log10fdr, y = gene_disp)) +
  ggplot2::geom_col(
    ggplot2::aes(fill = z_score),
    width = 0.72, colour = "#1A1A1A", linewidth = 0.36
  ) +
  ggplot2::geom_col(
    data = bar_df %>% dplyr::filter(is_target),
    ggplot2::aes(x = neg_log10fdr, y = gene_disp),
    fill = as.character(style$target_color),
    width = 0.72, colour = "#111111", linewidth = 0.55, inherit.aes = FALSE
  ) +
  ggplot2::geom_vline(
    xintercept = fdr_line_x, linetype = "dashed",
    colour = as.character(style$target_color), linewidth = 0.55
  ) +
  ggplot2::scale_fill_gradientn(
    colours = c(as.character(style$bar_low_color), as.character(style$bar_mid_color), as.character(style$bar_high_color)),
    limits = z_rng_b,
    name = "Z-score",
    labels = function(v) fmt_minus(format(round(v, 2), trim = TRUE)),
    guide = ggplot2::guide_colorbar(
      direction = "horizontal",
      title.position = "left",
      title.vjust = 0.82,
      barwidth = grid::unit(2.6, "cm"),
      barheight = grid::unit(0.24, "cm"),
      frame.colour = "#111111",
      frame.linewidth = 0.45,
      ticks.colour = "#111111",
      ticks.linewidth = 0.40
    )
  ) +
  ggplot2::scale_x_continuous(
    limits = c(0, x_max_b),
    expand = ggplot2::expansion(mult = c(0, 0.02)),
    breaks = scales::pretty_breaks(n = 4)
  ) +
  ggplot2::labs(
    title = sprintf("%s (Top %d)", as.character(style$panel_b_title), k_bar),
    x = expression(bold("\u2212" * log[10] * "(BH FDR)")),
    y = NULL
  ) +
  base_theme(frame_style) +
  ggplot2::theme(
    panel.grid.major.y = ggplot2::element_blank(),
    panel.grid.major.x = ggplot2::element_line(colour = "#EAECEF", linewidth = 0.35),
    axis.text.y = ggplot2::element_text(
      size = bar_y_fs, face = "italic", colour = "#111111",
      margin = ggplot2::margin(r = 3)
    ),
    legend.position = if (legend_pos == "none") "none" else legend_pos,
    legend.justification = "center",
    legend.margin = ggplot2::margin(t = 0, b = 2, l = 0, r = 0),
    legend.box.margin = ggplot2::margin(t = 0, b = 0)
  )

if (show_fc_badge) {
  # Avoid collision between non-significant bar Z-score labels and the dashed FDR line at fdr_line_x
  bar_df <- bar_df %>%
    dplyr::mutate(
      badge_x = ifelse(
        neg_log10fdr < fdr_line_x & (neg_log10fdr + x_max_b * 0.24 >= fdr_line_x),
        fdr_line_x + x_max_b * 0.025,
        neg_log10fdr + x_max_b * 0.02
      )
    )
  p_b <- p_b +
    ggplot2::geom_text(
      data = bar_df,
      ggplot2::aes(x = badge_x, y = gene_disp, label = val_badge),
      hjust = 0, size = max(2.2, min(base_size * 0.25, 3.0 - max(0, k_bar - 18) * 0.04)),
      colour = "#222222", family = font_family
    )
}

combined <- (p_a + p_b) +
  patchwork::plot_layout(widths = c(1.38, 1.0)) +
  patchwork::plot_annotation(
    title = if (nzchar(as.character(style$title))) as.character(style$title) else NULL,
    tag_levels = "A",
    theme = ggplot2::theme(
      plot.title = ggplot2::element_text(
        face = "bold", size = base_size * 1.18, colour = "#111111",
        hjust = 0, family = font_family, margin = ggplot2::margin(b = 4)
      ),
      plot.tag = ggplot2::element_text(
        face = "bold", size = base_size * 1.25, colour = "#111111", family = font_family
      ),
      plot.margin = ggplot2::margin(t = 6, r = 8, b = 6, l = 6)
    )
  )

dir.create(cli$out, recursive = TRUE, showWarnings = FALSE)
png_path <- file.path(cli$out, "figure.png")
pdf_path <- file.path(cli$out, "figure.pdf")
svg_path <- file.path(cli$out, "figure.svg")

ggplot2::ggsave(png_path, plot = combined, width = width_in, height = height_in, dpi = dpi_val, bg = "white")
grDevices::cairo_pdf(pdf_path, width = width_in, height = height_in, bg = "white")
print(combined)
grDevices::dev.off()

if (requireNamespace("svglite", quietly = TRUE)) {
  svglite::svglite(svg_path, width = width_in, height = height_in, bg = "white")
  print(combined)
  grDevices::dev.off()
} else {
  grDevices::svg(svg_path, width = width_in, height = height_in, bg = "white")
  print(combined)
  grDevices::dev.off()
}

params_used <- list(
  template_id = "virtual-ko-gene-rank-lollipop",
  interface = "virtual-ko-gene-rank-table",
  input_file = basename(csv_path),
  primary_perturbation_gene = primary_target,
  cell_type = if (!all(is.na(df$cell_type))) df$cell_type[1L] else NULL,
  method_id = if (!all(is.na(df$method_id))) df$method_id[1L] else NULL,
  n_genes_total = n_genes,
  n_significant = n_sig,
  target_gene_present = n_target_present > 0L,
  top_labeled_genes = lbl_df$gene,
  top_bar_genes = as.character(bar_df$gene),
  style_effective = style
)
jsonlite::write_json(
  params_used,
  path = file.path(cli$out, "params_used.json"),
  auto_unbox = TRUE,
  pretty = TRUE,
  null = "null"
)
