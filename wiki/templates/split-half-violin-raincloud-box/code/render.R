#!/usr/bin/env Rscript
# ==============================================================================
# Template: split-half-violin-raincloud-box (Iron Law 7/12 Gold · Pure Canvas)
# Interfaces: render-grouped-values (required) + slice-group-stats (optional, 0 inline stats)
# Native gghalves::geom_half_violin + embedded narrow white boxplot + coord_cartesian
# ==============================================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(gghalves)
  library(dplyr)
  library(readr)
  library(jsonlite)
  library(scales)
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

csv_path <- file.path(data_dir, "render-grouped-values.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("celltype", "group", "value") %in% colnames(df)))
df$celltype <- as.character(df$celltype)
df$group    <- as.character(df$group)
df$value    <- as.numeric(df$value)
df <- df[is.finite(df$value) & !is.na(df$celltype) & nzchar(df$celltype), , drop = FALSE]
if (nrow(df) == 0L) stop("Input render-grouped-values.csv has 0 finite rows.")

mode_val <- if (!is.null(style$mode)) as.character(style$mode) else "multi_raincloud"
sort_med <- if (!is.null(style$sort_by_median)) isTRUE(style$sort_by_median) else TRUE
show_ref <- if (!is.null(style$show_ref_median)) isTRUE(style$show_ref_median) else TRUE
ref_col  <- if (!is.null(style$ref_line_col)) as.character(style$ref_line_col) else "#B83227"
font_fam <- if (!is.null(style$font_family)) as.character(style$font_family) else "sans"
y_lab    <- if (!is.null(style$ylab)) as.character(style$ylab) else "Signature score"
title_txt <- if (!is.null(style$title) && nzchar(as.character(style$title))) as.character(style$title) else NULL

# Use group as x-axis in two_group_portrait when only 1 celltype exists; otherwise celltype
use_col <- if (identical(mode_val, "two_group_portrait") && length(unique(df$celltype)) == 1L) "group" else "celltype"
df$x_cat <- as.character(df[[use_col]])

meds <- tapply(df$value, df$x_cat, stats::median, na.rm = TRUE)
cat_lvls <- if (sort_med) names(sort(meds, decreasing = TRUE)) else unique(df$x_cat)
df$x_cat <- factor(df$x_cat, levels = cat_lvls)
nc <- length(cat_lvls)

# Optional precomputed stat note table with strict unique-key matching (ZERO inline stats, ZERO silent first-row fallback!)
st_path <- file.path(data_dir, "slice-group-stats.csv")
stat_note_txt <- ""
if (file.exists(st_path)) {
  st <- as.data.frame(readr::read_csv(st_path, show_col_types = FALSE))
  if (nrow(st) > 0L) {
    req_st_cols <- c("slice_id", "feature", "group_a", "group_b", "p_value")
    if (!all(req_st_cols %in% colnames(st))) {
      stop("Missing required columns in slice-group-stats.csv: ", paste(setdiff(req_st_cols, colnames(st)), collapse = ", "))
    }
    st$slice_id <- as.character(st$slice_id)
    st$feature  <- as.character(st$feature)
    st$group_a  <- ifelse(is.na(st$group_a), "", trimws(as.character(st$group_a)))
    st$group_b  <- ifelse(is.na(st$group_b), "", trimws(as.character(st$group_b)))
    dup_st <- duplicated(paste(st$slice_id, st$feature, st$group_a, st$group_b, sep = "\t"))
    if (any(dup_st)) {
      stop("Ambiguous duplicate (slice_id, feature, group_a, group_b) keys in slice-group-stats.csv: count=", sum(dup_st))
    }

    global_tokens <- c("All", "All_clusters", "Global", "Omnibus")

    req_sl <- if (!is.null(style$stat_slice_id) && nzchar(as.character(style$stat_slice_id))) {
      as.character(style$stat_slice_id)
    } else if (identical(use_col, "group") && length(unique(df$celltype)) == 1L) {
      c(unique(df$celltype)[1], "Global")
    } else if (length(unique(df$group)) == 1L) {
      c(unique(df$group)[1], "Global")
    } else {
      "Global"
    }
    cand <- st[st$slice_id %in% req_sl, , drop = FALSE]

    req_feat <- if (!is.null(style$stat_feature) && nzchar(as.character(style$stat_feature))) as.character(style$stat_feature) else ""
    if (nzchar(req_feat)) {
      cand <- cand[cand$feature == req_feat, , drop = FALSE]
    }

    req_ga <- if (!is.null(style$stat_group_a) && nzchar(as.character(style$stat_group_a))) as.character(style$stat_group_a) else ""
    req_gb <- if (!is.null(style$stat_group_b) && nzchar(as.character(style$stat_group_b))) as.character(style$stat_group_b) else ""
    if (nzchar(req_ga) && nzchar(req_gb)) {
      cand <- cand[(cand$group_a == req_ga & cand$group_b == req_gb) | (cand$group_a == req_gb & cand$group_b == req_ga), , drop = FALSE]
    } else if (nc == 2L) {
      cand <- cand[
        (cand$group_a == cat_lvls[1] & cand$group_b == cat_lvls[2]) |
        (cand$group_a == cat_lvls[2] & cand$group_b == cat_lvls[1]),
        , drop = FALSE
      ]
    } else if (nc >= 3L) {
      cand <- cand[cand$group_a %in% global_tokens | cand$group_b %in% global_tokens, , drop = FALSE]
    }

    if (nrow(cand) == 0L) {
      stop(sprintf(
        "No matching stat row in slice-group-stats.csv for slice_id in [%s], feature='%s', categories=[%s].",
        paste(req_sl, collapse = ", "), req_feat, paste(cat_lvls, collapse = ", ")
      ))
    }
    if (nrow(cand) > 1L) {
      stop(sprintf(
        "Ambiguous multiple (%d) matching stat rows in slice-group-stats.csv for slice_id in [%s], feature='%s', categories=[%s]; disambiguate via style.stat_slice_id / style.stat_feature / style.stat_group_a / style.stat_group_b.",
        nrow(cand), paste(req_sl, collapse = ", "), req_feat, paste(cat_lvls, collapse = ", ")
      ))
    }
    st_row <- cand[1, , drop = FALSE]
    ga <- st_row$group_a[1]
    gb <- st_row$group_b[1]
    ga_is_global <- ga %in% global_tokens
    gb_is_global <- gb %in% global_tokens
    is_pure_global <- (ga_is_global && gb_is_global) || (ga_is_global && !nzchar(gb))
    is_one_vs_global <- (ga_is_global && !gb_is_global && nzchar(gb)) || (gb_is_global && !ga_is_global && nzchar(ga))
    if (nc >= 3L && is_pure_global) {
      # Valid multi-group omnibus/global comparison key
    } else if (nc >= 3L && is_one_vs_global) {
      non_global_grp <- if (ga_is_global) gb else ga
      if (!(non_global_grp %in% cat_lvls)) {
        stop(sprintf(
          "Selected global/one-vs-all stat row (%s vs %s) references non-plotted category '%s'; plotted categories are [%s].",
          ga, gb, non_global_grp, paste(cat_lvls, collapse = ", ")
        ))
      }
    } else {
      if (!(ga %in% cat_lvls && gb %in% cat_lvls)) {
        stop(sprintf(
          "Selected stat row comparison (%s vs %s) does not belong to plotted categories [%s].",
          ga, gb, paste(cat_lvls, collapse = ", ")
        ))
      }
    }
    if ("stat_label" %in% colnames(st_row) && !is.na(st_row$stat_label[1]) && nzchar(as.character(st_row$stat_label[1]))) {
      stat_note_txt <- as.character(st_row$stat_label[1])
    } else if (is.finite(as.numeric(st_row$p_value[1]))) {
      pv <- as.numeric(st_row$p_value[1])
      stat_note_txt <- if (pv < 2.2e-16) "P < 2.2e\u221216" else sprintf("P = %.3g", pv)
    }
  }
}

# Safe zero-variance jitter ONLY for half-violin KDE (boxplot uses exact raw values!)
v_span <- diff(range(df$value, na.rm = TRUE))
eps <- if (is.finite(v_span) && v_span > 0) v_span * 1e-4 else 1e-4
vln_df <- df %>%
  dplyr::group_by(x_cat) %>%
  dplyr::mutate(
    sd_g = stats::sd(value, na.rm = TRUE),
    val_kde = ifelse(!is.finite(sd_g) | sd_g < 1e-10, value + seq(-eps, eps, length.out = dplyr::n()), value)
  ) %>%
  dplyr::ungroup()

pal_raw <- unlist(style$palette)
if (length(pal_raw) < nc) pal_raw <- grDevices::colorRampPalette(c("#E69A9A", "#F4C2A1", "#F4CA64", "#B6CE82", "#94BBE0", "#C8A8D8"))(nc)
pal_cat <- setNames(pal_raw[seq_len(nc)], cat_lvls)

# coord_cartesian preserves 100% unfiltered observations in geom_boxplot!
q99 <- max(tapply(df$value, df$x_cat, function(v) stats::quantile(v, 0.99, na.rm = TRUE)), na.rm = TRUE)
q01 <- min(tapply(df$value, df$x_cat, function(v) stats::quantile(v, 0.01, na.rm = TRUE)), na.rm = TRUE)
yspan <- max(q99 - q01, 1e-3)
y_hi <- q99 + yspan * 0.24
y_lo <- q01 - yspan * 0.05
max_ch <- max(nchar(cat_lvls))
x_fs <- max(6.4, min(8.4, 8.2 - max(0, max_ch - 12) * 0.08))
fmt_minus <- function(x) gsub("-", "\u2212", format(round(x, 2), trim = TRUE, scientific = FALSE))

p <- ggplot2::ggplot(df, ggplot2::aes(x = x_cat, y = value, fill = x_cat)) +
  gghalves::geom_half_violin(
    data = vln_df,
    ggplot2::aes(x = x_cat, y = val_kde, fill = x_cat),
    side = "r", nudge = 0.08, trim = TRUE, scale = "width", width = 0.72,
    colour = NA, alpha = 0.92, inherit.aes = FALSE
  ) +
  ggplot2::geom_boxplot(
    width = 0.16, outlier.shape = NA, fill = "white", colour = "#222222",
    linewidth = 0.48, position = ggplot2::position_nudge(x = -0.06)
  ) +
  ggplot2::scale_fill_manual(values = pal_cat, guide = "none") +
  ggplot2::scale_y_continuous(breaks = scales::pretty_breaks(n = 5), labels = fmt_minus) +
  ggplot2::coord_cartesian(ylim = c(y_lo, y_hi)) +
  ggplot2::labs(title = title_txt, x = NULL, y = y_lab) +
  ggplot2::theme_classic(base_size = 8.4, base_family = font_fam) +
  ggplot2::theme(
    panel.border = ggplot2::element_rect(fill = NA, colour = "#222222", linewidth = 0.70),
    axis.line = ggplot2::element_blank(),
    axis.ticks = ggplot2::element_line(colour = "#222222", linewidth = 0.50),
    plot.title = ggplot2::element_text(size = 9.4, face = "bold", hjust = 0.5, colour = "#111111"),
    axis.text.x = ggplot2::element_text(angle = 38, hjust = 1, size = x_fs, face = "bold", colour = "#111111"),
    axis.text.y = ggplot2::element_text(size = 7.8, face = "bold", colour = "#111111"),
    axis.title.y = ggplot2::element_text(size = 8.6, face = "bold", colour = "#111111"),
    plot.background = ggplot2::element_rect(fill = "white", colour = NA),
    plot.margin = ggplot2::margin(6, 8, 6, 8)
  )

if (show_ref && nc >= 1L) {
  ref_y <- as.numeric(meds[cat_lvls[1]])
  p <- p + ggplot2::geom_hline(yintercept = ref_y, linetype = "dashed", colour = ref_col, linewidth = 0.55)
}
if (nzchar(stat_note_txt)) {
  p <- p + ggplot2::annotate(
    "text", x = (nc + 1) / 2, y = q99 + yspan * 0.14,
    label = stat_note_txt, family = font_fam, fontface = "bold", size = 2.9, colour = "#111111"
  )
}

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else if (nc <= 2L) 3.1 else max(4.2, min(9.5, 1.8 + nc * 0.72))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(3.6, min(6.2, 3.2 + max_ch * 0.04))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
