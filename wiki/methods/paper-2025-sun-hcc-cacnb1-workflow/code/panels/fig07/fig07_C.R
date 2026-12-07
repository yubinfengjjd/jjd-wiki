# src/panels/fig07/fig07_C.R — Native maftools::lollipopPlot2 for RB1 (zero C-letter & title overlap)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave3.R"))

suppressPackageStartupMessages(library(maftools))

maf <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "fig07_maf_low_high.rds"))

draw_lollipop <- function() {
  par(oma = c(0.0, 0.8, 1.0, 0.1))
  maftools::lollipopPlot2(
    m1 = maf$maf_low,
    m2 = maf$maf_high,
    gene = "RB1",
    m1_name = "Low",
    m2_name = "High",
    pointSize = 1.90,
    domainLabelSize = 0.82,
    axisTextSize = c(0.88, 0.88),
    legendTxtSize = 1.00,
    showDomainLabel = TRUE,
    roundedRect = FALSE
  )
}

pdf_path <- file.path(PAPER_ROOT, "runs", "panels", "fig07", "fig07_C.pdf")
png_path <- sub("\\.pdf$", ".png", pdf_path)
dir.create(dirname(pdf_path), recursive = TRUE, showWarnings = FALSE)

grDevices::cairo_pdf(filename = pdf_path, width = 2.34, height = 2.02, pointsize = 6.2, family = FONT_FAMILY)
draw_lollipop()
grDevices::dev.off()

grDevices::png(filename = png_path, width = round(2.34 * 300), height = round(2.02 * 300),
               res = 300, pointsize = 6.2, type = "cairo", bg = "white")
draw_lollipop()
grDevices::dev.off()
