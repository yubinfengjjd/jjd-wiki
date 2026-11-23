suppressPackageStartupMessages({
  library(ggplot2); library(dplyr); library(ggtext); library(readr); library(jsonlite)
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

df <- readr::read_csv(file.path(data_dir, "cellchat_lr_bubble.csv"), show_col_types = FALSE)
top_lrs <- df %>%
  dplyr::group_by(interaction_name_2) %>%
  dplyr::summarise(mp = max(prob, na.rm = TRUE), .groups = "drop") %>%
  dplyr::arrange(dplyr::desc(mp)) %>%
  dplyr::slice_head(n = 24) %>%
  dplyr::pull(interaction_name_2)
must_lrs <- unique(df$interaction_name_2[grepl("ANXA1|FPR3|TNFSF14|CD86", df$interaction_name_2)])
keep_lrs <- unique(c(must_lrs, top_lrs))[seq_len(min(24L, length(unique(c(must_lrs, top_lrs)))))]

bdf <- df %>%
  dplyr::filter(interaction_name_2 %in% keep_lrs) %>%
  dplyr::mutate(
    source_target = paste0(source, " -> ", target),
    pval_bin = ifelse(pval <= 0.01, "p < 0.01", "0.01 < p < 0.05")
  )

lr_lvls <- unique(bdf$interaction_name_2)
hi_lrs <- lr_lvls[grepl("ANXA1 - FPR3|ANXA1 - FPR1|TNFSF14 - TNFRSF14|CD86 - CD28", lr_lvls)]
lr_md <- setNames(
  ifelse(lr_lvls %in% hi_lrs,
         paste0("<span style='color:#B2182B;'><b>", lr_lvls, "</b></span>"),
         paste0("<span style='color:#000000;'><b>", lr_lvls, "</b></span>")),
  lr_lvls
)
row_lvls <- unique(bdf$source_target)
row_md <- setNames(
  ifelse(grepl("^CD56\\+CD16- NK", row_lvls),
         paste0("<span style='color:#B2182B;'><b>", row_lvls, "</b></span>"),
         paste0("<span style='color:#000000;'><b>", row_lvls, "</b></span>")),
  row_lvls
)

p <- ggplot2::ggplot(bdf, ggplot2::aes(x = interaction_name_2, y = source_target, color = prob, size = pval_bin)) +
  ggplot2::geom_point(alpha = 0.94) +
  ggplot2::scale_color_gradientn(colours = c("#3B4CC0", "#67C2A5", "#FEE08B", "#D73027"), name = "Communication\nprobability") +
  ggplot2::scale_size_manual(values = c("0.01 < p < 0.05" = 2.6, "p < 0.01" = 4.4), name = "P value") +
  ggplot2::scale_x_discrete(limits = lr_lvls, labels = lr_md) +
  ggplot2::scale_y_discrete(position = "right", limits = row_lvls, labels = row_md) +
  ggplot2::labs(title = title_txt, x = NULL, y = NULL) +
  theme_jtm_serif(base_size = 8.8) +
  ggplot2::theme(
    panel.grid.major = ggplot2::element_line(color = "#CCCCCC", linewidth = 0.45),
    panel.border = ggplot2::element_rect(color = "black", fill = NA, linewidth = 0.70),
    axis.line = ggplot2::element_blank(),
    axis.text.x = ggtext::element_markdown(angle = 50, hjust = 1, vjust = 1, family = "serif", size = 7.4),
    axis.text.y.right = ggtext::element_markdown(family = "serif", size = 8.2),
    legend.position = "right",
    plot.margin = ggplot2::margin(6, 10, 6, 72)
  )


ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
