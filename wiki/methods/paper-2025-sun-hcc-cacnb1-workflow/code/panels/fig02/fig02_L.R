# src/panels/fig02/fig02_L.R — Native aPEAR GO BP enrichment similarity network (gseaResult RDS)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))

suppressPackageStartupMessages({
  library(aPEAR)
  library(DOSE)
})

gse_obj <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "fig02_gsego_apear.rds"))
enr_df  <- as.data.frame(gse_obj@result)

set.seed(42)
p_net <- aPEAR::enrichmentNetwork(
  enrichment      = enr_df,
  simMethod       = "jaccard",
  clustMethod     = "markov",
  clustNameMethod = "pagerank",
  colorBy         = "NES",
  nodeSize        = "setSize",
  colorType       = "nes",
  innerCutoff     = 0.12,
  outerCutoff     = 0.50,
  drawEllipses    = FALSE,
  fontSize        = 2.65,
  repelLabels     = TRUE,
  minClusterSize  = 4,
  plotOnly        = TRUE,
  verbose         = FALSE
)

# L2 visual polish: 100% Sun 2025 IJBM NES gradient + Pathway size & slim NES legend
nes_lim <- max(abs(range(enr_df$NES, na.rm = TRUE)), 2.5)
p <- p_net +
  scale_x_continuous(expand = expansion(mult = 0.14)) +
  scale_y_continuous(expand = expansion(mult = 0.08)) +
  coord_cartesian(clip = "off") +
  scale_color_gradientn(
    colours = PAL_APEAR_NES,
    limits  = c(-nes_lim, nes_lim),
    name    = "NES",
    guide   = guide_colorbar(
      order = 2,
      barwidth  = unit(19.5, "pt"),
      barheight = unit(94.0, "pt"),
      ticks = FALSE,
      frame.colour = NA
    )
  ) +
  scale_size_continuous(
    name   = "Pathway size",
    range  = c(1.6, 8.0),
    breaks = c(100, 200, 300, 400),
    guide  = guide_legend(order = 1, override.aes = list(colour = INK_BLACK))
  ) +
  theme(
    plot.background   = element_rect(fill = BG_WHITE, colour = NA),
    panel.background  = element_rect(fill = BG_WHITE, colour = NA),
    legend.position   = "right",
    legend.title      = element_text(size = 11.2, colour = INK_BLACK),
    legend.text       = element_text(size = 9.8, colour = INK_BLACK),
    legend.spacing.y  = unit(18, "pt"),
    plot.margin       = margin(6, 12, 6, 8)
  )

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig02", "fig02_L.pdf"), 10.34, 5.45)
