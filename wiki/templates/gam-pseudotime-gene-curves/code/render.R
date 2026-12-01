#!/usr/bin/env Rscript
# Template: gam-pseudotime-gene-curves (Iron Law 7/8 Gold)
# Primary method: dynamic-feature-analysis
# Interface: pseudotime-trajectory-table.csv (PRE-FITTED prediction curve rows: gene, pseudotime, fit, se, n_cells, branch_state — NEVER fakes per-cell expression!)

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
if (is.null(data_dir) || is.null(out_dir)) stop("Usage: Rscript code/render.R --data <dir> --out <dir> [--style <json>]")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

spec <- jsonlite::fromJSON(file.path(tpl_root, "spec.json"), simplifyVector = FALSE)
style <- if (is.null(spec$style)) list() else spec$style
if (!is.null(style_file) && file.exists(style_file)) {
  ov <- jsonlite::fromJSON(style_file, simplifyVector = FALSE)
  for (k in names(ov)) if (!is.null(ov[[k]])) style[[k]] <- ov[[k]]
}

csv_path <- file.path(data_dir, "pseudotime-trajectory-table.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
# Strictly require pre-fitted curve columns (gene, pseudotime, fit, se, branch_state)
stopifnot(all(c("gene", "pseudotime", "fit", "se", "branch_state") %in% colnames(df)))
df$gene <- factor(as.character(df$gene), levels = unique(as.character(df$gene)))
df$branch_state <- as.character(df$branch_state)
df$pseudotime <- as.numeric(df$pseudotime)
df$fit <- as.numeric(df$fit)
df$se <- pmax(0, as.numeric(df$se))
df$ymin <- df$fit - 1.96 * df$se
df$ymax <- df$fit + 1.96 * df$se

n_genes <- length(levels(df$gene))
n_br <- length(unique(df$branch_state))
ncol_v <- if (!is.null(style$ncol)) as.integer(style$ncol) else if (n_genes <= 4L) 2L else if (n_genes <= 8L) 2L else 3L
nrow_v <- ceiling(n_genes / ncol_v)

br_lvls <- unique(df$branch_state)
pal_base_br <- c("#2B7A78", "#C84B31", "#3C5488", "#8C564B", "#7B3294", "#E6AB02", "#1B9E77", "#D95F02")
pal_br <- if (n_br <= length(pal_base_br)) pal_base_br[seq_len(n_br)] else grDevices::hcl.colors(n_br, "Dark 3")
names(pal_br) <- br_lvls
df$branch_state <- factor(df$branch_state, levels = br_lvls)
max_br_ch <- max(nchar(br_lvls))
leg_ncol <- max(1L, min(n_br, floor(7.0 / (0.55 + 0.085 * max_br_ch))))
leg_nrow <- ceiling(n_br / leg_ncol)

p <- ggplot2::ggplot(df, ggplot2::aes(x = pseudotime, y = fit, colour = branch_state, fill = branch_state)) +
  ggplot2::geom_ribbon(ggplot2::aes(ymin = ymin, ymax = ymax), alpha = 0.22, colour = NA) +
  ggplot2::geom_line(linewidth = 0.80) +
  ggplot2::scale_colour_manual(values = pal_br, name = "Branch") +
  ggplot2::scale_fill_manual(values = pal_br, name = "Branch") +
  ggplot2::facet_wrap(~ gene, ncol = ncol_v, scales = "free_y") +
  ggplot2::labs(x = "Pseudotime", y = NULL) +
  ggplot2::theme_bw(base_size = 8.2, base_family = "sans") +
  ggplot2::theme(
    panel.border = ggplot2::element_rect(colour = "#111111", fill = NA, linewidth = 0.60),
    panel.grid = ggplot2::element_blank(),
    strip.background = ggplot2::element_blank(),
    strip.text = ggplot2::element_text(size = 8.0, face = "italic", colour = "#111111", margin = ggplot2::margin(b = 2)),
    axis.text = ggplot2::element_text(size = 6.8, colour = "#111111"),
    axis.title.x = ggplot2::element_text(size = 7.6, colour = "#111111"),
    axis.ticks = ggplot2::element_line(colour = "#111111", linewidth = 0.45),
    legend.position = if (n_br > 1L) "bottom" else "none",
    legend.box.margin = ggplot2::margin(0, 0, 0, 0),
    legend.title = ggplot2::element_text(size = 7.2, face = "bold"),
    legend.text = ggplot2::element_text(size = 6.8),
    panel.spacing = grid::unit(0.32, "cm"),
    plot.margin = ggplot2::margin(6, 8, 6, 6)
  ) +
  ggplot2::guides(colour = ggplot2::guide_legend(nrow = leg_nrow, byrow = TRUE), fill = ggplot2::guide_legend(nrow = leg_nrow, byrow = TRUE))

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(3.6, ncol_v * 1.95, if (n_br > 1L) leg_ncol * (0.55 + 0.085 * max_br_ch) + 0.4 else 0)
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(3.4, nrow_v * 1.55 + if (n_br > 1L) 0.25 + 0.22 * leg_nrow else 0.1)
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
