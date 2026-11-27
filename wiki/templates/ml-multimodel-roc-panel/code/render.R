#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(jsonlite)
  library(ggplot2)
  library(dplyr)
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
    i <- i + 1L
  }
  stopifnot(!is.null(res$data), !is.null(res$out))
  res
}

load_style <- function(style_path, defaults) {
  st <- defaults
  script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
  if (length(script_arg) > 0L) {
    tpl_root <- dirname(dirname(normalizePath(sub("^--file=", "", script_arg[1]), mustWork = FALSE)))
    sp_file <- file.path(tpl_root, "spec.json")
    if (file.exists(sp_file)) {
      sp <- jsonlite::fromJSON(sp_file, simplifyVector = TRUE)
      if (is.list(sp$style)) {
        for (nm in names(sp$style)) if (!is.null(sp$style[[nm]])) st[[nm]] <- sp$style[[nm]]
      }
    }
  }
  if (!is.null(style_path) && nzchar(style_path) && file.exists(style_path)) {
    ov <- jsonlite::fromJSON(style_path, simplifyVector = TRUE)
    if (is.list(ov)) {
      for (nm in names(ov)) if (!is.null(ov[[nm]])) st[[nm]] <- ov[[nm]]
    }
  }
  st
}

save_ggplot_all <- function(p, out_dir, width_in, height_in, dpi = 300L) {
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  png_p <- file.path(out_dir, "figure.png")
  pdf_p <- file.path(out_dir, "figure.pdf")
  svg_p <- file.path(out_dir, "figure.svg")
  ggplot2::ggsave(png_p, plot = p, width = width_in, height = height_in, dpi = dpi, bg = "white")
  grDevices::cairo_pdf(pdf_p, width = width_in, height = height_in, bg = "white")
  print(p)
  grDevices::dev.off()
  grDevices::svg(svg_p, width = width_in, height = height_in, bg = "white")
  print(p)
  grDevices::dev.off()
}

pt2mm <- function(pt) pt / ggplot2::.pt

fmt_p_expr <- function(p) {
  if (is.na(p) || !is.finite(p)) return('italic("P") * " = NA"')
  if (p < 2.2e-16) return('italic("P") * " < 2.2e-16"')
  if (p < 0.001)   return(sprintf('italic("P") * " = %.1e"', p))
  if (p < 0.01)    return(sprintf('italic("P") * " = %.4f"', p))
  sprintf('italic("P") * " = %.3f"', p)
}

fmt_p_short <- function(p) {
  if (is.na(p) || !is.finite(p)) return("NA")
  if (p < 0.001) return("<0.001")
  if (p < 0.01)  return(sprintf("%.3f", p))
  sprintf("%.2f", p)
}

recycle_pal <- function(pal, n) {
  if (length(pal) >= n) return(pal[seq_len(n)])
  grDevices::colorRampPalette(pal)(n)
}

suppressPackageStartupMessages({
  library(pROC)
  library(grid)
})

cli <- parse_cli()
st <- load_style(cli$style, list(
  width = 3.8, height = 4.0, dpi = 300,
  title = "Multi-Model ROC Comparison",
  cohort = "",
  palette = c("#4B89B9", "#D9822B", "#419D78", "#C94A4A", "#8C6BB1", "#E69F00", "#0072B2", "#CC79A7"),
  max_models = 8,
  font_size = 10.2
))

df <- utils::read.csv(file.path(cli$data, "binary-ml-predictions.csv"), stringsAsFactors = FALSE, check.names = FALSE)
stopifnot(all(c("cohort", "model_id") %in% colnames(df)))
coh <- if (nzchar(st$cohort) && st$cohort %in% df$cohort) st$cohort else df$cohort[1]
df <- df[df$cohort == coh, , drop = FALSE]

has_curve <- "curve_type" %in% colnames(df) && any(tolower(as.character(df$curve_type)) == "roc", na.rm = TRUE)
if (has_curve) {
  sub <- df[tolower(as.character(df$curve_type)) == "roc", , drop = FALSE]
  if ("curve_role" %in% colnames(sub) && any(tolower(as.character(sub$curve_role)) == "model", na.rm = TRUE)) {
    sub <- sub[tolower(as.character(sub$curve_role)) == "model", , drop = FALSE]
  }
  roc_df <- data.frame(
    model_id = as.character(sub$model_id),
    x = as.numeric(sub$x_val),
    y = as.numeric(sub$y_val),
    stringsAsFactors = FALSE
  )
  roc_df <- roc_df[is.finite(roc_df$x) & is.finite(roc_df$y), , drop = FALSE]
} else {
  stopifnot(all(c("y_true", "y_prob") %in% colnames(df)))
  mods0 <- unique(as.character(df$model_id))
  roc_df <- dplyr::bind_rows(lapply(mods0, function(m) {
    dm <- df[df$model_id == m & is.finite(df$y_true) & is.finite(df$y_prob), , drop = FALSE]
    ro <- pROC::roc(response = as.integer(dm$y_true > 0), predictor = dm$y_prob,
                    levels = c(0, 1), direction = "<", quiet = TRUE)
    data.frame(model_id = m, x = 1 - ro$specificities, y = ro$sensitivities, stringsAsFactors = FALSE)
  }))
}

roc_df <- roc_df %>% dplyr::arrange(model_id, x, y)
auc_tbl <- roc_df %>%
  dplyr::group_by(model_id) %>%
  dplyr::summarise(auroc = sum(diff(x) * (head(y, -1) + tail(y, -1)) / 2), .groups = "drop") %>%
  dplyr::arrange(dplyr::desc(auroc)) %>%
  head(as.integer(st$max_models))

mods <- auc_tbl$model_id
roc_df <- roc_df[roc_df$model_id %in% mods, , drop = FALSE]
roc_df$model_id <- factor(roc_df$model_id, levels = mods)
pal <- stats::setNames(recycle_pal(unlist(st$palette), length(mods)), mods)

# Order legend rows shortest-top -> longest-bottom to fit strictly inside lower-right triangle below y=x!
short_lbl <- function(s) {
  s <- gsub("Stepglm\\[backward\\]", "Step[bwd]", s)
  s <- gsub("Stepglm\\[both\\]", "Step[both]", s)
  ifelse(nchar(s) > 20L, paste0(substr(s, 1L, 17L), "..."), s)
}
auc_tbl$disp <- short_lbl(auc_tbl$model_id)
auc_tbl$lbl  <- sprintf("%s = %.3f", auc_tbl$disp, auc_tbl$auroc)
auc_tri <- auc_tbl[order(nchar(auc_tbl$lbl)), , drop = FALSE]
n_m <- nrow(auc_tri)
leg_pt <- if (n_m <= 5L) 8.2 else if (n_m <= 7L) 6.5 else 5.8
# Estimate left x-extent of topmost label to guarantee y_hi_leg stays strictly below diagonal y=x!
x_left_top <- 0.992 - nchar(auc_tri$lbl[1]) * leg_pt * 0.0033
y_hi_cap <- max(0.18, min(0.35, x_left_top - 0.045))
step_y <- if (n_m <= 5L) 0.056 else 0.046
y_hi_leg <- min(y_hi_cap, 0.025 + (n_m - 1) * step_y)
leg_df <- data.frame(
  col   = unname(pal[auc_tri$model_id]),
  y_pos = seq(y_hi_leg, 0.025, length.out = n_m),
  lbl   = auc_tri$lbl,
  stringsAsFactors = FALSE
)

fs <- as.numeric(st$font_size)
p <- ggplot2::ggplot(roc_df, ggplot2::aes(x = x, y = y, color = model_id)) +
  ggplot2::geom_abline(slope = 1, intercept = 0, linetype = "dashed", colour = "#888888", linewidth = 0.65) +
  ggplot2::geom_line(linewidth = 1.05) +
  ggplot2::geom_text(data = leg_df, ggplot2::aes(x = 0.992, y = y_pos, label = lbl),
                     colour = leg_df$col, inherit.aes = FALSE, hjust = 1, vjust = 0.5,
                     size = pt2mm(leg_pt), fontface = "bold") +
  ggplot2::scale_color_manual(values = pal) +
  ggplot2::scale_x_continuous(limits = c(0, 1), breaks = seq(0, 1, 0.25), labels = sprintf("%.2f", seq(0, 1, 0.25)), expand = c(0.02, 0.02)) +
  ggplot2::scale_y_continuous(limits = c(0, 1), breaks = seq(0, 1, 0.25), labels = sprintf("%.2f", seq(0, 1, 0.25)), expand = c(0.02, 0.02)) +
  ggplot2::coord_equal() +
  ggplot2::labs(title = st$title, x = "1 - Specificity (FPR)", y = "Sensitivity (TPR)") +
  ggplot2::theme_classic(base_size = fs, base_family = "sans") +
  ggplot2::theme(
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    axis.line         = ggplot2::element_blank(),
    panel.border      = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 1.00),
    panel.grid.major  = ggplot2::element_line(colour = "#E6E6E6", linewidth = 0.45),
    axis.ticks        = ggplot2::element_line(colour = "#111111", linewidth = 0.80),
    axis.ticks.length = grid::unit(3.8, "pt"),
    legend.position   = "none",
    axis.text         = ggplot2::element_text(size = fs * 0.92, colour = "#111111"),
    axis.title        = ggplot2::element_text(size = fs * 1.08, face = "bold", colour = "#111111"),
    plot.title        = ggplot2::element_text(size = fs * 1.15, face = "bold", hjust = 0.5, colour = "#111111", margin = ggplot2::margin(b = 5)),
    plot.margin       = ggplot2::margin(8, 8, 4, 6)
  )

save_ggplot_all(p, cli$out, as.numeric(st$width), as.numeric(st$height), as.integer(st$dpi))
