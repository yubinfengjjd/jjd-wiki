# Atomic Panel Script: Fig 4K — EC Top3_Metabolic_pathway horizontal lollipop chart (scMetabolism AUCell + limma)
# Native pkg: ggplot2 on AUCell+limma one-vs-rest output (L2)

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

p <- build_metabolism_lollipop(
  limma_tsv = file.path(PAPER_ROOT, "data_small", "tables", "endo_metabolism_aucell_limma.tsv"),
  pal = PAL_EC,
  title_txt = "Top3_Metabolic_pathway",
  top_n_per_cluster = 3,
  max_pathways = 20,
  path_fs = 7.8,
  leg_fs = 7.2
)

save_panel_outputs(plot_obj = p, fig_id = "fig04", panel_id = "K", width_in = 4.96, height_in = 6.42)
cat("[DONE] fig04_K\n")
