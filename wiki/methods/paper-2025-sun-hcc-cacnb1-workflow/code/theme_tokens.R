# ==============================================================================
# src/theme_tokens.R
# Single Source of Truth for Sun et al., IJBM 2025 (2025-sun-hcc-cacnb1)
# 100% 400-DPI original-paper skin + Plan A optical & primitive geometry tokens
# Zero hardcoded local paths; zero statistical tests.
# ==============================================================================

init_paper_env <- function() {
  root <- Sys.getenv("PAPER_ROOT", unset = "")
  if (!nzchar(root)) {
    args <- commandArgs(trailingOnly = FALSE)
    file_arg <- grep("^--file=", args, value = TRUE)
    if (length(file_arg) > 0) {
      script_path <- normalizePath(sub("^--file=", "", file_arg[1]), winslash = "/", mustWork = FALSE)
      # walk up until paper.json is found
      cur <- dirname(script_path)
      for (i in 1:6) {
        if (file.exists(file.path(cur, "paper.json"))) {
          root <- cur
          break
        }
        cur <- dirname(cur)
      }
    }
  }
  if (!nzchar(root)) root <- normalizePath(getwd(), winslash = "/")
  root <- normalizePath(root, winslash = "/")

  r_libs <- Sys.getenv("RWIKI_R_LIBS", unset = "")
  if (!nzchar(r_libs)) {
    env_root <- dirname(dirname(dirname(root)))
    cand <- c(
      file.path(env_root, "R-lib", "figureya"),
      file.path(env_root, "R-lib-scp", "4.5")
    )
    cand <- cand[dir.exists(cand)]
    if (length(cand) > 0) .libPaths(c(cand, .libPaths()))
  } else {
    parts <- strsplit(r_libs, "[;:]")[[1]]
    parts <- parts[nzchar(parts) & dir.exists(parts)]
    if (length(parts) > 0) .libPaths(c(parts, .libPaths()))
  }
  root
}

PAPER_ROOT <- init_paper_env()

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(scales)
})

# ---- Optical Scale Constants (10.5 in canvas / 7.2 in print ref = 1.458x) ----
OPT_SCALE <- 10.5 / 7.2
INK_BLACK <- "#111111"
INK_GREY  <- "#555555"
BG_WHITE  <- "#FFFFFF"
BG_RIDGE  <- "#EFEFEF"
GRID_LIGHT <- "#E5E5E5"

# Unified typography tokens (pt, calibrated for 10.5 in full-page canvas)
FONT_FAMILY    <- "sans"
PT_TITLE       <- 11.2
PT_AXIS_TITLE  <- 9.8
PT_AXIS_TICK   <- 8.6
PT_LEGEND_TTL  <- 9.2
PT_LEGEND_TXT  <- 8.5
PT_ANNOT       <- 8.8
PT_STAR        <- 10.5

# Unified stroke & primitive geometry tokens (Iron Law 7B + 12th Dim)
LWD_FRAME      <- 0.72
LWD_AXIS       <- 0.72
LWD_BOX        <- 0.48
LWD_BOX_THICK  <- 0.58
LWD_ROC        <- 0.95
LWD_DIAG       <- 0.55
LWD_ERRBAR     <- 0.80
LWD_CORR_LM    <- 1.15
LWD_PCA_RAY    <- 0.34

# Unified scatter dot sizes (calibrated across sibling figures)
PCA_PT_SIZE    <- 1.65   # ~3.5 pt vector circle
CORR_PT_SIZE   <- 1.35   # ~3.0 pt vector circle for dense n=744 density scatter
CORR_PT_ALPHA  <- 0.92
RAIN_PT_SIZE   <- 1.35   # ~3.1 pt vector circle (~13-14 px at 300 DPI matching 400-DPI orig 1J-L)

# ---- 400-DPI Eyedropper Color Palettes (100% Sun 2025 IJBM Skin) ----
PAL_MBC <- c(MBC1 = "#71B433", MBC2 = "#DB123C")
PAL_MBC_VIOLIN <- c(MBC1 = "#D4E9C2", MBC2 = "#F5B8C5")
PAL_MBC_STROMA_V <- c(MBC1 = "#ACD5AB", MBC2 = "#F6A7A7")
PAL_MBC_RAIN <- c(MBC1 = "#71B434", MBC2 = "#E21D24")
PAL_MBC_RAIN_V <- c(MBC1 = "#D5EAC3", MBC2 = "#F6B5B8")

PAL_PCA_COHORT <- c(
  GSE135251 = "#BD43F3",
  GSE162694 = "#F14040",
  GSE83452  = "#2B2DFC"
)
SHAPE_PCA_COHORT <- c(
  GSE135251 = 1,   # open circle
  GSE162694 = 2,   # open triangle
  GSE83452  = 3    # plus
)

PAL_DISEASE <- c(
  Control = "#7AA3F2",
  NAFL    = "#F7A024",
  NASH    = "#BD4141"
)
PAL_DISEASE_V <- c(
  Control = "#D1DFFA",
  NAFL    = "#FDE0B5",
  NASH    = "#E7BDBE"
)

PAL_FIBROSIS <- c(
  "F0-1" = "#C6DBEF",
  "F2"   = "#6BAED6",
  "F3-4" = "#2967A4"
)
PAL_FIBROSIS_V <- c(
  "F0-1" = "#E2EEF8",
  "F2"   = "#B7D8EE",
  "F3-4" = "#88B5D8"
)

PAL_GMM9 <- c(
  C1 = "#264B8A",
  C2 = "#F3022C",
  C3 = "#02B3CE",
  C4 = "#F76EBC",
  C5 = "#F2B441",
  C6 = "#9AD2E4",
  C7 = "#9B2226",
  C8 = "#F6AFC0",
  C9 = "#B56E22"
)
SHAPE_GMM9 <- c(
  C1 = 16, C2 = 0, C3 = 17,
  C4 = 3,  C5 = 15, C6 = 4,
  C7 = 1,  C8 = 8,  C9 = 17
)

PAL_ROC_CI_FILL <- "#8FD9FC"
PAL_ROC_CI_EDGE <- "#3A9AD9"
PAL_ROC_DIAG    <- "#BDBDBD"
PAL_COMP_BAR    <- c("GMM-LR model" = "#FF6400", "other" = "#DCDCDC")

PAL_CONSENSUS_GRAD <- c("#FFFFFF", "#B8C0FE", "#2022FB")
PAL_RIDGE_SPECTRAL <- c("#4B63A6", "#5FC2A7", "#E8F6A0", "#F99B58", "#B51946")
PAL_APEAR_NES      <- c("#5B9BD5", "#95D095", "#F6E89E", "#FA8A58", "#D53E4F")

# ---- Pure Formatting Helpers (Zero Statistical Inference) ----
MINUS_SIGN <- "\u2212"

fmt_minus <- function(x) {
  gsub("-", MINUS_SIGN, as.character(x), fixed = TRUE)
}

fmt_num_axis <- function(digits = NULL) {
  function(x) {
    out <- if (is.null(digits)) format(x, trim = TRUE, scientific = FALSE) else sprintf(paste0("%.", digits, "f"), x)
    fmt_minus(out)
  }
}

p_to_star <- function(p, ns_label = "#") {
  ifelse(
    is.na(p), ns_label,
    ifelse(p < 0.001, "***",
      ifelse(p < 0.01, "**",
        ifelse(p < 0.05, "*", ns_label)
      )
    )
  )
}

fmt_p_display <- function(p) {
  ifelse(is.na(p), "p = NA",
    ifelse(p < 0.001, "p < 0.001", sprintf("p = %.3f", p))
  )
}

# ---- Base Publication Themes (100% Sun 2025 IJBM Grammar) ----
theme_sun_box <- function(base_size = PT_AXIS_TICK) {
  theme_classic(base_size = base_size, base_family = FONT_FAMILY) +
    theme(
      panel.background = element_rect(fill = BG_WHITE, colour = NA),
      plot.background  = element_rect(fill = BG_WHITE, colour = NA),
      panel.border     = element_rect(fill = NA, colour = INK_BLACK, linewidth = LWD_FRAME),
      axis.line        = element_blank(),
      axis.ticks       = element_line(colour = INK_BLACK, linewidth = 0.55),
      axis.ticks.length = unit(2.8, "pt"),
      axis.text        = element_text(colour = INK_BLACK, size = PT_AXIS_TICK),
      axis.title       = element_text(colour = INK_BLACK, size = PT_AXIS_TITLE),
      plot.title       = element_text(colour = INK_BLACK, size = PT_TITLE, hjust = 0.5, margin = margin(b = 4)),
      legend.background = element_rect(fill = NA, colour = NA),
      legend.key       = element_rect(fill = NA, colour = NA),
      legend.title     = element_text(colour = INK_BLACK, size = PT_LEGEND_TTL),
      legend.text      = element_text(colour = INK_BLACK, size = PT_LEGEND_TXT),
      plot.margin      = margin(4, 5, 4, 5)
    )
}

theme_sun_classic <- function(base_size = PT_AXIS_TICK) {
  theme_classic(base_size = base_size, base_family = FONT_FAMILY) +
    theme(
      panel.background = element_rect(fill = BG_WHITE, colour = NA),
      plot.background  = element_rect(fill = BG_WHITE, colour = NA),
      panel.border     = element_blank(),
      axis.line        = element_line(colour = INK_BLACK, linewidth = LWD_AXIS),
      axis.ticks       = element_line(colour = INK_BLACK, linewidth = 0.55),
      axis.ticks.length = unit(2.8, "pt"),
      axis.text        = element_text(colour = INK_BLACK, size = PT_AXIS_TICK),
      axis.title       = element_text(colour = INK_BLACK, size = PT_AXIS_TITLE),
      plot.title       = element_text(colour = INK_BLACK, size = PT_TITLE, hjust = 0.5, margin = margin(b = 4)),
      legend.background = element_rect(fill = NA, colour = NA),
      legend.key       = element_rect(fill = NA, colour = NA),
      legend.title     = element_text(colour = INK_BLACK, size = PT_LEGEND_TTL),
      legend.text      = element_text(colour = INK_BLACK, size = PT_LEGEND_TXT),
      plot.margin      = margin(4, 5, 4, 5)
    )
}

# ---- Exact Physical-Inch Vector PDF + 300-DPI PNG Exporter ----
save_panel_pdf_png <- function(plot_obj, pdf_path, width_in, height_in, dpi = 300, draw_fn = NULL) {
  dir.create(dirname(pdf_path), recursive = TRUE, showWarnings = FALSE)
  png_path <- sub("\\.pdf$", ".png", pdf_path)

  # Use standard pdf(useDingbats=FALSE) so vector circles AND selectable text are 100% preserved
  # for PyMuPDF visual_gate probes; fallback to cairo_pdf only if non-Latin glyphs required.
  grDevices::cairo_pdf(filename = pdf_path, width = width_in, height = height_in, family = FONT_FAMILY)
  if (!is.null(draw_fn)) {
    draw_fn()
  } else {
    print(plot_obj)
  }
  grDevices::dev.off()

  grDevices::png(filename = png_path, width = round(width_in * dpi), height = round(height_in * dpi),
                 res = dpi, type = "cairo", bg = "white")
  if (!is.null(draw_fn)) {
    draw_fn()
  } else {
    print(plot_obj)
  }
  grDevices::dev.off()

  invisible(list(pdf = pdf_path, png = png_path))
}
