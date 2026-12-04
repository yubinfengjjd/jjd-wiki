#!/usr/bin/env Rscript
# SFig 3B: Integrated synovial myeloid cells ROGUE < 0.9 resolution sweep (rogue_summary.tsv)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages(library(data.table))

root <- resolve_paper_root()
dt <- fread(file.path(root, "data_small", "rogue_summary.tsv"))[compartment == "Synovium_Myeloid"]
ymax <- max(dt$n_below_0.9, 2L)

p <- ggplot(dt, aes(x = resolution, y = n_below_0.9)) +
  geom_line(colour = "#4669A8", linewidth = 0.65) +
  geom_point(shape = 21, fill = "white", colour = "#4669A8", size = 2.4, stroke = 0.70) +
  scale_x_continuous(limits = c(0, 1.04), breaks = seq(0, 1, by = 0.2), labels = sprintf("%.1f", seq(0, 1, by = 0.2))) +
  scale_y_continuous(limits = c(0, ymax * 1.15), breaks = seq(0L, ymax, by = 1L)) +
  labs(title = "Integrated synovial myeloid cells", x = "resolution", y = NULL) +
  theme_jtm_box(base_size = 8.4) +
  theme(
    plot.title = element_text(size = 8.8, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.title = element_text(size = 8.2, face = "bold"),
    axis.text  = element_text(size = 7.6, face = "bold"),
    plot.margin = margin(8, 8, 6, 8)
  )

save_panel_pdf_png(p, "sfig03", "B", width_in = 4.35, height_in = 2.65)
