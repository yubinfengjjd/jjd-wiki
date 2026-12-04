#!/usr/bin/env Rscript
# Fig 1C (Round 2/2 Final): Enlarged condition proportion pie chart & exterior labels with tight 1B-1C spacing
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))

root <- resolve_paper_root()
pb  <- readRDS(file.path(root, "data_small", "pb_harmony_thin.rds"))
syn <- readRDS(file.path(root, "data_small", "syn_harmony_thin.rds"))

all_dis <- c(as.character(pb$meta$disease), as.character(syn$meta$disease))
rm(pb, syn); invisible(gc(FALSE))
all_dis <- ifelse(all_dis == "Healthy+TNF", "TNF", all_dis)

cond_ord <- c("Healthy", "PsA", "TNF", "RA", "OA", "JIA+TNF", "JIA", "GA", "AS")
df <- as.data.frame(table(disease = all_dis), stringsAsFactors = FALSE)
cond_ord <- cond_ord[cond_ord %in% df$disease]
df$disease <- factor(df$disease, levels = cond_ord)
df <- df[order(df$disease), ]
df$pct  <- 100 * df$Freq / sum(df$Freq)
df$ymax <- cumsum(df$pct)
df$ymin <- c(0, head(df$ymax, -1))
df$ymid <- (df$ymin + df$ymax) / 2
df$lbl  <- sprintf("%s\n%.2f%%", df$disease, df$pct)

# Enlarged pie disc filling panel height cleanly; wider horizontal exterior anchors remove dead whitespace
r_pie <- 1.06
theta <- pi / 2 - 2 * pi * (df$ymid / 100)
df$x_edge <- r_pie * cos(theta)
df$y_edge <- r_pie * sin(theta)

df$x_lbl <- 1.55 * cos(theta)
df$y_lbl <- 1.25 * sin(theta)
df$x_lbl[df$disease == "Healthy"] <-  0.62; df$y_lbl[df$disease == "Healthy"] <-  1.26
df$x_lbl[df$disease == "PsA"]     <-  1.66; df$y_lbl[df$disease == "PsA"]     <-  0.22
df$x_lbl[df$disease == "TNF"]     <-  1.42; df$y_lbl[df$disease == "TNF"]     <- -0.94
df$x_lbl[df$disease == "RA"]      <-  0.56; df$y_lbl[df$disease == "RA"]      <- -1.26
df$x_lbl[df$disease == "OA"]      <- -0.34; df$y_lbl[df$disease == "OA"]      <- -1.28
df$x_lbl[df$disease == "JIA+TNF"] <- -1.28; df$y_lbl[df$disease == "JIA+TNF"] <- -1.04
df$x_lbl[df$disease == "JIA"]     <- -1.68; df$y_lbl[df$disease == "JIA"]     <- -0.22
df$x_lbl[df$disease == "GA"]      <- -1.52; df$y_lbl[df$disease == "GA"]      <-  0.74
df$x_lbl[df$disease == "AS"]      <- -0.66; df$y_lbl[df$disease == "AS"]      <-  1.24

wedge_polys <- do.call(rbind, lapply(seq_len(nrow(df)), function(i) {
  a1 <- pi / 2 - 2 * pi * (df$ymin[i] / 100)
  a2 <- pi / 2 - 2 * pi * (df$ymax[i] / 100)
  ang <- seq(a1, a2, length.out = max(18L, ceiling(abs(a2 - a1) * 50)))
  data.frame(disease = df$disease[i], x = c(0, r_pie * cos(ang), 0), y = c(0, r_pie * sin(ang), 0), stringsAsFactors = FALSE)
}))
wedge_polys$disease <- factor(wedge_polys$disease, levels = cond_ord)

p <- ggplot() +
  geom_polygon(data = wedge_polys, aes(x = x, y = y, fill = disease), colour = "white", linewidth = 0.60) +
  geom_segment(data = df, aes(x = x_edge * 0.99, y = y_edge * 0.99, xend = x_lbl * 0.84, yend = y_lbl * 0.84),
               colour = "#444444", linewidth = 0.45) +
  geom_text(data = df, aes(x = x_lbl, y = y_lbl, label = lbl),
            family = JTM_FONT, fontface = "bold", size = 3.75, lineheight = 0.88, colour = "#111111") +
  scale_fill_manual(values = PAL_DISEASE, guide = "none") +
  coord_fixed(ratio = 1, xlim = c(-2.12, 2.38), ylim = c(-1.42, 1.42), clip = "off") +
  theme_void(base_family = JTM_FONT) +
  theme(plot.background = element_rect(fill = "white", colour = NA),
        plot.margin = margin(0, 2, 0, 0))

save_panel_pdf_png(p, "fig01", "C", width_in = 5.30, height_in = 2.55)
