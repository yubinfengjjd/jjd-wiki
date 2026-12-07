# src/panels/fig01/fig01_D.R — Bray-Curtis PCoA centroids ± SD crossbars
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig01_pcoa_bray.tsv"), check.names = FALSE)
# Scale coordinates cleanly to percentage/1000 units if very small, or keep exact native axis scale
v1 <- round(df$pcoa1_var[1], 1)
v2 <- round(df$pcoa2_var[1], 1)
p_perm <- df$permanova_p[1]

# Compute pure mean & SD per cluster (descriptive location/dispersion only, zero hypothesis test)
sum_df <- df %>%
  group_by(cluster) %>%
  summarise(
    mx = mean(pcoa1), sdx = sd(pcoa1),
    my = mean(pcoa2), sdy = sd(pcoa2),
    .groups = "drop"
  ) %>%
  mutate(short_lbl = ifelse(cluster == "MBC1", "C1", "C2"))

# Match original orientation: C1 on left, C2 on right (sign-invariant ordination flip if needed)
sign_x <- if (sum_df$mx[sum_df$cluster == "MBC1"] > sum_df$mx[sum_df$cluster == "MBC2"]) -1 else 1
sum_df$mx <- sum_df$mx * sign_x
# Convert tiny Bray-Curtis proportions to clean readable display units (x1000) if max < 0.1
scale_fac <- if (max(abs(c(sum_df$mx + sum_df$sdx, sum_df$my + sum_df$sdy))) < 0.08) 1000 else 1
sum_df$mx  <- sum_df$mx  * scale_fac
sum_df$sdx <- sum_df$sdx * scale_fac
sum_df$my  <- sum_df$my  * scale_fac
sum_df$sdy <- sum_df$sdy * scale_fac

x_lim <- range(c(sum_df$mx - sum_df$sdx, sum_df$mx + sum_df$sdx))
y_lim <- range(c(sum_df$my - sum_df$sdy, sum_df$my + sum_df$sdy))
x_pad <- 0.25 * diff(x_lim); y_pad <- 0.30 * diff(y_lim)

perm_txt <- paste0("PERMANOVA\ntest: ", ifelse(p_perm < 0.001, "p < 0.001", sprintf("p = %.3f", p_perm)))

c1_row <- sum_df[sum_df$cluster == "MBC1", , drop = FALSE]
c2_row <- sum_df[sum_df$cluster == "MBC2", , drop = FALSE]

p <- ggplot(sum_df, aes(x = mx, y = my)) +
  geom_segment(aes(x = mx - sdx, xend = mx + sdx, y = my, yend = my, colour = cluster), linewidth = 0.95) +
  geom_segment(aes(x = mx, xend = mx, y = my - sdy, yend = my + sdy, colour = cluster), linewidth = 0.95) +
  # C1: solid green filled circle with white text
  geom_point(data = c1_row, shape = 21, size = 11.0, fill = "#7CC538", colour = "#7CC538", stroke = 1.2) +
  geom_text(data = c1_row, aes(label = short_lbl), colour = "white", fontface = "bold", size = 9.5 / ggplot2::.pt) +
  # C2: white filled circle with thick crimson border and crimson text
  geom_point(data = c2_row, shape = 21, size = 11.0, fill = "white", colour = "#DB123C", stroke = 1.6) +
  geom_text(data = c2_row, aes(label = short_lbl), colour = "#DB123C", fontface = "bold", size = 9.5 / ggplot2::.pt) +
  annotate(
    "text",
    x = x_lim[1] - 0.18 * diff(x_lim),
    y = y_lim[2] + 0.24 * diff(y_lim),
    label = perm_txt,
    hjust = 0, vjust = 1,
    size = 8.4 / ggplot2::.pt,
    colour = INK_BLACK,
    lineheight = 1.12
  ) +
  scale_colour_manual(values = c(MBC1 = "#7CC538", MBC2 = "#DB123C"), guide = "none") +
  scale_x_continuous(labels = fmt_num_axis()) +
  scale_y_continuous(labels = fmt_num_axis()) +
  coord_cartesian(xlim = c(x_lim[1] - x_pad, x_lim[2] + x_pad),
                  ylim = c(y_lim[1] - 0.18 * diff(y_lim), y_lim[2] + y_pad)) +
  labs(
    title = "PCoA analysis",
    x = sprintf("PCoA1 [%.1f%%]", v1),
    y = sprintf("PCoA2 [%.1f%%]", v2)
  ) +
  theme_sun_box() +
  theme(plot.title = element_text(size = 10.6, hjust = 0.5))

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig01", "fig01_D.pdf"), 2.10, 2.85)
