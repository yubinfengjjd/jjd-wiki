#!/usr/bin/env Rscript
# SFig 13C: 1,000x spatial permutation null histograms for ANXA1_FPR3 co-localization difference
# Directly binds frozen data_small/s14_perm_1000_null.tsv.gz & runs/s14_perm_1000_summary.json.
# Strict zero inline stat calls; honest non-significant permutation results (P_std & P_torus) in open headroom.
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(jsonlite)
  library(patchwork)
})

root <- resolve_paper_root()
pn  <- fread(file.path(root, "data_small", "s14_perm_1000_null.tsv.gz"))
s14 <- jsonlite::fromJSON(file.path(root, "runs", "s14_perm_1000_summary.json"))

make_perm_hist <- function(slide_id) {
  d <- pn[slide == slide_id & is.finite(null_3group_std)]
  meta <- s14[["anxa1_fpr3_3group_perm_1000"]][[slide_id]]
  obs_d  <- as.numeric(meta[["obs_anxa1_fpr3_diff_CD56Mye5_vs_MyeNK"]])
  p_std  <- as.numeric(meta[["perm_1000_3group_std_p"]])
  p_tor  <- as.numeric(meta[["perm_1000_2d_toroidal_shift_p"]])

  # Precompute histogram max bin count to place labels cleanly in pure white headroom (0 overlap!)
  h_info <- hist(d$null_3group_std, breaks = 26, plot = FALSE)
  max_f <- max(h_info$counts)
  x_min <- min(min(d$null_3group_std), obs_d) - 0.04
  x_max <- max(max(d$null_3group_std), obs_d) + 0.04

  obs_str <- gsub("-", "\u2212", sprintf("%.3f", obs_d))
  lbl_diff <- paste0("Difference = ", obs_str)
  lbl_p    <- sprintf("italic(P)[std] == '%.3f' * ',' ~ italic(P)[torus] == '%.3f'", p_std, p_tor)

  # Anchor text cleanly in open top-right white headroom above all bars & well clear of red vertical line
  tx_x <- x_max - 0.008
  tx_h <- 1.0

  ggplot(d, aes(x = null_3group_std)) +
    geom_histogram(bins = 26, fill = "#595959", colour = NA) +
    geom_vline(xintercept = obs_d, linetype = "dashed", colour = "#B83227", linewidth = 0.85) +
    annotate("text", x = tx_x, y = max_f * 1.24, label = lbl_diff, hjust = tx_h,
             family = JTM_FONT, fontface = "bold", size = 3.1, colour = "#111111") +
    annotate("text", x = tx_x, y = max_f * 1.11, label = lbl_p, parse = TRUE, hjust = tx_h,
             family = JTM_FONT, size = 3.0, colour = "#111111") +
    scale_x_continuous(
      limits = c(x_min, x_max),
      breaks = pretty_breaks(n = 5),
      labels = function(x) gsub("-", "\u2212", as.character(x))
    ) +
    scale_y_continuous(limits = c(0, max_f * 1.34), breaks = pretty_breaks(n = 4), expand = c(0, 0)) +
    labs(title = slide_id, x = "Permutation difference", y = "Frequency") +
    theme_jtm_open(base_size = 8.8) +
    theme(
      plot.title = element_text(size = 9.6, face = "bold", hjust = 0.5, margin = margin(b = 3)),
      axis.title = element_text(size = 8.8, face = "bold", colour = "#111111"),
      axis.text  = element_text(size = 8.0, face = "bold", colour = "#111111"),
      plot.margin = margin(4, 14, 4, 10)
    )
}

p_all <- (make_perm_hist("GSM7146857") | make_perm_hist("GSM7146858")) +
  plot_layout(widths = c(1, 1)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig13", "C", width_in = 12.28, height_in = 2.86)
