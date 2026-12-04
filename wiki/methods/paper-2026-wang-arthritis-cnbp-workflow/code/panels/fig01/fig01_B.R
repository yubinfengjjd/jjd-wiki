#!/usr/bin/env Rscript
# Fig 1B: Stacked cell count bar plot by condition (Synovium dark blue atop PB light blue)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))

root <- resolve_paper_root()
pb <- readRDS(file.path(root, "data_small", "pb_harmony_thin.rds"))
syn <- readRDS(file.path(root, "data_small", "syn_harmony_thin.rds"))

df_pb  <- as.data.frame(table(disease = pb$meta$disease), stringsAsFactors = FALSE)
df_pb$tissue <- "PB"
df_syn <- as.data.frame(table(disease = syn$meta$disease), stringsAsFactors = FALSE)
df_syn$tissue <- "Synovium"
rm(pb, syn); invisible(gc(FALSE))

df <- rbind(df_pb, df_syn)
df$disease <- ifelse(df$disease == "Healthy+TNF", "TNF", df$disease)
cond_ord <- c("Healthy", "AS", "GA", "JIA", "JIA+TNF", "OA", "PsA", "RA", "TNF")
cond_ord <- cond_ord[cond_ord %in% unique(df$disease)]
df$disease <- factor(df$disease, levels = cond_ord)
df$tissue  <- factor(df$tissue, levels = c("Synovium", "PB"))
df$n_e5    <- df$Freq / 1e5

totals <- aggregate(Freq ~ disease, df, sum)
totals$n_e5 <- totals$Freq / 1e5
totals$lbl  <- format(totals$Freq, big.mark = ",", trim = TRUE)

p <- ggplot(df, aes(x = disease, y = n_e5, fill = tissue)) +
  geom_col(width = 0.72, colour = "#222222", linewidth = 0.35) +
  geom_text(
    data = totals,
    aes(x = disease, y = n_e5, label = lbl),
    inherit.aes = FALSE, vjust = -0.35, size = 2.6,
    family = JTM_FONT, fontface = "bold", colour = "#111111"
  ) +
  scale_fill_manual(values = PAL_TISSUE, name = NULL) +
  scale_y_continuous(
    limits = c(0, max(totals$n_e5) * 1.15),
    expand = c(0, 0),
    breaks = pretty_breaks(n = 4)
  ) +
  labs(x = NULL, y = expression(bold("Cell number (" * "\u00d7" * "10"^5 * ")"))) +
  theme_jtm_open(base_size = 11) +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1, size = 10),
    axis.text.y = element_text(size = 10),
    legend.position = c(0.14, 0.86),
    legend.key.size = unit(3.5, "mm"),
    legend.text = element_text(size = 10, face = "bold"),
    plot.margin = margin(8, 8, 4, 18)
  )

save_panel_pdf_png(p, "fig01", "B", width_in = 5.20, height_in = 2.55)
