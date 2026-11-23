suppressPackageStartupMessages({
  library(ggplot2); library(dplyr); library(patchwork); library(readr); library(jsonlite)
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
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else 7.2
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 5.2
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
title_txt <- if (!is.null(style$title)) as.character(style$title) else ""

theme_jtm_serif <- function(base_size = 9.0) {
  ggplot2::theme_classic(base_size = base_size, base_family = "serif") +
    ggplot2::theme(
      text = ggplot2::element_text(color = "black", family = "serif"),
      axis.line = ggplot2::element_line(color = "black", linewidth = 0.65),
      axis.ticks = ggplot2::element_line(color = "black", linewidth = 0.55),
      axis.text = ggplot2::element_text(color = "black", family = "serif", face = "bold", size = base_size - 0.6),
      axis.title = ggplot2::element_text(color = "black", family = "serif", face = "bold", size = base_size + 0.4),
      plot.title = ggplot2::element_text(color = "black", family = "serif", face = "bold", size = base_size + 1.2, hjust = 0.5),
      legend.background = ggplot2::element_blank(),
      legend.key = ggplot2::element_blank(),
      legend.text = ggplot2::element_text(color = "black", family = "serif", face = "bold", size = base_size - 0.8),
      legend.title = ggplot2::element_text(color = "black", family = "serif", face = "bold", size = base_size - 0.3),
      plot.background = ggplot2::element_rect(fill = "white", color = NA),
      panel.background = ggplot2::element_rect(fill = "white", color = NA)
    )
}

df <- readr::read_csv(file.path(data_dir, "roe_matrix.csv"), show_col_types = FALSE)
cond_ord <- unique(as.character(df$condition))
st_ord <- unique(as.character(df$subtype))
if ("CNBP+ monocyte" %in% st_ord) st_ord <- c("CNBP+ monocyte", setdiff(st_ord, "CNBP+ monocyte"))

df <- df %>%
  dplyr::mutate(
    condition = factor(condition, levels = rev(cond_ord)),
    subtype = factor(subtype, levels = st_ord),
    log2_disp = ifelse(observed == 0, NA_real_, pmax(pmin(log2_Ro_e, 3.0), -2.5))
  )

cond_cols <- setNames(rep(c("#F0B7B7", "#4E9A51", "#7D95C4", "#A879C9", "#F5D0A9", "#D97724"), length.out = length(cond_ord)), cond_ord)
st_cols <- setNames(rep(c("#A9D18E", "#F4B183", "#8FAADC", "#C5B0D5", "#F2A2A2", "#74C476", "#E7969C", "#9ECAE1", "#C46C6C", "#5B84B1"), length.out = length(st_ord)), st_ord)

top_df <- df %>% dplyr::group_by(subtype) %>% dplyr::mutate(prop = observed / max(sum(observed), 1)) %>% dplyr::ungroup()
left_df <- df %>% dplyr::group_by(condition) %>% dplyr::mutate(prop = observed / max(sum(observed), 1)) %>% dplyr::ungroup()

p_top <- ggplot2::ggplot(top_df, ggplot2::aes(x = subtype, y = prop, fill = condition)) +
  ggplot2::geom_col(width = 0.90, color = "white", linewidth = 0.25) +
  ggplot2::scale_fill_manual(values = cond_cols, name = NULL) +
  ggplot2::scale_y_continuous(position = "right", breaks = c(0, 0.5, 1.0), expand = c(0, 0)) +
  ggplot2::labs(x = NULL, y = "Sample composition") +
  theme_jtm_serif(base_size = 8.5) +
  ggplot2::theme(axis.text.x = ggplot2::element_blank(), axis.ticks.x = ggplot2::element_blank(),
                 axis.line.x = ggplot2::element_blank(), legend.position = "none",
                 axis.title.y.right = ggplot2::element_text(angle = 270, size = 8.2))

p_left <- ggplot2::ggplot(left_df, ggplot2::aes(x = prop, y = condition, fill = subtype)) +
  ggplot2::geom_col(width = 0.88, color = "white", linewidth = 0.25) +
  ggplot2::scale_fill_manual(values = st_cols, guide = "none") +
  ggplot2::scale_x_reverse(breaks = c(0, 0.5, 1.0), expand = c(0, 0)) +
  ggplot2::labs(x = "% Among myeloid", y = NULL) +
  theme_jtm_serif(base_size = 8.5) +
  ggplot2::theme(axis.text.y = ggplot2::element_blank(), axis.ticks.y = ggplot2::element_blank(),
                 axis.line.y = ggplot2::element_blank())

p_hm <- ggplot2::ggplot(df, ggplot2::aes(x = subtype, y = condition, fill = log2_disp)) +
  ggplot2::geom_tile(color = "white", linewidth = 0.70) +
  ggplot2::scale_fill_gradientn(colours = c("#7BC09D", "#F7F7F7", "#F2C4C4", "#DF6D6D"),
                                limits = c(-2.5, 3.0), na.value = "#C7C7C7", name = "Log2(R o/e)") +
  ggplot2::scale_y_discrete(position = "right") +
  ggplot2::labs(x = NULL, y = NULL) +
  theme_jtm_serif(base_size = 8.5) +
  ggplot2::theme(axis.line = ggplot2::element_blank(), axis.ticks = ggplot2::element_blank(),
                 axis.text.x = ggplot2::element_text(angle = 45, hjust = 1, vjust = 1),
                 legend.position = "bottom", legend.key.width = ggplot2::unit(0.85, "cm"),
                 legend.key.height = ggplot2::unit(0.28, "cm"))

leg_df <- data.frame(
  cond = factor(cond_ord, levels = cond_ord),
  x = rep(c(0.08, 0.56), length.out = length(cond_ord)),
  y = rev(rep(seq_len(ceiling(length(cond_ord) / 2)), each = 2))[seq_along(cond_ord)]
)
p_leg <- ggplot2::ggplot(leg_df, ggplot2::aes(x = x, y = y)) +
  ggplot2::geom_tile(ggplot2::aes(fill = cond), width = 0.14, height = 0.62, color = "white", linewidth = 0.4) +
  ggplot2::geom_text(ggplot2::aes(x = x + 0.10, label = cond), hjust = 0, size = 2.9, fontface = "bold", family = "serif") +
  ggplot2::scale_fill_manual(values = cond_cols, guide = "none") +
  ggplot2::coord_cartesian(xlim = c(0, 1.15), ylim = c(0.4, max(leg_df$y) + 0.6)) +
  ggplot2::theme_void(base_family = "serif")

p <- (p_leg | p_top) / (p_left | p_hm) +
  patchwork::plot_layout(widths = c(0.32, 0.68), heights = c(0.28, 0.72)) +
  patchwork::plot_annotation(
    title = title_txt,
    theme = ggplot2::theme(plot.title = ggplot2::element_text(family = "serif", face = "bold", size = 11.5, hjust = 0.5))
  )


ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
