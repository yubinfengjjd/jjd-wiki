#!/usr/bin/env Rscript
# Template: scmetabolism-multidot-ribbon-lollipop (Iron Law 7/8 Gold)
# Interface: pathway-diff-table.csv (cluster, pathway, contrast, score_diff, p_value, p_adjust, [effect_unit])
# Hard statistical parity: x-axis = -ln(P.Value) (natural log, NOT -log10), BH p_adjust filters significant dots,
# dot size = limma pathway score_diff (NEVER mislabelled as gene-expression logFC!)

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(readr)
  library(jsonlite)
  library(stringr)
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

csv_path <- file.path(data_dir, "pathway-diff-table.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("cluster", "pathway", "contrast", "score_diff", "p_value", "p_adjust") %in% colnames(df)))

df$cluster <- as.character(df$cluster)
df$pathway <- as.character(df$pathway)
df$score_diff <- as.numeric(df$score_diff)
df$p_value <- as.numeric(df$p_value)
df$p_adjust <- as.numeric(df$p_adjust)

alpha <- if (!is.null(style$padj_cutoff)) as.numeric(style$padj_cutoff) else 0.05
df_sig <- df[is.finite(df$p_adjust) & df$p_adjust < alpha & is.finite(df$score_diff) & df$score_diff > 0, , drop = FALSE]
if (nrow(df_sig) == 0L) {
  # No silent fall-back to the unfiltered table: report an explicit "no passing items" result.
  res <- list(status = "no_passing_items", padj_cutoff = alpha, n_input_rows = nrow(df),
              message = sprintf("No pathway x cluster passed p_adjust < %g with score_diff > 0; no figure was drawn.", alpha))
  jsonlite::write_json(res, file.path(out_dir, "result.json"), auto_unbox = TRUE, pretty = TRUE)
  message("scmetabolism-multidot-ribbon-lollipop: ", res$message)
  quit(save = "no", status = 3L)
}

# Strictly natural logarithm -ln(P.Value), clipped safely against exact 0
df_sig$neg_ln_p <- -log(pmax(df_sig$p_value, 1e-300))

wrap_w <- if (!is.null(style$wrap_width)) as.integer(style$wrap_width) else 34L
df_sig$pw_wrap <- stringr::str_wrap(df_sig$pathway, width = wrap_w)

pw_ord <- df_sig %>%
  dplyr::group_by(pw_wrap) %>%
  dplyr::summarise(max_x = max(neg_ln_p, na.rm = TRUE), .groups = "drop") %>%
  dplyr::arrange(max_x)
df_sig$pw_wrap <- factor(df_sig$pw_wrap, levels = pw_ord$pw_wrap)
pw_ord$pw_wrap <- factor(pw_ord$pw_wrap, levels = pw_ord$pw_wrap)

cl_lvls <- unique(df_sig$cluster)
pal_base <- c("#E64B35","#4DBBD5","#00A087","#3C5488","#F39B7F","#8491B4","#91D1C2","#DC0000","#7E6148","#B09C85","#66A61E","#E7298A","#7570B3","#D95F02")
cl_pal <- setNames(rep_len(pal_base, length(cl_lvls)), cl_lvls)
df_sig$cluster <- factor(df_sig$cluster, levels = cl_lvls)

sz_title <- if ("effect_unit" %in% colnames(df_sig) && any(nzchar(na.omit(as.character(df_sig$effect_unit))))) {
  gsub("_", " ", na.omit(as.character(df_sig$effect_unit))[1])
} else {
  "Score diff"
}

n_pw <- nrow(pw_ord)
y_fs <- max(6.2, min(7.8, 8.0 - max(0, n_pw - 14) * 0.08))

p <- ggplot2::ggplot(df_sig, ggplot2::aes(x = neg_ln_p, y = pw_wrap)) +
  ggplot2::geom_segment(data = pw_ord, ggplot2::aes(x = 0, xend = max_x, y = pw_wrap, yend = pw_wrap),
                        inherit.aes = FALSE, colour = "#D9DCE0", linewidth = 2.6, lineend = "round") +
  ggplot2::geom_point(ggplot2::aes(colour = cluster, size = score_diff), alpha = 0.90) +
  ggplot2::scale_colour_manual(values = cl_pal, name = "Subcluster") +
  ggplot2::scale_size_continuous(range = c(1.6, 4.6), name = sz_title) +
  ggplot2::labs(x = expression(-ln(italic(P))), y = NULL) +
  ggplot2::theme_bw(base_size = 8.4) +
  ggplot2::theme(
    panel.border = ggplot2::element_rect(colour = "#111111", fill = NA, linewidth = 0.60),
    panel.grid.major.y = ggplot2::element_blank(),
    panel.grid.minor = ggplot2::element_blank(),
    panel.grid.major.x = ggplot2::element_line(colour = "#EFEFEF", linewidth = 0.35),
    axis.text.y = ggplot2::element_text(size = y_fs, colour = "#111111", lineheight = 0.88),
    axis.text.x = ggplot2::element_text(size = 7.4, colour = "#111111"),
    axis.title.x = ggplot2::element_text(size = 8.0, colour = "#111111"),
    legend.position = "bottom",
    legend.box = "horizontal",
    legend.title = ggplot2::element_text(size = 7.0, face = "bold"),
    legend.text = ggplot2::element_text(size = 6.2),
    legend.key.size = grid::unit(0.28, "cm"),
    plot.margin = ggplot2::margin(6, 8, 6, 6)
  ) +
  ggplot2::guides(colour = ggplot2::guide_legend(ncol = min(3L, ceiling(length(cl_lvls) / 4)), override.aes = list(size = 2.6)))

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else 5.6
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(4.2, min(9.2, 1.6 + n_pw * 0.34))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
