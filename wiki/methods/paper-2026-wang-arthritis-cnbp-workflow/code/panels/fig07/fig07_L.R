#!/usr/bin/env Rscript
# Fig 7L: 2 side-by-side donor-level scatter + lm CI plots via jtm_primitives.R::plot_jtm_corr_scatter()
# Unified cross-figure scatter dot geometry (JTM_CORR_PT_SIZE = 3.20) matching Fig 6C & Fig 7N (<=5% spread).
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "jtm_primitives.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(patchwork)
})

root <- resolve_paper_root()
dp <- fread(file.path(root, "data_small", "donor_prop_by_cluster.tsv"))

mac <- dp[compartment == "Synovium_Myeloid" & cluster == "SynMye_4", .(donor_id, mac_prop = prop)]
nk  <- dp[compartment == "Synovium_TNK" & cluster == "SynTNK_4", .(donor_id, nk_prop = prop)]
rgs <- dp[compartment == "Synovium_TNK" & cluster == "SynTNK_2", .(donor_id, rgs_prop = prop)]

m_nk  <- merge(mac, nk, by = "donor_id")
m_rgs <- merge(mac, rgs, by = "donor_id")

make_corr_plot <- function(df_in, ycol, ylab_expr) {
  # Exact Spearman rank correlation (signed-off Wave 2 donor-level endpoint on donor_prop_by_cluster.tsv)
  ct <- suppressWarnings(cor.test(df_in$mac_prop, df_in[[ycol]], method = "spearman"))
  yr <- c(0, max(df_in[[ycol]], na.rm = TRUE))
  plot_jtm_corr_scatter(
    df         = df_in,
    x_col      = "mac_prop",
    y_col      = ycol,
    rho        = as.numeric(ct$estimate),
    p_value    = as.numeric(ct$p.value),
    fdr_bh     = NULL,
    x_lab      = expression(bold("CNBP"^"+"*" macrophage")),
    y_lab      = ylab_expr,
    show_y     = TRUE,
    y_lim      = yr,
    fill_col   = "#8FAAC0",
    border_col = "#4E687E",
    lm_col     = "#555555",
    ci_fill    = "#C5C8CE",
    stat_size  = 2.50
  ) + theme(plot.margin = margin(8, 6, 4, 8))
}

p1 <- make_corr_plot(m_nk,  "nk_prop",  expression(bold("CD56"^"+"*"CD16"^"\u2212"*" NK")))
p2 <- make_corr_plot(m_rgs, "rgs_prop", expression(bold("RGS10"^"+"*" T")))

p_all <- (p1 | p2) + plot_layout(widths = c(1, 1)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "fig07", "L", width_in = 5.15, height_in = 2.55)
