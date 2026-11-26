suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(readr)
  library(jsonlite)
  library(scales)
  library(cowplot)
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
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else 13.2
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 8.0
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
title_txt <- if (!is.null(style$title)) as.character(style$title) else "TCGA-THCA Genetic Alterations & CancerSEA Pathway Activation"

onco_df <- readr::read_csv(file.path(data_dir, "tcga_oncoplot_cancersea.csv"), show_col_types = FALSE)
fdr_df  <- readr::read_csv(file.path(data_dir, "pathway_fdr.csv"), show_col_types = FALSE)
stopifnot(nrow(onco_df) >= 20, nrow(fdr_df) >= 2, all(is.finite(onco_df$SPP1_TAM_score)))

onco_df <- onco_df %>%
  dplyr::arrange(SPP1_TAM_score, patient_id) %>%
  dplyr::mutate(x_idx = seq_len(dplyr::n()))
n_samp <- nrow(onco_df)

theme_npj_base <- function(base_size = 6.2) {
  ggplot2::theme_classic(base_size = base_size, base_family = "sans") +
    ggplot2::theme(
      plot.background  = ggplot2::element_rect(fill = "white", colour = NA),
      panel.background = ggplot2::element_rect(fill = "white", colour = NA),
      axis.text        = ggplot2::element_text(colour = "#1A1A1A"),
      legend.background = ggplot2::element_blank()
    )
}

# Track 1: Top 10 Mutated Genes Oncoplot
mut_cols <- grep("^mut_", colnames(onco_df), value = TRUE)
gene_freq <- sapply(mut_cols, function(mc) sum(!is.na(onco_df[[mc]]) & onco_df[[mc]] != "WT" & onco_df[[mc]] != ""))
top10_cols <- names(sort(gene_freq, decreasing = TRUE))[seq_len(min(10, length(gene_freq)))]
top10_genes <- sub("^mut_", "", top10_cols)

gene_p <- sapply(top10_cols, function(mc) {
  m_bin <- (!is.na(onco_df[[mc]]) & onco_df[[mc]] != "WT" & onco_df[[mc]] != "")
  tbl <- table(m_bin, onco_df$SPP1_TAM_group_median)
  if (nrow(tbl) < 2 || ncol(tbl) < 2) return(1)
  stats::fisher.test(tbl)$p.value
})
gene_star <- ifelse(gene_p < 0.001, "***", ifelse(gene_p < 0.01, "**", ifelse(gene_p < 0.05, "*", "")))
gene_pct  <- round(100 * gene_freq[top10_cols] / n_samp)
gene_lbl_right <- paste0(top10_genes, gene_star)
gene_lbl_left  <- paste0(gene_pct, "%")

onco_long <- onco_df %>%
  dplyr::select(x_idx, dplyr::all_of(top10_cols)) %>%
  tidyr::pivot_longer(-x_idx, names_to = "mut_col", values_to = "alt") %>%
  dplyr::mutate(
    gene_idx = match(mut_col, rev(top10_cols)),
    alt_clean = dplyr::case_when(
      is.na(alt) | alt == "" | alt == "WT" ~ "WT",
      grepl("Missense", alt, ignore.case = TRUE) ~ "Missense",
      grepl("Nonsense", alt, ignore.case = TRUE) ~ "Nonsense",
      grepl("Splice", alt, ignore.case = TRUE)   ~ "Splice Site",
      grepl("Frame_Shift_Del", alt, ignore.case = TRUE) ~ "Frame Shift Del",
      grepl("Frame_Shift_Ins", alt, ignore.case = TRUE) ~ "Frame Shift Ins",
      grepl("In_Frame", alt, ignore.case = TRUE) ~ "In Frame Del",
      grepl("Multi", alt, ignore.case = TRUE)    ~ "Multi Hit",
      TRUE ~ "Other"
    )
  )

PAL_ALT <- c(
  "WT" = "#F1F3F5", "Missense" = "#38759F", "Splice Site" = "#E5A468", "Nonsense" = "#C63B2B",
  "Frame Shift Del" = "#8C6BB1", "Frame Shift Ins" = "#409079", "In Frame Del" = "#D97A6D",
  "Multi Hit" = "#333333", "Other" = "#7F8C8D"
)

p_T1 <- ggplot2::ggplot(onco_long, ggplot2::aes(x = x_idx, y = gene_idx, fill = alt_clean)) +
  ggplot2::geom_tile(height = 0.82, width = 1.0) +
  ggplot2::scale_fill_manual(values = PAL_ALT, name = "Alterations", breaks = setdiff(names(PAL_ALT), "WT")) +
  ggplot2::scale_x_continuous(limits = c(0.5, n_samp + 0.5), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(breaks = seq_along(top10_cols), labels = rev(gene_lbl_left),
                              sec.axis = ggplot2::dup_axis(labels = rev(gene_lbl_right)), expand = c(0, 0)) +
  ggplot2::labs(
    title = title_txt,
    subtitle = "Asterisks (*<0.05, **<0.01, ***<0.001): Top 10 mutations = nominal Fisher exact P (unadjusted); CancerSEA pathways = BH-FDR.",
    x = NULL, y = NULL
  ) +
  theme_npj_base(6.2) +
  ggplot2::theme(
    axis.line = ggplot2::element_blank(), axis.ticks = ggplot2::element_blank(), axis.text.x = ggplot2::element_blank(),
    plot.title = ggplot2::element_text(size = 7.8, face = "bold", hjust = 0.5, margin = ggplot2::margin(b = 1)),
    plot.subtitle = ggplot2::element_text(size = 5.5, colour = "#333333", hjust = 0.5, face = "italic", margin = ggplot2::margin(b = 3)),
    axis.text.y.left = ggplot2::element_text(size = 5.4, colour = "#333333", margin = ggplot2::margin(r = 2)),
    axis.text.y.right = ggplot2::element_text(size = 5.8, face = "bold.italic", colour = "#111111", margin = ggplot2::margin(l = 2)),
    panel.border = ggplot2::element_rect(fill = NA, colour = "#333333", linewidth = 0.35),
    legend.position = "right", legend.key.size = grid::unit(6, "pt"),
    legend.title = ggplot2::element_text(size = 5.8, face = "bold"), legend.text = ggplot2::element_text(size = 5.2),
    plot.margin = ggplot2::margin(4, 2, 1, 4)
  )

# Track 2: Uncapped CancerSEA ssGSEA Z-score Heatmap
csea_cols <- paste0("csea_", fdr_df$pathway)
csea_mat <- scale(as.matrix(onco_df[, csea_cols, drop = FALSE]))
stopifnot(all(apply(csea_mat, 2, stats::sd, na.rm = TRUE) > 0))
csea_df <- as.data.frame(csea_mat)
csea_df$x_idx <- onco_df$x_idx

pw_lbl_star <- paste0(fdr_df$pathway, " ", ifelse(is.na(fdr_df$asterisk), "", fdr_df$asterisk))
csea_long <- csea_df %>%
  tidyr::pivot_longer(-x_idx, names_to = "col", values_to = "z") %>%
  dplyr::mutate(pw = sub("^csea_", "", col), y_idx = match(pw, rev(fdr_df$pathway)))

z6_min <- min(csea_long$z, na.rm = TRUE)
z6_max <- max(csea_long$z, na.rm = TRUE)
z6_lim <- max(4.2, ceiling(max(abs(c(z6_min, z6_max))) * 10) / 10)
stopifnot(z6_min >= -z6_lim, z6_max <= z6_lim)

p_T2 <- ggplot2::ggplot(csea_long, ggplot2::aes(x = x_idx, y = y_idx, fill = z)) +
  ggplot2::geom_raster() +
  ggplot2::scale_fill_gradientn(
    name = sprintf("ssGSEA Z\n(uncapped\n%.2f..%.2f)", z6_min, z6_max),
    colors = c("#23543A", "#68A07E", "#F3EED9", "#E5BD68", "#A86214"),
    values = scales::rescale(c(-z6_lim, -1.6, 0, 1.6, z6_lim), from = c(-z6_lim, z6_lim)),
    limits = c(-z6_lim, z6_lim), breaks = c(-4, -2, 0, 2, 4)
  ) +
  ggplot2::scale_x_continuous(limits = c(0.5, n_samp + 0.5), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(breaks = seq_len(nrow(fdr_df)), labels = rev(pw_lbl_star), position = "right", expand = c(0, 0)) +
  ggplot2::labs(x = NULL, y = NULL) +
  ggplot2::guides(fill = ggplot2::guide_colorbar(barwidth = grid::unit(0.22, "cm"), barheight = grid::unit(1.5, "cm"))) +
  theme_npj_base(6.2) +
  ggplot2::theme(
    axis.line = ggplot2::element_blank(), axis.ticks = ggplot2::element_blank(), axis.text.x = ggplot2::element_blank(),
    axis.text.y.right = ggplot2::element_text(size = 5.6, colour = "#111111", margin = ggplot2::margin(l = 2)),
    panel.border = ggplot2::element_rect(fill = NA, colour = "#333333", linewidth = 0.35),
    legend.position = "right", legend.title = ggplot2::element_text(size = 5.0, face = "bold"),
    legend.text = ggplot2::element_text(size = 4.8),
    plot.margin = ggplot2::margin(1, 2, 1, 4)
  )

# Track 3: Aligned Continuous Tracks
make_cont_track <- function(col_name, right_lbl, draw_line = FALSE, y_cap = NULL) {
  d <- data.frame(x_idx = onco_df$x_idx, y = onco_df[[col_name]])
  if (!is.null(y_cap)) d$y <- pmin(d$y, y_cap)
  p <- ggplot2::ggplot(d, ggplot2::aes(x = x_idx, y = y))
  if (draw_line) {
    p <- p + ggplot2::geom_line(colour = "#222222", linewidth = 0.65)
  } else {
    p <- p + ggplot2::geom_point(size = 0.45, alpha = 0.72, colour = "#2C3E50", shape = 16, stroke = 0) +
      ggplot2::geom_hline(yintercept = stats::median(d$y, na.rm = TRUE), colour = "#444444", linewidth = 0.35)
  }
  p +
    ggplot2::scale_x_continuous(limits = c(0.5, n_samp + 0.5), expand = c(0, 0)) +
    ggplot2::scale_y_continuous(breaks = scales::pretty_breaks(n = 3),
                                sec.axis = ggplot2::dup_axis(breaks = mean(range(d$y, na.rm = TRUE)), labels = right_lbl)) +
    ggplot2::labs(x = NULL, y = NULL) +
    theme_npj_base(5.8) +
    ggplot2::theme(
      axis.text.x = ggplot2::element_blank(), axis.ticks.x = ggplot2::element_blank(), axis.line = ggplot2::element_blank(),
      panel.border = ggplot2::element_rect(fill = NA, colour = "#333333", linewidth = 0.35),
      axis.text.y.left = ggplot2::element_text(size = 4.8),
      axis.text.y.right = ggplot2::element_text(size = 5.6, face = "bold", colour = "#111111"),
      axis.ticks.y.right = ggplot2::element_blank(),
      plot.margin = ggplot2::margin(1, 2, 1, 4)
    )
}

p_T3a <- make_cont_track("age",            "Diagnosis Age",  FALSE)
p_T3b <- make_cont_track("mutation_count", "Mutation Count", FALSE, y_cap = 60)
p_T3c <- make_cont_track("SPP1_TAM_score", "SPP1+ TAM",      TRUE)

# Track 4: 8 Clinical Annotation Ribbons + Complete 23-Category Key
clin_df <- onco_df %>%
  dplyr::mutate(
    Sex     = ifelse(is.na(sex) | sex == "", "NA", ifelse(toupper(sex) == "MALE", "Male", "Female")),
    pT_g    = dplyr::case_when(grepl("^T1", pT) ~ "T1", grepl("^T2", pT) ~ "T2",
                               grepl("^T3", pT) ~ "T3", grepl("^T4", pT) ~ "T4", TRUE ~ "TX/NA"),
    pN_g    = dplyr::case_when(grepl("^N0", pN) ~ "N0", grepl("^N1", pN) ~ "N1", TRUE ~ "NX/NA"),
    Stage_g = dplyr::case_when(grepl("Stage IV", pStage) ~ "Stage IV", grepl("Stage III", pStage) ~ "Stage III",
                               grepl("Stage II", pStage) ~ "Stage II", grepl("Stage I", pStage) ~ "Stage I", TRUE ~ "NA"),
    OS_g    = ifelse(is.na(OS), "NA", ifelse(OS == 1, "Deceased", "Living")),
    DFS_g   = ifelse(is.na(DFS), "NA", ifelse(DFS == 1, "Recurred", "Disease Free")),
    PFS_g   = ifelse(is.na(PFS), "NA", ifelse(PFS == 1, "Progressed", "Progression Free")),
    SPP1_g  = SPP1_TAM_group_median
  )

col_map_clin <- c(
  "Female" = "#E8B4BC", "Male" = "#7DA7C4",
  "T1" = "#C5E1A5", "T2" = "#81C784", "T3" = "#FFB74D", "T4" = "#E57373", "TX/NA" = "#E0E0E0",
  "N0" = "#90CAF9", "N1" = "#E57373", "NX/NA" = "#E0E0E0",
  "Stage I" = "#C5E1A5", "Stage II" = "#81C784", "Stage III" = "#FFB74D", "Stage IV" = "#C63B2B",
  "Living" = "#86BDC8", "Deceased" = "#C63B2B",
  "Disease Free" = "#A8CF87", "Recurred" = "#E5854B",
  "Progression Free" = "#92B9DA", "Progressed" = "#D65A5A",
  "Low" = "#38759F", "High" = "#C63B2B", "NA" = "#EEEEEE"
)

track_order <- c("Sex", "pT_g", "pN_g", "Stage_g", "OS_g", "DFS_g", "PFS_g", "SPP1_g")
track_lbls  <- c("Sex", "pT", "pN", "pStage", "OS Status", "DFS Status", "PFS Status", "SPP1+ TAM")

clin_long <- clin_df %>%
  dplyr::select(x_idx, dplyr::all_of(track_order)) %>%
  tidyr::pivot_longer(-x_idx, names_to = "trk", values_to = "val") %>%
  dplyr::mutate(y_idx = match(trk, rev(track_order)), hex = unname(col_map_clin[val]))

p_T4 <- ggplot2::ggplot(clin_long, ggplot2::aes(x = x_idx, y = y_idx, fill = I(hex))) +
  ggplot2::geom_tile(height = 0.88, width = 1.0) +
  ggplot2::scale_x_continuous(limits = c(0.5, n_samp + 0.5), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(breaks = 1:8, labels = rev(track_lbls), position = "right", expand = c(0, 0)) +
  ggplot2::labs(x = sprintf("Patients Ordered by SPP1+ TAM Score (n = %d; Low -> High)", n_samp), y = NULL) +
  theme_npj_base(6.2) +
  ggplot2::theme(
    axis.line = ggplot2::element_blank(), axis.ticks = ggplot2::element_blank(), axis.text.x = ggplot2::element_blank(),
    axis.title.x = ggplot2::element_text(size = 6.2, colour = "#333333", margin = ggplot2::margin(t = 3)),
    axis.text.y.right = ggplot2::element_text(size = 5.6, face = "bold", colour = "#111111", margin = ggplot2::margin(l = 2)),
    panel.border = ggplot2::element_rect(fill = NA, colour = "#333333", linewidth = 0.35),
    plot.margin = ggplot2::margin(1, 2, 2, 4)
  )

hdr_df <- data.frame(
  x = c(0.8, 18.8, 46.5, 66.8,  0.8, 20.4, 44.8, 72.6),
  y = c(2, 2, 2, 2,             1, 1, 1, 1),
  lbl = c("Sex:", "pT:", "pN:", "pStage:", "OS:", "DFS:", "PFS:", "SPP1+ TAM:"),
  stringsAsFactors = FALSE
)
sw_df <- data.frame(
  x = c(5.2, 12.0,  22.4, 26.8, 31.2, 35.6, 40.0,  50.2, 54.8, 59.4,  73.2, 76.8, 80.8, 85.2, 89.6,
        4.6, 11.4,  24.8, 35.8,  49.0, 62.6,  82.2, 87.6),
  y = c(rep(2, 15), rep(1, 8)),
  lbl = c("Female", "Male", "T1", "T2", "T3", "T4", "TX/NA", "N0", "N1", "NX/NA", "I", "II", "III", "IV", "NA",
          "Living", "Deceased", "Disease Free", "Recurred", "Progression Free", "Progressed", "Low", "High"),
  col = c("#E8B4BC", "#7DA7C4", "#C5E1A5", "#81C784", "#FFB74D", "#E57373", "#E0E0E0", "#90CAF9", "#E57373", "#E0E0E0",
          "#C5E1A5", "#81C784", "#FFB74D", "#C63B2B", "#EEEEEE", "#86BDC8", "#C63B2B", "#A8CF87", "#E5854B",
          "#92B9DA", "#D65A5A", "#38759F", "#C63B2B"),
  stringsAsFactors = FALSE
)
p_key <- ggplot2::ggplot() +
  ggplot2::geom_text(data = hdr_df, ggplot2::aes(x = x, y = y, label = lbl),
                     hjust = 0, size = 1.95, fontface = "bold", colour = "#111111") +
  ggplot2::geom_tile(data = sw_df, ggplot2::aes(x = x, y = y, fill = I(col)),
                     width = 0.95, height = 0.48, colour = "#444444", linewidth = 0.25) +
  ggplot2::geom_text(data = sw_df, ggplot2::aes(x = x + 0.75, y = y, label = lbl),
                     hjust = 0, size = 1.85, colour = "#222222") +
  ggplot2::scale_x_continuous(limits = c(0, 96), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = c(0.45, 2.55), expand = c(0, 0)) +
  ggplot2::theme_void() + ggplot2::theme(plot.margin = ggplot2::margin(1, 4, 2, 4))

tracks_aligned <- cowplot::plot_grid(
  p_T1, p_T2, p_T3a, p_T3b, p_T3c, p_T4,
  ncol = 1, align = "v", axis = "lr",
  rel_heights = c(0.25, 0.31, 0.08, 0.08, 0.08, 0.20)
)
p_final <- cowplot::plot_grid(tracks_aligned, p_key, ncol = 1, rel_heights = c(0.92, 0.08))

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p_final, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p_final, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p_final, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
