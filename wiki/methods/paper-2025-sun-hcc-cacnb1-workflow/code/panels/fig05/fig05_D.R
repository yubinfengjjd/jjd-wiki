# src/panels/fig05/fig05_D.R — Native Monocle 2 DDRTree trajectory + zero-occlusion Pseudotime inset
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave2.R"))

suppressPackageStartupMessages({
  library(monocle)
  library(cowplot)
})

cds <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "fig05_monocle_cds.rds"))
tr  <- read.delim(file.path(PAPER_ROOT, "data_small", "fig05_monocle_trajectory.tsv"), check.names = FALSE)
Biobase::pData(cds)$cell_state <- factor(
  tr$cell_state[match(colnames(cds), tr$cell_id)],
  levels = c("HSC-like", "Intermediate", "MFB-like")
)

# Expand y upper headroom so top-right Pseudotime inset sits strictly in empty whitespace (0 cell centers occluded)
y_rng <- range(Biobase::pData(cds)$Pseudotime, na.rm = TRUE)
rd    <- t(cds@reducedDimS)
y_lo  <- min(rd[, 2], na.rm = TRUE) - 0.5
y_hi  <- max(rd[, 2], na.rm = TRUE) + diff(range(rd[, 2], na.rm = TRUE)) * 1.08

p_main <- monocle::plot_cell_trajectory(
  cds,
  color_by = "cell_state",
  cell_size = 1.35,
  cell_link_size = 0.65,
  show_branch_points = FALSE,
  show_state_number = FALSE
) +
  scale_colour_manual(values = PAL_MES_CELLSTATE[c("HSC-like", "Intermediate", "MFB-like")], name = NULL) +
  scale_x_continuous(labels = fmt_num_axis()) +
  scale_y_continuous(limits = c(y_lo, y_hi), labels = fmt_num_axis()) +
  labs(x = "Component 1", y = "Component 2") +
  theme_sun_classic() +
  theme(
    legend.position = c(0.68, 0.16),
    legend.background = element_rect(fill = alpha("white", 0.90), colour = NA),
    legend.key.height = unit(9, "pt"),
    legend.text = element_text(size = 8.0, colour = INK_BLACK),
    plot.margin = margin(10, 4, 4, 10)
  )

p_inset <- monocle::plot_cell_trajectory(
  cds,
  color_by = "Pseudotime",
  cell_size = 0.55,
  cell_link_size = 0.35,
  show_branch_points = FALSE,
  show_state_number = FALSE
) +
  scale_colour_gradient(
    low = "#132B43", high = "#56B1F7", name = "Pseudotime",
    guide = guide_colorbar(
      direction = "horizontal",
      title.position = "top",
      title.hjust = 0.5,
      barwidth = unit(40, "pt"),
      barheight = unit(5.0, "pt"),
      ticks = FALSE
    )
  ) +
  labs(x = NULL, y = NULL) +
  theme_sun_box() +
  theme(
    axis.text = element_blank(),
    axis.ticks = element_blank(),
    legend.position = "top",
    legend.title = element_text(size = 7.2, face = "bold", colour = INK_BLACK),
    legend.text  = element_text(size = 6.4, colour = INK_BLACK),
    legend.margin = margin(0, 0, -2, 0),
    plot.background = element_rect(fill = "white", colour = INK_BLACK, linewidth = 0.55),
    panel.border = element_blank(),
    plot.margin = margin(2, 2, 2, 2)
  )

p_comb <- cowplot::ggdraw() +
  cowplot::draw_plot(p_main,  x = 0.00, y = 0.00, width = 1.00, height = 1.00) +
  cowplot::draw_plot(p_inset, x = 0.48, y = 0.63, width = 0.47, height = 0.35)

save_panel_pdf_png(p_comb, file.path(PAPER_ROOT, "runs", "panels", "fig05", "fig05_D.pdf"), 3.12, 2.75)
