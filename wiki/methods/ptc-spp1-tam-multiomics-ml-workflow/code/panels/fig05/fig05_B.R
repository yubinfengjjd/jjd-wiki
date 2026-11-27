#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 5 Panel B (Iron Law 7 Pure Canvas · 2.0x Optical Scale)
# TCGA-THCA + GTEx TM4SF1+Malig Abundance (GTEx / ANT / pN0 / pN1)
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

tcga_df  <- data.table::fread(file.path(DATA_DIR, "fig05", "fig05_tcga_gtex_abundance.tsv"), data.table = FALSE)
stats_df <- data.table::fread(file.path(DATA_DIR, "fig05", "fig05_group_stats_fdr.tsv"), data.table = FALSE)
stopifnot(nrow(tcga_df) == 1167L, all(is.finite(tcga_df$TM4SF1_Malig)))

tcga_df <- tcga_df %>%
  dplyr::mutate(group4 = dplyr::case_when(
    normal_source == "Normal_GTEx" ~ "Normal_GTEx",
    normal_source == "ANT_TCGA"    ~ "ANT_TCGA",
    tissue_group  == "pN0"         ~ "pN0",
    tissue_group  == "pN1"         ~ "pN1",
    TRUE ~ tissue_group
  ))

lvl4 <- c("Normal_GTEx", "ANT_TCGA", "pN0", "pN1")
n4   <- as.integer(table(tcga_df$group4)[lvl4])
tcga_df$grp <- factor(tcga_df$group4, levels = lvl4)

x_expr4 <- c(
  parse(text = sprintf('"GTEx (n=%d)"', n4[1])),
  parse(text = sprintf('"ANT (n=%d)"', n4[2])),
  parse(text = sprintf('italic("pN0") * " (n=%d)"', n4[3])),
  parse(text = sprintf('italic("pN1") * " (n=%d)"', n4[4]))
)

sum_d <- tcga_df %>%
  dplyr::group_by(grp) %>%
  dplyr::summarise(
    med = stats::median(TM4SF1_Malig, na.rm = TRUE),
    q25 = stats::quantile(TM4SF1_Malig, 0.25, na.rm = TRUE),
    q75 = stats::quantile(TM4SF1_Malig, 0.75, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  dplyr::mutate(x_num = as.numeric(grp))

get_p_num <- function(fam, ga, gb, sig_filter = NULL) {
  r <- stats_df %>% dplyr::filter(family == fam, group_a == ga, group_b == gb)
  if (!is.null(sig_filter)) r <- r %>% dplyr::filter(signature == sig_filter)
  stopifnot(nrow(r) >= 1L)
  r$wilcox_p[1]
}

p_gtex_ant <- get_p_num("fig05_normal_source_split", "ANT_TCGA", "Normal_GTEx", "TM4SF1_Malig")
p_pn0_pn1  <- get_p_num("fig05B_tcga_gtex", "pN0", "pN1")

yr <- range(tcga_df$TM4SF1_Malig, na.rm = TRUE)
ys <- diff(yr)
br_df <- data.frame(
  x1   = c(1, 3),
  x2   = c(2, 4),
  y    = c(yr[2] + 0.06 * ys, yr[2] + 0.19 * ys),
  expr = c(w3_fmt_p_expr(p_gtex_ant), w3_fmt_p_expr(p_pn0_pn1)),
  stringsAsFactors = FALSE
)

p_B <- ggplot2::ggplot(tcga_df, ggplot2::aes(x = grp, y = TM4SF1_Malig, colour = grp)) +
  ggbeeswarm::geom_quasirandom(width = 0.30, size = 1.18, alpha = 0.68, stroke = 0) +
  ggplot2::geom_errorbar(
    data = sum_d, ggplot2::aes(x = grp, ymin = q25, ymax = q75),
    inherit.aes = FALSE, width = 0.30, linewidth = F5_LWD_IQR, colour = "#111111"
  ) +
  ggplot2::geom_segment(
    data = sum_d,
    ggplot2::aes(x = x_num - 0.32, xend = x_num + 0.32, y = med, yend = med),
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
  ggplot2::scale_colour_manual(values = W3_PAL_F5_TCGA4[lvl4]) +
  ggplot2::scale_x_discrete(labels = x_expr4) +
  ggplot2::scale_y_continuous(limits = c(yr[1] - 0.04 * ys, yr[2] + 0.31 * ys), expand = c(0.01, 0)) +
  ggplot2::labs(title = "TCGA-THCA + GTEx", x = NULL, y = w3_ylab_tm4sf1()) +
  f5_theme(framed = FALSE) +
  ggplot2::theme(
    legend.position = "none",
    axis.text.x     = ggplot2::element_text(size = 10.4, angle = 42, hjust = 1, vjust = 1, colour = "#111111"),
    plot.margin     = ggplot2::margin(14, 6, 4, 8)
  )

export_panel_ggplot(p_B, "fig05", "B", width_in = 3.15, height_in = 3.85, dpi = 300L)
rm(list = ls()); gc()
