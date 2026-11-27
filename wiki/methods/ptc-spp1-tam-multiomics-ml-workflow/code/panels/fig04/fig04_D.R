#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 4 Panel D (Atomic Panel Script · Round 2/2 MAJOR 4 Fix)
# Native Package: CellChat::netVisual_bubble(comparison=c(1,2), line.on=FALSE)
#                 ORIG Diverging Blue -> White -> Coral -> Crimson + Numeric Ticks
# Physical Size : 7.35 x 2.60 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) {
  dirname(dirname(dirname(normalizePath(.this_script))))
} else {
  "src"
}
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig04", "fig04_helpers.R"))

suppressPackageStartupMessages({
  library(CellChat)
  library(data.table)
  library(ggplot2)
  library(ggtext)
  library(grid)
})

cc_m   <- readRDS(file.path(DATA_DIR, "fig04", "fig04_cellchat_merged.rds"))
lr_ref <- data.table::fread(file.path(DATA_DIR, "fig04", "fig04_cellchat_lr_spp1_to_tm4sf1.tsv"), data.table = FALSE)

bub_res <- CellChat::netVisual_bubble(
  cc_m,
  sources.use = "SPP1+ TAM",
  targets.use = "TM4SF1+ Malig",
  comparison  = c(1, 2),
  line.on     = FALSE,
  return.data = TRUE
)
comm_df <- bub_res$communication
stopifnot(nrow(comm_df) == nrow(lr_ref), nrow(comm_df) == 31L, length(unique(comm_df$interaction_name_2)) == 25L)
k_cc  <- paste(as.character(comm_df$interaction_name_2), as.character(comm_df$dataset), sep = "||")
k_ref <- paste(as.character(lr_ref$interaction_name_2), as.character(lr_ref$ln_group), sep = "||")
im <- match(k_cc, k_ref)
stopifnot(!any(is.na(im)))
max_d <- max(abs(comm_df$prob.original - lr_ref$prob[im]))
stopifnot(max_d < 1e-12)
cat(sprintf("[VERIFY fig04_D] 31/31 records (25 unique L-R) prob.original match frozen TSV | max_abs_diff = %.3e\n", max_d))

p_raw <- CellChat::netVisual_bubble(
  cc_m,
  sources.use     = "SPP1+ TAM",
  targets.use     = "TM4SF1+ Malig",
  comparison      = c(1, 2),
  line.on         = FALSE,
  dot.size.min    = 1.9,
  dot.size.max    = 3.7,
  font.size       = 6.0,
  font.size.title = 7.8,
  angle.x         = 0
)

min_sym <- intToUtf8(0x2212L)
title_expr <- parse(text = 'bold("SPP1"^"+"*"TAM" %->% "TM4SF1"^"+"*"Malig")')
pr_rng <- range(comm_df$prob, na.rm = TRUE)
bks_d  <- round(seq(pr_rng[1], pr_rng[2], length.out = 3), 2)

# Flip horizontal + ORIG Fig 4D diverging blue -> sky -> light -> coral -> crimson + real numeric ticks!
p_D <- p_raw +
  ggplot2::coord_flip() +
  ggplot2::scale_x_discrete(labels = function(x) {
    ifelse(grepl("LN-", x, fixed = TRUE), paste0("Tumor(LN", min_sym, ")"), "Tumor(LN+)")
  }) +
  ggplot2::scale_y_discrete(labels = function(y) {
    ifelse(grepl("^SPP1", y), paste0("<b style='color:#A50F15'>", y, "</b>"), y)
  }) +
  ggplot2::scale_colour_gradientn(
    colors = c("#2166AC", "#92C5DE", "#E9ECEF", "#F46D43", "#B2182B"),
    limits = pr_rng,
    breaks = bks_d,
    labels = sprintf("%.2f", bks_d),
    name   = "Commun.\nProb."
  ) +
  ggplot2::labs(
    title = title_expr,
    x = NULL, y = NULL
  ) +
  ggplot2::guides(
    colour = ggplot2::guide_colorbar(
      title = "Commun.\nProb.",
      barwidth = grid::unit(0.22, "cm"), barheight = grid::unit(1.15, "cm"),
      frame.colour = TOKEN_BORDER_BLACK, frame.linewidth = 0.35
    ),
    size = "none"
  ) +
  ggplot2::theme(
    plot.title       = ggplot2::element_text(size = 8.0, face = "bold", colour = TOKEN_INK_PRIMARY, hjust = 0.01, margin = ggplot2::margin(b = 2)),
    panel.border     = ggplot2::element_rect(fill = NA, colour = "#222222", linewidth = 0.55),
    panel.grid.major = ggplot2::element_line(colour = "#ECEEEF", linewidth = 0.30),
    axis.text.x      = ggtext::element_markdown(angle = 90, hjust = 1, vjust = 0.5, size = 5.6, colour = TOKEN_INK_PRIMARY),
    axis.text.y      = ggplot2::element_text(size = 6.8, colour = TOKEN_INK_PRIMARY, face = "bold"),
    legend.position  = "right",
    legend.title     = ggplot2::element_text(size = 5.8, face = "bold", colour = TOKEN_INK_PRIMARY),
    legend.text      = ggplot2::element_text(size = 5.4, colour = TOKEN_INK_PRIMARY),
    plot.background  = ggplot2::element_rect(fill = "white", colour = NA),
    plot.margin      = ggplot2::margin(6, 4, 2, 10)
  )

export_panel_ggplot(p_D, "fig04", "D", width_in = 7.35, height_in = 2.60, dpi = 300L)
rm(list = ls()); gc()
