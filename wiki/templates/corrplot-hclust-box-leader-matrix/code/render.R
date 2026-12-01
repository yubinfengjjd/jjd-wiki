#!/usr/bin/env Rscript
# Template: corrplot-hclust-box-leader-matrix (Iron Law 7/8 Gold)
# Interface: render-correlation-heatmap.csv (row, column, similarity, row_group, column_group, row_order, column_order)
# Native corrplot::corrplot(type="full", order="hclust", addrect=k, rect.col="black") + non-overlapping right dashed leader labels

suppressPackageStartupMessages({
  library(corrplot)
  library(dplyr)
  library(readr)
  library(jsonlite)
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

csv_path <- file.path(data_dir, "render-correlation-heatmap.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("row", "column", "similarity") %in% colnames(df)))
df$row <- as.character(df$row); df$column <- as.character(df$column); df$similarity <- as.numeric(df$similarity)

r_ord <- unique(df$row); c_ord <- unique(df$column)
stopifnot(setequal(r_ord, c_ord))
n <- length(r_ord)
mat <- matrix(0.0, nrow = n, ncol = n, dimnames = list(r_ord, r_ord))
for (k in seq_len(nrow(df))) mat[df$row[k], df$column[k]] <- df$similarity[k]
mat <- 0.5 * (mat + t(mat))
diag(mat) <- 1.0
mat <- pmax(pmin(mat, 1.0), -1.0)

addrect_k <- if (!is.null(style$addrect)) as.integer(style$addrect) else max(2L, min(5L, floor(n / 4L)))
pal_cor <- grDevices::colorRampPalette(c("#053061", "#2166AC", "#92C5DE", "#F7F7F7", "#F4A582", "#B2182B", "#67001F"))(200)

max_ch <- max(nchar(r_ord))
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(6.2, 4.6 + max_ch * 0.16)
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(5.2, min(11.0, 4.4 + n * 0.13))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
lbl_cex <- max(0.45, min(0.76, 0.80 - max(0, n - 18) * 0.011 - max(0, max_ch - 18) * 0.008))

draw_fn <- function() {
  old_par <- par(no.readonly = TRUE); on.exit(par(old_par), add = TRUE)
  # corrplot() resets par(mar) from its own `mar` argument, so the outer-annotation margins (left colorbar + right leader labels)
  # MUST be passed through `mar` -- otherwise they are clipped away. Margins scale with label length (lines of text).
  mar_left  <- 5.0
  mar_right <- 3.0 + max_ch * 0.46 * lbl_cex / 0.70 * 0.80
  res <- corrplot::corrplot(
    mat, method = "color", type = "full", order = "hclust", hclust.method = "ward.D2",
    addrect = addrect_k, rect.col = "#111111", rect.lwd = 1.6,
    col = pal_cor, tl.pos = "n", cl.pos = "n",
    mar = c(1.0, mar_left, 1.0, mar_right)
  )
  par(xpd = NA)
  # Crisp left vertical colorbar [-1, 1] (immune to corrplot 0.95 cl.pos="l" bug)
  cb_x0 <- -max(1.35, n * 0.085); cb_x1 <- -max(0.55, n * 0.035)
  yb <- seq(0.5, n + 0.5, length.out = length(pal_cor) + 1)
  for (ci in seq_along(pal_cor)) rect(cb_x0, yb[ci], cb_x1, yb[ci + 1], col = pal_cor[ci], border = NA)
  rect(cb_x0, 0.5, cb_x1, n + 0.5, border = "#333333", lwd = 0.7)
  tks <- seq(-1, 1, by = 0.5)
  tys <- 0.5 + (tks + 1) / 2 * n
  segments(cb_x0 - 0.12, tys, cb_x0, tys, col = "#111111", lwd = 0.6)
  text(cb_x0 - 0.22, tys, labels = gsub("-", "\u2212", sprintf("%.1f", tks), fixed = TRUE), adj = c(1, 0.5), cex = 0.68, col = "#111111")
  ord_nms <- rownames(res$corr)
  ys <- rev(seq_len(n))
  x_right <- n + 0.5
  x_text  <- n + max(1.4, n * 0.07)
  for (i in seq_len(n)) {
    segments(x0 = x_right + 0.15, y0 = ys[i], x1 = x_text - 0.25, y1 = ys[i], lty = 3, col = "#666666", lwd = 0.65)
    text(x = x_text, y = ys[i], labels = ord_nms[i], adj = c(0, 0.5), cex = lbl_cex, col = "#111111")
  }
}

png(file.path(out_dir, "figure.png"), width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white"); draw_fn(); dev.off()
grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = w_in, height = h_in, bg = "white"); draw_fn(); dev.off()
grDevices::svg(file.path(out_dir, "figure.svg"), width = w_in, height = h_in, bg = "white"); draw_fn(); dev.off()
