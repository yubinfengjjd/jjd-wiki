# src/panels/fig05/fig05_F.R — 6 Mfuzz metabolic pathway clusters using native mfuzz_cl$centers (zero F-letter frame contact)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave2.R"))

suppressPackageStartupMessages(library(grid))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig05_mfuzz_6patterns.tsv"), check.names = FALSE)
mf <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "fig05_mfuzz_eset.rds"))

df$state <- factor(df$state, levels = c("HSC", "Inter", "MFB"))
df$cluster_pattern <- factor(df$cluster_pattern, levels = paste("Cluster", 1:6))

# Native Mfuzz cluster centers from mfuzz_cl$centers (replaces manual arithmetic mean)
ctr_mat <- mf$mfuzz_cl$centers
cent <- data.frame(
  cluster_pattern = factor(rep(paste("Cluster", seq_len(nrow(ctr_mat))), times = ncol(ctr_mat)),
                           levels = paste("Cluster", 1:6)),
  state = factor(rep(colnames(ctr_mat), each = nrow(ctr_mat)), levels = c("HSC", "Inter", "MFB")),
  center_val = as.numeric(ctr_mat)
)

p <- ggplot(df, aes(x = state, y = mean_expr_z, group = pathway)) +
  geom_line(colour = "#7FC97F", alpha = 0.58, linewidth = 0.45) +
  geom_line(data = cent, aes(x = state, y = center_val, group = cluster_pattern),
            colour = "#E31A1C", linewidth = 1.25, inherit.aes = FALSE) +
  facet_wrap(~ cluster_pattern, nrow = 2, ncol = 3) +
  scale_y_continuous(breaks = c(-1.0, -0.5, 0.0, 0.5, 1.0), labels = fmt_num_axis(1)) +
  labs(x = NULL, y = "Expression changes") +
  theme_sun_classic() +
  theme(
    strip.background = element_blank(),
    strip.text       = element_text(size = 9.4, colour = INK_BLACK, margin = margin(b = 3)),
    axis.text.x      = element_text(size = 8.4, colour = INK_BLACK),
    axis.text.y      = element_text(size = 7.8, colour = INK_BLACK),
    axis.title.y     = element_text(size = 9.2, colour = INK_BLACK),
    panel.spacing    = unit(8, "pt"),
    plot.background  = element_rect(fill = BG_WHITE, colour = INK_BLACK, linewidth = 0.85),
    plot.margin      = margin(6, 8, 6, 8)
  )

# Offset framed box inset down-right so composed panel letter 'F' at top-left has wide white clearance
draw_fn <- function() {
  pushViewport(viewport(x = 0.52, y = 0.475, width = 0.94, height = 0.92))
  grid.draw(ggplot2::ggplotGrob(p))
  popViewport()
}

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig05", "fig05_F.pdf"), 5.18, 3.72, draw_fn = draw_fn)
