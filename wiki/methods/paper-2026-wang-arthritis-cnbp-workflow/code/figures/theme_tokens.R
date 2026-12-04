#!/usr/bin/env Rscript
# ==============================================================================
# Single Source of Truth Visual Tokens & Shared Helpers for 2026-wang-arthritis-cnbp
# Aesthetic Ground Truth: Wang et al., J Transl Med 2026 (400-DPI official figures)
# Zero hardcoded local paths: resolves PAPER_ROOT via env var or --file= location.
# ==============================================================================

setup_r_libs <- function() {
  env_libs <- Sys.getenv("RWIKI_R_LIBS", unset = "")
  extra <- character(0)
  if (nzchar(env_libs)) {
    extra <- strsplit(env_libs, .Platform$path.sep, fixed = TRUE)[[1]]
  } else {
    # Infer sibling R-lib folders relative to PAPER_ROOT (zero hardcoded absolute path)
    pr <- resolve_paper_root()
    cand_base <- dirname(dirname(dirname(pr)))
    cands <- c(file.path(cand_base, "R-lib", "figureya"),
               file.path(cand_base, "R-lib-scp", "4.5"))
    extra <- cands[dir.exists(cands)]
  }
  if (length(extra) > 0L) {
    .libPaths(unique(c(extra, .libPaths())))
  }
  invisible(.libPaths())
}

resolve_paper_root <- function() {
  pr <- Sys.getenv("PAPER_ROOT", unset = "")
  if (nzchar(pr) && dir.exists(pr)) return(normalizePath(pr, winslash = "/"))
  fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
  if (length(fa) > 0L) {
    f <- normalizePath(sub("^--file=", "", fa[1]), winslash = "/")
    # Works whether called from src/figures/*.R or src/panels/<fig>/*.R
    d <- dirname(f)
    for (k in 1:5) {
      if (dir.exists(file.path(d, "data_small")) && dir.exists(file.path(d, "src"))) {
        return(normalizePath(d, winslash = "/"))
      }
      d <- dirname(d)
    }
  }
  normalizePath(getwd(), winslash = "/")
}

setup_r_libs()

suppressPackageStartupMessages({
  library(Matrix)
  library(ggplot2)
  library(scales)
  library(grid)
})

# ---- Core Typography & Formatting Helpers (Iron Laws 3, 6, 7B) ----
JTM_FONT <- "Times New Roman"

fmt_minus <- function(x) {
  gsub("-", "\u2212", as.character(x), fixed = TRUE)
}

fmt_p_str <- function(p) {
  if (is.na(p) || !is.finite(p)) return("NA")
  if (p < 2.2e-16) return("< 2.2e\u221216")
  if (p < 0.001) return(paste0("= ", fmt_minus(sprintf("%.2e", p))))
  sprintf("= %.3f", p)
}

fmt_p_expr <- function(p) {
  sprintf('bolditalic("P")*bold(" %s")', fmt_p_str(p))
}

# Convert "CNBP+ monocyte" -> plotmath expression with true superscript "+"
make_sup_expr_vec <- function(labels, bold_face = TRUE) {
  out <- vector("list", length(labels))
  for (i in seq_along(labels)) {
    lbl <- as.character(labels[i])
    lbl_m <- fmt_minus(lbl)
    if (grepl("\\+", lbl_m)) {
      parts <- strsplit(lbl_m, "\\+", fixed = FALSE)[[1]]
      p1 <- parts[1]
      p2 <- if (length(parts) >= 2L) paste(parts[-1], collapse = "+") else ""
      txt <- if (nzchar(p2)) sprintf('"%s"^"+"*"%s"', p1, p2) else sprintf('"%s"^"+"', p1)
    } else {
      txt <- sprintf('"%s"', gsub('"', "'", lbl_m, fixed = TRUE))
    }
    out[[i]] <- parse(text = if (bold_face) paste0("bold(", txt, ")") else txt)[[1]]
  }
  as.expression(out)
}

# ---- 400-DPI Eyedropper Color Tokens (JTM 2026 Original Ground Truth) ----
PAL_TISSUE <- c("Synovium" = "#3D72A8", "PB" = "#C6DBEF")

PAL_DISEASE <- c(
  "Healthy"     = "#C8DBEA",
  "AS"          = "#F0B9B3",
  "GA"          = "#D8E4BC",
  "IA"          = "#C7B8DA",
  "JIA"         = "#F2C6E8",
  "JIA+TNF"     = "#EB933E",
  "OA"          = "#6F8EC0",
  "PsA"         = "#B6CE82",
  "RA"          = "#5D9E6C",
  "Healthy+TNF" = "#B48AC9",
  "TNF"         = "#B48AC9"
)

PAL_PB_MAJOR <- c(
  "B"       = "#F2A9C0",
  "Myeloid" = "#B8CBE5",
  "T/NK"    = "#A6D4A7",
  "Other"   = "#C8C8C8"
)

PAL_SYN_MAJOR <- c(
  "B"           = "#F2A9C0",
  "Endothelial" = "#EFE38B",
  "Myeloid"     = "#B8CBE5",
  "Stromal"     = "#F0B995",
  "T/NK"        = "#A6D4A7",
  "Other"       = "#C8C8C8"
)

# 12 Frozen PB Myeloid Subclusters (PBMye_0 .. PBMye_11) with biological top-marker names
PB_MYE_LEVELS <- paste0("PBMye_", 0:11)
PB_MYE_LABELS <- c(
  "PBMye_0"  = "CD14+ mono: 0",
  "PBMye_1"  = "PPBP+ mono: 1",
  "PBMye_2"  = "FCGR3A+ mono: 2",
  "PBMye_3"  = "ZNF331+ mono: 3",
  "PBMye_4"  = "CXCR2+ mono: 4",
  "PBMye_5"  = "IL1R2+ mono: 5",
  "PBMye_6"  = "ATP6V0C+ mono: 6",
  "PBMye_7"  = "RNASE2+ mono: 7",
  "PBMye_8"  = "FLT3+ DC: 8",
  "PBMye_9"  = "BCL11B+ mono: 9",
  "PBMye_10" = "CNBP+ mono: 10",
  "PBMye_11" = "FN3K+ mono: 11"
)
PB_MYE_SHORT <- sub(": [0-9]+$", "", PB_MYE_LABELS)

PAL_PB_MYE <- c(
  "PBMye_0"  = "#C8E2A5",
  "PBMye_1"  = "#F4BBC6",
  "PBMye_2"  = "#E5B999",
  "PBMye_3"  = "#F1DC9A",
  "PBMye_4"  = "#95CE98",
  "PBMye_5"  = "#B3DBE8",
  "PBMye_6"  = "#E68398",
  "PBMye_7"  = "#D4706A",
  "PBMye_8"  = "#4F7CA9",
  "PBMye_9"  = "#D9A875",
  "PBMye_10" = "#B4A0D4",
  "PBMye_11" = "#88A89B"
)

# 8 Frozen Synovium Myeloid Subclusters (SynMye_0 .. SynMye_7)
SYN_MYE_LEVELS <- paste0("SynMye_", 0:7)
SYN_MYE_LABELS <- c(
  "SynMye_0" = "PRG4+ mac: 0",
  "SynMye_1" = "APOBEC3A+ mono: 1",
  "SynMye_2" = "CD163+ mac: 2",
  "SynMye_3" = "CCL4+ mono: 3",
  "SynMye_4" = "CNBP+ mac: 4",
  "SynMye_5" = "TIMD4+ mac: 5",
  "SynMye_6" = "EML4+ mono: 6",
  "SynMye_7" = "HLA-DOB+ DC: 7"
)
SYN_MYE_SHORT <- sub(": [0-9]+$", "", SYN_MYE_LABELS)

PAL_SYN_MYE <- c(
  "SynMye_0" = "#E4E99C",
  "SynMye_1" = "#A4D99E",
  "SynMye_2" = "#59AD6B",
  "SynMye_3" = "#C5C2DC",
  "SynMye_4" = "#F1C47E",
  "SynMye_5" = "#8F8AC2",
  "SynMye_6" = "#F0A58C",
  "SynMye_7" = "#B4D8E7"
)

PAL_VISIUM_GROUP <- c(
  "CNBP+ macrophage" = "#F2CA65",
  "Other myeloid"    = "#83B4DC",
  "Others"           = "#B5D6B2"
)

PAL_SPOTTEDPY_SIG <- c(
  "ANXA1-FPR3 hotspots"     = "#F6B99D",
  "CD86-CD28 hotspots"      = "#95CE98",
  "MYC-Glycolysis hotspots" = "#9CCBF2"
)

PAL_HOT_COLD <- c(
  "CNBP+ macrophage hotspots"  = "#F2CA65",
  "CNBP+ macrophage coldspots" = "#80C7B5"
)

# ---- Standard JTM Themes (Times New Roman, Solid #111111 Ink) ----
theme_jtm_open <- function(base_size = 10) {
  theme_classic(base_size = base_size, base_family = JTM_FONT) +
    theme(
      text             = element_text(family = JTM_FONT, colour = "#111111"),
      plot.title       = element_text(face = "bold", colour = "#111111", hjust = 0.5, size = rel(1.05)),
      axis.title       = element_text(face = "bold", colour = "#111111", size = rel(1.0)),
      axis.text        = element_text(face = "bold", colour = "#111111", size = rel(0.9)),
      axis.line        = element_line(colour = "#111111", linewidth = 0.55),
      axis.ticks       = element_line(colour = "#111111", linewidth = 0.50),
      axis.ticks.length = unit(1.3, "mm"),
      legend.title     = element_text(face = "bold", colour = "#111111", size = rel(0.95)),
      legend.text      = element_text(face = "bold", colour = "#111111", size = rel(0.88)),
      legend.background = element_blank(),
      legend.key       = element_blank(),
      plot.background  = element_rect(fill = "white", colour = NA),
      panel.background = element_rect(fill = "white", colour = NA)
    )
}

theme_jtm_box <- function(base_size = 10) {
  theme_jtm_open(base_size = base_size) +
    theme(
      axis.line    = element_blank(),
      panel.border = element_rect(fill = NA, colour = "#111111", linewidth = 0.65)
    )
}

# Symmetric centroid-padded square viewport (Iron Law 8A: <=1% frame variance, zero stretch)
square_pad_coord <- function(xv, yv, pad_mult = 1.08) {
  xr <- range(xv, na.rm = TRUE)
  yr <- range(yv, na.rm = TRUE)
  span <- max(diff(xr), diff(yr), 1e-6) * pad_mult
  cx <- mean(xr)
  cy <- mean(yr)
  coord_fixed(
    ratio = 1,
    xlim = c(cx - span / 2, cx + span / 2),
    ylim = c(cy - span / 2, cy + span / 2),
    expand = FALSE
  )
}

# Deterministic stratified subsampling only for dense scatter (>120k cells) to keep raster crisp & RAM <1 GB
subsample_idx <- function(n, max_n = 120000L, seed = 42L) {
  if (n <= max_n) return(seq_len(n))
  set.seed(seed)
  sort(sample.int(n, max_n))
}

# ---- Wave 2 Synovium T/NK Subcluster Tokens (7 Frozen Subclusters SynTNK_0 .. SynTNK_6) ----
SYN_TNK_LEVELS <- paste0("SynTNK_", 0:6)
SYN_TNK_LABELS <- c(
  "SynTNK_0" = "IL7R+ T: 0",
  "SynTNK_1" = "CD3E+ T: 1",
  "SynTNK_2" = "RGS10+ T: 2",
  "SynTNK_3" = "Mye-like T: 3",
  "SynTNK_4" = "CD56+CD16- NK: 4",
  "SynTNK_5" = "Low-CD3 T/NK: 5",
  "SynTNK_6" = "CD4+ T: 6"
)
SYN_TNK_SHORT <- sub(": [0-9]+$", "", SYN_TNK_LABELS)
PAL_SYN_TNK <- c(
  "SynTNK_0" = "#D7BFD9",
  "SynTNK_1" = "#D2D7A4",
  "SynTNK_2" = "#E28794",
  "SynTNK_3" = "#82AD6D",
  "SynTNK_4" = "#94BFE1",
  "SynTNK_5" = "#9C8F4B",
  "SynTNK_6" = "#E8B685"
)

# Minimalist external-unavailable placeholder (2026-12-03 two-tier gap policy: zero heavy dark-grey box)
make_minimal_gap_panel <- function(title_txt, reason_txt, title_size = 3.05, reason_size = 2.60) {
  ggplot() +
    annotate("rect", xmin = 0.03, xmax = 0.97, ymin = 0.05, ymax = 0.95,
             fill = "#FCFCFC", colour = "#DCDCDC", linewidth = 0.45, linetype = "dashed") +
    annotate("text", x = 0.50, y = 0.58, label = title_txt,
             family = JTM_FONT, fontface = "bold", size = title_size, colour = "#222222", lineheight = 0.92) +
    annotate("text", x = 0.50, y = 0.36, label = reason_txt,
             family = JTM_FONT, fontface = "italic", size = reason_size, colour = "#666666", lineheight = 0.92) +
    scale_x_continuous(limits = c(0, 1), expand = c(0, 0)) +
    scale_y_continuous(limits = c(0, 1), expand = c(0, 0)) +
    labs(x = NULL, y = NULL) +
    theme_void(base_family = JTM_FONT) +
    theme(
      plot.background = element_rect(fill = "white", colour = NA),
      plot.margin = margin(8, 6, 6, 12)
    )
}

# Save exact physical-inch vector PDF (Cairo Times New Roman) + 300-DPI PNG preview
save_panel_pdf_png <- function(plot_obj, fig_id, panel_id, width_in, height_in, dpi = 300L, draw_fn = NULL) {
  root <- resolve_paper_root()
  out_dir <- file.path(root, "runs", "panels", fig_id)
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  pdf_path <- file.path(out_dir, sprintf("%s_%s.pdf", fig_id, panel_id))
  png_path <- file.path(out_dir, sprintf("%s_%s.png", fig_id, panel_id))

  grDevices::cairo_pdf(pdf_path, width = width_in, height = height_in, family = JTM_FONT)
  if (!is.null(draw_fn)) {
    draw_fn()
  } else {
    print(plot_obj)
  }
  grDevices::dev.off()

  ragg::agg_png(png_path, width = width_in, height = height_in, units = "in", res = dpi, background = "white")
  if (!is.null(draw_fn)) {
    draw_fn()
  } else {
    print(plot_obj)
  }
  grDevices::dev.off()

  message(sprintf("[SAVED] %s (%.2fx%.2f in) -> %s", paste0(fig_id, "_", panel_id), width_in, height_in, pdf_path))
  invisible(list(pdf = pdf_path, png = png_path))
}
