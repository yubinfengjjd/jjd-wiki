# Atomic Panel Script: Fig 4E — EC PROGENy 14-pathway activity heatmap
# Native pkg: ComplexHeatmap (L1)

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

draw_4e <- function() {
  draw_progeny_heatmap(
    progeny_tsv = file.path(PAPER_ROOT, "data_small", "tables", "endo_progeny_top500.tsv"),
    label_fs = 7.4
  )
}

save_panel_outputs(draw_fn = draw_4e, fig_id = "fig04", panel_id = "E", width_in = 2.88, height_in = 3.30)
cat("[DONE] fig04_E\n")
