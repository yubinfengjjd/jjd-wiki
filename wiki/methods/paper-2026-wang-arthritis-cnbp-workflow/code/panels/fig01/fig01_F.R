#!/usr/bin/env Rscript
# Fig 1F (Round 2/2): PB two-tier cell count bar (clean horizontal labels) + distinct alluvial flow stacked proportion bar
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages(library(patchwork))

root <- resolve_paper_root()
pb <- readRDS(file.path(root, "data_small", "pb_harmony_thin.rds"))
meta <- data.frame(
  disease = ifelse(as.character(pb$meta$disease) == "Healthy+TNF", "TNF", as.character(pb$meta$disease)),
  cluster = as.character(pb$meta$cluster),
  stringsAsFactors = FALSE
)
rm(pb); invisible(gc(FALSE))

cond_ord <- c("Healthy", "AS", "GA", "JIA", "JIA+TNF", "PsA", "RA", "TNF")
cond_ord <- cond_ord[cond_ord %in% unique(meta$disease)]
cl_ord   <- c("B", "Myeloid", "Other", "T/NK")

cnt <- as.data.frame(table(disease = meta$disease), stringsAsFactors = FALSE)
cnt$disease <- factor(cnt$disease, levels = cond_ord)
cnt$idx <- as.numeric(cnt$disease)
# Format exact counts cleanly horizontal without neighbor collisions (e.g. 164.8k or exact integer with clean stagger)
cnt$lbl <- ifelse(cnt$Freq >= 10000, sprintf("%.1fk", cnt$Freq / 1000), as.character(cnt$Freq))

tab <- as.data.frame(table(disease = meta$disease, cluster = meta$cluster), stringsAsFactors = FALSE)
tab$disease <- factor(tab$disease, levels = cond_ord)
tab$cluster <- factor(tab$cluster, levels = cl_ord)
tot_map <- setNames(cnt$Freq, as.character(cnt$disease))
tab$prop <- tab$Freq / tot_map[as.character(tab$disease)]
tab$idx  <- as.numeric(tab$disease)

bar_hw <- 0.27
bars_df <- do.call(rbind, lapply(split(tab, tab$idx), function(d) {
  d <- d[match(rev(cl_ord), as.character(d$cluster)), ]
  d$ymax <- cumsum(d$prop)
  d$ymin <- c(0, head(d$ymax, -1))
  d
}))

ribbons <- list()
for (i in seq_len(length(cond_ord) - 1L)) {
  d1 <- bars_df[bars_df$idx == i, ]
  d2 <- bars_df[bars_df$idx == (i + 1L), ]
  for (cl in cl_ord) {
    r1 <- d1[d1$cluster == cl, ]
    r2 <- d2[d2$cluster == cl, ]
    ribbons[[length(ribbons) + 1L]] <- data.frame(
      id = paste0(i, "_", cl), cluster = cl,
      x = c(i + bar_hw, i + 1 - bar_hw, i + 1 - bar_hw, i + bar_hw),
      y = c(r1$ymin, r2$ymin, r2$ymax, r1$ymax),
      stringsAsFactors = FALSE
    )
  }
}
rib_df <- do.call(rbind, ribbons)
rib_df$cluster <- factor(rib_df$cluster, levels = cl_ord)

p_top <- ggplot(cnt, aes(x = idx, y = Freq)) +
  geom_col(width = 0.66, fill = "#AFCBDE", colour = NA) +
  geom_text(aes(label = lbl), vjust = -0.35, size = 2.05, family = JTM_FONT, fontface = "bold", colour = "#111111") +
  scale_x_continuous(breaks = seq_along(cond_ord), limits = c(0.45, length(cond_ord) + 0.55), expand = c(0, 0)) +
  scale_y_continuous(limits = c(0, max(cnt$Freq) * 1.22), expand = c(0, 0), labels = comma,
                     breaks = c(0, 50000, 100000, 150000)) +
  labs(x = NULL, y = "Cell number") +
  coord_cartesian(clip = "off") +
  theme_jtm_open(base_size = 9.5) +
  theme(
    axis.text.x = element_blank(),
    axis.ticks.x = element_blank(),
    axis.line.x = element_blank(),
    plot.margin = margin(8, 4, 5, 10)
  )

p_bot <- ggplot() +
  geom_polygon(data = rib_df, aes(x = x, y = y, group = id, fill = cluster), alpha = 0.52) +
  geom_rect(data = bars_df, aes(xmin = idx - bar_hw, xmax = idx + bar_hw, ymin = ymin, ymax = ymax, fill = cluster),
            colour = "white", linewidth = 0.55) +
  scale_fill_manual(values = PAL_PB_MAJOR, breaks = cl_ord, name = NULL) +
  scale_x_continuous(breaks = seq_along(cond_ord), labels = cond_ord,
                     limits = c(0.45, length(cond_ord) + 0.55), expand = c(0, 0)) +
  scale_y_continuous(limits = c(0, 1), breaks = c(0, 0.25, 0.50, 0.75, 1.00),
                     labels = sprintf("%.2f", c(0, 0.25, 0.50, 0.75, 1.00)), expand = c(0, 0)) +
  labs(x = NULL, y = "Proportion") +
  theme_jtm_open(base_size = 9.5) +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1, size = 8.8),
    legend.position = "right",
    legend.key.width = unit(3.8, "mm"),
    legend.key.height = unit(7.5, "mm"),
    legend.text = element_text(size = 8.8, face = "bold"),
    legend.margin = margin(0, 0, 0, 2),
    plot.margin = margin(2, 2, 4, 10)
  )

p_all <- (p_top / p_bot) + plot_layout(heights = c(0.36, 0.64))

save_panel_pdf_png(p_all, "fig01", "F", width_in = 3.45, height_in = 3.20)
