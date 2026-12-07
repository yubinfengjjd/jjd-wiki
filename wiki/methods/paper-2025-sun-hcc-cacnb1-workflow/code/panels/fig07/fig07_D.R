# src/panels/fig07/fig07_D.R — 3-cohort CTNNB1 vs RB1 oncoprint exclusivity strips with honest NS Fisher p
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave3.R"))

suppressPackageStartupMessages(library(grid))

ex <- read.delim(file.path(PAPER_ROOT, "data_small", "fig07_wes_3cohorts_exclusivity.tsv"), check.names = FALSE)
ex$cohort <- factor(ex$cohort, levels = c("MSK-HCC", "INSERM-HCC", "TCGA-HCC"))
ex <- ex[order(ex$cohort), , drop = FALSE]

draw_fn <- function() {
  # 3 stacked horizontal cohort oncoprint bands (deterministic ordering, generous right clearance for INSERM-HCC)
  y_tops <- c(0.80, 0.48, 0.16)
  bar_h  <- 0.072
  x0     <- 0.34
  x_w    <- 0.56

  for (i in seq_len(nrow(ex))) {
    row <- ex[i, ]
    n_tot <- row$n_patients
    n_c   <- row$ctnnb1_mut_n
    n_r   <- row$rb1_mut_n
    n_co  <- row$co_mut_n
    n_c_only <- max(0L, n_c - n_co)
    n_r_only <- max(0L, n_r - n_co)

    # Header with exact n and honest Fisher p (all NS) — generous top & right clearance (zero clipping)
    hdr <- sprintf("%s (n=%d, p=%.3f ns)", as.character(row$cohort), n_tot, row$fisher_p)
    grid.text(hdr, x = x0 + 0.5 * x_w, y = y_tops[i] + 0.088,
              gp = gpar(fontsize = 5.7, col = INK_BLACK, fontfamily = FONT_FAMILY))

    # Row 1: CTNNB1
    yc <- y_tops[i]
    grid.text(sprintf("CTNNB1  %d%%", round(row$ctnnb1_pct)), x = x0 - 0.02, y = yc,
              just = c("right", "center"), gp = gpar(fontsize = 5.8, col = INK_BLACK, fontfamily = FONT_FAMILY))
    grid.rect(x = x0 + 0.5 * x_w, y = yc, width = x_w, height = bar_h,
              gp = gpar(fill = "#E0E0E0", col = NA))
    if (n_c > 0) {
      wc <- (n_c / n_tot) * x_w
      grid.rect(x = x0 + 0.5 * wc, y = yc, width = wc, height = bar_h,
                gp = gpar(fill = "#2CA02C", col = NA))
    }

    # Row 2: RB1
    yr <- yc - 0.102
    grid.text(sprintf("RB1     %d%%", round(row$rb1_pct)), x = x0 - 0.02, y = yr,
              just = c("right", "center"), gp = gpar(fontsize = 5.8, col = INK_BLACK, fontfamily = FONT_FAMILY))
    grid.rect(x = x0 + 0.5 * x_w, y = yr, width = x_w, height = bar_h,
              gp = gpar(fill = "#E0E0E0", col = NA))
    if (n_co > 0) {
      x_co_start <- x0 + (n_c_only / n_tot) * x_w
      w_co       <- (n_co / n_tot) * x_w
      grid.rect(x = x_co_start + 0.5 * w_co, y = yr, width = max(w_co, 0.008), height = bar_h,
                gp = gpar(fill = "#222222", col = NA))
    }
    if (n_r_only > 0) {
      x_r_start <- x0 + (n_c / n_tot) * x_w
      w_r       <- (n_r_only / n_tot) * x_w
      grid.rect(x = x_r_start + 0.5 * w_r, y = yr, width = max(w_r, 0.010), height = bar_h,
                gp = gpar(fill = "#D95F02", col = NA))
    }
  }
}

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig07", "fig07_D.pdf"), 2.08, 2.02, draw_fn = draw_fn)
