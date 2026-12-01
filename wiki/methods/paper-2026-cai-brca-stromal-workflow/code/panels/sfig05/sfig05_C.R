# Atomic Panel Script: SFig 5C — 10 Mural subcluster faceted horizontal KEGG ORA barplots [Errata-corrected Mural]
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
  kegg_tsv = file.path(PAPER_ROOT, "data_small", "tables", "pvl_kegg_ora.tsv"),
  cluster_order = MURAL_PAPER_ORDER,
  ncol_grid = 3,
  top_n = 6,
  bar_fill = "#8E1B42",
  title_fs = 8.5,
  text_fs = 6.8
)

save_panel_outputs(plot_obj = p, fig_id = "sfig05", panel_id = "C", width_in = 11.88, height_in = 5.95)
cat("[DONE] sfig05_C (10 Mural KEGG ORA facets)\n")
