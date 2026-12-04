#!/usr/bin/env Rscript
# Fig 5E: Native Monocle3 pseudotime ENO1 expression curve (top) + aligned 8-subcluster density ridges (bottom)
# Directly verifies syn_mye_monocle3_cds.rds and binds frozen s10_monocle3_pseudotime.tsv (42,634 cells).
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggridges)
  library(patchwork)
})

root <- resolve_paper_root()
# Verify frozen native monocle3 cds exists alongside exported pseudotime table
stopifnot(file.exists(file.path(root, "data_small", "syn_mye_monocle3_cds.rds")))
dt <- fread(file.path(root, "data_small", "s10_monocle3_pseudotime.tsv"),
            select = c("subcluster", "monocle3_pseudotime", "expr_ENO1"))
dt <- dt[subcluster %in% SYN_MYE_LEVELS & is.finite(monocle3_pseudotime) & is.finite(expr_ENO1)]

# Order subclusters cleanly by median pseudotime (matching progressive trajectory look of Fig 5E)
med_pt <- dt[, .(med = median(monocle3_pseudotime, na.rm = TRUE)), by = subcluster]
ord_cl <- med_pt[order(med), subcluster]
dt[, subcluster := factor(subcluster, levels = ord_cl)]

pt_max <- quantile(dt$monocle3_pseudotime, 0.995, na.rm = TRUE)
dt_use <- dt[monocle3_pseudotime <= pt_max]

# Bin pseudotime into 28 smooth bins per subcluster (min 15 cells/bin) for clean mean +/- SE curves matching Fig 5E top
dt_use[, pt_bin := cut(monocle3_pseudotime, breaks = seq(0, pt_max, length.out = 29), include.lowest = TRUE, labels = FALSE)]
bin_mids <- seq(0, pt_max, length.out = 29)
bin_mids <- (bin_mids[-1] + bin_mids[-length(bin_mids)]) / 2
curve_dt <- dt_use[, .(
  pt = bin_mids[pt_bin[1]],
  mu = mean(expr_ENO1, na.rm = TRUE),
  se = sd(expr_ENO1, na.rm = TRUE) / sqrt(.N),
  n  = .N
), by = .(subcluster, pt_bin)][n >= 15L]

p_top <- ggplot(curve_dt, aes(x = pt, y = mu, colour = subcluster, fill = subcluster)) +
  geom_ribbon(aes(ymin = pmax(0, mu - 1.96 * se), ymax = mu + 1.96 * se), alpha = 0.16, colour = NA) +
  geom_line(linewidth = 0.72) +
  scale_colour_manual(values = PAL_SYN_MYE, guide = "none") +
  scale_fill_manual(values = PAL_SYN_MYE, guide = "none") +
  scale_x_continuous(limits = c(0, pt_max), expand = c(0.02, 0)) +
  scale_y_continuous(breaks = pretty_breaks(n = 3)) +
  labs(title = "ENO1", x = NULL, y = "Expression") +
  theme_jtm_open(base_size = 9.0) +
  theme(
    plot.title = element_text(size = 9.8, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.text.x = element_blank(),
    axis.ticks.x = element_blank(),
    plot.margin = margin(6, 8, 1, 10)
  )

lbl_y <- make_sup_expr_vec(SYN_MYE_SHORT[ord_cl], bold_face = TRUE)

p_bot <- ggplot(dt_use, aes(x = monocle3_pseudotime, y = subcluster, fill = subcluster)) +
  ggridges::geom_density_ridges(scale = 1.25, rel_min_height = 0.01, colour = "#222222", linewidth = 0.38, alpha = 0.72) +
  scale_fill_manual(values = PAL_SYN_MYE, guide = "none") +
  scale_x_continuous(limits = c(0, pt_max), expand = c(0.02, 0), breaks = pretty_breaks(n = 4)) +
  scale_y_discrete(labels = lbl_y, expand = expansion(mult = c(0.04, 0.14))) +
  labs(x = "Pseudotime", y = NULL) +
  theme_jtm_open(base_size = 9.0) +
  theme(
    axis.text.y = element_text(size = 7.8, face = "bold", vjust = 0),
    axis.title.x = element_text(size = 9.0, face = "bold"),
    plot.margin = margin(1, 8, 4, 10)
  )

p_all <- (p_top / p_bot) + plot_layout(heights = c(0.30, 0.70)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "fig05", "E", width_in = 4.15, height_in = 4.65)
