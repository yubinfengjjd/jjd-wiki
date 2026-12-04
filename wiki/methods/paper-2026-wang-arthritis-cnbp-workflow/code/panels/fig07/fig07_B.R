#!/usr/bin/env Rscript
# Fig 7B: Synovium T/NK subcluster proportion alluvial flow across frozen diseases (AS, OA, PsA, RA)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
})

root <- resolve_paper_root()
dt <- fread(file.path(root, "data_small", "s_wave2to4_syn_tnk_contract.tsv.gz"),
            select = c("disease", "subcluster"))
dis_ord <- c("AS", "OA", "PsA", "RA")
dt <- dt[disease %in% dis_ord & subcluster %in% SYN_TNK_LEVELS]
dt[, disease := factor(disease, levels = dis_ord)]
dt[, subcluster := factor(subcluster, levels = SYN_TNK_LEVELS)]

tab <- dt[, .N, by = .(disease, subcluster)]
grid_all <- CJ(disease = factor(dis_ord, levels = dis_ord),
               subcluster = factor(SYN_TNK_LEVELS, levels = SYN_TNK_LEVELS))
tab <- merge(grid_all, tab, by = c("disease", "subcluster"), all.x = TRUE)
tab[is.na(N), N := 0L]
tab[, tot := sum(N), by = disease]
tab[, prop := ifelse(tot > 0, N / tot, 0)]
setorder(tab, disease, subcluster)
tab[, ymax := cumsum(prop), by = disease]
tab[, ymin := ymax - prop]
tab[, xpos := as.integer(disease)]

bar_w <- 0.44
polys <- rbindlist(lapply(seq_len(length(dis_ord) - 1L), function(i) {
  d1 <- tab[xpos == i]
  d2 <- tab[xpos == (i + 1L)]
  rbindlist(lapply(SYN_TNK_LEVELS, function(cl) {
    r1 <- d1[subcluster == cl]; r2 <- d2[subcluster == cl]
    data.table(
      subcluster = cl,
      gid = paste(i, cl, sep = "_"),
      x = c(i + bar_w / 2, i + 1 - bar_w / 2, i + 1 - bar_w / 2, i + bar_w / 2),
      y = c(r1$ymin, r2$ymin, r2$ymax, r1$ymax)
    )
  }))
}))
polys[, subcluster := factor(subcluster, levels = SYN_TNK_LEVELS)]

lbl_vec <- make_sup_expr_vec(SYN_TNK_SHORT[SYN_TNK_LEVELS], bold_face = TRUE)
names(lbl_vec) <- SYN_TNK_LEVELS

p <- ggplot() +
  geom_polygon(data = polys, aes(x = x, y = y, group = gid, fill = subcluster), alpha = 0.55, colour = NA) +
  geom_rect(data = tab, aes(xmin = xpos - bar_w / 2, xmax = xpos + bar_w / 2,
                            ymin = ymin, ymax = ymax, fill = subcluster),
            colour = "white", linewidth = 0.30) +
  scale_fill_manual(values = PAL_SYN_TNK, labels = lbl_vec, name = NULL) +
  scale_x_continuous(breaks = seq_along(dis_ord), labels = dis_ord, expand = expansion(mult = c(0.06, 0.06))) +
  scale_y_continuous(position = "right", limits = c(0, 1.005), breaks = c(0, 0.25, 0.50, 0.75, 1.00),
                     labels = c("0.00", "0.25", "0.50", "0.75", "1.00"), expand = c(0, 0)) +
  labs(x = NULL, y = "Proportion") +
  theme_jtm_open(base_size = 8.4) +
  theme(
    axis.line.y.left = element_blank(),
    axis.ticks.y.left = element_blank(),
    axis.line.y.right = element_line(colour = "#111111", linewidth = 0.50),
    axis.ticks.y.right = element_line(colour = "#111111", linewidth = 0.45),
    axis.title.y.right = element_text(size = 8.6, face = "bold", angle = 270, vjust = 1.6),
    axis.text.x = element_text(size = 8.0, face = "bold", angle = 45, hjust = 1),
    axis.text.y = element_text(size = 7.6, face = "bold"),
    legend.position = "right",
    legend.key.height = unit(3.1, "mm"),
    legend.key.width  = unit(3.0, "mm"),
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 7.2),
    legend.margin = margin(0, 2, 0, 2),
    plot.margin = margin(10, 2, 6, 12)
  )

save_panel_pdf_png(p, "fig07", "B", width_in = 3.45, height_in = 2.90)
