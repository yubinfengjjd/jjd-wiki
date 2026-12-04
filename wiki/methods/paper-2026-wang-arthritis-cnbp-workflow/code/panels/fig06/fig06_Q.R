#!/usr/bin/env Rscript
# Fig 6Q: GSE134420 mouse SIA myeloid subcluster alluvial proportion flow across SIA_0, SIA_1, SIA_2, SIA_5
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages(library(data.table))

root <- resolve_paper_root()
vsc <- readRDS(file.path(root, "data_small", "val_sc_thin.rds"))
g13 <- vsc$GSE134420
df <- data.table(
  tp = sub("^GSM[0-9]+_", "", as.character(g13$meta$orig.ident)),
  cl = as.character(g13$meta$RNA_snn_res.0.5)
)
rm(vsc, g13); invisible(gc(FALSE))

tp_ord <- c("SIA_0", "SIA_1", "SIA_2", "SIA_5")
cl_ord <- as.character(sort(as.integer(unique(df$cl))))
pal10 <- setNames(c("#E4E99C","#C5E0A5","#6BB892","#46995C","#2C7A42",
                    "#B8B8D8","#8A78B8","#F4D484","#EB9A3E","#D65A28")[seq_along(cl_ord)], cl_ord)

tab <- df[, .N, by = .(tp, cl)]
grid_all <- CJ(tp = tp_ord, cl = cl_ord)
tab <- merge(grid_all, tab, by = c("tp", "cl"), all.x = TRUE)
tab[is.na(N), N := 0L]
tab[, prop := N / sum(N), by = tp]
tab[, tp := factor(tp, levels = tp_ord)]
tab[, cl := factor(cl, levels = rev(cl_ord))]
setorder(tab, tp, cl)
tab[, ymax := cumsum(prop), by = tp]
tab[, ymin := ymax - prop]
tab[, x_idx := as.integer(tp)]

bar_hw <- 0.24
rib_list <- list()
for (i in seq_len(length(tp_ord) - 1L)) {
  d1 <- tab[x_idx == i]
  d2 <- tab[x_idx == i + 1L]
  for (cc in rev(cl_ord)) {
    r1 <- d1[cl == cc]; r2 <- d2[cl == cc]
    rib_list[[length(rib_list) + 1L]] <- data.frame(
      cl = cc, gid = paste0(i, "_", cc),
      x = c(i + bar_hw, i + 1 - bar_hw, i + 1 - bar_hw, i + bar_hw),
      y = c(r1$ymin, r2$ymin, r2$ymax, r1$ymax),
      stringsAsFactors = FALSE
    )
  }
}
rib_df <- rbindlist(rib_list)
rib_df[, cl := factor(cl, levels = cl_ord)]
tab[, cl_f := factor(as.character(cl), levels = cl_ord)]

p <- ggplot() +
  geom_polygon(data = rib_df, aes(x = x, y = y, group = gid, fill = cl), alpha = 0.45, colour = NA) +
  geom_rect(data = tab, aes(xmin = x_idx - bar_hw, xmax = x_idx + bar_hw, ymin = ymin, ymax = ymax, fill = cl_f),
            colour = "white", linewidth = 0.35) +
  scale_fill_manual(values = pal10, name = NULL) +
  guides(fill = guide_legend(ncol = 1, keyheight = unit(3.3, "mm"), keywidth = unit(3.3, "mm"))) +
  scale_x_continuous(breaks = seq_along(tp_ord), labels = tp_ord, position = "top", expand = c(0.05, 0.05)) +
  scale_y_continuous(limits = c(0, 1), breaks = c(0, 0.25, 0.50, 0.75, 1.00), expand = c(0, 0)) +
  labs(x = NULL, y = "% Among mononuclear phagocytes") +
  theme_jtm_open(base_size = 8.8) +
  theme(
    axis.line.x = element_blank(),
    axis.ticks.x = element_blank(),
    axis.text.x.top = element_text(size = 8.4, face = "bold"),
    legend.position = "right",
    legend.text = element_text(size = 7.8, face = "bold"),
    plot.margin = margin(6, 4, 6, 10)
  )

save_panel_pdf_png(p, "fig06", "Q", width_in = 4.25, height_in = 3.55)
