# Atomic Panel Script: SFig 4D — 12 EC subcluster faceted horizontal KEGG ORA barplots
# Native pkg: clusterProfiler + ggplot2 + cowplot (L2)

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

suppressPackageStartupMessages({
  library(cowplot)
})

p <- build_kegg_ora_facets(
  kegg_tsv = file.path(PAPER_ROOT, "data_small", "tables", "endo_kegg_ora.tsv"),
  cluster_order = EC_PAPER_ORDER,
  ncol_grid = 3,
  top_n = 5,
  bar_fill = "#8E1B42",
  title_fs = 7.6,
  text_fs = 6.5
)

save_panel_outputs(plot_obj = p, fig_id = "sfig04", panel_id = "D", width_in = 7.78, height_in = 5.68)
cat("[DONE] sfig04_D (12 EC KEGG ORA facets)\n")
