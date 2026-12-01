# Atomic Panel Script: Fig 3A — TCGA-BRCA (01A, n=1,081) BayesPrism Fib x TME Spearman correlation heatmap [Round 2]
# Native pkg: corrplot::corrplot (L1, Iron Law 1 & 5)

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

suppressPackageStartupMessages({
  library(corrplot)
})

frac <- read.delim(file.path(PAPER_ROOT, "data_small", "tables", "tcga_brca_bayesprism_fractions.tsv"),
                   check.names = FALSE)
ec_cols    <- intersect(EC_PAPER_ORDER, colnames(frac))
mural_cols <- intersect(MURAL_PAPER_ORDER, colnames(frac))
fib_cols   <- intersect(FIB_PAPER_ORDER, colnames(frac))

mat_df <- frac[, fib_cols, drop = FALSE]
mat_df$Cancer_cell       <- frac$Epi
mat_df$Endothelial_cell  <- rowSums(frac[, ec_cols, drop = FALSE], na.rm = TRUE)
mat_df$Mural_cell        <- rowSums(frac[, mural_cols, drop = FALSE], na.rm = TRUE)

tme_map <- c(
  "CD8T_Tex"        = "Exhausted_T",
  "CD8T_effector"   = "Cytotoxic_T",
  "CD4T_Treg"       = "Regulatory.T",
  "CD4T_Tfh"        = "CD4_Tfh",
  "CD4T_effector"   = "CD4_Effector_T",
  "Naive_T"         = "CD4_Naive_T",
  "T_Cycling"       = "Cycling_T",
  "NK"              = "NK",
  "NKT"             = "NKT",
  "B_Memory"        = "Memory.B",
  "B_Naive"         = "Naive.B",
  "B_Plasma"        = "Plasma.B",
  "DCs"             = "DCs",
  "Monocyte"        = "Monocyte",
  "Macrophage"      = "Macrophage",
  "M2_LAM1"         = "M2_LAM1_FABP5",
  "M2_LAM2"         = "M2_LAM2_APOE",
  "Myeloid_Cycling" = "Cycling_Myeloid"
)
for (nm in names(tme_map)) {
  src_c <- tme_map[[nm]]
  if (src_c %in% colnames(frac)) mat_df[[nm]] <- frac[[src_c]]
}

cor_mat <- stats::cor(as.matrix(mat_df), method = "spearman", use = "pairwise.complete.obs")
cor_mat[is.na(cor_mat)] <- 0

pal_corr <- colorRampPalette(c("#67001F", "#B2182B", "#D6604D", "#F4A582", "#F7F7F7",
                               "#92C5DE", "#4393C3", "#2166AC", "#053061"))(200)

draw_3a <- function() {
  par(mar = c(0.4, 3.6, 0.4, 6.2), xpd = TRUE)
  res <- corrplot::corrplot(
    cor_mat,
    method = "color",
    type = "full",
    order = "hclust",
    hclust.method = "ward.D2",
    addrect = 5,
    rect.col = "#111111",
    rect.lwd = 1.6,
    col = pal_corr,
    tl.pos = "n",
    cl.pos = "n",
    addgrid.col = NA,
    diag = TRUE,
    mar = c(0.3, 3.4, 0.3, 6.0)
  )
  # Crisp right-side row labels aligned to hclust order (zero overlap with heatmap!)
  ord_names <- rownames(res$corr)
  n_vars <- length(ord_names)
  usr <- par("usr")
  y_pos <- rev(seq_len(n_vars))
  x_edge <- n_vars + 0.55
  segments(x_edge, y_pos, x_edge + 1.1, y_pos, col = "#666666", lty = 3, lwd = 0.55)
  text(x_edge + 1.35, y_pos, labels = ord_names, adj = c(0, 0.5), cex = 0.46, col = "#111111")

  # Crisp left vertical colorbar (-1.0 to 1.0 with true minus signs, completely unclipped)
  x_left  <- 0.5 - 3.0
  x_right <- 0.5 - 1.5
  y_bot   <- 0.5
  y_top   <- n_vars + 0.5
  n_col   <- length(pal_corr)
  ys <- seq(y_bot, y_top, length.out = n_col + 1)
  for (k in seq_len(n_col)) {
    rect(x_left, ys[k], x_right, ys[k + 1], col = pal_corr[k], border = NA)
  }
  rect(x_left, y_bot, x_right, y_top, border = "#111111", lwd = 0.8)
  ticks <- seq(-1, 1, by = 0.2)
  ty <- y_bot + (ticks + 1) / 2 * (y_top - y_bot)
  segments(x_left - 0.5, ty, x_left, ty, col = "#111111", lwd = 0.65)
  text(x_left - 0.8, ty,
       labels = fmt_minus(sprintf("%.1f", ticks)),
       adj = c(1, 0.5), cex = 0.52, col = "#111111")
}

save_panel_outputs(draw_fn = draw_3a, fig_id = "fig03", panel_id = "A", width_in = 5.62, height_in = 3.70)
cat("[DONE] fig03_A (Round 2)\n")
