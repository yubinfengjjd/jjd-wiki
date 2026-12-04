#!/usr/bin/env Rscript
# Fig 6M: GSE243917 myeloid subtype composition across 11 AMP-RA donors (BRI-1281..BRI-1611) + top donut
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(patchwork)
})

root <- resolve_paper_root()
dt <- fread(file.path(root, "data_small", "val_gse243917_thin.tsv.gz"),
            select = c("ct_subtype", "donor"))
dt[, sid := sub(":.*$", "", ct_subtype)]
top7 <- names(head(sort(table(dt$sid), decreasing = TRUE), 7L))
dt[, grp := ifelse(sid %in% top7, sid, "Other")]
levs <- c(top7, "Other")
pal8 <- c("#D9A7AF","#B9D6EE","#F6C8DF","#8DE08D","#5A9A5E","#F8BF87","#E07B20","#C8C8C8")
names(pal8) <- levs

# Top donut of overall RA myeloid composition
tot <- dt[, .N, by = grp]
tot[, pct := N / sum(N)]
tot[, grp := factor(grp, levels = levs)]
setorder(tot, grp)
tot[, ymax := cumsum(pct)]
tot[, ymin := c(0, head(ymax, -1))]

p_donut <- ggplot(tot, aes(ymax = ymax, ymin = ymin, xmax = 4, xmin = 2.4, fill = grp)) +
  geom_rect(colour = "white", linewidth = 0.25) +
  coord_polar(theta = "y") +
  xlim(c(1.0, 4.1)) +
  scale_fill_manual(values = pal8, guide = "none") +
  theme_void() +
  theme(plot.margin = margin(2, 2, 0, 2))

# Per-donor subtype proportion across 11 RA donors (top 7 subtypes)
dn <- dt[, .N, by = .(donor, grp)]
dn[, prop := N / sum(N), by = donor]
dn7 <- dn[grp %in% top7]
dn7[, grp := factor(grp, levels = top7)]

p_box <- ggplot(dn7, aes(x = grp, y = prop, fill = grp)) +
  geom_boxplot(width = 0.56, outlier.shape = NA, colour = "#222222", linewidth = 0.40, alpha = 0.85) +
  geom_jitter(width = 0.16, size = 1.0, alpha = 0.65, colour = "#333333") +
  scale_fill_manual(values = pal8[top7], guide = "none") +
  scale_y_continuous(breaks = pretty_breaks(n = 4)) +
  labs(x = "RA donors (n=11)", y = "Proportion") +
  theme_jtm_box(base_size = 8.4) +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1, size = 7.4, face = "bold"),
    axis.title.x = element_text(size = 8.0, face = "bold"),
    plot.margin = margin(2, 6, 4, 8)
  )

p_all <- (p_donut / p_box) + plot_layout(heights = c(0.22, 0.78)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "fig06", "M", width_in = 2.70, height_in = 3.65)
