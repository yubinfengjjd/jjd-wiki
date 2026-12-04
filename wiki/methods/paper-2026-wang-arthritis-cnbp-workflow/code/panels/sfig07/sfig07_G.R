#!/usr/bin/env Rscript
# SFig 7G: Stacked PKM + LDHA Monocle3 pseudotime curves aligned over ggridges 8-subcluster pseudotime density ridges
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggridges)
  library(patchwork)
})

root <- resolve_paper_root()
pt <- fread(file.path(root, "data_small", "s10_monocle3_pseudotime.tsv"))
ct <- fread(file.path(root, "data_small", "s_wave2to4_syn_mye_contract.tsv.gz"),
            select = c("cell", "subcluster", "PKM", "LDHA"))
dt <- merge(ct, pt[, .(cell, pseudotime = monocle3_pseudotime)], by = "cell")
dt <- dt[subcluster %in% SYN_MYE_LEVELS & is.finite(pseudotime)]
ord_cl <- dt[, .(med = median(pseudotime)), by = subcluster][order(med)]$subcluster
dt[, subcluster := factor(subcluster, levels = ord_cl)]

pt_hi <- quantile(dt$pseudotime, 0.995, na.rm = TRUE)
dt <- dt[pseudotime <= pt_hi]
set.seed(42)
dt_sm <- dt[subsample_idx(nrow(dt), 16000L, 42L)]

make_curve <- function(g) {
  ggplot(dt_sm, aes(x = pseudotime, y = .data[[g]], colour = subcluster, fill = subcluster)) +
    geom_smooth(method = "loess", span = 0.75, se = TRUE, alpha = 0.14, linewidth = 0.65) +
    scale_colour_manual(values = PAL_SYN_MYE, guide = "none") +
    scale_fill_manual(values = PAL_SYN_MYE, guide = "none") +
    scale_x_continuous(limits = c(0, pt_hi), expand = c(0.02, 0.02)) +
    scale_y_continuous(breaks = pretty_breaks(n = 3)) +
    labs(title = g, x = NULL, y = "Expression") +
    theme_jtm_box(base_size = 8.0) +
    theme(
      plot.title = element_text(size = 8.6, face = "bold", hjust = 0.5, margin = margin(b = 1)),
      axis.text.x = element_blank(),
      axis.ticks.x = element_blank(),
      axis.title.y = element_text(size = 7.8, face = "bold"),
      plot.margin = margin(4, 6, 2, 8)
    )
}

lbl_y <- make_sup_expr_vec(SYN_MYE_SHORT[ord_cl], bold_face = TRUE)
p_ridge <- ggplot(dt, aes(x = pseudotime, y = subcluster, fill = subcluster)) +
  ggridges::geom_density_ridges(scale = 1.15, rel_min_height = 0.01, colour = "#222222", linewidth = 0.35, alpha = 0.75) +
  scale_fill_manual(values = PAL_SYN_MYE, guide = "none") +
  scale_y_discrete(labels = lbl_y, expand = expansion(mult = c(0.04, 0.14))) +
  scale_x_continuous(limits = c(0, pt_hi), breaks = pretty_breaks(n = 5), expand = c(0.02, 0.02)) +
  labs(x = "Pseudotime", y = NULL) +
  theme_jtm_box(base_size = 8.0) +
  theme(
    axis.text.y = element_text(size = 7.2, face = "bold"),
    axis.title.x = element_text(size = 8.2, face = "bold"),
    plot.margin = margin(2, 6, 4, 8)
  )

p_all <- (make_curve("PKM") / make_curve("LDHA") / p_ridge) + plot_layout(heights = c(0.22, 0.22, 0.56)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig07", "G", width_in = 3.90, height_in = 7.50)
