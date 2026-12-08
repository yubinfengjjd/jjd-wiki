#!/usr/bin/env Rscript
# Template: perturbation-response-gi-panel (craft_tier: gold)
# Interface: perturbation-response-profile-table.csv
#   Required: perturbation, perturbation_type, gene, pred_mean, ctrl_mean, delta_pred
#   Optional: obs_mean, delta_obs, pred_std, gi_synergy_score, cell_type, method_id
# Zero inline hypothesis tests (pure algebraic descriptive summaries r, RMSE, sign concordance).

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

fmt_minus <- function(x) gsub("-", "\u2212", x, fixed = TRUE)

truncate_label <- function(s, max_chars = 22L) {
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
spec <- jsonlite::fromJSON(file.path(tpl_root, "spec.json"), simplifyVector = TRUE)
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

width_in      <- as.numeric(style$width_in)
height_in     <- as.numeric(style$height_in)
dpi_val       <- as.integer(style$dpi)
focus_req     <- trimws(as.character(style$focus_perturbation))
top_k_label   <- as.integer(style$top_k_label)
top_k_gi      <- as.integer(style$top_k_gi_label)
gi_thr        <- as.numeric(style$gi_threshold)
epi_tol       <- as.numeric(style$epistasis_add_tol)
show_err      <- isTRUE(style$show_errorbars)
font_family   <- as.character(style$font_family)
base_size     <- as.numeric(style$base_size)
frame_style   <- as.character(style$frame_style)
legend_pos    <- as.character(style$legend_position)

if (!is.finite(width_in) || width_in < 5 || width_in > 24) stop("Invalid width_in.")
if (!is.finite(height_in) || height_in < 3 || height_in > 20) stop("Invalid height_in.")
if (is.na(dpi_val) || dpi_val < 72L || dpi_val > 1200L) stop("Invalid dpi.")
if (is.na(top_k_label) || top_k_label < 1L) stop("Invalid top_k_label.")
if (is.na(top_k_gi) || top_k_gi < 1L) stop("Invalid top_k_gi_label.")
if (!is.finite(gi_thr) || gi_thr <= 0) stop("Invalid gi_threshold (must be > 0).")
if (!is.finite(epi_tol) || epi_tol <= 0) stop("Invalid epistasis_add_tol (must be > 0).")
if (!frame_style %in% c("box", "classic")) stop("Invalid frame_style.")
if (!legend_pos %in% c("top", "bottom", "none")) stop("Invalid legend_position.")

csv_path <- file.path(cli$data, "perturbation-response-profile-table.csv")
if (!file.exists(csv_path)) stop(sprintf("Required input table not found: %s", basename(csv_path)))

df_raw <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE, progress = FALSE))
req_cols <- c("perturbation", "perturbation_type", "gene", "pred_mean", "ctrl_mean", "delta_pred")
missing_cols <- setdiff(req_cols, colnames(df_raw))
if (length(missing_cols) > 0L) {
  stop(sprintf("Missing required column(s) in perturbation-response-profile-table.csv: %s", paste(missing_cols, collapse = ", ")))
}
if (nrow(df_raw) < 3L) stop("Input table must contain at least 3 rows.")

df <- df_raw %>%
  dplyr::mutate(
    perturbation      = trimws(as.character(perturbation)),
    perturbation_type = trimws(as.character(perturbation_type)),
    gene              = trimws(as.character(gene)),
    pred_mean         = suppressWarnings(as.numeric(pred_mean)),
    ctrl_mean         = suppressWarnings(as.numeric(ctrl_mean)),
    delta_pred        = suppressWarnings(as.numeric(delta_pred)),
    obs_mean          = if ("obs_mean" %in% colnames(df_raw)) suppressWarnings(as.numeric(obs_mean)) else NA_real_,
    delta_obs         = if ("delta_obs" %in% colnames(df_raw)) suppressWarnings(as.numeric(delta_obs)) else NA_real_,
    pred_std          = if ("pred_std" %in% colnames(df_raw)) suppressWarnings(as.numeric(pred_std)) else NA_real_,
    gi_synergy_score  = if ("gi_synergy_score" %in% colnames(df_raw)) suppressWarnings(as.numeric(gi_synergy_score)) else NA_real_,
    cell_type         = if ("cell_type" %in% colnames(df_raw)) trimws(as.character(cell_type)) else NA_character_,
    method_id         = if ("method_id" %in% colnames(df_raw)) trimws(as.character(method_id)) else NA_character_
  )

if (any(!is.finite(df$pred_mean)) || any(!is.finite(df$ctrl_mean)) || any(!is.finite(df$delta_pred))) {
  stop("Non-finite values detected in required numeric columns (pred_mean, ctrl_mean, delta_pred).")
}

# Pick focus perturbation deterministically: explicit style -> first double_ko with GI -> first double_ko -> first perturbation
all_perts <- sort(unique(df$perturbation[nzchar(df$perturbation)]))
if (nzchar(focus_req)) {
  if (!focus_req %in% all_perts) stop(sprintf("Requested focus_perturbation '%s' not found in table.", focus_req))
  focus_pert <- focus_req
} else {
  dbl_gi <- df %>% dplyr::filter(perturbation_type == "double_ko" & is.finite(gi_synergy_score)) %>% dplyr::pull(perturbation) %>% unique() %>% sort()
  dbl_any <- df %>% dplyr::filter(perturbation_type == "double_ko") %>% dplyr::pull(perturbation) %>% unique() %>% sort()
  focus_pert <- if (length(dbl_gi) > 0L) dbl_gi[1L] else if (length(dbl_any) > 0L) dbl_any[1L] else all_perts[1L]
}

df_focus <- df %>%
  dplyr::filter(perturbation == focus_pert) %>%
  dplyr::arrange(gene) %>%
  dplyr::distinct(gene, .keep_all = TRUE) %>%
  dplyr::mutate(gene_short = truncate_label(gene, 20L))

if (nrow(df_focus) < 3L) stop("Selected perturbation subset has fewer than 3 unique genes.")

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
      panel.grid.major  = ggplot2::element_line(colour = "#EEF0F3", linewidth = 0.35),
      panel.grid.minor  = ggplot2::element_blank(),
      legend.background = ggplot2::element_rect(fill = "white", colour = NA),
      legend.key        = ggplot2::element_rect(fill = "white", colour = NA),
      legend.text       = ggplot2::element_text(colour = "#111111", size = base_size * 0.82),
      legend.title      = ggplot2::element_text(colour = "#111111", size = base_size * 0.84, face = "bold"),
      legend.position   = if (legend_pos == "none") "none" else legend_pos,
      legend.direction  = "horizontal",
      legend.justification = "center",
      legend.margin     = ggplot2::margin(t = 0, b = 2, l = 0, r = 0),
      legend.box.margin = ggplot2::margin(t = 0, b = 0)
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

ctx_tag <- if (!all(is.na(df_focus$cell_type)) && nzchar(df_focus$cell_type[1L])) paste0(" · ", df_focus$cell_type[1L]) else ""

# --- PANEL A: Predicted vs Observed Delta Expression (or Unseen Extrapolation Fallback) ---
has_obs <- sum(is.finite(df_focus$delta_obs)) >= 3L
has_std <- show_err && any(is.finite(df_focus$pred_std) & df_focus$pred_std > 0)

pearson_r <- NA_real_
rmse_val <- NA_real_
dir_acc_pct <- NA_real_
panel_a_mode <- "pred_vs_obs_scatter"

if (has_obs) {
  df_a <- df_focus %>%
    dplyr::filter(is.finite(delta_obs)) %>%
    dplyr::mutate(
      same_sign = (delta_obs >= 0 & delta_pred >= 0) | (delta_obs < 0 & delta_pred < 0),
      conc_group = dplyr::case_when(
        same_sign & delta_obs >= 0 ~ "Up-concordant",
        same_sign & delta_obs < 0  ~ "Down-concordant",
        TRUE                       ~ "Discordant"
      ),
      conc_group = factor(conc_group, levels = c("Up-concordant", "Down-concordant", "Discordant")),
      mag_rank = abs(delta_obs) + abs(delta_pred)
    )

  # Pure algebraic descriptive summaries (zero statistical hypothesis testing)
  sd_x <- stats::sd(df_a$delta_obs)
  sd_y <- stats::sd(df_a$delta_pred)
  pearson_r <- if (is.finite(sd_x) && is.finite(sd_y) && sd_x > 1e-12 && sd_y > 1e-12) {
    stats::cov(df_a$delta_obs, df_a$delta_pred) / (sd_x * sd_y)
  } else {
    NA_real_
  }
  rmse_val <- sqrt(mean((df_a$delta_pred - df_a$delta_obs)^2))
  # Sign concordance on non-zero observed genes
  nz_obs <- abs(df_a$delta_obs) > 1e-9
  dir_acc_pct <- if (any(nz_obs)) 100 * mean(df_a$same_sign[nz_obs]) else 100 * mean(df_a$same_sign)

  lbl_a <- df_a %>%
    dplyr::arrange(dplyr::desc(mag_rank), gene) %>%
    dplyr::slice_head(n = min(top_k_label, nrow(df_a)))

  lim_rng <- range(c(df_a$delta_obs, df_a$delta_pred,
                     if (has_std) df_a$delta_pred - df_a$pred_std else numeric(0),
                     if (has_std) df_a$delta_pred + df_a$pred_std else numeric(0)), finite = TRUE)
  pad_a <- max(diff(lim_rng) * 0.12, 0.15)
  ax_lim <- c(lim_rng[1L] - pad_a, lim_rng[2L] + pad_a)

  pt_sz_a <- if (nrow(df_a) <= 30L) 3.1 else if (nrow(df_a) <= 100L) 2.7 else 2.1

  p_a <- ggplot2::ggplot(df_a, ggplot2::aes(x = delta_obs, y = delta_pred)) +
    ggplot2::geom_hline(yintercept = 0, colour = "#B0B8C1", linetype = "dotted", linewidth = 0.45) +
    ggplot2::geom_vline(xintercept = 0, colour = "#B0B8C1", linetype = "dotted", linewidth = 0.45) +
    ggplot2::geom_abline(slope = 1, intercept = 0, colour = "#333333", linetype = "dashed", linewidth = 0.58)

  if (has_std) {
    p_a <- p_a +
      ggplot2::geom_errorbar(
        ggplot2::aes(ymin = delta_pred - pred_std, ymax = delta_pred + pred_std),
        width = 0, colour = "#666666", linewidth = 0.32, alpha = 0.65
      )
  }

  set.seed(42L)
  p_a <- p_a +
    ggplot2::geom_point(
      ggplot2::aes(fill = conc_group),
      shape = 21, colour = "#1A1A1A", stroke = 0.42, size = pt_sz_a, alpha = 0.92,
      show.legend = TRUE
    ) +
    ggrepel::geom_label_repel(
      data = lbl_a,
      ggplot2::aes(label = gene_short),
      fill = "white", colour = "#111111",
      label.size = 0.30, label.r = grid::unit(0.10, "lines"),
      label.padding = grid::unit(0.14, "lines"),
      fontface = "bold.italic", size = base_size * 0.25, family = font_family,
      force = 2.4, box.padding = 0.36, point.padding = 0.26,
      min.segment.length = 0.05, segment.colour = "#444444", segment.size = 0.32,
      max.overlaps = 40L, seed = 42L, show.legend = FALSE
    ) +
    ggplot2::annotate(
      "label",
      x = ax_lim[1L] + 0.02 * diff(ax_lim),
      y = ax_lim[2L] - 0.02 * diff(ax_lim),
      label = sprintf(
        "r = %s\nRMSE = %.2f\nDir. Acc. = %.1f%%",
        if (is.finite(pearson_r)) fmt_minus(sprintf("%.2f", pearson_r)) else "NA",
        rmse_val, dir_acc_pct
      ),
      hjust = 0, vjust = 1,
      fill = scales::alpha("#F8F9FA", 0.94), colour = "#111111",
      linewidth = 0.38, label.r = grid::unit(0.12, "lines"),
      label.padding = grid::unit(0.28, "lines"),
      size = base_size * 0.27, fontface = "bold", family = font_family
    ) +
    ggplot2::scale_fill_manual(
      values = c(
        "Up-concordant"   = as.character(style$up_color),
        "Down-concordant" = as.character(style$down_color),
        "Discordant"      = as.character(style$discordant_color)
      ),
      name = NULL, drop = FALSE,
      guide = ggplot2::guide_legend(
        override.aes = list(shape = 21, size = 2.9, colour = "#1A1A1A", stroke = 0.42, alpha = 0.95)
      )
    ) +
    ggplot2::scale_x_continuous(
      limits = ax_lim, labels = function(v) fmt_minus(format(round(v, 2), trim = TRUE)),
      expand = ggplot2::expansion(mult = c(0.01, 0.01))
    ) +
    ggplot2::scale_y_continuous(
      limits = ax_lim, labels = function(v) fmt_minus(format(round(v, 2), trim = TRUE)),
      expand = ggplot2::expansion(mult = c(0.01, 0.01))
    ) +
    ggplot2::coord_fixed(ratio = 1) +
    ggplot2::labs(
      title = sprintf("%s (%s%s)", as.character(style$panel_a_title), focus_pert, ctx_tag),
      x = "Observed \u0394Expression (vs. Ctrl)",
      y = "Predicted \u0394Expression (vs. Ctrl)"
    ) +
    base_theme(frame_style)
} else {
  # Graceful unseen-extrapolation fallback (no delta_obs ground truth)
  panel_a_mode <- "unseen_pred_waterfall"
  df_a <- df_focus %>%
    dplyr::arrange(dplyr::desc(abs(delta_pred)), gene) %>%
    dplyr::slice_head(n = min(20L, nrow(df_focus))) %>%
    dplyr::mutate(
      gene_ord = factor(gene_short, levels = rev(gene_short)),
      dir_lbl = factor(ifelse(delta_pred >= 0, "Predicted Up", "Predicted Down"),
                       levels = c("Predicted Up", "Predicted Down"))
    )
  p_a <- ggplot2::ggplot(df_a, ggplot2::aes(x = delta_pred, y = gene_ord)) +
    ggplot2::geom_vline(xintercept = 0, colour = "#222222", linewidth = 0.5) +
    ggplot2::geom_segment(ggplot2::aes(x = 0, xend = delta_pred, yend = gene_ord, colour = dir_lbl), linewidth = 0.8) +
    ggplot2::geom_point(ggplot2::aes(fill = dir_lbl), shape = 21, colour = "#1A1A1A", size = 3.0, stroke = 0.45) +
    ggplot2::scale_fill_manual(values = c("Predicted Up" = as.character(style$up_color), "Predicted Down" = as.character(style$down_color)), name = NULL) +
    ggplot2::scale_colour_manual(values = c("Predicted Up" = as.character(style$up_color), "Predicted Down" = as.character(style$down_color)), guide = "none") +
    ggplot2::scale_x_continuous(labels = function(v) fmt_minus(format(round(v, 2), trim = TRUE))) +
    ggplot2::labs(
      title = sprintf("Predicted \u0394Expression (%s%s)", focus_pert, ctx_tag),
      x = "Predicted \u0394Expression (vs. Ctrl)",
      y = NULL
    ) +
    base_theme(frame_style) +
    ggplot2::theme(axis.text.y = ggplot2::element_text(face = "italic"))
}

# --- PANEL B: Combinatorial Genetic Interaction (GI) Quadrant ---
df_gi_src <- df_focus %>% dplyr::filter(is.finite(gi_synergy_score))
panel_b_mode <- "gi_quadrant"
gi_counts <- list()

if (nrow(df_gi_src) >= 3L) {
  # Derive additive expectation from constituent single_ko perturbations when available;
  # otherwise algebraically delta_add = delta_pred - gi_synergy_score
  add_source <- "algebraic_delta_minus_gi"
  parts <- unlist(strsplit(focus_pert, "\\+"))
  if (length(parts) == 2L && !any(tolower(parts) %in% c("ctrl", "control"))) {
    s1 <- df %>% dplyr::filter(perturbation %in% c(paste0(parts[1L], "+ctrl"), paste0("ctrl+", parts[1L]), parts[1L]),
                               perturbation_type == "single_ko") %>%
      dplyr::group_by(gene) %>% dplyr::summarise(d1 = mean(delta_pred, na.rm = TRUE), .groups = "drop")
    s2 <- df %>% dplyr::filter(perturbation %in% c(paste0(parts[2L], "+ctrl"), paste0("ctrl+", parts[2L]), parts[2L]),
                               perturbation_type == "single_ko") %>%
      dplyr::group_by(gene) %>% dplyr::summarise(d2 = mean(delta_pred, na.rm = TRUE), .groups = "drop")
    if (nrow(s1) >= 3L && nrow(s2) >= 3L) {
      merged_add <- df_gi_src %>%
        dplyr::left_join(s1, by = "gene") %>%
        dplyr::left_join(s2, by = "gene")
      if (all(is.finite(merged_add$d1)) && all(is.finite(merged_add$d2))) {
        df_gi_src$delta_add <- merged_add$d1 + merged_add$d2
        add_source <- "sum_of_constituent_single_ko"
      }
    }
  }
  if (!"delta_add" %in% colnames(df_gi_src)) {
    df_gi_src$delta_add <- df_gi_src$delta_pred - df_gi_src$gi_synergy_score
  }

  df_b <- df_gi_src %>%
    dplyr::mutate(
      gi_regime = dplyr::case_when(
        abs(gi_synergy_score) < gi_thr ~ "Additive",
        abs(delta_add) < epi_tol       ~ "Epistasis",
        (delta_add * gi_synergy_score) > 0 ~ "Synergy",
        TRUE                           ~ "Buffering"
      ),
      gi_regime = factor(gi_regime, levels = c("Synergy", "Buffering", "Epistasis", "Additive"))
    )

  gi_counts <- as.list(table(df_b$gi_regime))

  lbl_b <- df_b %>%
    dplyr::filter(gi_regime != "Additive") %>%
    dplyr::arrange(dplyr::desc(abs(gi_synergy_score)), gene) %>%
    dplyr::slice_head(n = min(top_k_gi, nrow(.)))
  if (nrow(lbl_b) == 0L) {
    lbl_b <- df_b %>%
      dplyr::arrange(dplyr::desc(abs(gi_synergy_score)), gene) %>%
      dplyr::slice_head(n = min(top_k_gi, nrow(df_b)))
  }

  xr_b <- range(c(df_b$delta_add, -epi_tol, epi_tol), finite = TRUE)
  yr_b <- range(c(df_b$gi_synergy_score, -gi_thr * 1.4, gi_thr * 1.4), finite = TRUE)
  xpad_b <- max(diff(xr_b) * 0.12, 0.15)
  ypad_b <- max(diff(yr_b) * 0.16, 0.12)
  xlim_b <- c(xr_b[1L] - xpad_b, xr_b[2L] + xpad_b)
  ylim_b <- c(yr_b[1L] - ypad_b, yr_b[2L] + ypad_b)

  pt_sz_b <- if (nrow(df_b) <= 30L) 3.1 else if (nrow(df_b) <= 100L) 2.7 else 2.1

  gi_cols <- c(
    "Synergy"   = as.character(style$synergy_color),
    "Buffering" = as.character(style$buffering_color),
    "Epistasis" = as.character(style$epistasis_color),
    "Additive"  = as.character(style$additive_color)
  )

  # Subtle shaded additive band so non-additive GI hits stand out clearly
  # Order rows so Additive renders underneath and non-Additive hits render crisply on top,
  # using a single unified legend-bearing geom_point(show.legend = TRUE) so zero-count categories
  # ALWAYS display their colored dot glyph in ggplot2 3.5+/4.0!
  df_b_ord <- df_b %>%
    dplyr::mutate(
      is_hit = (gi_regime != "Additive"),
      pt_sz_row = ifelse(is_hit, pt_sz_b * 1.08, pt_sz_b * 0.88),
      pt_alpha_row = ifelse(is_hit, 0.95, 0.78),
      pt_stroke_row = ifelse(is_hit, 0.48, 0.30)
    ) %>%
    dplyr::arrange(is_hit, gene)

  set.seed(42L)
  p_b <- ggplot2::ggplot(df_b_ord, ggplot2::aes(x = delta_add, y = gi_synergy_score)) +
    ggplot2::annotate(
      "rect", xmin = -Inf, xmax = Inf, ymin = -gi_thr, ymax = gi_thr,
      fill = "#F2F4F7", alpha = 0.72
    ) +
    ggplot2::geom_hline(yintercept = 0, colour = "#8C96A0", linewidth = 0.42) +
    ggplot2::geom_vline(xintercept = 0, colour = "#8C96A0", linetype = "dotted", linewidth = 0.45) +
    ggplot2::geom_hline(yintercept = c(-gi_thr, gi_thr), colour = "#444444", linetype = "dashed", linewidth = 0.48) +
    ggplot2::geom_point(
      ggplot2::aes(fill = gi_regime),
      shape = 21,
      colour = ifelse(df_b_ord$is_hit, "#111111", "#555555"),
      stroke = df_b_ord$pt_stroke_row,
      size   = df_b_ord$pt_sz_row,
      alpha  = df_b_ord$pt_alpha_row,
      show.legend = TRUE
    ) +
    ggrepel::geom_label_repel(
      data = lbl_b,
      ggplot2::aes(label = gene_short, colour = gi_regime),
      fill = "white",
      label.size = 0.30, label.r = grid::unit(0.10, "lines"),
      label.padding = grid::unit(0.14, "lines"),
      fontface = "bold.italic", size = base_size * 0.25, family = font_family,
      force = 2.6, box.padding = 0.42, point.padding = 0.34,
      min.segment.length = 0.05, segment.colour = "#444444", segment.size = 0.32,
      max.overlaps = 40L, seed = 42L, show.legend = FALSE
    ) +
    ggplot2::annotate(
      "text", x = xlim_b[2L] - 0.02 * diff(xlim_b), y = ylim_b[2L] - 0.02 * diff(ylim_b),
      label = "Synergy (+)", hjust = 1, vjust = 1,
      colour = as.character(style$synergy_color), fontface = "bold",
      size = base_size * 0.26, family = font_family
    ) +
    ggplot2::annotate(
      "text", x = xlim_b[1L] + 0.02 * diff(xlim_b), y = ylim_b[2L] - 0.02 * diff(ylim_b),
      label = "Buffering", hjust = 0, vjust = 1,
      colour = as.character(style$buffering_color), fontface = "bold",
      size = base_size * 0.26, family = font_family
    ) +
    ggplot2::annotate(
      "text", x = xlim_b[2L] - 0.02 * diff(xlim_b), y = ylim_b[1L] + 0.02 * diff(ylim_b),
      label = "Antagonism", hjust = 1, vjust = 0,
      colour = as.character(style$buffering_color), fontface = "bold",
      size = base_size * 0.26, family = font_family
    ) +
    ggplot2::annotate(
      "text", x = xlim_b[1L] + 0.02 * diff(xlim_b), y = ylim_b[1L] + 0.02 * diff(ylim_b),
      label = "Synergy (\u2212)", hjust = 0, vjust = 0,
      colour = as.character(style$synergy_color), fontface = "bold",
      size = base_size * 0.26, family = font_family
    ) +
    ggplot2::scale_fill_manual(
      values = gi_cols, name = NULL, drop = FALSE,
      guide = ggplot2::guide_legend(
        override.aes = list(shape = 21, size = 2.9, colour = "#1A1A1A", stroke = 0.42, alpha = 0.95)
      )
    ) +
    ggplot2::scale_colour_manual(values = gi_cols, guide = "none") +
    ggplot2::scale_x_continuous(
      limits = xlim_b, labels = function(v) fmt_minus(format(round(v, 2), trim = TRUE)),
      expand = ggplot2::expansion(mult = c(0.01, 0.01))
    ) +
    ggplot2::scale_y_continuous(
      limits = ylim_b, labels = function(v) fmt_minus(format(round(v, 2), trim = TRUE)),
      expand = ggplot2::expansion(mult = c(0.01, 0.01))
    ) +
    ggplot2::labs(
      title = sprintf("%s (%s)", as.character(style$panel_b_title), focus_pert),
      x = "Expected Additive \u0394Expression",
      y = "GI Synergy Score (Non-Additive Shift)"
    ) +
    base_theme(frame_style)
} else {
  # Graceful fallback when gi_synergy_score is absent (pure single-gene table)
  panel_b_mode <- "top_deg_paired_dumbbell"
  add_source <- "none"
  df_b <- df_focus %>%
    dplyr::arrange(dplyr::desc(abs(delta_pred)), gene) %>%
    dplyr::slice_head(n = min(15L, nrow(df_focus))) %>%
    dplyr::mutate(gene_ord = factor(gene_short, levels = rev(gene_short)))

  p_b <- ggplot2::ggplot(df_b, ggplot2::aes(y = gene_ord)) +
    ggplot2::geom_vline(xintercept = 0, colour = "#333333", linetype = "dashed", linewidth = 0.45) +
    ggplot2::geom_segment(
      ggplot2::aes(x = if (has_obs) delta_obs else 0, xend = delta_pred, yend = gene_ord),
      colour = "#7F8C8D", linewidth = 0.7
    ) +
    ggplot2::geom_point(ggplot2::aes(x = delta_pred, fill = "Predicted"), shape = 21, colour = "#111111", size = 3.0, stroke = 0.45)
  if (has_obs) {
    p_b <- p_b +
      ggplot2::geom_point(ggplot2::aes(x = delta_obs, fill = "Observed"), shape = 23, colour = "#111111", size = 3.0, stroke = 0.45)
  }
  p_b <- p_b +
    ggplot2::scale_fill_manual(
      values = c("Predicted" = as.character(style$up_color), "Observed" = as.character(style$down_color)),
      name = NULL
    ) +
    ggplot2::scale_x_continuous(labels = function(v) fmt_minus(format(round(v, 2), trim = TRUE))) +
    ggplot2::labs(
      title = sprintf("Top Perturbed Genes (%s)", focus_pert),
      x = "\u0394Expression (vs. Ctrl)",
      y = NULL
    ) +
    base_theme(frame_style) +
    ggplot2::theme(axis.text.y = ggplot2::element_text(face = "italic"))
}

combined <- (p_a | p_b) +
  patchwork::plot_layout(widths = c(1.0, 1.08)) +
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
  template_id = "perturbation-response-gi-panel",
  interface = "perturbation-response-profile-table",
  input_file = basename(csv_path),
  focus_perturbation = focus_pert,
  cell_type = if (!all(is.na(df_focus$cell_type))) df_focus$cell_type[1L] else NULL,
  method_id = if (!all(is.na(df_focus$method_id))) df_focus$method_id[1L] else NULL,
  n_genes = nrow(df_focus),
  panel_a_mode = panel_a_mode,
  panel_b_mode = panel_b_mode,
  additive_baseline_source = add_source,
  descriptive_metrics = list(
    pearson_r = if (is.finite(pearson_r)) round(pearson_r, 5) else NULL,
    rmse = if (is.finite(rmse_val)) round(rmse_val, 5) else NULL,
    direction_concordance_pct = if (is.finite(dir_acc_pct)) round(dir_acc_pct, 2) else NULL
  ),
  gi_regime_counts = gi_counts,
  style_effective = style
)
jsonlite::write_json(
  params_used,
  path = file.path(cli$out, "params_used.json"),
  auto_unbox = TRUE,
  pretty = TRUE,
  null = "null"
)
