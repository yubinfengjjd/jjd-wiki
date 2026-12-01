# Atomic Panel Script: Fig 5K — Mural Top_Metabolic_pathway horizontal lollipop chart (scMetabolism AUCell + limma)
# Native pkg: ggplot2 on AUCell+limma one-vs-rest output (L2)

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

p <- build_metabolism_lollipop(
  limma_tsv = file.path(PAPER_ROOT, "data_small", "tables", "pvl_metabolism_aucell_limma.tsv"),
  pal = PAL_MURAL,
  title_txt = "Top_Metabolic_pathway",
  top_n_per_cluster = 3,
  max_pathways = 16,
  path_fs = 8.0,
  leg_fs = 7.4
)

save_panel_outputs(plot_obj = p, fig_id = "fig05", panel_id = "K", width_in = 5.08, height_in = 6.52)
cat("[DONE] fig05_K\n")
