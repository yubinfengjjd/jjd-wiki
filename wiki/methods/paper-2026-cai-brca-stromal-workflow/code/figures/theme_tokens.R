# Single Source of Truth: Visual Tokens, Palettes, Typography & Shared Pure Helpers (Iron Laws 1-7)
# Zero hardcoded paths; resolves PAPER_ROOT via src/00_common.R

get_script_dir <- function() {
  args <- commandArgs(trailingOnly = FALSE)
  farg <- grep("^--file=", args, value = TRUE)
  if (length(farg) > 0) return(dirname(normalizePath(sub("^--file=", "", farg[1]), winslash = "/")))
  normalizePath(getwd(), winslash = "/")
}

resolve_common_r <- function() {
  env_root <- Sys.getenv("PAPER_ROOT", "")
  if (nzchar(env_root) && file.exists(file.path(env_root, "src", "00_common.R"))) {
    return(file.path(env_root, "src", "00_common.R"))
  }
  d <- get_script_dir()
  for (k in 1:5) {
    cand <- file.path(d, "src", "00_common.R")
    if (file.exists(cand)) return(cand)
    cand2 <- file.path(d, "00_common.R")
    if (file.exists(cand2)) return(cand2)
    d <- dirname(d)
  }
  stop("Cannot locate src/00_common.R")
}

source(resolve_common_r())

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(RColorBrewer)
  library(scales)
  library(grid)
  library(svglite)
})

# Unicode typographic constants (Iron Law 3 & 7B)
MINUS_SIGN <- intToUtf8(0x2212L)
SUP_PLUS   <- intToUtf8(0x207AL)
TIMES_SIGN <- intToUtf8(0x00D7L)
SUP_3      <- intToUtf8(0x00B3L)

fmt_minus <- function(x) {
  gsub("-", MINUS_SIGN, as.character(x), fixed = TRUE)
}

fmt_plus <- function(x) {
  gsub("\\+", SUP_PLUS, as.character(x))
}

# Paper-canonical display labels & orderings
FIB_RAW_ORDER <- c(
  "C1_Fib_ACTA2","C2_Fib_HSPA6","C3_Fib_PLA2G2A","C4_Fib_BNC2","C5_Fib_CXCL8",
  "C6_Fib_NFKB1","C7_Fib_APOD","C8_Fib_CCL19","C9_Fib_COL12A1","C10_Fib_ABCA8",
  "C11_Fib_ENO1","C12_Fib_CD74","C13_Fib_LUM","C14_Fib_A2M"
)
FIB_PAPER_ORDER <- c(
  "C1_mFib_ACTA2","C2_ifnFib_HSPA6","C3_lpFib_PLA2G2A","C4_iFib_BNC2","C5_iFib_CXCL8",
  "C6_iFib_NFKB1","C7_lpFib_APOD","C8_iFib_CCL19","C9_mFib_COL12A1","C10_lpFib_ABCA8",
  "C11_tFib_ENO1","C12_apFib_CD74","C13_lpFib_LUM","C14_tFib_A2M"
)
FIB_MAP <- setNames(FIB_PAPER_ORDER, FIB_RAW_ORDER)

EC_RAW_ORDER <- c(
  "C1_ArtECs_SEMA3G+","C2_ArtECs_DLL4+","C3_CapECs_CD36+","C4_tips_PGF+",
  "C5_VenECs_HIF1A+","C6_VenECs_CD74+","C7_tECs_DOCK4+","C8_emtECs_CD24+",
  "C9_emtECs_COL1A1+","C10_nECs_IL6+","C11_nECs_HMOX1+","C12_LECs_CCL21+"
)
EC_PAPER_ORDER <- c(
  "C1_ArtEC_SEMA3G","C2_ArtEC_DLL4","C3_CapEC_CD36","C4_TipEC_PGF",
  "C5_VenEC_HIF1A","C6_VenEC_CD74","C7_tEC_DOCK4","C8_emtEC_CD24",
  "C9_emtEC_COL1A1","C10_nEC_IL6","C11_nEC_HMOX1","C12_LEC_CCL21"
)
EC_MAP <- setNames(EC_PAPER_ORDER, EC_RAW_ORDER)

MURAL_RAW_ORDER <- c(
  "C1_MLY9+SMC","C2_FN1+SMC","C3_MYH11+SMC",
  "C1_COL3A1+PC","C2_CCL19+PC","C3_CD74+PC","C4_SEPT7+PC",
  "C5_PRKG1+PC","C6_CXCL8+PC","C7_GJA5+PC"
)
MURAL_PAPER_ORDER <- c(
  "C1_SMC_MLY9","C2_SMC_FN1","C3_SMC_MYH11",
  "C1_tPC_COL3A1","C2_tPC_CCL19","C3_tPC_CD74","C4_tPC_SEPT7",
  "C5_tPC_PRKG1","C6_nPC_CXCL8","C7_nPC_GJA5"
)
MURAL_MAP <- setNames(MURAL_PAPER_ORDER, MURAL_RAW_ORDER)

MURAL_FIG5C_ORDER <- c(
  "C1_tPC_COL3A1","C2_tPC_CCL19","C3_tPC_CD74","C4_tPC_SEPT7",
  "C5_tPC_PRKG1","C6_nPC_CXCL8","C7_nPC_GJA5",
  "C1_SMC_MLY9","C2_SMC_FN1","C3_SMC_MYH11"
)

ALL_TO_PAPER <- c(
  FIB_MAP, EC_MAP, MURAL_MAP,
  setNames(EC_PAPER_ORDER, gsub("\\+$", "", EC_RAW_ORDER)),
  setNames(EC_PAPER_ORDER, gsub("\\+$", "_", EC_RAW_ORDER)),
  setNames(MURAL_PAPER_ORDER, gsub("\\+", "", MURAL_RAW_ORDER)),
  setNames(MURAL_PAPER_ORDER, gsub("\\+", "_", MURAL_RAW_ORDER)),
  setNames(FIB_PAPER_ORDER, FIB_PAPER_ORDER),
  setNames(EC_PAPER_ORDER, EC_PAPER_ORDER),
  setNames(MURAL_PAPER_ORDER, MURAL_PAPER_ORDER)
)

to_paper_label <- function(x) {
  x <- as.character(x)
  m <- ALL_TO_PAPER[x]
  ifelse(is.na(m), x, unname(m))
}

# 400-DPI eyedropper palettes matching original Fig 1-6
PAL_MAJOR <- c("Mural cell" = "#9CC4DF", "EC" = "#1F6FA8", "Fib" = "#A6D482")

PAL_FIB <- c(
  "C1_mFib_ACTA2"    = "#9EC3DF",
  "C2_ifnFib_HSPA6"  = "#4393C3",
  "C3_lpFib_PLA2G2A" = "#64B064",
  "C4_iFib_BNC2"     = "#7BB661",
  "C5_iFib_CXCL8"    = "#55A052",
  "C6_iFib_NFKB1"    = "#E8A267",
  "C7_lpFib_APOD"    = "#E67E22",
  "C8_iFib_CCL19"    = "#E88B86",
  "C9_mFib_COL12A1"  = "#C0392B",
  "C10_lpFib_ABCA8"  = "#B85D82",
  "C11_tFib_ENO1"    = "#8A56A8",
  "C12_apFib_CD74"   = "#9E82B5",
  "C13_lpFib_LUM"    = "#EAD26E",
  "C14_tFib_A2M"     = "#A07060"
)

PAL_EC <- c(
  "C1_ArtEC_SEMA3G" = "#3B6998",
  "C2_ArtEC_DLL4"   = "#5B8EC2",
  "C3_CapEC_CD36"   = "#B86B9E",
  "C4_TipEC_PGF"    = "#9C7EB5",
  "C5_VenEC_HIF1A"  = "#6B86A8",
  "C6_VenEC_CD74"   = "#4A5A78",
  "C7_tEC_DOCK4"    = "#8E939C",
  "C8_emtEC_CD24"   = "#A0625C",
  "C9_emtEC_COL1A1" = "#786C6A",
  "C10_nEC_IL6"     = "#9B7BA3",
  "C11_nEC_HMOX1"   = "#C7A687",
  "C12_LEC_CCL21"   = "#C75B46"
)

PAL_MURAL <- c(
  "C1_SMC_MLY9"   = "#9E4747",
  "C2_SMC_FN1"    = "#C9A96A",
  "C3_SMC_MYH11"  = "#C4B59B",
  "C1_tPC_COL3A1" = "#D8BFD8",
  "C2_tPC_CCL19"  = "#E3A7B8",
  "C3_tPC_CD74"   = "#C88A4B",
  "C4_tPC_SEPT7"  = "#9A6340",
  "C5_tPC_PRKG1"  = "#8B4C39",
  "C6_nPC_CXCL8"  = "#699B74",
  "C7_nPC_GJA5"   = "#C2CE98"
)

PAL_SPECTRAL_REV <- rev(brewer.pal(11, "Spectral"))
PAL_PRGN_REV     <- rev(brewer.pal(9, "PRGn"))
PAL_RDBU_REV     <- rev(brewer.pal(9, "RdBu"))
PAL_PIYG_REV     <- rev(brewer.pal(11, "PiYG"))

# Exact physical-inch lossless exporter (PDF + SVG + 300-DPI PNG)
save_panel_outputs <- function(plot_obj = NULL, draw_fn = NULL, fig_id, panel_id, width_in, height_in) {
  out_dir <- file.path(PAPER_ROOT, "runs", "panels", fig_id)
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  stem <- file.path(out_dir, sprintf("%s_%s", fig_id, panel_id))

  pdf_path <- paste0(stem, ".pdf")
  svg_path <- paste0(stem, ".svg")
  png_path <- paste0(stem, ".png")

  if (!is.null(draw_fn)) {
    grDevices::cairo_pdf(pdf_path, width = width_in, height = height_in, family = "sans")
    draw_fn()
    grDevices::dev.off()

    svglite::svglite(svg_path, width = width_in, height = height_in, system_fonts = list(sans = "Arial"))
    draw_fn()
    grDevices::dev.off()

    ragg::agg_png(png_path, width = width_in, height = height_in, units = "in", res = 300, background = "white")
    draw_fn()
    grDevices::dev.off()
  } else {
    grDevices::cairo_pdf(pdf_path, width = width_in, height = height_in, family = "sans")
    print(plot_obj)
    grDevices::dev.off()

    svglite::svglite(svg_path, width = width_in, height = height_in, system_fonts = list(sans = "Arial"))
    print(plot_obj)
    grDevices::dev.off()

    ragg::agg_png(png_path, width = width_in, height = height_in, units = "in", res = 300, background = "white")
    print(plot_obj)
    grDevices::dev.off()
  }
  invisible(list(pdf = pdf_path, svg = svg_path, png = png_path))
}

# Shared pure helper: corner L-shaped short arrow axes (tidydr fallback-safe)
add_corner_l_axes <- function(p, x_range, y_range, xlab = "UMAP_1", ylab = "UMAP_2",
                              frac = 0.22, text_size = 2.8, lwd = 0.65) {
  dx <- diff(x_range); dy <- diff(y_range)
  x0 <- x_range[1] - 0.04 * dx
  y0 <- y_range[1] - 0.04 * dy
  x1 <- x0 + frac * dx
  y1 <- y0 + frac * dy
  seg_df <- data.frame(x = c(x0, x0), y = c(y0, y0), xend = c(x1, x0), yend = c(y0, y1))
  p +
    geom_segment(
      data = seg_df,
      aes(x = x, y = y, xend = xend, yend = yend),
      inherit.aes = FALSE,
      colour = "#111111", linewidth = lwd,
      arrow = arrow(length = unit(0.11, "cm"), type = "closed")
    ) +
    annotate("text", x = x0 + 0.04 * dx, y = y0 - 0.045 * dy, label = xlab,
             size = text_size, colour = "#111111", hjust = 0, vjust = 1) +
    annotate("text", x = x0 - 0.045 * dx, y = y0 + 0.04 * dy, label = ylab,
             size = text_size, colour = "#111111", hjust = 0, vjust = 0, angle = 90) +
    coord_cartesian(
      xlim = c(x0 - 0.09 * dx, x_range[2] + 0.03 * dx),
      ylim = c(y0 - 0.10 * dy, y_range[2] + 0.03 * dy),
      clip = "off"
    )
}

# Shared pure helper: split Normal vs Tumor UMAP (Fig 2A / 4A / 5A)
build_split_condition_umap <- function(srt, reduction, pal, cluster_order,
                                       legend_ncol = 2, show_l_axes = FALSE,
                                       axis_prefix = "UMAP2D", pt_size = 0.38,
                                       title_size = 10.5, legend_size = 8.0) {
  emb <- as.data.frame(Seurat::Embeddings(srt, reduction))
  colnames(emb)[1:2] <- c("u1", "u2")
  meta <- srt@meta.data[rownames(emb), , drop = FALSE]
  emb$paper_label <- factor(to_paper_label(meta$subclusters), levels = cluster_order)
  emb$cluster_num <- as.integer(emb$paper_label)
  emb$Tissue <- as.character(meta$Tissue)

  xr <- range(emb$u1, na.rm = TRUE)
  yr <- range(emb$u2, na.rm = TRUE)

  make_half <- function(cond_val, title_txt, add_axes = FALSE) {
    fg <- emb %>% filter(Tissue == cond_val)
    cents <- fg %>% group_by(paper_label, cluster_num) %>%
      summarise(u1 = median(u1), u2 = median(u2), n = n(), .groups = "drop") %>%
      filter(n >= 5)
    p <- ggplot() +
      geom_point(data = emb, aes(u1, u2), colour = "#DCDCDC", size = max(pt_size * 1.9, 0.80), alpha = 0.78, stroke = 0) +
      geom_point(data = fg, aes(u1, u2, colour = paper_label), size = max(pt_size * 2.2, 0.90), alpha = 0.92, stroke = 0) +
      geom_text(data = cents, aes(u1, u2, label = cluster_num), size = 2.6, fontface = "bold", colour = "#222222") +
      scale_colour_manual(values = pal, drop = FALSE, name = "subclusters:") +
      labs(title = title_txt) +
      theme_void(base_size = 10) +
      theme(
        plot.title = element_text(hjust = 0.5, size = title_size, face = "plain", colour = "#111111", margin = margin(b = 2)),
        legend.position = "none",
        plot.margin = margin(2, 2, 2, 2)
      )
    if (add_axes) {
      p <- add_corner_l_axes(p, xr, yr, paste0(axis_prefix, "_1"), paste0(axis_prefix, "_2"),
                             frac = 0.24, text_size = 2.5, lwd = 0.55)
    } else {
      p <- p + coord_cartesian(xlim = xr + c(-0.04, 0.04) * diff(xr),
                               ylim = yr + c(-0.04, 0.04) * diff(yr), clip = "off")
    }
    p
  }

  p1 <- make_half("Normal", "Adjacent normal tissue", add_axes = show_l_axes)
  p2 <- make_half("Tumor", "Tumor", add_axes = FALSE)

  # Bulletproof direct-ggplot compact multi-column legend (immune to cowplot::get_legend ggplot2 3.5+ issues)
  n_cl <- length(cluster_order)
  n_per_col <- ceiling(n_cl / legend_ncol)
  leg_df <- data.frame(
    paper_label = cluster_order,
    col_hex = unname(pal[cluster_order]),
    col_idx = (seq_len(n_cl) - 1L) %/% n_per_col,
    row_idx = n_per_col - ((seq_len(n_cl) - 1L) %% n_per_col),
    stringsAsFactors = FALSE
  )
  p_leg <- ggplot(leg_df, aes(x = col_idx, y = row_idx)) +
    geom_point(aes(colour = col_hex), size = 2.6, shape = 16) +
    scale_colour_identity() +
    geom_text(aes(x = col_idx + 0.09, label = paper_label),
              hjust = 0, size = legend_size / 2.845, colour = "#111111") +
    annotate("text", x = -0.02, y = n_per_col + 0.85, label = "subclusters:",
             hjust = 0, size = (legend_size + 0.6) / 2.845, fontface = "bold", colour = "#111111") +
    coord_cartesian(xlim = c(-0.08, legend_ncol - 0.05), ylim = c(0.4, n_per_col + 1.25), clip = "off") +
    theme_void() +
    theme(plot.margin = margin(2, 4, 2, 6))
  top_row <- cowplot::plot_grid(p1, p2, ncol = 2, rel_widths = c(1, 1))
  cowplot::plot_grid(top_row, p_leg, ncol = 1, rel_heights = c(0.64, 0.36))
}

# Shared pure helper: 3-block composite Cox + 5-Subtype Ro/e + 3-Tissue Ro/e (Fig 2C / 4C / 5C)
draw_cox_roe_composite <- function(lineage_key, col_order, roe_sub_file, roe_tis_file,
                                   inhouse_file, tcga_cox_file, cell_fs = 7.4, label_fs = 8.2) {
  suppressPackageStartupMessages({
    library(ComplexHeatmap)
    library(circlize)
  })
  tcga <- read.delim(tcga_cox_file, check.names = FALSE)
  inh  <- read.delim(inhouse_file, check.names = FALSE)
  rsub <- read.delim(roe_sub_file, check.names = FALSE)
  rtis <- read.delim(roe_tis_file, check.names = FALSE)

  rsub$pl <- to_paper_label(rsub$cluster)
  rtis$pl <- to_paper_label(rtis$cluster)

  # Block 1: Cox Risk/Protective/NA (PH-violated or missing)
  cox_mat <- matrix("NA", nrow = 2, ncol = length(col_order),
                    dimnames = list(c("TCGA cohort", "Inhouse cohort"), col_order))
  cox_star <- matrix("", nrow = 2, ncol = length(col_order), dimnames = dimnames(cox_mat))

  for (cl in col_order) {
    tr <- tcga[tcga$celltype == cl, , drop = FALSE]
    if (nrow(tr) == 1) {
      elig <- isTRUE(as.logical(tr$constant_hr_eligible[1]))
      hr   <- suppressWarnings(as.numeric(tr$HR[1]))
      pv   <- suppressWarnings(as.numeric(tr$p_value[1]))
      if (!elig || is.na(hr)) {
        cox_mat["TCGA cohort", cl] <- "PH_NA"
      } else {
        cox_mat["TCGA cohort", cl] <- ifelse(hr >= 1, "Risk factor", "Protective factor")
        if (!is.na(pv) && pv < 0.01) cox_star["TCGA cohort", cl] <- "**"
        else if (!is.na(pv) && pv < 0.05) cox_star["TCGA cohort", cl] <- "*"
      }
    }
    ir <- inh[inh$variable == cl, , drop = FALSE]
    if (nrow(ir) == 1) {
      hr <- suppressWarnings(as.numeric(ir$HR[1]))
      pv <- suppressWarnings(as.numeric(ir$p.value[1]))
      if (!is.na(hr)) {
        cox_mat["Inhouse cohort", cl] <- ifelse(hr >= 1, "Risk factor", "Protective factor")
        if (!is.na(pv) && pv < 0.01) cox_star["Inhouse cohort", cl] <- "**"
        else if (!is.na(pv) && pv < 0.05) cox_star["Inhouse cohort", cl] <- "*"
      }
    }
  }

  # Block 2: 5 Subtype Ro/e
  sub_rows <- c("Normal", "Luminal_A", "Luminal_B", "HER2", "TNBC")
  mat_sub <- matrix(NA_real_, nrow = length(sub_rows), ncol = length(col_order),
                    dimnames = list(sub_rows, col_order))
  for (i in seq_len(nrow(rsub))) {
    g <- as.character(rsub$group[i]); cl <- rsub$pl[i]
    if (g %in% sub_rows && cl %in% col_order) mat_sub[g, cl] <- as.numeric(rsub$roe[i])
  }

  # Block 3: 3 Tissue Ro/e
  tis_rows <- c("Normal", "Tumor", "Lymphnode")
  mat_tis <- matrix(NA_real_, nrow = length(tis_rows), ncol = length(col_order),
                    dimnames = list(tis_rows, col_order))
  for (i in seq_len(nrow(rtis))) {
    g <- as.character(rtis$group[i]); cl <- rtis$pl[i]
    if (g %in% tis_rows && cl %in% col_order) mat_tis[g, cl] <- as.numeric(rtis$roe[i])
  }

  cox_cols <- c("Risk factor" = "#B83227", "Protective factor" = "#4C72B0",
                "PH_NA" = "#BDBDBD", "NA" = "#D9D9D9")
  col_sub <- circlize::colorRamp2(c(0, 0.5, 1.0, 1.5, 2.0),
                                  c("#FFFDF8", "#FEE8C8", "#FDBB84", "#F08A24", "#C84B08"))
  col_tis <- circlize::colorRamp2(c(0, 0.5, 1.0, 1.5, 2.0),
                                  c("#FCFBFD", "#E7E1EF", "#C994C7", "#984EA3", "#5E1F82"))

  ht1 <- Heatmap(
    cox_mat, name = "cox_status", col = cox_cols,
    cluster_rows = FALSE, cluster_columns = FALSE,
    show_column_names = FALSE, show_row_names = TRUE,
    row_names_side = "right",
    row_names_gp = gpar(fontsize = label_fs, col = "#111111"),
    rect_gp = gpar(col = "white", lwd = 1.0),
    border = "#111111", border_gp = gpar(lwd = 1.1),
    height = unit(0.46, "in"),
    show_heatmap_legend = FALSE,
    cell_fun = function(j, i, x, y, w, h, fill) {
      if (cox_mat[i, j] == "PH_NA") {
        grid.segments(x - w * 0.42, y - h * 0.42, x + w * 0.42, y + h * 0.42,
                      gp = gpar(col = "#555555", lwd = 0.8))
      }
      st <- cox_star[i, j]
      if (nzchar(st)) {
        grid.text(st, x, y - unit(0.4, "pt"), gp = gpar(fontsize = cell_fs + 1.8, fontface = "bold", col = "#111111"))
      }
    }
  )

  ht2 <- Heatmap(
    mat_sub, name = "roe_sub", col = col_sub,
    cluster_rows = FALSE, cluster_columns = FALSE,
    show_column_names = FALSE, show_row_names = TRUE,
    row_names_side = "right",
    row_names_gp = gpar(fontsize = label_fs, col = "#111111"),
    rect_gp = gpar(col = "white", lwd = 0.9),
    border = "#111111", border_gp = gpar(lwd = 1.1),
    height = unit(1.15, "in"),
    show_heatmap_legend = FALSE,
    cell_fun = function(j, i, x, y, w, h, fill) {
      val <- mat_sub[i, j]
      if (!is.na(val)) {
        txt_col <- if (val >= 1.85) "#FFFFFF" else "#111111"
        grid.text(sprintf("%.1f", val), x, y, gp = gpar(fontsize = cell_fs, col = txt_col))
      }
    }
  )

  ht3 <- Heatmap(
    mat_tis, name = "roe_tis", col = col_tis,
    cluster_rows = FALSE, cluster_columns = FALSE,
    show_column_names = TRUE, show_row_names = TRUE,
    row_names_side = "right", column_names_side = "bottom",
    column_names_rot = 90,
    row_names_gp = gpar(fontsize = label_fs, col = "#111111"),
    column_names_gp = gpar(fontsize = label_fs - 0.3, col = "#111111"),
    rect_gp = gpar(col = "white", lwd = 0.9),
    border = "#111111", border_gp = gpar(lwd = 1.1),
    height = unit(0.69, "in"),
    show_heatmap_legend = FALSE,
    cell_fun = function(j, i, x, y, w, h, fill) {
      val <- mat_tis[i, j]
      if (!is.na(val)) {
        txt_col <- if (val >= 1.75) "#FFFFFF" else "#111111"
        grid.text(sprintf("%.1f", val), x, y, gp = gpar(fontsize = cell_fs, col = txt_col))
      }
    }
  )

  # Compact right legends
  lg_cox <- Legend(
    labels = c("Risk factor", "Protective factor"),
    legend_gp = gpar(fill = c("#B83227", "#4C72B0")),
    labels_gp = gpar(fontsize = label_fs - 0.8, col = "#111111"),
    grid_height = unit(3.2, "mm"), grid_width = unit(3.2, "mm"),
    border = NA
  )
  lg_sub <- Legend(
    title = "Ro/e", col_fun = col_sub, at = c(0, 0.5, 1, 1.5, 2),
    title_gp = gpar(fontsize = label_fs - 0.6, fontface = "bold", col = "#111111"),
    labels_gp = gpar(fontsize = label_fs - 1.0, col = "#111111"),
    legend_height = unit(18, "mm"), grid_width = unit(3.0, "mm")
  )
  lg_tis <- Legend(
    title = "Ro/e", col_fun = col_tis, at = c(0, 0.5, 1, 1.5, 2),
    title_gp = gpar(fontsize = label_fs - 0.6, fontface = "bold", col = "#111111"),
    labels_gp = gpar(fontsize = label_fs - 1.0, col = "#111111"),
    legend_height = unit(18, "mm"), grid_width = unit(3.0, "mm")
  )
  lg_roe_pair <- packLegend(lg_sub, lg_tis, direction = "horizontal", gap = unit(2.5, "mm"))

  ht_list <- ht1 %v% ht2 %v% ht3
  draw(
    ht_list,
    ht_gap = unit(1.8, "mm"),
    padding = unit(c(2, 2, 2, 2), "mm"),
    annotation_legend_list = list(lg_cox, lg_roe_pair),
    annotation_legend_side = "right",
    merge_legend = FALSE
  )
}

# Shared pure helper: PROGENy heatmap (Fig 2E / 4E / 5E)
draw_progeny_heatmap <- function(progeny_tsv, label_fs = 7.6) {
  suppressPackageStartupMessages({ library(ComplexHeatmap); library(circlize) })
  df <- read.delim(progeny_tsv, check.names = FALSE)
  rn <- to_paper_label(df$subcluster)
  mat <- as.matrix(df[, setdiff(colnames(df), "subcluster"), drop = FALSE])
  rownames(mat) <- rn
  mat_t <- t(mat) # pathways x subclusters
  # Column-wise / row-wise z-scale clamped to [-2, 2] matching author pheatmap
  mat_z <- t(scale(t(mat_t)))
  mat_z[mat_z > 2] <- 2
  mat_z[mat_z < -2] <- -2
  mat_z[is.na(mat_z)] <- 0

  col_fun <- circlize::colorRamp2(c(-2, -1, 0, 1, 2), c("#2B3B8F", "#8DA0CB", "#FFFFFF", "#F4A582", "#C62828"))
  ht <- Heatmap(
    mat_z, name = "Z-scale", col = col_fun,
    cluster_rows = TRUE, cluster_columns = TRUE,
    show_row_dend = FALSE, show_column_dend = FALSE,
    row_names_side = "right", column_names_side = "bottom",
    column_names_rot = 90,
    row_names_gp = gpar(fontsize = label_fs, col = "#111111"),
    column_names_gp = gpar(fontsize = label_fs - 0.3, col = "#111111"),
    rect_gp = gpar(col = "white", lwd = 0.8),
    heatmap_legend_param = list(
      title = "Z-scale",
      at = c(-2, -1, 0, 1, 2),
      labels = fmt_minus(c("-2", "-1", "0", "1", "2")),
      title_gp = gpar(fontsize = label_fs, fontface = "bold", col = "#111111"),
      labels_gp = gpar(fontsize = label_fs - 0.6, col = "#111111"),
      legend_height = unit(18, "mm"),
      grid_width = unit(3.0, "mm")
    )
  )
  draw(ht, padding = unit(c(2, 2, 2, 2), "mm"), heatmap_legend_side = "right")
}

# Shared pure helper: CellChat PRGn outlined bubble plot with 1:1 bottom-left side-by-side vertical legends (Iron Law 8B 4D)
# Supports leg_order = "prob_left" (Fig 2K/5J/6C/SFig 6D) and "cbar_left" (Fig 6F), plus plotmath y_labels.
build_cellchat_bubble <- function(df, x_col = "interaction_name", y_col = "pair_label",
                                  x_levels = NULL, y_levels = NULL,
                                  highlight_y = character(0),
                                  y_labels = NULL,
                                  y_fs = 8.4, x_fs = 8.2, leg_fs = 7.4,
                                  size_range = c(1.6, 5.2),
                                  prob_breaks = NULL,
                                  leg_order = "prob_left",
                                  leg_box = c(0.01, 0.01, 0.42, 0.20),
                                  bottom_pad_pt = 6,
                                  legend_pos = "bottom_left") {
  d <- df %>% filter(!is.na(prob) & prob > 0)
  if (!is.null(x_levels)) d[[x_col]] <- factor(d[[x_col]], levels = x_levels)
  if (!is.null(y_levels)) d[[y_col]] <- factor(d[[y_col]], levels = y_levels)

  y_cols <- if (length(highlight_y) > 0) {
    lv <- levels(factor(d[[y_col]]))
    ifelse(lv %in% highlight_y, "#C62828", "#111111")
  } else {
    "#111111"
  }

  prng <- range(d$prob, na.rm = TRUE)
  if (is.null(prob_breaks)) {
    brks <- pretty(prng, n = 3)
    brks <- brks[brks > 0 & brks >= prng[1] * 0.75 & brks <= prng[2] * 1.15]
    if (length(brks) < 3) brks <- round(seq(prng[1], prng[2], length.out = 3), 2)
    if (length(brks) > 4) brks <- brks[seq(1, length(brks), length.out = 3)]
  } else {
    brks <- prob_breaks
  }
  lim_lo <- min(prng[1], min(brks))
  lim_hi <- max(prng[2], max(brks))

  p_main <- ggplot(d, aes(x = .data[[x_col]], y = .data[[y_col]])) +
    geom_point(aes(size = prob, fill = prob), shape = 21, colour = "#111111", stroke = 0.55) +
    scale_fill_gradientn(colours = PAL_PRGN_REV, limits = c(lim_lo, lim_hi), oob = scales::squish) +
    scale_size_continuous(range = size_range, limits = c(lim_lo, lim_hi)) +
    theme_bw(base_size = 9.5) +
    theme(
      panel.border = element_rect(colour = "#111111", fill = NA, linewidth = 0.7),
      panel.grid.major = element_line(colour = "#EAEAEA", linewidth = 0.35),
      panel.grid.minor = element_blank(),
      axis.title = element_blank(),
      axis.text.x = element_text(angle = 90, hjust = 1, vjust = 0.5, size = x_fs, colour = "#111111"),
      axis.text.y = element_text(size = y_fs, colour = y_cols),
      axis.ticks = element_line(colour = "#111111", linewidth = 0.45),
      legend.position = "none",
      plot.margin = margin(4, 6, bottom_pad_pt, 4)
    )
  if (!is.null(y_labels)) {
    p_main <- p_main + scale_y_discrete(labels = y_labels)
  }

  # Left/Right mini legend 1: vertical 'prob' circle size stack — strictly identical scale_size_continuous, shape=21 & stroke=0.55 as data panel!
  n_b <- length(brks)
  df_sz <- data.frame(
    y = seq(n_b, 1, by = -1),
    prob_val = brks,
    lbl = sprintf("%.2f", brks),
    stringsAsFactors = FALSE
  )
  p_prob <- ggplot(df_sz, aes(x = 0.55, y = y)) +
    geom_point(aes(size = prob_val), shape = 21, fill = "#111111", colour = "#111111", stroke = 0.55) +
    scale_size_continuous(range = size_range, limits = c(lim_lo, lim_hi), guide = "none") +
    geom_text(aes(x = 1.25, label = lbl), hjust = 0, size = (leg_fs - 0.5) / 2.845, colour = "#111111") +
    annotate("text", x = 0.15, y = n_b + 0.85, label = "prob", hjust = 0, vjust = 0,
             size = leg_fs / 2.845, colour = "#111111") +
    coord_cartesian(xlim = c(0.05, 3.2), ylim = c(0.35, n_b + 1.55), clip = "off") +
    theme_void() +
    theme(plot.margin = margin(2, 2, 2, 2))

  # Hard runtime assertion: exact data-scale == legend-scale parity (max_abs_diff < 1e-6, identical shape=21 & stroke=0.55)
  gb_main <- ggplot2::ggplot_build(p_main)
  gb_prob <- ggplot2::ggplot_build(p_prob)
  main_sz_mapped <- gb_main$plot$scales$get_scales("size")$map(brks)
  leg_sz_mapped  <- gb_prob$data[[1]]$size
  stopifnot(
    all(abs(main_sz_mapped - leg_sz_mapped) < 1e-6),
    all(gb_main$data[[1]]$shape == 21),
    all(gb_prob$data[[1]]$shape == 21),
    all(abs(gb_main$data[[1]]$stroke - 0.55) < 1e-9),
    all(abs(gb_prob$data[[1]]$stroke - 0.55) < 1e-9)
  )

  # Left/Right mini legend 2: sleek slim vertical 'Communication\nProbability' PRGn colorbar (aspect ~ 5.5:1!)
  df_cb <- data.frame(x = 0.70, y = seq(lim_lo, lim_hi, length.out = 80))
  tk_df <- data.frame(y = brks, lbl = sprintf("%.2f", brks))
  y_span <- max(lim_hi - lim_lo, 1e-4)
  p_cbar <- ggplot(df_cb, aes(x = x, y = y, fill = y)) +
    geom_tile(width = 0.52) +
    scale_fill_gradientn(colours = PAL_PRGN_REV, limits = c(lim_lo, lim_hi)) +
    geom_text(data = tk_df, aes(x = 1.15, y = y, label = lbl), inherit.aes = FALSE,
              hjust = 0, size = (leg_fs - 0.6) / 2.845, colour = "#111111") +
    annotate("text", x = 0.35, y = lim_hi + 0.10 * y_span, label = "Communication\nProbability",
             hjust = 0, vjust = 0, lineheight = 0.90, size = (leg_fs - 0.5) / 2.845, colour = "#111111") +
    coord_cartesian(xlim = c(0.25, 3.6), ylim = c(lim_lo - 0.06 * y_span, lim_hi + 0.42 * y_span), clip = "off") +
    theme_void() +
    theme(legend.position = "none", plot.margin = margin(2, 2, 2, 2))

  if (identical(leg_order, "cbar_left")) {
    p_leg <- cowplot::plot_grid(p_cbar, p_prob, ncol = 2, rel_widths = c(0.54, 0.46))
  } else {
    p_leg <- cowplot::plot_grid(p_prob, p_cbar, ncol = 2, rel_widths = c(0.46, 0.54))
  }

  cowplot::ggdraw(p_main) +
    cowplot::draw_plot(p_leg, x = leg_box[1], y = leg_box[2], width = leg_box[3], height = leg_box[4])
}

# Shared pure helper: scMetabolism AUCell + limma horizontal lollipop chart (Fig 4K / 5K / SFig 2E)
build_metabolism_lollipop <- function(limma_tsv, pal, title_txt, top_n_per_cluster = 3,
                                      max_pathways = 20, path_fs = 8.0, leg_fs = 7.4,
                                      wrap_width = 28, line_h = 0.85, chart_rel_h = 0.79,
                                      max_chars = 80) {
  df <- read.delim(limma_tsv, check.names = FALSE)
  df$celltype <- to_paper_label(df$subcluster)
  df <- df %>% filter(logFC > 0, adj.P.Val < 0.05) %>%
    mutate(neg_log_p = pmin(-log(pmax(P.Value, 1e-300)), 750))

  top_pw <- df %>%
    group_by(celltype) %>%
    slice_max(order_by = neg_log_p, n = top_n_per_cluster, with_ties = FALSE) %>%
    ungroup() %>%
    distinct(KEGGID) %>%
    pull(KEGGID)

  sub <- df %>% filter(KEGGID %in% top_pw)
  pw_ord <- sub %>% group_by(KEGGID) %>%
    summarise(mx = max(neg_log_p), .groups = "drop") %>%
    arrange(desc(mx)) %>%
    slice_head(n = max_pathways) %>%
    arrange(mx) %>%
    pull(KEGGID)

  fmt_pw <- function(x) {
    s <- stringr::str_trunc(as.character(x), width = max_chars)
    stringr::str_wrap(s, width = wrap_width)
  }

  sub <- sub %>% filter(KEGGID %in% pw_ord) %>%
    mutate(
      KEGG_wrap = fmt_pw(KEGGID),
      KEGG_wrap = factor(KEGG_wrap, levels = unique(fmt_pw(pw_ord))),
      celltype = factor(celltype, levels = names(pal))
    )

  seg_df <- sub %>% group_by(KEGG_wrap) %>%
    summarise(xmax = max(neg_log_p), .groups = "drop")

  p_chart <- ggplot() +
    geom_segment(data = seg_df, aes(x = 0, xend = xmax, y = KEGG_wrap, yend = KEGG_wrap),
                 colour = "#D6D6D6", linewidth = 2.4, lineend = "butt") +
    geom_point(data = sub, aes(x = neg_log_p, y = KEGG_wrap, colour = celltype, size = logFC), alpha = 0.90) +
    scale_colour_manual(values = pal, name = "celltype", drop = FALSE) +
    scale_size_continuous(name = "logFC", range = c(1.5, 4.4), breaks = scales::pretty_breaks(3)) +
    scale_x_continuous(expand = expansion(mult = c(0.03, 0.08))) +
    labs(title = title_txt, x = paste0(MINUS_SIGN, "Log (P value)"), y = NULL) +
    theme_bw(base_size = 9.2) +
    theme(
      plot.title = element_text(hjust = 0.5, size = 10.2, colour = "#111111", margin = margin(b = 4)),
      panel.border = element_rect(colour = "#888888", fill = NA, linewidth = 0.55),
      panel.grid.major.y = element_blank(),
      panel.grid.minor = element_blank(),
      panel.grid.major.x = element_line(colour = "#EBEBEB", linewidth = 0.35),
      axis.text.y = element_text(size = path_fs - 0.3, colour = "#111111", lineheight = line_h),
      axis.text.x = element_text(size = 8.2, colour = "#111111"),
      axis.title.x = element_text(size = 9.2, colour = "#111111", margin = margin(t = 3)),
      legend.position = "none",
      plot.margin = margin(4, 8, 3, 4)
    )

  # Bulletproof full-width bottom legend (logFC size left + 2-col celltype right, ZERO right-edge clipping!)
  fc_rng <- pretty(range(sub$logFC, na.rm = TRUE), n = 3)
  fc_rng <- fc_rng[fc_rng > 0]
  if (length(fc_rng) > 3) fc_rng <- fc_rng[1:3]
  df_sz <- data.frame(val = fc_rng, y = rev(seq_along(fc_rng)),
                      sz = scales::rescale(fc_rng, to = c(1.8, 4.4)))
  p_sz <- ggplot(df_sz, aes(x = 0.15, y = y)) +
    geom_point(aes(size = sz), colour = "#111111") +
    scale_size_identity() +
    geom_text(aes(x = 0.42, label = sprintf("%.2f", val)), hjust = 0, size = leg_fs / 2.845, colour = "#111111") +
    annotate("text", x = 0.05, y = length(fc_rng) + 0.85, label = "logFC", hjust = 0,
             fontface = "bold", size = (leg_fs + 0.5) / 2.845, colour = "#111111") +
    coord_cartesian(xlim = c(0, 1.0), ylim = c(0.3, length(fc_rng) + 1.25), clip = "off") +
    theme_void()

  ct_names <- names(pal)
  n_ct <- length(ct_names)
  n_per <- ceiling(n_ct / 2)
  df_ct <- data.frame(
    ct = ct_names, col_hex = unname(pal),
    cx = (seq_len(n_ct) - 1L) %/% n_per,
    ry = n_per - ((seq_len(n_ct) - 1L) %% n_per),
    stringsAsFactors = FALSE
  )
  p_ct <- ggplot(df_ct, aes(x = cx, y = ry)) +
    geom_point(aes(colour = col_hex), size = 2.4, shape = 16) +
    scale_colour_identity() +
    geom_text(aes(x = cx + 0.08, label = ct), hjust = 0, size = leg_fs / 2.845, colour = "#111111") +
    annotate("text", x = -0.02, y = n_per + 0.85, label = "celltype", hjust = 0,
             fontface = "bold", size = (leg_fs + 0.5) / 2.845, colour = "#111111") +
    coord_cartesian(xlim = c(-0.08, 2.05), ylim = c(0.3, n_per + 1.25), clip = "off") +
    theme_void()

  p_leg <- cowplot::plot_grid(p_sz, p_ct, ncol = 2, rel_widths = c(0.24, 0.76))
  cowplot::plot_grid(p_chart, p_leg, ncol = 1, rel_heights = c(chart_rel_h, 1 - chart_rel_h))
}


# ============================================================================
# Wave 2 Shared Visual Tokens & Pure Helpers (SFig 1-6, Iron Laws 1-7)
# ============================================================================

PAL_GSE <- c(
  "GSE246613"    = "#9ECAE1",
  "GSE148673"    = "#1F78B4",
  "GSE195861"    = "#A6D854",
  "GSE249361"    = "#33A02C",
  "in_house"     = "#FDBF6F",
  "E-MTAB-10607" = "#FF7F00",
  "GSE225600"    = "#FB9A99",
  "GSE139495"    = "#E31A1C",
  "GSE161529"    = "#CAB2D6",
  "GSE180286"    = "#6A3D9A",
  "GSE176078"    = "#E6E080"
)

PAL_TISSUE_PROP <- c("ANT" = "#1B9E77", "N" = "#1B9E77", "T" = "#D95F02", "LM" = "#7570B3")

p_to_star <- function(p) {
  ifelse(is.na(p), "ns",
         ifelse(p < 1e-4, "****",
                ifelse(p < 1e-3, "***",
                       ifelse(p < 0.01, "**",
                              ifelse(p < 0.05, "*", "ns")))))
}

# Native Seurat::DotPlot (L1/L2) styled to 400-DPI original SFig 1B / 2B / 4B / 5B
build_native_seurat_dotplot <- function(srt, group_col, group_levels, genes,
                                        y_fs = 8.4, x_fs = 7.4, leg_fs = 8.0,
                                        dot_scale = 5.2, pct_title = "Percent",
                                        exp_title = "Ave Exp") {
  present <- genes[genes %in% rownames(srt)]
  if (length(present) == 0) stop("No requested marker genes found in Seurat object!")
  srt@meta.data$.plot_group <- factor(unname(as.character(srt@meta.data[[group_col]])), levels = group_levels)
  Seurat::Idents(srt) <- ".plot_group"

  p <- Seurat::DotPlot(
    srt,
    features = present,
    cols = c("#3B427E", "#E31A1C"),
    dot.scale = dot_scale,
    scale = TRUE
  ) +
    scale_colour_gradientn(
      colours = c("#2C3570", "#7B7FA6", "#E8E8EE", "#F08A6C", "#D91E18"),
      name = exp_title,
      labels = fmt_minus
    ) +
    scale_size_continuous(
      name = pct_title,
      breaks = c(25, 50, 75),
      range = c(0.7, dot_scale)
    ) +
    labs(x = NULL, y = NULL) +
    theme_classic(base_size = 9.5) +
    theme(
      axis.line = element_line(colour = "#111111", linewidth = 0.6),
      axis.ticks = element_line(colour = "#111111", linewidth = 0.5),
      axis.text.x = element_text(angle = 90, hjust = 1, vjust = 0.5, size = x_fs, colour = "#111111"),
      axis.text.y = element_text(size = y_fs, colour = "#111111"),
      legend.title = element_text(size = leg_fs, colour = "#111111"),
      legend.text = element_text(size = leg_fs - 0.6, colour = "#111111"),
      legend.key.height = unit(0.32, "cm"),
      legend.key.width = unit(0.30, "cm"),
      legend.margin = margin(2, 2, 2, 2),
      plot.margin = margin(4, 6, 4, 4)
    ) +
    guides(
      size = guide_legend(order = 1, override.aes = list(colour = "#111111")),
      colour = guide_colorbar(order = 2, barwidth = unit(0.32, "cm"), barheight = unit(1.8, "cm"))
    )
  p
}

# Shared SFig 2A / 4A / 5A composite: GSE UMAP + Ratio stacked bar + Patient proportion boxplot + same-source BH stars
build_gse_umap_plus_prop_panel <- function(srt, reduction, axis_prefix,
                                           cluster_order, prop_tsv, stats_tsv,
                                           x_prop_label, normal_label = "ANT",
                                           pt_size = 0.50, y_fs = 6.8, leg_fs = 6.8) {
  emb <- as.data.frame(Seurat::Embeddings(srt, reduction))
  colnames(emb)[1:2] <- c("u1", "u2")
  meta <- srt@meta.data[rownames(emb), , drop = FALSE]
  emb$GSE_number <- as.character(meta$GSE_number)
  emb$paper_label <- factor(unname(to_paper_label(meta$subclusters)), levels = cluster_order)
  emb$num_id <- as.integer(emb$paper_label)
  present_gse <- intersect(names(PAL_GSE), unique(emb$GSE_number))
  emb$GSE_number <- factor(emb$GSE_number, levels = present_gse)

  cents <- emb %>% group_by(paper_label, num_id) %>%
    summarise(u1 = median(u1), u2 = median(u2), .groups = "drop")
  xr <- range(emb$u1, na.rm = TRUE); yr <- range(emb$u2, na.rm = TRUE)

  p_umap <- ggplot(emb, aes(u1, u2, colour = GSE_number)) +
    geom_point(size = pt_size, alpha = 0.78, stroke = 0) +
    geom_text(data = cents, aes(label = num_id), colour = "#111111", size = 2.5, fontface = "bold", show.legend = FALSE) +
    scale_colour_manual(values = PAL_GSE[present_gse], drop = FALSE) +
    theme_void() +
    theme(legend.position = "none", plot.margin = margin(8, 2, 2, 6))
  p_umap <- add_corner_l_axes(p_umap, xr, yr, paste0(axis_prefix, "_1"), paste0(axis_prefix, "_2"),
                              frac = 0.24, text_size = 1.95, lwd = 0.5)

  # Direct compact 2-col GSE legend
  n_g <- length(present_gse)
  n_per <- ceiling(n_g / 2)
  leg_df <- data.frame(
    gse = present_gse, col_hex = unname(PAL_GSE[present_gse]),
    cx = (seq_len(n_g) - 1L) %/% n_per,
    ry = n_per - ((seq_len(n_g) - 1L) %% n_per),
    stringsAsFactors = FALSE
  )
  p_gleg <- ggplot(leg_df, aes(x = cx, y = ry)) +
    geom_point(aes(colour = col_hex), size = 2.1, shape = 16) +
    scale_colour_identity() +
    geom_text(aes(x = cx + 0.11, label = gse), hjust = 0, size = leg_fs / 2.845, colour = "#111111") +
    annotate("text", x = -0.02, y = n_per + 0.85, label = "GSE_number:", hjust = 0,
             fontface = "bold", size = (leg_fs + 0.4) / 2.845, colour = "#111111") +
    coord_cartesian(xlim = c(-0.08, 2.15), ylim = c(0.3, n_per + 1.25), clip = "off") +
    theme_void() + theme(plot.margin = margin(1, 2, 2, 4))

  p_left <- cowplot::plot_grid(p_umap, p_gleg, ncol = 1, rel_heights = c(0.70, 0.30))

  # Right: Same-source patient proportions & stats
  prop_df <- read.delim(prop_tsv, check.names = FALSE)
  stat_df <- read.delim(stats_tsv, check.names = FALSE)

  prop_df$paper_label <- factor(unname(to_paper_label(prop_df$subcluster)), levels = cluster_order)
  prop_df$Tissue_grp <- factor(
    ifelse(prop_df$Tissue == "Normal", normal_label,
           ifelse(prop_df$Tissue == "Tumor", "T", "LM")),
    levels = c(normal_label, "T", "LM")
  )

  # Ratio stacked bar (mean tissue proportion per subcluster normalized to 100%)
  rat_df <- prop_df %>%
    group_by(paper_label, Tissue_grp) %>%
    summarise(tot_cnt = sum(count, na.rm = TRUE), .groups = "drop") %>%
    group_by(paper_label) %>%
    mutate(frac = tot_cnt / sum(tot_cnt)) %>%
    ungroup()

  p_rat <- ggplot(rat_df, aes(x = frac, y = paper_label, fill = Tissue_grp)) +
    geom_col(width = 0.68, position = position_stack(reverse = TRUE)) +
    scale_fill_manual(values = PAL_TISSUE_PROP[c(normal_label, "T", "LM")]) +
    scale_x_continuous(breaks = c(0, 0.5, 1), labels = c("0%", "50%", "100%"), expand = c(0.06, 0)) +
    labs(x = "Ratio", y = NULL) +
    theme_bw(base_size = 7.5) +
    theme(
      panel.border = element_rect(colour = "#111111", fill = NA, linewidth = 0.5),
      panel.grid = element_blank(),
      axis.text.y = element_blank(),
      axis.ticks.y = element_blank(),
      axis.text.x = element_text(angle = 90, hjust = 1, vjust = 0.5, size = 6.0, colour = "#111111"),
      axis.title.x = element_text(size = 7.2, colour = "#111111", margin = margin(t = 2)),
      legend.position = "none",
      plot.margin = margin(2, 7, 2, 2)
    )

  # Patient-level boxplot + jitter + same-source KW BH stars
  kw_df <- stat_df %>%
    filter(comparison == "Normal_vs_Tumor_vs_Lymphnode") %>%
    mutate(
      paper_label = factor(unname(to_paper_label(subcluster)), levels = cluster_order),
      star = p_to_star(p_adj_BH)
    )

  xmax_prop <- max(prop_df$proportion, na.rm = TRUE)
  xmax_lim <- max(1.0, xmax_prop) * 1.18

  p_box <- ggplot(prop_df, aes(x = proportion, y = paper_label, colour = Tissue_grp)) +
    geom_boxplot(aes(fill = Tissue_grp), alpha = 0.18, outlier.shape = NA,
                 linewidth = 0.32, width = 0.68, position = position_dodge(width = 0.72)) +
    geom_point(size = 0.55, alpha = 0.78, position = position_jitterdodge(jitter.width = 0.14, dodge.width = 0.72)) +
    geom_text(data = kw_df, aes(x = xmax_lim * 0.96, y = paper_label, label = star),
              inherit.aes = FALSE, hjust = 1, size = 2.4, colour = "#111111") +
    scale_colour_manual(values = PAL_TISSUE_PROP[c(normal_label, "T", "LM")], name = NULL) +
    scale_fill_manual(values = PAL_TISSUE_PROP[c(normal_label, "T", "LM")], name = NULL) +
    scale_x_continuous(breaks = c(0, 0.25, 0.50, 0.75, 1.00), limits = c(0, xmax_lim), expand = c(0.05, 0)) +
    labs(x = x_prop_label, y = NULL) +
    theme_bw(base_size = 7.5) +
    theme(
      panel.border = element_rect(colour = "#111111", fill = NA, linewidth = 0.5),
      panel.grid = element_blank(),
      axis.text.y = element_blank(),
      axis.ticks.y = element_blank(),
      axis.text.x = element_text(angle = 90, hjust = 1, vjust = 0.5, size = 6.0, colour = "#111111"),
      axis.title.x = element_text(size = 7.2, colour = "#111111", margin = margin(t = 2)),
      legend.position = "none",
      plot.margin = margin(2, 4, 2, 7)
    )

  # Top compact Tissue legend (ANT / T / LM)
  t_df <- data.frame(
    lbl = c(normal_label, "T", "LM"),
    col_hex = unname(PAL_TISSUE_PROP[c(normal_label, "T", "LM")]),
    x = c(0.15, 0.48, 0.78),
    stringsAsFactors = FALSE
  )
  p_tleg <- ggplot(t_df, aes(x = x, y = 0.5)) +
    geom_point(aes(colour = col_hex), size = 2.2, shape = 15) +
    scale_colour_identity() +
    geom_text(aes(x = x + 0.055, label = lbl), hjust = 0, size = 2.5, colour = "#111111") +
    coord_cartesian(xlim = c(0, 1.05), ylim = c(0, 1), clip = "off") +
    theme_void()

  p_bars <- cowplot::plot_grid(p_rat, NULL, p_box, ncol = 3, rel_widths = c(0.30, 0.05, 0.65), align = "h", axis = "tb")
  p_right <- cowplot::plot_grid(p_tleg, p_bars, ncol = 1, rel_heights = c(0.08, 0.92))

  cowplot::plot_grid(p_left, p_right, ncol = 2, rel_widths = c(0.54, 0.46))
}

# Shared SFig 4D / 5C faceted horizontal KEGG ORA barplots (deep burgundy #8B1E3F)
build_kegg_ora_facets <- function(kegg_tsv, cluster_order, ncol_grid = 3, top_n = 5,
                                  bar_fill = "#8E1B42", title_fs = 8.4, text_fs = 7.0) {
  df <- read.delim(kegg_tsv, check.names = FALSE)
  df$paper_label <- unname(to_paper_label(df$cluster))
  df$neg_log10_padj <- -log10(pmax(as.numeric(df$p.adjust), 1e-300))

  plots <- lapply(cluster_order, function(cl) {
    sub <- df %>%
      filter(paper_label == cl) %>%
      arrange(p.adjust, desc(Count)) %>%
      distinct(Description, .keep_all = TRUE) %>%
      slice_head(n = top_n) %>%
      mutate(
        desc_short = make.unique(stringr::str_trunc(as.character(Description), width = 36)),
        desc_fac = factor(desc_short, levels = rev(desc_short))
      )
    if (nrow(sub) == 0) {
      return(ggplot() + annotate("text", x = 0.5, y = 0.5, label = "No significant KEGG", size = 2.6, colour = "#666666") +
               labs(title = cl) + theme_void() +
               theme(plot.title = element_text(hjust = 0.5, size = title_fs, colour = "#111111")))
    }
    xmax <- max(sub$neg_log10_padj, na.rm = TRUE) * 1.28
    ggplot(sub, aes(x = neg_log10_padj, y = desc_fac)) +
      geom_col(fill = bar_fill, width = 0.78) +
      geom_text(aes(label = Count), hjust = -0.22, size = (text_fs - 0.3) / 2.845, colour = "#111111") +
      scale_x_continuous(limits = c(0, xmax), expand = c(0, 0), breaks = scales::pretty_breaks(3)) +
      labs(title = cl, x = paste0(MINUS_SIGN, "log10(p.adjust)"), y = NULL) +
      theme_bw(base_size = 8.0) +
      theme(
        plot.title = element_text(hjust = 0.5, size = title_fs, colour = "#111111", margin = margin(b = 2)),
        panel.border = element_rect(colour = "#888888", fill = NA, linewidth = 0.45),
        panel.grid.major = element_line(colour = "#EBEBEB", linewidth = 0.3, linetype = "dashed"),
        panel.grid.minor = element_blank(),
        axis.text.y = element_text(size = text_fs, colour = "#111111"),
        axis.text.x = element_text(size = text_fs - 0.5, colour = "#111111"),
        axis.title.x = element_text(size = text_fs, colour = "#111111", margin = margin(t = 1)),
        plot.margin = margin(3, 10, 3, 3)
      )
  })
  cowplot::plot_grid(plotlist = plots, ncol = ncol_grid, align = "v", axis = "lr")
}


# Iron Law 8A helper: symmetric square viewport padding with strict coord_fixed(ratio = 1) (zero stretching!)
square_pad_coord <- function(sx, sy, pad_mult = 1.06) {
  xr <- range(sx, na.rm = TRUE)
  yr <- range(sy, na.rm = TRUE)
  mx_span <- max(diff(xr), diff(yr), 1e-6) * pad_mult
  cx_m <- mean(xr); cy_m <- mean(yr)
  coord_fixed(
    ratio = 1,
    xlim = cx_m + c(-0.5, 0.5) * mx_span,
    ylim = cy_m + c(-0.5, 0.5) * mx_span,
    expand = FALSE
  )
}
