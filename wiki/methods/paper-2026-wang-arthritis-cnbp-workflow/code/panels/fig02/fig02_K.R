#!/usr/bin/env Rscript
# Fig 2K (Plan A Full Backfill): Real CSRNP1 regulon VIPER activity across all 12 PB myeloid subclusters!
# Directly binds data_small/s9_tf_extended_pb_mye_cells.tsv.gz (61,621 cells, DoRothEA A-E, 155 targets).
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages(library(data.table))

root <- resolve_paper_root()
dt <- fread(file.path(root, "data_small", "s9_tf_extended_pb_mye_cells.tsv.gz"),
            select = c("subcluster", "CSRNP1"))
dt <- dt[subcluster %in% PB_MYE_LEVELS & is.finite(CSRNP1)]
dt[, subcluster := factor(subcluster, levels = PB_MYE_LEVELS)]

kw_p <- kruskal.test(CSRNP1 ~ subcluster, data = dt)$p.value
p_lbl <- fmt_p_expr(kw_p)

# Trim extreme 0.5% display whiskers cleanly via boxplot without outliers (Iron Law 6: matches original Fig 2K)
q_lims <- quantile(dt$CSRNP1, c(0.005, 0.995), na.rm = TRUE)
y_span <- diff(q_lims)
y_lo <- q_lims[1] - 0.06 * y_span
y_hi <- q_lims[2] + 0.16 * y_span

lbl_x <- make_sup_expr_vec(PB_MYE_SHORT[PB_MYE_LEVELS], bold_face = TRUE)

p <- ggplot(dt, aes(x = subcluster, y = CSRNP1, fill = subcluster)) +
  geom_boxplot(width = 0.62, outlier.shape = NA, colour = "#222222", linewidth = 0.40, alpha = 0.88) +
  annotate("text", x = 6.5, y = y_hi - 0.04 * y_span, label = p_lbl, parse = TRUE,
           family = JTM_FONT, size = 3.05, colour = "#111111") +
  scale_fill_manual(values = PAL_PB_MYE, guide = "none") +
  scale_x_discrete(labels = lbl_x) +
  scale_y_continuous(labels = fmt_minus, breaks = pretty_breaks(n = 4)) +
  coord_cartesian(ylim = c(y_lo, y_hi)) +
  labs(x = NULL, y = "CSRNP1 regulon") +
  theme_jtm_open(base_size = 9.0) +
  theme(
    axis.title.y = element_text(size = 9.0, face = "bold", margin = margin(r = 3)),
    axis.text.x = element_text(size = 7.1, face = "bold", angle = 45, hjust = 1, vjust = 1),
    axis.text.y = element_text(size = 8.0, face = "bold"),
    plot.margin = margin(12, 6, 4, 16)
  )

save_panel_pdf_png(p, "fig02", "K", width_in = 3.00, height_in = 2.02)
