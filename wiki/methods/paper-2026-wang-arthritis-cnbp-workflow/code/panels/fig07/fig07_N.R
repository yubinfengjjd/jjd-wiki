#!/usr/bin/env Rscript
# Fig 7N: GSE225731 (n=74) bulk 25-gene CD56+CD16- NK ssGSEA vs DAS28CRP (left) & SJC28 (right)
# Refactored onto jtm_primitives.R::plot_jtm_corr_scatter() with exact frozen s12_spearman.tsv stats (0 stat-test calls).
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "jtm_primitives.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(patchwork)
})

root <- resolve_paper_root()
bk <- fread(file.path(root, "data_small", "s12_bulk_scores.tsv"))
sp <- fread(file.path(root, "data_small", "s12_spearman.tsv"))

dt <- bk[dataset == "GSE225731" & is.finite(NK_CD56_prov)]

make_sc <- function(ycol, ylab_txt) {
  d <- dt[is.finite(get(ycol))]
  sr <- sp[dataset == "GSE225731" & signature == "NK_CD56_prov" & endpoint == ycol][1]
  stopifnot(nrow(sr) == 1L, is.finite(sr$rho), is.finite(sr$p_value))
  plot_jtm_corr_scatter(
    df         = d,
    x_col      = "NK_CD56_prov",
    y_col      = ycol,
    rho        = as.numeric(sr$rho),
    p_value    = as.numeric(sr$p_value),
    fdr_bh     = NULL,
    x_lab      = expression(bold("CD56"^"+"*"CD16"^"\u2212"*" NK")),
    y_lab      = ylab_txt,
    show_y     = TRUE,
    fill_col   = "#7CAAD5",
    border_col = "#3D6FA1",
    lm_col     = "#3D6FA1",
    ci_fill    = "#BDD5EC",
    stat_size  = 2.45
  ) + theme(plot.margin = margin(2, 6, 4, 8))
}

p_title <- ggplot() +
  annotate("text", x = 0.5, y = 0.5, label = "GSE225731", family = JTM_FONT, fontface = "bold", size = 3.2, colour = "#111111") +
  coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
  theme_void() + theme(plot.margin = margin(2, 0, 0, 0))

p_all <- p_title / (make_sc("DAS28CRP", "DAS28CRP") | make_sc("SJC28", "SJC28")) +
  plot_layout(heights = c(0.12, 0.88)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "fig07", "N", width_in = 4.95, height_in = 2.55)
