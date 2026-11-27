# ==============================================================================
# Shared Publication Theme & Eyedropper-Locked D1 Palettes for pmc13788201
# Journal: npj Precision Oncology (2026) 10:452
# Author : Viz-Director
# ==============================================================================

.rwiki_libs <- strsplit(Sys.getenv("RWIKI_R_LIBS", ""), .Platform$path.sep, fixed = TRUE)[[1]]
.rwiki_libs <- .rwiki_libs[nzchar(.rwiki_libs) & dir.exists(.rwiki_libs)]
if (length(.rwiki_libs) > 0) .libPaths(c(.rwiki_libs, .libPaths()))

suppressPackageStartupMessages({
  library(ggplot2)
  library(scales)
  library(grid)
})

.script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
.default_root <- if (length(.script_arg) > 0) {
  dirname(dirname(dirname(normalizePath(sub("^--file=", "", .script_arg[1]), mustWork = FALSE))))
} else {
  "."
}
PAPER_ROOT <- Sys.getenv("PAPER_ROOT", .default_root)
DATA_DIR   <- file.path(PAPER_ROOT, "data_small")
RUNS_DIR   <- file.path(PAPER_ROOT, "runs")
REVIEW_DIR <- file.path(PAPER_ROOT, "review")
dir.create(RUNS_DIR, showWarnings = FALSE, recursive = TRUE)
dir.create(REVIEW_DIR, showWarnings = FALSE, recursive = TRUE)

# ------------------------------------------------------------------------------
# D4: npj Precision Oncology Sans-Serif Typography & Stroke Theme
# ------------------------------------------------------------------------------
FONT_FAMILY <- "sans"

theme_npj_po <- function(base_size = 7.5, base_family = FONT_FAMILY) {
  theme_classic(base_size = base_size, base_family = base_family) +
    theme(
      plot.background   = element_rect(fill = "white", colour = NA),
      panel.background  = element_rect(fill = "white", colour = NA),
      axis.line         = element_line(colour = "#222222", linewidth = 0.4),
      axis.ticks        = element_line(colour = "#222222", linewidth = 0.35),
      axis.ticks.length = unit(2, "pt"),
      axis.text         = element_text(colour = "#1A1A1A", size = rel(0.9)),
      axis.title        = element_text(colour = "#111111", size = rel(1.0), face = "plain"),
      plot.title        = element_text(colour = "#111111", size = rel(1.05), face = "bold", hjust = 0.5,
                                       margin = margin(b = 3)),
      plot.subtitle     = element_text(colour = "#444444", size = rel(0.82), hjust = 0.5,
                                       margin = margin(b = 2)),
      legend.background = element_rect(fill = NA, colour = NA),
      legend.key        = element_rect(fill = NA, colour = NA),
      legend.title      = element_text(size = rel(0.9), face = "bold", colour = "#111111"),
      legend.text       = element_text(size = rel(0.85), colour = "#1A1A1A"),
      legend.key.size   = unit(7, "pt"),
      legend.margin     = margin(1, 2, 1, 2),
      strip.background  = element_rect(fill = "#F3F4F6", colour = "#222222", linewidth = 0.35),
      strip.text        = element_text(size = rel(0.9), face = "bold", colour = "#111111",
                                       margin = margin(2, 3, 2, 3)),
      plot.margin       = margin(3, 4, 3, 4)
    )
}

# Clean minimal axis for UMAP / t-SNE with bottom-left L-axis or clean frame
theme_npj_umap <- function(base_size = 7.5, base_family = FONT_FAMILY) {
  theme_npj_po(base_size = base_size, base_family = base_family) +
    theme(
      axis.text  = element_blank(),
      axis.ticks = element_blank(),
      axis.line  = element_line(colour = "#222222", linewidth = 0.45)
    )
}

# ------------------------------------------------------------------------------
# D1: Eyedropper-Verified Hex Palettes from Original Paper PNGs
# ------------------------------------------------------------------------------
PAL_FIG1_CELLTYPE <- c(
  "T cell"     = "#425785",
  "B cell"     = "#409079",
  "Throcytes"  = "#9F2B39",
  "Thyrocytes" = "#9F2B39",
  "Fib"        = "#B2DB87",
  "NK cell"    = "#92B8DA",
  "Plasma"     = "#D6873B",
  "Myeloid"    = "#C65341",
  "Endo"       = "#52A5C1"
)

PAL_TISSUE3 <- c(
  "ANT"        = "#92B8DA",
  "Tumor(LN-)" = "#296098",
  "Tumor(LN+)" = "#B1DB87",
  "LN-"        = "#296098",
  "LN+"        = "#B1DB87"
)

PAL_TISSUE_LN2 <- c(
  "Tumor(LN-)" = "#296098",
  "Tumor(LN+)" = "#409079",
  "PTC(LN-)"   = "#4A6D8C",
  "PTC(LN+)"   = "#E5B93C"
)

PAL_SAMPLES5 <- c(
  "Patient 01# ANT"        = "#92B9DA",
  "Patient 01# Tumor(LN-)" = "#486D87",
  "Patient 02# Tumor(LN+)" = "#C65341",
  "Patient 03# ANT"        = "#B1DB87",
  "Patient 03# Tumor(LN-)" = "#E5854B"
)

PAL_ROE_GRADIENT <- c("#EDF5F9", "#C9E2ED", "#90C1DC", "#689AC8", "#C95D6A", "#9F2B39")

PAL_FIG2_MP <- c(
  "MP1" = "#00468B",
  "MP2" = "#EC0000",
  "MP3" = "#42B540",
  "MP4" = "#0099B3",
  "MP5" = "#925EA0",
  "MP6" = "#D6873C",
  "MP7" = "#C75240",
  "MP8" = "#AD002B"
)

PAL_FIG2_EPI_SUBTYPE <- c(
  "IGSF1+ Malig"  = "#92B9DA",
  "C3+ Malig"     = "#B1DB87",
  "TM4SF1+ Malig" = "#7CC07A",
  "APOE+ Malig"   = "#8A8D91",
  "FN1+ Malig"    = "#296098",
  "nTFCs"         = "#408F79"
)

PAL_FIG2_EPI_CLUSTERS <- c(
  "C00" = "#408F79", "C01" = "#51A5C1", "C02" = "#B1DB87", "C03" = "#C75240",
  "C04" = "#92B9DA", "C05" = "#D6873C", "C06" = "#435786", "C07" = "#9F2B38",
  "C08" = "#B6AA82", "C09" = "#E5C64B", "C10" = "#6AB89A", "C11" = "#CA8298",
  "C12" = "#88A8C8", "C13" = "#A66A8A"
)

PAL_FIG3_MYELOID11 <- c(
  "SPP1+ TAM"   = "#9E2B38",
  "APOC1+ TAM"  = "#C65341",
  "C1Q+ TAM"    = "#B1DB86",
  "Cycling Mye" = "#435786",
  "CD14+ mono"  = "#CA8298",
  "CD16+ mono"  = "#DC9E3D",
  "Neut"        = "#5D95B8",
  "cDC1"        = "#337851",
  "cDC2"        = "#E5854B",
  "mDC"         = "#92B9DA",
  "pDC"         = "#57C3F2",
  "unassigned"  = "#B8B8B8"
)

PAL_FIG3_MACRO4 <- c(
  "SPP1+ TAM"   = "#486D87",
  "APOC1+ TAM"  = "#C65341",
  "C1Q+ TAM"    = "#B1DB87",
  "Cycling Mye" = "#92B9DA"
)

PAL_FIG5_GROUPS <- c(
  "Normal"      = "#7093B6",
  "Normal_GTEx" = "#7093B6",
  "ANT_TCGA"    = "#48698A",
  "pN0"         = "#A8CF87",
  "pN1"         = "#D67A6E"
)

PAL_FIG5_KM_OS  <- c("High" = "#BC3C29", "Low" = "#0072B5")
PAL_FIG5_KM_PFS <- c("High" = "#DF8F44", "Low" = "#384E55")

PAL_FIG7_TOP5 <- c(
  "#4682B4", "#CA8180", "#58B4D1", "#EAB787", "#5BA882"
)

PAL_FIG7_PN <- c("pN0" = "#3B7FA6", "pN1" = "#D66A34")

# ------------------------------------------------------------------------------
# Helper: Panel tag wrapper (preserves exact original letters, e.g., B-J)
# ------------------------------------------------------------------------------
tag_panel <- function(p, letter, size = 11, x = 0.01, y = 0.99) {
  cowplot::ggdraw(p) +
    cowplot::draw_label(
      letter, x = x, y = y, hjust = 0, vjust = 1,
      fontfamily = FONT_FAMILY, fontface = "bold", size = size, colour = "#000000"
    )
}

# ------------------------------------------------------------------------------
# Helper: Save dual high-res PNG (ragg) + valid vector PDF (cairo_pdf / pdf)
# ------------------------------------------------------------------------------
save_fig_dual <- function(plot_obj, fig_id, width_in, height_in, dpi = 300) {
  out_png <- file.path(RUNS_DIR, paste0(fig_id, ".png"))
  out_pdf <- file.path(RUNS_DIR, paste0(fig_id, ".pdf"))

  if (requireNamespace("ragg", quietly = TRUE)) {
    ragg::agg_png(out_png, width = width_in, height = height_in, units = "in",
                  res = dpi, background = "white")
  } else {
    grDevices::png(out_png, width = width_in, height = height_in, units = "in",
                   res = dpi, bg = "white")
  }
  if (inherits(plot_obj, "grob") || inherits(plot_obj, "gTree")) {
    grid::grid.newpage()
    grid::grid.draw(plot_obj)
  } else {
    print(plot_obj)
  }
  grDevices::dev.off()

  # Vector PDF (useDingbats = FALSE prevents glyph issues; cairo_pdf if available)
  tryCatch({
    grDevices::cairo_pdf(out_pdf, width = width_in, height = height_in, bg = "white")
    if (inherits(plot_obj, "grob") || inherits(plot_obj, "gTree")) {
      grid::grid.newpage()
      grid::grid.draw(plot_obj)
    } else {
      print(plot_obj)
    }
    grDevices::dev.off()
  }, error = function(e) {
    grDevices::pdf(out_pdf, width = width_in, height = height_in, bg = "white", useDingbats = FALSE)
    if (inherits(plot_obj, "grob") || inherits(plot_obj, "gTree")) {
      grid::grid.newpage()
      grid::grid.draw(plot_obj)
    } else {
      print(plot_obj)
    }
    grDevices::dev.off()
  })

  cat(sprintf("[OK] Saved %s (%.1f x %.1f in @ %d dpi) & %s\n",
              out_png, width_in, height_in, dpi, out_pdf))
  invisible(list(png = out_png, pdf = out_pdf))
}

# Helper: Format p-values cleanly
fmt_pval <- function(p) {
  ifelse(is.na(p), "NA",
         ifelse(p < 2.2e-16, "P < 2.2e-16",
                ifelse(p < 0.001, sprintf("P = %.1e", p),
                       sprintf("P = %.3f", p))))
}
