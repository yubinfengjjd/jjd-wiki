#!/usr/bin/env Rscript
# ==============================================================================
# Template: cellchat-dual-cohort-highlight-bubble (Iron Law 7 Gold)
# Interface: cellchat-lr-table (source, target, ligand, receptor, pathway_name, prob, pval, [group])
# Flipped horizontal dual-cohort comparison bubble plot with sequential/diverging palette
# and bold crimson ggtext::element_markdown highlight on key ligand-receptor pairs
# ==============================================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(ggtext)
  library(dplyr)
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

csv_path <- file.path(data_dir, "cellchat-lr-table.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("source", "target", "ligand", "receptor", "prob", "pval") %in% colnames(df)))

df$source   <- as.character(df$source)
df$target   <- as.character(df$target)
df$ligand   <- as.character(df$ligand)
df$receptor <- as.character(df$receptor)
df$prob     <- as.numeric(df$prob)
df$pval     <- as.numeric(df$pval)
df$group    <- if ("group" %in% colnames(df) && any(!is.na(df$group) & nzchar(as.character(df$group)))) {
  as.character(df$group)
} else {
  paste0(df$source, " -> ", df$target)
}
df <- df[is.finite(df$prob) & df$prob > 0, , drop = FALSE]
stopifnot(nrow(df) >= 1L)

df$pair_lbl <- paste0(df$ligand, " - ", df$receptor)
df$grp_disp <- gsub("-", "\u2212", df$group, fixed = TRUE)

agg <- df %>%
  dplyr::group_by(pair_lbl, grp_disp) %>%
  dplyr::summarise(prob = max(prob, na.rm = TRUE), pval = min(pval, na.rm = TRUE), .groups = "drop")

# Order pairs by pathway/peak probability or preserve input order
pair_ord <- unique(df$pair_lbl)
grp_ord  <- unique(df$grp_disp)
agg$pair_f <- factor(agg$pair_lbl, levels = pair_ord)
agg$grp_f  <- factor(agg$grp_disp, levels = grp_ord)
agg$p_sz   <- ifelse(agg$pval < 0.01, 3.6, ifelse(agg$pval < 0.05, 2.7, 1.9))

# Highlight matching L-R pairs in bold crimson
hi_rx <- if (!is.null(style$highlight_regex) && nzchar(as.character(style$highlight_regex))) {
  as.character(style$highlight_regex)
} else {
  "^SPP1\\s*-"
}
x_md <- setNames(
  vapply(pair_ord, function(s) {
    esc <- gsub("&", "&amp;", gsub("<", "&lt;", gsub(">", "&gt;", s)))
    if (grepl(hi_rx, s, ignore.case = TRUE)) {
      paste0("<b style='color:#A50F15'>", esc, "</b>")
    } else {
      esc
    }
  }, character(1)),
  pair_ord
)

pal_mode <- if (!is.null(style$palette) && nzchar(as.character(style$palette))) tolower(as.character(style$palette)) else "diverging"
grad_cols <- if (pal_mode == "sequential") {
  c("#E2F2E3", "#88CFA6", "#3E9CA8", "#2B6496", "#1A2E5C")
} else {
  c("#2B5C8F", "#6FA1C9", "#F2F4F7", "#E67E66", "#B82222")
}

pr <- range(agg$prob, na.rm = TRUE)
if (diff(pr) < 1e-8) pr <- c(max(0, pr[1] * 0.8), pr[2] * 1.2 + 0.01)
bks <- seq(pr[1], pr[2], length.out = 3)
bk_fmt <- if (pr[2] < 0.005) "%.4f" else if (pr[2] < 0.05) "%.3f" else "%.2f"

np <- length(pair_ord); ng <- length(grp_ord)
max_p_ch <- max(nchar(pair_ord))
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(6.8, min(14.5, 2.2 + np * 0.20))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(3.0, min(6.5, 1.4 + ng * 0.48 + max_p_ch * 0.045))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
x_fs <- max(5.2, min(7.2, 6.8 - max(0, np - 25) * 0.05 - max(0, max_p_ch - 18) * 0.06))
title_txt <- if (!is.null(style$title) && nzchar(as.character(style$title))) {
  as.character(style$title)
} else {
  paste0(unique(df$source)[1], " \u2192 ", unique(df$target)[1])
}

p <- ggplot2::ggplot(agg, ggplot2::aes(x = pair_f, y = grp_f, colour = prob, size = p_sz)) +
  ggplot2::geom_point(shape = 16, alpha = 0.94) +
  ggplot2::scale_colour_gradientn(
    colors = grad_cols,
    limits = pr,
    breaks = bks,
    labels = sprintf(bk_fmt, bks),
    name   = "Commun.\nProb."
  ) +
  ggplot2::scale_size_identity() +
  ggplot2::scale_x_discrete(labels = x_md) +
  ggplot2::labs(title = title_txt, x = NULL, y = NULL) +
  ggplot2::guides(
    colour = ggplot2::guide_colorbar(
      title = "Commun.\nProb.",
      barwidth = grid::unit(0.24, "cm"), barheight = grid::unit(1.25, "cm"),
      frame.colour = "#111111", frame.linewidth = 0.40
    )
  ) +
  ggplot2::theme_bw(base_size = 8.0, base_family = "sans") +
  ggplot2::theme(
    plot.background  = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background = ggplot2::element_rect(fill = "white", colour = NA),
    panel.border     = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 0.65),
    panel.grid.major = ggplot2::element_line(colour = "#ECEEEF", linewidth = 0.35),
    panel.grid.minor = ggplot2::element_blank(),
    plot.title       = ggplot2::element_text(size = 8.8, face = "bold", colour = "#111111", hjust = 0.01, margin = ggplot2::margin(b = 4)),
    axis.text.x      = ggtext::element_markdown(angle = 90, hjust = 1, vjust = 0.5, size = x_fs, colour = "#111111"),
    axis.text.y      = ggplot2::element_text(size = 7.6, face = "bold", colour = "#111111"),
    legend.position  = "right",
    legend.title     = ggplot2::element_text(size = 6.6, face = "bold", colour = "#111111"),
    legend.text      = ggplot2::element_text(size = 6.0, colour = "#111111"),
    plot.margin      = ggplot2::margin(6, 6, 4, 8)
  )

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
