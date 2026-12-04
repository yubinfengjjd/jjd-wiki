#!/usr/bin/env Rscript
# SFig 6D: Synovium myeloid CNBP_SIGNATURE AUCell spectral density ridges + vertical red dashed median + KW P
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggridges)
})

root <- resolve_paper_root()
au <- as.data.table(readRDS(file.path(root, "data_small", "aucell_scores_thin.rds"))$Synovium_Myeloid)
dt <- au[subcluster %in% SYN_MYE_LEVELS & is.finite(CNBP_SIGNATURE), .(subcluster, val = CNBP_SIGNATURE)]
dt[, subcluster := factor(subcluster, levels = SYN_MYE_LEVELS)]

kw_p <- kruskal.test(val ~ subcluster, data = dt)$p.value
med_cnbp <- median(dt[subcluster == "SynMye_4"]$val, na.rm = TRUE)
xr <- quantile(dt$val, c(0.002, 0.998), na.rm = TRUE)
lbl_y <- make_sup_expr_vec(SYN_MYE_SHORT[SYN_MYE_LEVELS], bold_face = TRUE)

p <- ggplot(dt, aes(x = val, y = subcluster, fill = after_stat(density))) +
  ggridges::geom_density_ridges_gradient(scale = 1.40, rel_min_height = 0.01, colour = "#222222", linewidth = 0.35) +
  geom_vline(xintercept = med_cnbp, linetype = "dashed", colour = "#B8292F", linewidth = 0.65) +
  annotate("text", x = xr[1] + 0.35 * diff(xr), y = 9.0, label = fmt_p_expr(kw_p), parse = TRUE,
           family = JTM_FONT, size = 2.75, colour = "#111111") +
  scale_fill_gradientn(
    colours = c("#2B5B84", "#54A4A6", "#E5DF76", "#E07B39", "#C52A2A"),
    name = "Cell density", breaks = range,
    guide = guide_colorbar(direction = "horizontal", title.position = "top",
                           barwidth = unit(18, "mm"), barheight = unit(2.2, "mm"),
                           ticks = FALSE, frame.colour = "#222222", frame.linewidth = 0.3)
  ) +
  scale_y_discrete(labels = lbl_y, expand = expansion(mult = c(0.05, 0.25))) +
  scale_x_continuous(limits = c(xr[1] - 0.02 * diff(xr), xr[2] + 0.05 * diff(xr)), breaks = pretty_breaks(n = 4)) +
  labs(x = "AUCell score", y = NULL) +
  theme_jtm_open(base_size = 8.2) +
  theme(
    axis.text.y = element_text(size = 7.4, face = "bold"),
    legend.position = "bottom",
    legend.title = element_text(size = 7.4, face = "bold"),
    legend.text = element_blank(),
    plot.margin = margin(8, 8, 2, 10)
  )

save_panel_pdf_png(p, "sfig06", "D", width_in = 4.45, height_in = 3.45)
