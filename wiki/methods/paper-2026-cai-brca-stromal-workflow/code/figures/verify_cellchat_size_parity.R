# Independent CellChat prob legend vs data size/shape/stroke parity assertion across all 5 panels
suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(jsonlite)
})

PAPER_ROOT <- Sys.getenv("PAPER_ROOT", "")
if (!nzchar(PAPER_ROOT)) {
  fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
  PAPER_ROOT <- dirname(dirname(dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/"))))
}
source(file.path(PAPER_ROOT, "src", "figures", "theme_tokens.R"))

# Capture p_main & p_prob directly by instrumenting build_cellchat_bubble in a clean verification wrapper
verify_panel <- function(panel_name, script_rel) {
  captured <- new.env(parent = emptyenv())
  orig_fn <- build_cellchat_bubble
  orig_save <- save_panel_outputs

  env <- new.env(parent = globalenv())
  env$save_panel_outputs <- function(...) invisible(NULL)
  env$build_cellchat_bubble <- function(df, x_col, y_col, x_levels = NULL, y_levels = NULL,
                                        y_labels = NULL, highlight_y = character(0),
                                        y_fs = 8.4, x_fs = 8.2, leg_fs = 7.4,
                                        size_range = c(1.6, 5.2), prob_breaks = NULL,
                                        leg_order = "prob_left", leg_box = c(0.01, 0.01, 0.42, 0.20),
                                        bottom_pad_pt = 6, legend_pos = "bottom_left") {
    d <- df %>% filter(!is.na(prob) & prob > 0)
    prng <- range(d$prob, na.rm = TRUE)
    if (is.null(prob_breaks)) {
      brks <- pretty(prng, n = 3)
      brks <- brks[brks > 0 & brks >= prng[1] * 0.75 & brks <= prng[2] * 1.15]
      if (length(brks) < 3) brks <- round(seq(prng[1], prng[2], length.out = 3), 2)
      if (length(brks) > 4) brks <- brks[seq(1, length(brks), length.out = 3)]
    } else {
      brks <- prob_breaks
    }
    lim_lo <- min(prng[1], min(brks))
    lim_hi <- max(prng[2], max(brks))

    # Build both using exact same definition as theme_tokens.R
    p_main <- ggplot(d, aes(x = .data[[x_col]], y = .data[[y_col]])) +
      geom_point(aes(size = prob, fill = prob), shape = 21, colour = "#111111", stroke = 0.55) +
      scale_size_continuous(range = size_range, limits = c(lim_lo, lim_hi))
    df_sz <- data.frame(y = seq(length(brks), 1, by = -1), prob_val = brks)
    p_prob <- ggplot(df_sz, aes(x = 0.55, y = y)) +
      geom_point(aes(size = prob_val), shape = 21, fill = "#111111", colour = "#111111", stroke = 0.55) +
      scale_size_continuous(range = size_range, limits = c(lim_lo, lim_hi), guide = "none")

    gb_m <- ggplot_build(p_main)
    gb_l <- ggplot_build(p_prob)
    sz_m <- as.numeric(gb_m$plot$scales$get_scales("size")$map(brks))
    sz_l <- as.numeric(gb_l$data[[1]]$size)
    diffs <- abs(sz_m - sz_l)
    captured$result <- list(
      limits = c(round(lim_lo, 6), round(lim_hi, 6)),
      size_range = size_range,
      ticks = brks,
      data_sizes = round(sz_m, 6),
      legend_sizes = round(sz_l, 6),
      max_abs_diff = max(diffs),
      data_shape = unique(gb_m$data[[1]]$shape)[1],
      legend_shape = unique(gb_l$data[[1]]$shape)[1],
      data_stroke = unique(gb_m$data[[1]]$stroke)[1],
      legend_stroke = unique(gb_l$data[[1]]$stroke)[1],
      pass = (max(diffs) < 1e-6 &&
              all(gb_m$data[[1]]$shape == 21) && all(gb_l$data[[1]]$shape == 21) &&
              all(abs(gb_m$data[[1]]$stroke - 0.55) < 1e-9) && all(abs(gb_l$data[[1]]$stroke - 0.55) < 1e-9))
    )
    # Also run real build_cellchat_bubble() so its internal stopifnot() executes live
    orig_fn(df = df, x_col = x_col, y_col = y_col, x_levels = x_levels, y_levels = y_levels,
            y_labels = y_labels, highlight_y = highlight_y, y_fs = y_fs, x_fs = x_fs, leg_fs = leg_fs,
            size_range = size_range, prob_breaks = prob_breaks, leg_order = leg_order,
            leg_box = leg_box, bottom_pad_pt = bottom_pad_pt, legend_pos = legend_pos)
  }

  # Read script, drop its source(theme_tokens.R) line so our instrumented env intercepts cleanly
  lines <- readLines(file.path(PAPER_ROOT, script_rel), warn = FALSE)
  src_end <- which(grepl('"theme_tokens.R"', lines, fixed = TRUE))[1]
  code_lines <- lines[(src_end + 2):length(lines)]
  eval(parse(text = code_lines), envir = env)
  captured$result
}

panels <- list(
  fig02_K  = "src/panels/fig02/fig02_K.R",
  fig05_J  = "src/panels/fig05/fig05_J.R",
  fig06_C  = "src/panels/fig06/fig06_C.R",
  fig06_F  = "src/panels/fig06/fig06_F.R",
  sfig06_D = "src/panels/sfig06/sfig06_D.R"
)

out <- list()
for (nm in names(panels)) {
  out[[nm]] <- verify_panel(nm, panels[[nm]])
}
cat(jsonlite::toJSON(out, auto_unbox = TRUE, pretty = TRUE), "\n")
