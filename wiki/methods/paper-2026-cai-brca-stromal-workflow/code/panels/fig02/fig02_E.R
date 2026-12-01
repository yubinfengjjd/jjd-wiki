# Atomic Panel Script: Fig 2E — CAF PROGENy 14-pathway activity heatmap
# Native pkg: ComplexHeatmap (L1)

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

draw_2e <- function() {
  draw_progeny_heatmap(
    progeny_tsv = file.path(PAPER_ROOT, "data_small", "tables", "caf_progeny_top500.tsv"),
    label_fs = 7.6
  )
}

save_panel_outputs(draw_fn = draw_2e, fig_id = "fig02", panel_id = "E", width_in = 3.34, height_in = 3.25)
cat("[DONE] fig02_E\n")
