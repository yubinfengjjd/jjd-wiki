# src/panels/fig07/fig07_A.R — Native maftools::forestPlot of differentially mutated genes (clean headers, zero A overlap)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave3.R"))

suppressPackageStartupMessages(library(maftools))

maf <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "fig07_maf_low_high.rds"))
mc  <- maf$maf_compare
# Clean short cohort names matching SampleSummary row order (1=MBDS-high 183, 2=MBDS-low 184)
mc$SampleSummary$Cohort <- c("High", "Low")
colnames(mc$results)[2:3] <- c("High", "Low")
mc$results <- mc$results[order(mc$results$pval), ][1:6, ]

draw_fn <- function() {
  # xpd = NA prevents maftools::forestPlot ylims = c(0.75, nrow) from clipping top row text
  par(xpd = NA, oma = c(0.05, 0.45, 0.95, 0.05), mar = c(0.4, 0.2, 0.5, 0.2), family = FONT_FAMILY)
  maftools::forestPlot(
    mafCompareRes = mc,
    pVal = 0.05,
    color = c("Low" = "#2B59C3", "High" = "#C82423"),
    geneFontSize = 0.70,
    titleSize = 0.72,
    lineWidth = 1.4
  )
}

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig07", "fig07_A.pdf"), 3.40, 2.02, draw_fn = draw_fn)
