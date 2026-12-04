#!/usr/bin/env Rscript
# Fig 2L (Plan A Full Backfill): Native GseaVis::gseaNb(subPlot = 2) combining BOTH exact original paper pathways,
# each computed on its OWN exact frozen gseaResult@geneList (ZERO mixing of ranking lists!):
# 1) HALLMARK_INFLAMMATORY_RESPONSE (pb_cnbp_gseaResult.rds: NES=-1.397, P=0.011, padj=0.036)
# 2) GOBP_INFLAMMATORY_RESPONSE (pb_cnbp_gobp_inflamm_gseaResult.rds: setSize=648, NES=-1.055, P=0.257, padj=0.257)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(GseaVis)
  library(DOSE)
  library(aplot)
  library(patchwork)
  library(gridExtra)
})

root <- resolve_paper_root()
gs_hm <- readRDS(file.path(root, "data_small", "pb_cnbp_gseaResult.rds"))
gs_go <- readRDS(file.path(root, "data_small", "pb_cnbp_gobp_inflamm_gseaResult.rds"))

# Run native GseaVis::gseaNb separately on each frozen S4 object so each running ES & barcode uses its own exact geneList!
nb_hm <- GseaVis::gseaNb(object = gs_hm, geneSetID = "HALLMARK_INFLAMMATORY_RESPONSE", subPlot = 2, addPval = FALSE)
nb_go <- GseaVis::gseaNb(object = gs_go, geneSetID = "GOBP_INFLAMMATORY_RESPONSE",     subPlot = 2, addPval = FALSE)

# Extract exact GseaVis-computed running ES curves and hit positions
es_hm <- nb_hm[[1]]$data
es_go <- nb_go[[1]]$data
es_hm$pathway <- "Hallmark inflammatory response"
es_go$pathway <- "GOBP inflammatory response"
es_df <- rbind(
  es_hm[, c("x", "runningScore", "pathway")],
  es_go[, c("x", "runningScore", "pathway")]
)
es_df$pathway <- factor(es_df$pathway, levels = c("Hallmark inflammatory response", "GOBP inflammatory response"))

hits_hm <- es_hm[es_hm$position == 1, c("x", "pathway")]
hits_go <- es_go[es_go$position == 1, c("x", "pathway")]
hits_df <- rbind(hits_hm, hits_go)
hits_df$pathway <- factor(hits_df$pathway, levels = c("Hallmark inflammatory response", "GOBP inflammatory response"))
hits_df$ymin <- ifelse(hits_df$pathway == "Hallmark inflammatory response", 0.52, 0.04)
hits_df$ymax <- ifelse(hits_df$pathway == "Hallmark inflammatory response", 0.96, 0.48)

pal_gsea <- c("Hallmark inflammatory response" = "#69B3A2", "GOBP inflammatory response" = "#7B7BB3")
xmax <- max(es_df$x, na.rm = TRUE)
ymin_es <- min(es_df$runningScore, na.rm = TRUE)
ymax_es <- max(0.38, max(es_df$runningScore, na.rm = TRUE) + 0.28)

p_top <- ggplot(es_df, aes(x = x, y = runningScore, colour = pathway)) +
  geom_hline(yintercept = 0, linetype = "dashed", colour = "#444444", linewidth = 0.45) +
  geom_line(linewidth = 1.10) +
  scale_colour_manual(values = pal_gsea, name = NULL) +
  scale_x_continuous(limits = c(1, xmax), expand = c(0.01, 0)) +
  scale_y_continuous(limits = c(ymin_es * 1.12, ymax_es), labels = fmt_minus, breaks = pretty_breaks(n = 5)) +
  labs(title = expression(bold("CNBP"^"+"*" monocyte")), x = NULL, y = "Running Enrichment Score") +
  theme_jtm_box(base_size = 9.2) +
  theme(
    plot.title = element_text(family = JTM_FONT, face = "bold", size = 10.4, hjust = 0.5, margin = margin(b = 2)),
    axis.text.x = element_blank(),
    axis.ticks.x = element_blank(),
    legend.position = c(0.28, 0.86),
    legend.background = element_rect(fill = "transparent", colour = NA),
    legend.key = element_rect(fill = "transparent", colour = NA),
    legend.key.width = unit(5.0, "mm"),
    legend.key.height = unit(3.4, "mm"),
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 7.4, colour = "#111111"),
    plot.margin = margin(6, 6, 1, 8)
  )

p_bar <- ggplot(hits_df) +
  geom_segment(aes(x = x, xend = x, y = ymin, yend = ymax, colour = pathway), linewidth = 0.25, alpha = 0.85) +
  geom_hline(yintercept = 0.50, colour = "#CCCCCC", linewidth = 0.30) +
  scale_colour_manual(values = pal_gsea, guide = "none") +
  scale_x_continuous(limits = c(1, xmax), expand = c(0.01, 0)) +
  scale_y_continuous(limits = c(0, 1), expand = c(0, 0)) +
  labs(x = "Rank in Ordered Dataset", y = NULL) +
  theme_jtm_box(base_size = 9.2) +
  theme(
    axis.text = element_blank(),
    axis.ticks = element_blank(),
    axis.title.x = element_text(size = 9.2, face = "bold", margin = margin(t = 3)),
    plot.margin = margin(1, 6, 4, 8)
  )

p_comb <- (p_top / p_bar) + plot_layout(heights = c(0.74, 0.26))

# Exact inset stats table matching both frozen RDS results
r_hm <- gs_hm@result[gs_hm@result$ID == "HALLMARK_INFLAMMATORY_RESPONSE", , drop = FALSE]
r_go <- gs_go@result[gs_go@result$ID == "GOBP_INFLAMMATORY_RESPONSE", , drop = FALSE]
tab_df <- data.frame(
  NES = fmt_minus(sprintf("%.3f", c(r_hm$NES[1], r_go$NES[1]))),
  Pvalue = sprintf("%.3f", c(r_hm$pvalue[1], r_go$pvalue[1])),
  `Adjusted pvalue` = sprintf("%.3f", c(r_hm$p.adjust[1], r_go$p.adjust[1])),
  check.names = FALSE,
  stringsAsFactors = FALSE
)

tt <- gridExtra::ttheme_minimal(
  base_family = JTM_FONT,
  base_size = 7.4,
  core = list(
    fg_params = list(fontface = "bold", col = "#111111"),
    bg_params = list(fill = c("#F7F7F7", "#FFFFFF"), col = NA),
    padding = unit(c(2.0, 1.8), "mm")
  ),
  colhead = list(
    fg_params = list(fontface = "bold", col = "#111111"),
    bg_params = list(fill = "#E2E2E2", col = NA),
    padding = unit(c(2.0, 1.8), "mm")
  )
)
tb_grob <- gridExtra::tableGrob(tab_df, rows = NULL, theme = tt)

draw_fn <- function() {
  print(p_comb)
  pushViewport(viewport(x = 0.76, y = 0.80, width = 0.40, height = 0.16, just = c("center", "center")))
  grid.draw(tb_grob)
  popViewport()
}

save_panel_pdf_png(NULL, "fig02", "L", width_in = 4.45, height_in = 3.30, draw_fn = draw_fn)
