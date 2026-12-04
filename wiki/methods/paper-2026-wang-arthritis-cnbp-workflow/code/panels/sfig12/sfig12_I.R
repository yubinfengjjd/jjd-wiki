#!/usr/bin/env Rscript
# SFig 12I: GSE225731 (n=74) NK_CD56_prov vs TJC28 Spearman scatter via read-only jtm_primitives.R::plot_jtm_corr_scatter()
# Reads exact frozen Spearman rho & p_value directly from data_small/s12_spearman.tsv (ZERO inline stat calls!).
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "jtm_primitives.R"))
suppressPackageStartupMessages({
  library(data.table)
})

root <- resolve_paper_root()
bk <- fread(file.path(root, "data_small", "s12_bulk_scores.tsv"))
sp <- fread(file.path(root, "data_small", "s12_spearman.tsv"))

d <- bk[dataset == "GSE225731" & is.finite(NK_CD56_prov) & is.finite(TJC28)]
sr <- sp[dataset == "GSE225731" & signature == "NK_CD56_prov" & endpoint == "TJC28"][1]
yr <- range(d$TJC28, na.rm = TRUE)

p <- plot_jtm_corr_scatter(
  df         = d,
  x_col      = "NK_CD56_prov",
  y_col      = "TJC28",
  rho        = as.numeric(sr$rho),
  p_value    = as.numeric(sr$p_value),
  fdr_bh     = NULL,
  x_lab      = expression(bold("CD56"^"+" * "CD16"^"\u2212" * " NK")),
  y_lab      = "TJC28",
  show_y     = TRUE,
  fill_col   = "#9CC2D6",
  border_col = "#5B84A0",
  lm_col     = "#7A8C99",
  ci_fill    = "#D4DCE2",
  stat_size  = 2.85,
  y_lim      = c(yr[1] - 0.04 * diff(yr), yr[2] + 0.22 * max(diff(yr), 1))
) +
  labs(title = "GSE225731") +
  theme(
    plot.title = element_text(family = JTM_FONT, size = 9.4, face = "bold", hjust = 0.5, colour = "#111111", margin = margin(b = 3)),
    plot.margin = margin(4, 8, 4, 6)
  )

save_panel_pdf_png(p, "sfig12", "I", width_in = 4.34, height_in = 3.30)
