#!/usr/bin/env Rscript
# Fig 5D: 2x3 Metabolic AUCell vs Extended VIPER TF (ZNF513, MYC) scatter + linear trend + top/right marginal densities
# Strictly uses TRUE SIGNED Spearman R & P (ZERO zero-clamping!) across all 42,634 synovial myeloid cells.
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggrastr)
  library(patchwork)
})

root <- resolve_paper_root()
met <- fread(file.path(root, "data_small", "s_wave2to4_syn_mye_contract.tsv.gz"),
             select = c("cell", "subcluster", "HALLMARK_GLYCOLYSIS", "REACTOME_PYRUVATE", "GOBP_LACTATE"))
tfs <- fread(file.path(root, "data_small", "s9_tf_extended_syn_mye_cells.tsv.gz"),
             select = c("cell", "ZNF513", "MYC"))
dt <- merge(met, tfs, by = "cell")
dt <- dt[subcluster %in% SYN_MYE_LEVELS]
dt[, subcluster := factor(subcluster, levels = SYN_MYE_LEVELS)]
rm(met, tfs); invisible(gc(FALSE))

# Stratified display sample (12,000 cells) for crisp raster; Spearman R & P computed on ALL 42,634 cells!
set.seed(42)
dt_disp <- dt[subsample_idx(nrow(dt), 12000L, 42L)]

x_cols <- c("HALLMARK_GLYCOLYSIS", "REACTOME_PYRUVATE", "GOBP_LACTATE")
x_lbls <- c("Glucose metabolism", "Pyruvate metabolism", "Lactate metabolic process")
y_cols <- c("ZNF513", "MYC")

make_top_dens <- function(xcol) {
  qx <- quantile(dt[[xcol]], c(0.002, 0.996), na.rm = TRUE)
  ggplot(dt_disp, aes(x = .data[[xcol]], colour = subcluster, fill = subcluster)) +
    geom_density(alpha = 0.16, linewidth = 0.42, adjust = 1.2) +
    scale_colour_manual(values = PAL_SYN_MYE, guide = "none") +
    scale_fill_manual(values = PAL_SYN_MYE, guide = "none") +
    coord_cartesian(xlim = qx) +
    theme_void() +
    theme(plot.margin = margin(2, 3, 0, 3))
}

make_right_dens <- function(ycol) {
  qy <- quantile(dt[[ycol]], c(0.005, 0.995), na.rm = TRUE)
  ggplot(dt_disp, aes(x = .data[[ycol]], colour = subcluster, fill = subcluster)) +
    geom_density(alpha = 0.18, linewidth = 0.42, adjust = 1.2) +
    scale_colour_manual(values = PAL_SYN_MYE, guide = "none") +
    scale_fill_manual(values = PAL_SYN_MYE, guide = "none") +
    coord_flip(xlim = qy) +
    theme_void() +
    theme(plot.margin = margin(3, 2, 3, 0))
}

make_cell_scatter <- function(xcol, ycol, xlab_txt, ylab_txt, show_x, show_y) {
  ct <- suppressWarnings(cor.test(dt[[xcol]], dt[[ycol]], method = "spearman"))
  r_val <- as.numeric(ct$estimate)
  p_val <- as.numeric(ct$p.value)
  r_str <- fmt_minus(sprintf("%.2f", r_val))
  p_str <- fmt_p_str(p_val)
  rp_expr <- sprintf('bolditalic("R")*bold(" = %s, ")*bolditalic("P")*bold(" %s")', r_str, p_str)

  qx <- quantile(dt[[xcol]], c(0.002, 0.996), na.rm = TRUE)
  qy <- quantile(dt[[ycol]], c(0.005, 0.995), na.rm = TRUE)

  ggplot(dt_disp, aes(x = .data[[xcol]], y = .data[[ycol]])) +
    ggrastr::geom_point_rast(aes(colour = subcluster), size = 0.42, alpha = 0.45, shape = 15, raster.dpi = 300) +
    geom_smooth(method = "lm", se = FALSE, colour = "#555555", linewidth = 0.72) +
    annotate("text", x = qx[1] + 0.04 * diff(qx), y = qy[2] - 0.05 * diff(qy),
             label = rp_expr, parse = TRUE, hjust = 0, vjust = 1,
             family = JTM_FONT, size = 2.65, colour = "#111111") +
    scale_colour_manual(values = PAL_SYN_MYE, guide = "none") +
    scale_x_continuous(breaks = pretty_breaks(n = 3)) +
    scale_y_continuous(labels = fmt_minus, breaks = pretty_breaks(n = 4)) +
    coord_cartesian(xlim = qx, ylim = qy) +
    labs(x = if (show_x) xlab_txt else NULL, y = if (show_y) ylab_txt else NULL) +
    theme_jtm_box(base_size = 8.6) +
    theme(
      axis.title.x = if (show_x) element_text(size = 8.4, face = "bold") else element_blank(),
      axis.title.y = if (show_y) element_text(size = 8.8, face = "bold") else element_blank(),
      axis.text.x  = if (show_x) element_text(size = 7.6, face = "bold") else element_blank(),
      axis.ticks.x = if (show_x) element_line(colour = "#111111", linewidth = 0.4) else element_blank(),
      axis.text.y  = if (show_y) element_text(size = 7.6, face = "bold") else element_blank(),
      axis.ticks.y = if (show_y) element_line(colour = "#111111", linewidth = 0.4) else element_blank(),
      plot.margin = margin(2, 3, 2, 3)
    )
}

# Build top-right subcluster legend panel
lbl_cl <- make_sup_expr_vec(SYN_MYE_SHORT[SYN_MYE_LEVELS], bold_face = TRUE)
leg_df <- data.frame(
  y = rev(seq_along(SYN_MYE_LEVELS)),
  col = unname(PAL_SYN_MYE[SYN_MYE_LEVELS]),
  sub = SYN_MYE_LEVELS,
  stringsAsFactors = FALSE
)
p_leg <- ggplot(leg_df, aes(x = 0.08, y = y)) +
  geom_point(aes(colour = I(col)), size = 1.85) +
  annotate("text", x = 0.22, y = leg_df$y, label = lbl_cl, hjust = 0, family = JTM_FONT, size = 2.05, colour = "#111111") +
  coord_cartesian(xlim = c(0, 1.65), ylim = c(0.1, length(SYN_MYE_LEVELS) + 0.9), expand = FALSE) +
  theme_void() +
  theme(plot.margin = margin(0, 0, 0, 2))

td1 <- make_top_dens(x_cols[1]); td2 <- make_top_dens(x_cols[2]); td3 <- make_top_dens(x_cols[3])
rd1 <- make_right_dens(y_cols[1]); rd2 <- make_right_dens(y_cols[2])

s11 <- make_cell_scatter(x_cols[1], y_cols[1], x_lbls[1], y_cols[1], FALSE, TRUE)
s12 <- make_cell_scatter(x_cols[2], y_cols[1], x_lbls[2], y_cols[1], FALSE, FALSE)
s13 <- make_cell_scatter(x_cols[3], y_cols[1], x_lbls[3], y_cols[1], FALSE, FALSE)
s21 <- make_cell_scatter(x_cols[1], y_cols[2], x_lbls[1], y_cols[2], TRUE,  TRUE)
s22 <- make_cell_scatter(x_cols[2], y_cols[2], x_lbls[2], y_cols[2], TRUE,  FALSE)
s23 <- make_cell_scatter(x_cols[3], y_cols[2], x_lbls[3], y_cols[2], TRUE,  FALSE)

p_all <- (td1 | td2 | td3 | p_leg) /
         (s11 | s12 | s13 | rd1) /
         (s21 | s22 | s23 | rd2) +
  plot_layout(heights = c(0.22, 0.38, 0.40), widths = c(1, 1, 1, 0.48)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "fig05", "D", width_in = 8.25, height_in = 4.65)
