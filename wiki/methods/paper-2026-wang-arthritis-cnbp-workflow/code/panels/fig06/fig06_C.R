#!/usr/bin/env Rscript
# Fig 6C: GSE225731 (n=74) CNBP+ macrophage bulk ssGSEA vs clinical endpoints (TJC28, SJC28, VASM, DAS28CRP)
# Uses project-level jtm_primitives.R::plot_jtm_corr_scatter() + exact frozen Spearman R, P, FDR from s12_spearman.tsv.
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "jtm_primitives.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(patchwork)
})

root <- resolve_paper_root()
bk <- fread(file.path(root, "data_small", "s12_bulk_scores.tsv"))[dataset == "GSE225731"]
sp <- fread(file.path(root, "data_small", "s12_spearman.tsv"))[dataset == "GSE225731" & signature == "Syn_CNBP_mac"]

endpoints <- c("TJC28", "SJC28", "VASM", "DAS28CRP")
yr <- range(bk$Syn_CNBP_mac, na.rm = TRUE)
# Raise top y_lim headroom (+18% of data span) so R/P/FDR annotations sit in pure white space above all scatter dots
yr_pad <- c(yr[1], yr[2] + 0.18 * max(diff(yr), 0.05))

make_ep <- function(ep, show_y) {
  st <- sp[endpoint == ep][1]
  plot_jtm_corr_scatter(
    df      = bk,
    x_col   = ep,
    y_col   = "Syn_CNBP_mac",
    rho     = st$rho,
    p_value = st$p_value,
    fdr_bh  = st$fdr_bh,
    x_lab   = ep,
    y_lab   = expression(bold("CNBP"^"+"*" macrophage")),
    show_y  = show_y,
    y_lim   = yr_pad
  )
}

p_ban <- ggplot() +
  annotate("rect", xmin = 0, xmax = 1, ymin = 0, ymax = 1, fill = "#FBE3CE", colour = NA) +
  annotate("text", x = 0.5, y = 0.5, label = "GSE225731", family = JTM_FONT, fontface = "bold", size = 3.4, colour = "#111111") +
  coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
  theme_void() +
  theme(plot.margin = margin(2, 4, 2, 10))

row_p <- (make_ep(endpoints[1], TRUE) | make_ep(endpoints[2], FALSE) |
          make_ep(endpoints[3], FALSE) | make_ep(endpoints[4], FALSE)) +
  plot_layout(widths = c(1.16, 1, 1, 1))

p_all <- (p_ban / row_p) + plot_layout(heights = c(0.11, 0.89)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "fig06", "C", width_in = 6.20, height_in = 2.55)
