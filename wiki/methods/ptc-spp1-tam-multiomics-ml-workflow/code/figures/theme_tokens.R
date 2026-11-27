# ==============================================================================
# Single Source of Truth Visual Tokens & Portable Helpers (pmc13788201)
# Skill: panel-by-panel-viz-craft | Zero Hardcoded Local Paths
# ==============================================================================

.load_rwiki_libs <- function() {
  raw <- Sys.getenv("RWIKI_R_LIBS", "")
  if (nzchar(raw)) {
    libs <- strsplit(raw, .Platform$path.sep, fixed = TRUE)[[1]]
    libs <- libs[nzchar(libs) & dir.exists(libs)]
    if (length(libs) > 0) .libPaths(unique(c(libs, .libPaths())))
  }
}
.load_rwiki_libs()

.resolve_paper_root <- function() {
  env_root <- Sys.getenv("PAPER_ROOT", "")
  if (nzchar(env_root) && dir.exists(env_root)) {
    return(normalizePath(env_root, winslash = "/", mustWork = FALSE))
  }
  farg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
  if (length(farg) > 0) {
    cur <- normalizePath(sub("^--file=", "", farg[1]), winslash = "/", mustWork = FALSE)
    d <- dirname(cur)
    for (i in 1:6) {
      if (dir.exists(file.path(d, "data_small")) && dir.exists(file.path(d, "src"))) {
        return(d)
      }
      parent <- dirname(d)
      if (identical(parent, d)) break
      d <- parent
    }
  }
  normalizePath(".", winslash = "/", mustWork = FALSE)
}

PAPER_ROOT <- .resolve_paper_root()
DATA_DIR   <- file.path(PAPER_ROOT, "data_small")
RUNS_DIR   <- file.path(PAPER_ROOT, "runs")
PANELS_OUT <- file.path(RUNS_DIR, "panels")
REVIEW_DIR <- file.path(PAPER_ROOT, "review")

# ------------------------------------------------------------------------------
# Typography, Stroke & Color Tokens (npj Precision Oncology 2026)
# ------------------------------------------------------------------------------
TOKEN_FONT_FAMILY  <- "sans"
TOKEN_INK_PRIMARY  <- "#111111"
TOKEN_INK_MUTED    <- "#555555"
TOKEN_CRIMSON_HI   <- "#96090D"
TOKEN_BORDER_BLACK <- "#111111"
TOKEN_INNER_GRID   <- "#3D3D3D"
TOKEN_CELL_GAP     <- "#FFFFFF"
TOKEN_LWD_OUTER    <- 1.8
TOKEN_LWD_INNER    <- 0.75
TOKEN_LWD_TICK     <- 1.6
TOKEN_LWD_CELL_GAP <- 1.6

# Eyedropper-locked Fig 3D Ro/e 9-stop non-linear diverging ramp (neutral = 1.0)
TOKEN_ROE_STOPS_VAL <- c(0.00, 0.40, 0.75, 1.00, 1.35, 1.75, 2.15, 2.50, 3.21)
TOKEN_ROE_STOPS_HEX <- c(
  "#26355C", "#39638C", "#6C9FC1", "#C2D6E2",
  "#F4E3E4", "#D67B6B", "#A63F37", "#631722", "#4E0F19"
)

# Eyedropper-locked Fig 3 Myeloid 11-subtype & 4-macrophage palettes
TOKEN_PAL_MYELOID11 <- c(
  "SPP1+ TAM"   = "#B22234",
  "unassigned"  = "#9B9B9B",
  "Neut"        = "#2C5282",
  "mDC"         = "#7E57C2",
  "Cycling Mye" = "#88A0B8",
  "cDC2"        = "#D97B48",
  "cDC1"        = "#2E7D5B",
  "CD16+ mono"  = "#E6B84D",
  "CD14+ mono"  = "#C04851",
  "C1Q+ TAM"    = "#A6CE75",
  "APOC1+ TAM"  = "#7A2036"
)

TOKEN_PAL_MACRO4 <- c(
  "APOC1+ TAM"  = "#C94B38",
  "C1Q+ TAM"    = "#A8CF7A",
  "Cycling Mye" = "#8EB8D9",
  "SPP1+ TAM"   = "#305882"
)

TOKEN_PAL_TISSUE3 <- c(
  "ANT"        = "#8DB4D2",
  "Tumor(LN-)" = "#3A6484",
  "Tumor(LN+)" = "#A9D37E"
)

TOKEN_PAL_SAMPLES5 <- c(
  "Patient 01# ANT"        = "#4C729B",
  "Patient 01# Tumor(LN-)" = "#8BB9CE",
  "Patient 02# Tumor(LN+)" = "#E37B40",
  "Patient 03# ANT"        = "#99C972",
  "Patient 03# Tumor(LN-)" = "#C94A4A"
)

TOKEN_PAL_FIG1_CT8 <- c(
  "T cell"    = "#3E5A88",
  "B cell"    = "#3D8E75",
  "Throcytes" = "#A62B35",
  "Fib"       = "#9CCB6F",
  "NK cell"   = "#70A6CE",
  "Plasma"    = "#D9822B",
  "Myeloid"   = "#C4503F",
  "Endo"      = "#4A9AB5"
)

# Plotmath helper: render true superscript '+' on subtype names (e.g. SPP1+ TAM -> italic(SPP1^"+"*TAM))
make_subtype_expr <- function(nms, bold_target = NULL) {
  out <- vector("list", length(nms))
  for (i in seq_along(nms)) {
    nm <- nms[i]
    is_hi <- !is.null(bold_target) && nm %in% bold_target
    if (grepl("+", nm, fixed = TRUE)) {
      parts <- trimws(strsplit(nm, "+", fixed = TRUE)[[1]])
      p1 <- parts[1]
      p2 <- if (length(parts) >= 2) parts[2] else ""
      expr_str <- if (is_hi) {
        sprintf('bolditalic("%s"^"+"*"%s")', p1, p2)
      } else {
        sprintf('italic("%s"^"+"*"%s")', p1, p2)
      }
    } else {
      expr_str <- if (is_hi) sprintf('bolditalic("%s")', nm) else sprintf('italic("%s")', nm)
    }
    out[[i]] <- parse(text = expr_str)[[1]]
  }
  as.expression(out)
}

# Unified npj Precision Oncology ggplot2 theme (crisp axes & tight bounds)
theme_npj_panel <- function(base_size = 9.0, framed = FALSE) {
  th <- ggplot2::theme_classic(base_size = base_size, base_family = TOKEN_FONT_FAMILY) +
    ggplot2::theme(
      plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
      panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
      axis.line         = ggplot2::element_line(colour = TOKEN_BORDER_BLACK, linewidth = 0.55),
      axis.ticks        = ggplot2::element_line(colour = TOKEN_BORDER_BLACK, linewidth = 0.50),
      axis.ticks.length = grid::unit(2.6, "pt"),
      axis.text         = ggplot2::element_text(colour = TOKEN_INK_PRIMARY, size = ggplot2::rel(0.92)),
      axis.title        = ggplot2::element_text(colour = TOKEN_INK_PRIMARY, size = ggplot2::rel(1.0)),
      plot.title        = ggplot2::element_text(colour = TOKEN_INK_PRIMARY, size = ggplot2::rel(1.06), face = "bold", hjust = 0.5, margin = ggplot2::margin(b = 3)),
      plot.subtitle     = ggplot2::element_text(colour = TOKEN_INK_MUTED, size = ggplot2::rel(0.76), face = "italic", hjust = 0.5, margin = ggplot2::margin(b = 3)),
      legend.background = ggplot2::element_blank(),
      legend.key        = ggplot2::element_blank()
    )
  if (framed) {
    th <- th + ggplot2::theme(
      axis.line    = ggplot2::element_blank(),
      panel.border = ggplot2::element_rect(fill = NA, colour = TOKEN_BORDER_BLACK, linewidth = 0.70)
    )
  }
  th
}

# ------------------------------------------------------------------------------
# Pure Assertions & Dual-Format Exact Physical-Inch Panel Export
# ------------------------------------------------------------------------------
assert_matrix_nonconstant <- function(mat, label = "matrix") {
  vals <- as.numeric(mat)
  stopifnot(length(vals) > 0, all(is.finite(vals)), stats::sd(vals) > 0)
  invisible(TRUE)
}

export_panel_ggplot <- function(plot_obj, fig_slug, panel_letter, width_in, height_in, dpi = 300L) {
  out_dir <- file.path(PANELS_OUT, fig_slug)
  dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
  pdf_path <- file.path(out_dir, sprintf("%s_%s.pdf", fig_slug, panel_letter))
  png_path <- file.path(out_dir, sprintf("%s_%s.png", fig_slug, panel_letter))

  ggplot2::ggsave(pdf_path, plot = plot_obj, width = width_in, height = height_in,
                  device = grDevices::cairo_pdf, bg = "white")
  ggplot2::ggsave(png_path, plot = plot_obj, width = width_in, height = height_in,
                  dpi = dpi, bg = "white")

  cat(sprintf("[PANEL OK] %s_%s -> %s & %s (%.2f x %.2f in @ %d dpi)\n",
              fig_slug, panel_letter, basename(pdf_path), basename(png_path),
              width_in, height_in, as.integer(dpi)))
  invisible(list(pdf = pdf_path, png = png_path))
}

export_panel_draw <- function(draw_fn, fig_slug, panel_letter, width_in, height_in, dpi = 300L) {
  out_dir <- file.path(PANELS_OUT, fig_slug)
  dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
  pdf_path <- file.path(out_dir, sprintf("%s_%s.pdf", fig_slug, panel_letter))
  png_path <- file.path(out_dir, sprintf("%s_%s.png", fig_slug, panel_letter))

  grDevices::cairo_pdf(filename = pdf_path, width = width_in, height = height_in,
                       family = TOKEN_FONT_FAMILY, bg = "white")
  on.exit(if (grDevices::dev.cur() > 1) grDevices::dev.off(), add = TRUE)
  draw_fn()
  grDevices::dev.off()
  on.exit(NULL)

  grDevices::png(filename = png_path, width = width_in, height = height_in,
                 units = "in", res = dpi, type = "cairo", bg = "white")
  on.exit(if (grDevices::dev.cur() > 1) grDevices::dev.off(), add = TRUE)
  draw_fn()
  grDevices::dev.off()
  on.exit(NULL)

  cat(sprintf("[PANEL OK] %s_%s -> %s & %s (%.2f x %.2f in @ %d dpi)\n",
              fig_slug, panel_letter, basename(pdf_path), basename(png_path),
              width_in, height_in, as.integer(dpi)))
  invisible(list(pdf = pdf_path, png = png_path))
}
