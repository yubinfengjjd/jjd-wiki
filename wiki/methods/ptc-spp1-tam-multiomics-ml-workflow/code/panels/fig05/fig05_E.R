#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 5 Panel E (Iron Law 7 Pure Canvas · 2.0x Optical Scale)
# Meta-PTC Cohort TM4SF1+Malig Abundance (Normal / pN0 / pN1; n=183, see fig05_notes.md)
# Physical Size : 3.15 x 3.85 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) {
  dirname(dirname(dirname(normalizePath(.this_script))))
} else {
  "src"
}
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig05", "fig05_helpers.R"))

suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
  library(ggplot2)
  library(ggbeeswarm)
  library(grid)
})

meta_df  <- data.table::fread(file.path(DATA_DIR, "fig05", "fig05_meta_ptc_abundance.tsv"), data.table = FALSE)
stats_df <- data.table::fread(file.path(DATA_DIR, "fig05", "fig05_group_stats_fdr.tsv"), data.table = FALSE)

lvl3 <- c("Normal", "pN0", "pN1")
meta_grp <- meta_df %>% dplyr::filter(tissue_group %in% lvl3)
stopifnot(nrow(meta_grp) == 183L, all(is.finite(meta_grp$TM4SF1_Malig)))

n3 <- as.integer(table(meta_grp$tissue_group)[lvl3])
meta_grp$grp <- factor(meta_grp$tissue_group, levels = lvl3)

x_expr3 <- c(
  parse(text = sprintf('"Normal (n=%d)"', n3[1])),
  parse(text = sprintf('italic("pN0") * " (n=%d)"', n3[2])),
  parse(text = sprintf('italic("pN1") * " (n=%d)"', n3[3]))
)

sum_d <- meta_grp %>%
  dplyr::group_by(grp) %>%
  dplyr::summarise(
    med = stats::median(TM4SF1_Malig, na.rm = TRUE),
    q25 = stats::quantile(TM4SF1_Malig, 0.25, na.rm = TRUE),
    q75 = stats::quantile(TM4SF1_Malig, 0.75, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  dplyr::mutate(x_num = as.numeric(grp))

get_p_num <- function(ga, gb) {
  r <- stats_df %>% dplyr::filter(family == "fig05E_meta_ptc", group_a == ga, group_b == gb)
  stopifnot(nrow(r) >= 1L)
  r$wilcox_p[1]
}

yr <- range(meta_grp$TM4SF1_Malig, na.rm = TRUE)
ys <- diff(yr)
br_df <- data.frame(
  x1   = c(1, 2, 1),
  x2   = c(2, 3, 3),
  y    = c(yr[2] + 0.06 * ys, yr[2] + 0.18 * ys, yr[2] + 0.30 * ys),
  expr = c(
    w3_fmt_p_expr(get_p_num("Normal", "pN0")),
    w3_fmt_p_expr(get_p_num("pN0", "pN1")),
    w3_fmt_p_expr(get_p_num("Normal", "pN1"))
  ),
  stringsAsFactors = FALSE
)

p_E <- ggplot2::ggplot(meta_grp, ggplot2::aes(x = grp, y = TM4SF1_Malig, colour = grp)) +
  ggbeeswarm::geom_quasirandom(width = 0.28, size = 1.35, alpha = 0.76, stroke = 0) +
  ggplot2::geom_errorbar(
    data = sum_d, ggplot2::aes(x = grp, ymin = q25, ymax = q75),
    inherit.aes = FALSE, width = 0.28, linewidth = F5_LWD_IQR, colour = "#111111"
  ) +
  ggplot2::geom_segment(
    data = sum_d,
    ggplot2::aes(x = x_num - 0.30, xend = x_num + 0.30, y = med, yend = med),
    inherit.aes = FALSE, linewidth = F5_LWD_MEDIAN, colour = "#111111"
  ) +
  ggplot2::geom_segment(
    data = br_df, ggplot2::aes(x = x1, xend = x2, y = y, yend = y),
    inherit.aes = FALSE, linewidth = F5_LWD_BRACKET, colour = "#111111"
  ) +
  ggplot2::geom_text(
    data = br_df, ggplot2::aes(x = (x1 + x2) / 2, y = y + 0.025 * ys, label = expr),
    parse = TRUE, inherit.aes = FALSE, size = f5_pt2mm(F5_PT_PVAL), vjust = 0, colour = "#111111"
  ) +
  ggplot2::scale_colour_manual(values = c("Normal" = "#5E7177", "pN0" = "#E5A76D", "pN1" = "#37B5DE")) +
  ggplot2::scale_x_discrete(labels = x_expr3) +
  ggplot2::scale_y_continuous(limits = c(yr[1] - 0.04 * ys, yr[2] + 0.42 * ys), expand = c(0.01, 0)) +
  ggplot2::labs(title = "Meta-PTC Cohort", x = NULL, y = w3_ylab_tm4sf1()) +
  f5_theme(framed = FALSE) +
  ggplot2::theme(
    legend.position = "none",
    axis.text.x     = ggplot2::element_text(size = 10.8, angle = 40, hjust = 1, vjust = 1, colour = "#111111"),
    plot.margin     = ggplot2::margin(14, 6, 4, 8)
  )

export_panel_ggplot(p_E, "fig05", "E", width_in = 3.15, height_in = 3.85, dpi = 300L)
rm(list = ls()); gc()
