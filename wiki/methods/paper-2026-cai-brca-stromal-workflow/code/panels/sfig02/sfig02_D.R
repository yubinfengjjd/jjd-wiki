# Atomic Panel Script: SFig 2D — 14 Fib subcluster KEGG ORA bubble matrix
# Native pkg: clusterProfiler + ggplot2 (L2)

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "tables", "caf_kegg_ora.tsv"), check.names = FALSE)
df$paper_label <- unname(to_paper_label(df$cluster))
df$logp <- -log10(pmax(as.numeric(df$p.adjust), 1e-300))

# Keep top 4 significant KEGG pathways per Fib subcluster, then display across all 14 subclusters
top_pw <- df %>%
  filter(p.adjust < 0.05) %>%
  group_by(paper_label) %>%
  arrange(p.adjust, desc(Count)) %>%
  slice_head(n = 4) %>%
  ungroup() %>%
  distinct(Description) %>%
  pull(Description)

sub <- df %>%
  filter(Description %in% top_pw, p.adjust < 0.05) %>%
  mutate(
    pw_clean = paste0("KEGG_", toupper(gsub("[^A-Za-z0-9]+", "_", Description))),
    pw_clean = gsub("_+$", "", pw_clean),
    pw_clean = stringr::str_trunc(pw_clean, width = 44)
  )

# Order columns like original SFig 2D diagonal progression (high-count clusters first)
col_ord <- sub %>%
  group_by(paper_label) %>%
  summarise(n_pw = n(), max_lp = max(logp), .groups = "drop") %>%
  arrange(desc(n_pw), desc(max_lp)) %>%
  pull(paper_label)
col_ord <- c(col_ord, setdiff(FIB_PAPER_ORDER, col_ord))

# Order pathways diagonally by their primary peak cluster
pw_ord <- sub %>%
  group_by(pw_clean) %>%
  slice_max(order_by = logp, n = 1, with_ties = FALSE) %>%
  ungroup() %>%
  mutate(col_rank = match(paper_label, col_ord)) %>%
  arrange(desc(col_rank), logp) %>%
  pull(pw_clean)

sub$paper_label <- factor(sub$paper_label, levels = col_ord)
sub$pw_clean <- factor(sub$pw_clean, levels = unique(pw_ord))

p <- ggplot(sub, aes(x = paper_label, y = pw_clean)) +
  geom_point(aes(size = Count, colour = logp), alpha = 0.92) +
  scale_colour_gradientn(
    colours = c("#E88873", "#CC4C8A", "#7A2A8A", "#3E1B73"),
    name = "logp"
  ) +
  scale_size_continuous(name = "Count", range = c(1.6, 4.8), breaks = scales::pretty_breaks(4)) +
  labs(x = NULL, y = NULL) +
  theme_bw(base_size = 8.5) +
  theme(
    panel.border = element_rect(colour = "#111111", fill = NA, linewidth = 0.6),
    panel.grid.major = element_line(colour = "#EAEAEA", linewidth = 0.35),
    panel.grid.minor = element_blank(),
    axis.text.y = element_text(size = 6.2, colour = "#333333"),
    axis.text.x = element_text(angle = 90, hjust = 1, vjust = 0.5, size = 7.4, colour = "#111111"),
    axis.ticks = element_line(colour = "#111111", linewidth = 0.4),
    legend.position = "right",
    legend.title = element_text(size = 8.2, colour = "#111111"),
    legend.text = element_text(size = 7.6, colour = "#111111"),
    legend.key.height = unit(0.32, "cm"),
    plot.margin = margin(6, 4, 4, 4)
  ) +
  guides(
    size = guide_legend(order = 1, override.aes = list(colour = "#111111")),
    colour = guide_colorbar(order = 2, barwidth = unit(0.28, "cm"), barheight = unit(1.8, "cm"))
  )

save_panel_outputs(plot_obj = p, fig_id = "sfig02", panel_id = "D", width_in = 6.82, height_in = 7.34)
cat(sprintf("[DONE] sfig02_D (%d pathways x %d clusters)\n", length(unique(sub$pw_clean)), length(col_ord)))
