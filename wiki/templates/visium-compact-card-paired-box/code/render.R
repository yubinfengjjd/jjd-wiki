#!/usr/bin/env Rscript
# ==============================================================================
# Template: visium-compact-card-paired-box (Iron Law 7/8/12 Gold · Pure Canvas)
# Interfaces: spatial-spot-feature-table + render-grouped-values + slice-group-stats
# Framed Visium slide card pairing coord_fixed(1) spot map + narrow-portrait boxplot (0 inline stats; strict unique-key stat lookup)
# ==============================================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(patchwork)
  library(cowplot)
  library(readr)
  library(jsonlite)
  library(scales)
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

sp_path  <- file.path(data_dir, "spatial-spot-feature-table.csv")
box_path <- file.path(data_dir, "render-grouped-values.csv")
st_path  <- file.path(data_dir, "slice-group-stats.csv")
stopifnot(file.exists(sp_path), file.exists(box_path), file.exists(st_path))

sp  <- as.data.frame(readr::read_csv(sp_path, show_col_types = FALSE))
bx  <- as.data.frame(readr::read_csv(box_path, show_col_types = FALSE))
st  <- as.data.frame(readr::read_csv(st_path, show_col_types = FALSE))

stopifnot(all(c("slice_id", "spot_id", "x", "y", "feature", "value") %in% colnames(sp)))
stopifnot(all(c("celltype", "group", "value") %in% colnames(bx)))
stopifnot(all(c("slice_id", "feature", "group_a", "group_b", "p_value") %in% colnames(st)))
if (nrow(sp) == 0L || nrow(bx) == 0L) stop("Spatial or boxplot input table has 0 rows.")

sp$slice_id <- as.character(sp$slice_id)
sp$spot_id  <- as.character(sp$spot_id)
sp$x        <- as.numeric(sp$x)
sp$y        <- as.numeric(sp$y)
sp$value    <- as.numeric(sp$value)
if (!("group" %in% colnames(sp))) sp$group <- "Spot"
sp$group    <- as.character(sp$group)
sp <- sp[is.finite(sp$x) & is.finite(sp$y) & is.finite(sp$value), , drop = FALSE]

dup_sp <- duplicated(paste(sp$slice_id, sp$spot_id, sp$feature, sep = "\t"))
if (any(dup_sp)) stop("Duplicate (slice_id, spot_id, feature) keys in spatial-spot-feature-table.csv: count=", sum(dup_sp))

# Explicit coordinate transform only — NEVER silently auto-rotate!
tf_mode <- if (!is.null(style$coord_transform)) as.character(style$coord_transform) else "none"
valid_tf <- c("none", "swap_xy", "flip_x", "flip_y", "rot90_cw", "rot90_ccw", "neg_yx")
if (!(tf_mode %in% valid_tf)) stop("Unsupported coord_transform: ", tf_mode)

apply_tf <- function(df_in, mode) {
  x0 <- df_in$x; y0 <- df_in$y
  if (mode == "none")      { df_in$xp <- x0;  df_in$yp <- y0 }
  else if (mode == "swap_xy")   { df_in$xp <- y0;  df_in$yp <- x0 }
  else if (mode == "flip_x")    { df_in$xp <- -x0; df_in$yp <- y0 }
  else if (mode == "flip_y")    { df_in$xp <- x0;  df_in$yp <- -y0 }
  else if (mode == "rot90_cw")  { df_in$xp <- y0;  df_in$yp <- -x0 }
  else if (mode == "rot90_ccw") { df_in$xp <- -y0; df_in$yp <- x0 }
  else if (mode == "neg_yx")    { df_in$xp <- -y0; df_in$yp <- -x0 }
  df_in
}
sp <- apply_tf(sp, tf_mode)

bx$slice_id <- as.character(bx$celltype)
bx$group    <- as.character(bx$group)
bx$value    <- as.numeric(bx$value)
bx <- bx[is.finite(bx$value), , drop = FALSE]

st$slice_id <- as.character(st$slice_id)
st$feature  <- as.character(st$feature)
st$group_a  <- ifelse(is.na(st$group_a), "", trimws(as.character(st$group_a)))
st$group_b  <- ifelse(is.na(st$group_b), "", trimws(as.character(st$group_b)))
dup_st <- duplicated(paste(st$slice_id, st$feature, st$group_a, st$group_b, sep = "\t"))
if (any(dup_st)) {
  stop("Ambiguous duplicate (slice_id, feature, group_a, group_b) keys in slice-group-stats.csv: count=", sum(dup_st))
}

global_tokens <- c("All", "All_clusters", "Global", "Omnibus")

resolve_slice_stat <- function(st_df, sl, d_sp_sl, present_g, style_cfg) {
  cand <- st_df[st_df$slice_id == sl, , drop = FALSE]
  req_feat <- if (!is.null(style_cfg$stat_feature) && nzchar(as.character(style_cfg$stat_feature))) {
    as.character(style_cfg$stat_feature)
  } else {
    uf <- unique(as.character(d_sp_sl$feature))
    if (length(uf) == 1L) uf[1] else ""
  }
  if (nzchar(req_feat)) {
    cand <- cand[cand$feature == req_feat, , drop = FALSE]
  }
  req_ga <- if (!is.null(style_cfg$stat_group_a) && nzchar(as.character(style_cfg$stat_group_a))) as.character(style_cfg$stat_group_a) else ""
  req_gb <- if (!is.null(style_cfg$stat_group_b) && nzchar(as.character(style_cfg$stat_group_b))) as.character(style_cfg$stat_group_b) else ""
  if (nzchar(req_ga) && nzchar(req_gb)) {
    cand <- cand[(cand$group_a == req_ga & cand$group_b == req_gb) | (cand$group_a == req_gb & cand$group_b == req_ga), , drop = FALSE]
  } else if (length(present_g) == 2L) {
    cand <- cand[
      (cand$group_a == present_g[1] & cand$group_b == present_g[2]) |
      (cand$group_a == present_g[2] & cand$group_b == present_g[1]),
      , drop = FALSE
    ]
  } else if (length(present_g) >= 3L) {
    cand <- cand[cand$group_a %in% global_tokens | cand$group_b %in% global_tokens, , drop = FALSE]
  }
  if (nrow(cand) == 0L) {
    stop(sprintf(
      "No matching stat row in slice-group-stats.csv for slice_id='%s', feature='%s', groups=[%s].",
      sl, req_feat, paste(present_g, collapse = ", ")
    ))
  }
  if (nrow(cand) > 1L) {
    stop(sprintf(
      "Ambiguous multiple (%d) matching stat rows in slice-group-stats.csv for slice_id='%s', feature='%s', groups=[%s]; disambiguate via style.stat_feature / style.stat_group_a / style.stat_group_b.",
      nrow(cand), sl, req_feat, paste(present_g, collapse = ", ")
    ))
  }
  st_sel <- cand[1, , drop = FALSE]
  ga <- st_sel$group_a[1]
  gb <- st_sel$group_b[1]
  ga_is_global <- ga %in% global_tokens
  gb_is_global <- gb %in% global_tokens
  is_pure_global <- (ga_is_global && gb_is_global) || (ga_is_global && !nzchar(gb))
  is_one_vs_global <- (ga_is_global && !gb_is_global && nzchar(gb)) || (gb_is_global && !ga_is_global && nzchar(ga))
  if (length(present_g) >= 3L && is_pure_global) {
    # Valid multi-group omnibus/global comparison key
  } else if (length(present_g) >= 3L && is_one_vs_global) {
    non_global_grp <- if (ga_is_global) gb else ga
    if (!(non_global_grp %in% present_g)) {
      stop(sprintf(
        "Selected global/one-vs-all stat row (%s vs %s) references non-plotted group '%s'; plotted groups for slice_id='%s' are [%s].",
        ga, gb, non_global_grp, sl, paste(present_g, collapse = ", ")
      ))
    }
  } else {
    if (!(ga %in% present_g && gb %in% present_g)) {
      stop(sprintf(
        "Selected stat row comparison (%s vs %s) does not belong to plotted groups [%s] for slice_id='%s'.",
        ga, gb, paste(present_g, collapse = ", "), sl
      ))
    }
  }
  st_sel
}

slices <- unique(sp$slice_id)
sp_grps <- unique(sp$group)
bx_grps <- unique(bx$group)

font_fam   <- if (!is.null(style$font_family)) as.character(style$font_family) else "sans"
hdr_bg     <- if (!is.null(style$header_bg)) as.character(style$header_bg) else "#CBE3C0"
brd_col    <- if (!is.null(style$border_col)) as.character(style$border_col) else "#4F7D43"
y_lab      <- if (!is.null(style$ylab)) as.character(style$ylab) else "Co-expression"
pt_sz      <- if (!is.null(style$pt_size)) as.numeric(style$pt_size) else 0.75

sp_pal_raw <- unlist(style$spatial_palette)
if (length(sp_pal_raw) < length(sp_grps)) sp_pal_raw <- grDevices::colorRampPalette(c("#F4C2A1", "#94BBE0", "#B8DAB8", "#D97C42"))(length(sp_grps))
sp_pal <- setNames(sp_pal_raw[seq_along(sp_grps)], sp_grps)

bx_pal_raw <- unlist(style$box_palette)
if (length(bx_pal_raw) < length(bx_grps)) bx_pal_raw <- grDevices::colorRampPalette(c("#F4C2A1", "#94BBE0", "#B8DAB8", "#D97C42"))(length(bx_grps))
bx_pal <- setNames(bx_pal_raw[seq_along(bx_grps)], bx_grps)

# Uniform symmetric aspect-locked viewport across all slices (Iron Law 8A)
spans <- lapply(slices, function(sl) {
  d <- sp[sp$slice_id == sl, , drop = FALSE]
  c(dx = diff(range(d$xp)), dy = diff(range(d$yp)))
})
max_dx <- max(vapply(spans, function(v) max(v["dx"], 1e-3), numeric(1)))
max_dy <- max(vapply(spans, function(v) max(v["dy"], 1e-3), numeric(1)))
card_asp <- max(0.85, min(1.55, max_dx / max_dy))

fmt_p <- function(pv) {
  if (!is.finite(pv)) return("")
  if (pv < 2.2e-16) "P < 2.2e\u221216"
  else if (pv < 0.001) paste0("P = ", gsub("e\\-0", "e\u2212", sprintf("%.2e", pv)))
  else paste0("P = ", sprintf("%.3f", pv))
}

build_card <- function(sl) {
  d_sp <- sp[sp$slice_id == sl, , drop = FALSE]
  d_sp$group <- factor(d_sp$group, levels = sp_grps)
  cx <- mean(range(d_sp$xp)); cy <- mean(range(d_sp$yp))
  half_h <- max(max_dy * 0.56, (max_dx * 0.56) / card_asp)
  half_w <- half_h * card_asp

  p_map <- ggplot2::ggplot(d_sp, ggplot2::aes(x = xp, y = yp, colour = group)) +
    ggplot2::geom_point(size = pt_sz, alpha = 0.90) +
    ggplot2::scale_colour_manual(values = sp_pal, name = NULL, drop = FALSE) +
    ggplot2::guides(colour = ggplot2::guide_legend(ncol = 1, override.aes = list(size = 2.4, shape = 15))) +
    ggplot2::coord_fixed(ratio = 1, xlim = c(cx - half_w, cx + half_w), ylim = c(cy - half_h, cy + half_h), expand = FALSE) +
    ggplot2::theme_void(base_family = font_fam) +
    ggplot2::theme(
      legend.position = "bottom",
      legend.text = ggplot2::element_text(size = 7.0, face = "bold", colour = "#111111"),
      legend.key.height = grid::unit(3.0, "mm"),
      plot.margin = ggplot2::margin(3, 4, 3, 4)
    )

  d_bx <- bx[bx$slice_id == sl, , drop = FALSE]
  if (nrow(d_bx) == 0L) {
    p_box <- ggplot2::ggplot() +
      ggplot2::annotate("text", x = 0.5, y = 0.5, label = "No paired box data", family = font_fam, size = 3.0) +
      ggplot2::theme_void()
  } else {
    present_g <- intersect(bx_grps, unique(d_bx$group))
    d_bx$group <- factor(d_bx$group, levels = present_g)
    st_row <- resolve_slice_stat(st, sl, d_sp, present_g, style)
    p_txt <- if ("stat_label" %in% colnames(st_row) && !is.na(st_row$stat_label[1]) && nzchar(as.character(st_row$stat_label[1]))) {
      as.character(st_row$stat_label[1])
    } else {
      fmt_p(as.numeric(st_row$p_value[1]))
    }

    q98 <- max(tapply(d_bx$value, d_bx$group, function(v) stats::quantile(v, 0.98, na.rm = TRUE)), na.rm = TRUE)
    if (!is.finite(q98) || q98 <= 0) q98 <- max(d_bx$value, na.rm = TRUE) + 0.1
    y_lo <- min(0, min(d_bx$value, na.rm = TRUE))

    p_box <- ggplot2::ggplot(d_bx, ggplot2::aes(x = group, y = value, fill = group)) +
      ggplot2::geom_boxplot(width = 0.52, outlier.shape = NA, colour = "#222222", linewidth = 0.42) +
      ggplot2::scale_fill_manual(values = bx_pal, guide = "none") +
      ggplot2::scale_y_continuous(breaks = scales::pretty_breaks(n = 4)) +
      ggplot2::coord_cartesian(ylim = c(y_lo, q98 * 1.28)) +
      ggplot2::labs(x = NULL, y = y_lab) +
      ggplot2::theme_classic(base_size = 7.8, base_family = font_fam) +
      ggplot2::theme(
        panel.border = ggplot2::element_rect(fill = NA, colour = "#222222", linewidth = 0.60),
        axis.line = ggplot2::element_blank(),
        axis.text.x = ggplot2::element_text(angle = 32, hjust = 1, size = 6.6, face = "bold", colour = "#111111"),
        axis.text.y = ggplot2::element_text(size = 7.0, face = "bold", colour = "#111111"),
        axis.title.y = ggplot2::element_text(size = 7.8, face = "bold", colour = "#111111"),
        plot.margin = ggplot2::margin(6, 5, 4, 4)
      )
    if (nzchar(p_txt)) {
      p_box <- p_box + ggplot2::annotate(
        "text", x = (length(present_g) + 1) / 2, y = q98 * 1.18,
        label = p_txt, family = font_fam, fontface = "bold", size = 2.6, colour = "#111111"
      )
    }
  }

  body <- (p_map | p_box) + patchwork::plot_layout(widths = c(1.55, 1.0))
  p_hdr <- ggplot2::ggplot() +
    ggplot2::geom_rect(ggplot2::aes(xmin = 0, xmax = 1, ymin = 0, ymax = 1), fill = hdr_bg, colour = NA) +
    ggplot2::annotate("text", x = 0.5, y = 0.5, label = sl, family = font_fam, fontface = "bold", size = 3.3, colour = "#111111") +
    ggplot2::coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
    ggplot2::theme_void()

  card_inner <- p_hdr / body + patchwork::plot_layout(heights = c(0.12, 0.88))
  cowplot::ggdraw(card_inner) +
    ggplot2::theme(
      plot.background = ggplot2::element_rect(fill = "white", colour = brd_col, linewidth = 0.9),
      plot.margin = ggplot2::margin(2, 3, 2, 3)
    )
}

cards <- lapply(slices, build_card)
ncol_val <- if (!is.null(style$ncol)) min(length(slices), max(1L, as.integer(style$ncol))) else min(length(slices), 2L)
nrow_val <- ceiling(length(slices) / ncol_val)
p_all <- patchwork::wrap_plots(cards, ncol = ncol_val) &
  ggplot2::theme(plot.background = ggplot2::element_rect(fill = "white", colour = NA))

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(4.8, ncol_val * 4.5)
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(3.6, nrow_val * 3.7)
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p_all, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p_all, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p_all, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
