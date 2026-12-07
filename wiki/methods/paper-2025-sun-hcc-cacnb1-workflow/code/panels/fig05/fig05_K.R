# src/panels/fig05/fig05_K.R — Top 10 altered metabolic pathways (M1..M10) HSC vs MFB + dashed key box
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave2.R"))

suppressPackageStartupMessages(library(grid))

scores <- read.delim(file.path(PAPER_ROOT, "data_small", "fig05_top10_metab_scores.tsv"), check.names = FALSE)
stats  <- read.delim(file.path(PAPER_ROOT, "data_small", "fig05_hsc_mfb_metab_diff.tsv"), check.names = FALSE)

pw_order <- unique(scores$pathway)
m_codes  <- paste0("M", seq_along(pw_order))
map_df   <- data.frame(pathway = pw_order, code = m_codes, stringsAsFactors = FALSE)
map_df$fdr  <- stats$fdr[match(map_df$pathway, stats$pathway)]
map_df$star <- p_to_star(map_df$fdr, "ns")

df <- scores %>%
  left_join(map_df[, c("pathway", "code")], by = "pathway") %>%
  mutate(
    code = factor(code, levels = m_codes),
    cell_state = factor(cell_state, levels = c("HSC", "MFB"))
  )

star_df <- map_df %>%
  mutate(code = factor(code, levels = m_codes), y = 3.72)

p_top <- ggplot(df, aes(x = code, y = score_z, fill = cell_state)) +
  geom_vline(xintercept = seq(1.5, 9.5, by = 1), colour = "#666666", linewidth = 0.35) +
  geom_hline(yintercept = 0, linetype = "dashed", colour = "#777777", linewidth = 0.45) +
  geom_violin(
    position = position_dodge(width = 0.76),
    colour = NA, alpha = 0.34, width = 0.72, trim = TRUE, scale = "width", show.legend = FALSE
  ) +
  geom_boxplot(
    position = position_dodge(width = 0.76),
    width = 0.32, notch = TRUE, notchwidth = 0.55,
    outlier.shape = NA, colour = INK_BLACK, linewidth = 0.40
  ) +
  geom_text(
    data = star_df, aes(x = code, y = y, label = star),
    inherit.aes = FALSE, fontface = "bold", size = 9.2 / ggplot2::.pt, colour = INK_BLACK
  ) +
  scale_fill_manual(values = c(HSC = "#71B433", MFB = "#DB123C"), name = NULL) +
  scale_y_continuous(breaks = c(-2, 0, 2), labels = fmt_num_axis()) +
  coord_cartesian(ylim = c(-2.6, 4.18)) +
  labs(x = NULL, y = "ssGSEA z-score") +
  theme_sun_box() +
  theme(
    axis.text.x = element_text(size = 8.4, colour = INK_BLACK),
    axis.text.y = element_text(size = 8.0, colour = INK_BLACK),
    axis.title.y = element_text(size = 9.0, colour = INK_BLACK),
    legend.position = "right",
    legend.justification = "top",
    legend.background = element_rect(fill = "white", colour = INK_BLACK, linewidth = 0.40),
    legend.margin = margin(2, 4, 2, 4),
    legend.key.height = unit(12, "pt"),
    legend.key.width  = unit(10, "pt"),
    legend.text = element_text(size = 8.4, colour = INK_BLACK),
    plot.margin = margin(12, 4, 2, 12)
  )

left_lines  <- paste0(m_codes[1:5], ":", pw_order[1:5])
right_lines <- paste0(m_codes[6:10], ":", pw_order[6:10])

draw_fn <- function() {
  pushViewport(viewport(x = 0.5, y = 0.67, width = 1.0, height = 0.66))
  grid.draw(ggplot2::ggplotGrob(p_top))
  popViewport()

  # Bottom dashed 2-column pathway key box matching original 5K
  pushViewport(viewport(x = 0.47, y = 0.17, width = 0.88, height = 0.31))
  grid.rect(gp = gpar(fill = "white", col = INK_BLACK, lty = "dashed", lwd = 0.65))
  ys <- seq(0.86, 0.14, length.out = 5)
  for (i in 1:5) {
    grid.text(left_lines[i],  x = 0.025, y = ys[i], just = c("left", "center"),
              gp = gpar(fontsize = 6.4, col = INK_BLACK, fontfamily = FONT_FAMILY))
    grid.text(right_lines[i], x = 0.515, y = ys[i], just = c("left", "center"),
              gp = gpar(fontsize = 6.4, col = INK_BLACK, fontfamily = FONT_FAMILY))
  }
  popViewport()
}

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig05", "fig05_K.pdf"), 5.06, 2.98, draw_fn = draw_fn)
