# Atomic Panel Script: SFig 2E — Fib scMetabolism(AUCell) + limma horizontal lollipop dotchart [T3 R2]
# Native pkg: ggplot2 (L2)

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

p <- build_metabolism_lollipop(
  limma_tsv = file.path(PAPER_ROOT, "data_small", "tables", "caf_metabolism_aucell_limma.tsv"),
  pal = PAL_FIB,
  title_txt = "Top_Metabolic_pathway",
  top_n_per_cluster = 2,
  max_pathways = 12,
  path_fs = 6.5,
  leg_fs = 6.5,
  wrap_width = 34,
  line_h = 0.78,
  chart_rel_h = 0.81,
  max_chars = 56
)

save_panel_outputs(plot_obj = p, fig_id = "sfig02", panel_id = "E", width_in = 5.00, height_in = 4.18)
cat("[DONE] sfig02_E (T3 R2: 13 pathways, crisp >2pt y-label spacing)\n")
