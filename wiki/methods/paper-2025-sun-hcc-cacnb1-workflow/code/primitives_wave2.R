# ==============================================================================
# src/primitives_wave2.R — Wave 2 (Fig 4-6) Isolated Visual Primitives
# Strictly isolated from Wave 1 signed src/primitives.R (zero stale drift).
# ==============================================================================
if (!exists("PAPER_ROOT", envir = .GlobalEnv)) {
  stop("Source src/theme_tokens.R and src/theme_tokens_wave2.R first")
}

# ------------------------------------------------------------------------------
# Wave 2 Prim A: CellChat Pathway Composite (Top ComplexHeatmap + Bottom 3-col Hierarchy)
# ------------------------------------------------------------------------------
prim_cellchat_pathway_composite <- function(cc_obj, pathway_name, title_txt) {
  suppressPackageStartupMessages({
    library(ComplexHeatmap)
    library(circlize)
    library(grid)
  })
  prob_arr <- cc_obj@netP$prob
  if (!(pathway_name %in% dimnames(prob_arr)[[3]])) {
    stop(paste("Pathway not found in CellChat netP$prob:", pathway_name))
  }
  mat_raw <- prob_arr[, , pathway_name]
  ct_order <- c("B_cell", "Cycling", "Endothelia", "Epithelia", "ILC",
                "Mesenchyme", "MP", "pDC", "Plasma", "T_cell")
  short_lbl <- c(B_cell = "B", Cycling = "Cycling", Endothelia = "Endothelia",
                 Epithelia = "Epithelia", ILC = "ILC", Mesenchyme = "Mesenchyme",
                 MP = "MP", pDC = "pDC", Plasma = "Plasma", T_cell = "T")
  ord20 <- c(paste0("high_", ct_order), paste0("low_", ct_order))
  ord20 <- ord20[ord20 %in% rownames(mat_raw)]
  mat <- mat_raw[ord20, ord20, drop = FALSE]

  disp_row <- sub("_cell$", "", ord20)
  disp_col <- unname(short_lbl[sub("^(high|low)_", "", ord20)])
  ct_vec   <- sub("^(high|low)_", "", ord20)

  pal_cc10 <- c(
    B_cell = "#E41A1C", Cycling = "#984EA3", Endothelia = "#4DAF4A",
    Epithelia = "#E6AB02", ILC = "#FF7F00", Mesenchyme = "#F781BF",
    MP = "#A65628", pDC = "#80B1D3", Plasma = "#66C2A5", T_cell = "#377EB8"
  )
  ct_cols <- unname(pal_cc10[ct_vec])

  vmax <- max(mat, na.rm = TRUE)
  if (!is.finite(vmax) || vmax <= 0) vmax <- 1e-4
  col_fun <- circlize::colorRamp2(
    c(0, vmax * 0.25, vmax * 0.55, vmax * 0.85, vmax),
    PAL_CC_PROB_HM
  )

  col_sums <- colSums(mat, na.rm = TRUE)
  row_sums <- rowSums(mat, na.rm = TRUE)

  ha_top <- HeatmapAnnotation(
    Strength = anno_barplot(col_sums, border = FALSE, gp = gpar(fill = ct_cols, col = NA),
                            axis_param = list(gp = gpar(fontsize = 5.0))),
    show_annotation_name = FALSE,
    height = unit(7.5, "mm")
  )
  ha_right <- rowAnnotation(
    Strength = anno_barplot(row_sums, border = FALSE, gp = gpar(fill = ct_cols, col = NA),
                            axis_param = list(gp = gpar(fontsize = 5.0))),
    show_annotation_name = FALSE,
    width = unit(7.5, "mm")
  )
  ha_left <- rowAnnotation(
    CT = ct_vec,
    col = list(CT = pal_cc10),
    show_annotation_name = FALSE,
    show_legend = FALSE,
    simple_anno_size = unit(1.6, "mm")
  )
  ha_bot <- HeatmapAnnotation(
    CT = ct_vec,
    col = list(CT = pal_cc10),
    show_annotation_name = FALSE,
    show_legend = FALSE,
    simple_anno_size = unit(1.6, "mm")
  )

  rownames(mat) <- disp_row
  colnames(mat) <- disp_col

  ht <- Heatmap(
    mat,
    name = "cc_prob",
    col = col_fun,
    cluster_rows = FALSE,
    cluster_columns = FALSE,
    row_names_side = "left",
    row_names_gp = gpar(fontsize = 5.2, col = INK_BLACK, fontfamily = FONT_FAMILY),
    column_names_side = "bottom",
    column_names_rot = 90,
    column_names_gp = gpar(fontsize = 5.2, col = INK_BLACK, fontfamily = FONT_FAMILY),
    rect_gp = gpar(col = "white", lwd = 0.30),
    border_gp = gpar(col = INK_BLACK, lwd = 1.5),
    top_annotation = ha_top,
    right_annotation = ha_right,
    left_annotation = ha_left,
    bottom_annotation = ha_bot,
    width  = ncol(mat) * unit(1.92, "mm"),
    height = nrow(mat) * unit(1.92, "mm"),
    column_title = title_txt,
    column_title_gp = gpar(fontsize = 9.0, col = INK_BLACK, fontfamily = FONT_FAMILY),
    row_title = "Sources (Sender)",
    row_title_gp = gpar(fontsize = 6.8, col = INK_BLACK, fontfamily = FONT_FAMILY),
    heatmap_legend_param = list(
      title = "Commun.\nProb.",
      title_gp = gpar(fontsize = 5.8, col = INK_BLACK, fontfamily = FONT_FAMILY),
      labels_gp = gpar(fontsize = 5.4, col = INK_BLACK),
      legend_height = unit(18, "mm"),
      grid_width = unit(2.4, "mm"),
      border = NA
    )
  )

  k10 <- length(ct_order)
  y_pos <- seq(k10, 1, by = -1)
  names(y_pos) <- ct_order

  edges_list <- list()
  for (s in ord20) {
    is_hi <- grepl("^high_", s)
    s_ct  <- sub("^(high|low)_", "", s)
    x_s   <- if (is_hi) 0.18 else 0.82
    y_s   <- y_pos[s_ct]
    for (t_ct in ct_order) {
      t_cols <- intersect(c(paste0("high_", t_ct), paste0("low_", t_ct)), colnames(mat_raw))
      w <- sum(mat_raw[s, t_cols], na.rm = TRUE)
      if (is.finite(w) && w > 0) {
        edges_list[[length(edges_list) + 1L]] <- data.frame(
          x = x_s, y = y_s, xend = 0.50, yend = y_pos[t_ct],
          w = w, sender_ct = s_ct, stringsAsFactors = FALSE
        )
      }
    }
  }
  edge_df <- if (length(edges_list) > 0) do.call(rbind, edges_list) else data.frame(x=numeric(),y=numeric(),xend=numeric(),yend=numeric(),w=numeric(),sender_ct=character())

  nodes_left  <- data.frame(x = 0.18, y = y_pos, ct = ct_order, lbl = paste0("high_", unname(short_lbl[ct_order])))
  nodes_mid   <- data.frame(x = 0.50, y = y_pos, ct = ct_order)
  nodes_right <- data.frame(x = 0.82, y = y_pos, ct = ct_order, lbl = paste0("low_",  unname(short_lbl[ct_order])))

  p_hier <- ggplot() +
    {if (nrow(edge_df) > 0) geom_segment(
      data = edge_df,
      aes(x = x, y = y, xend = xend, yend = yend, colour = sender_ct, linewidth = w),
      alpha = 0.72, show.legend = FALSE
    )} +
    geom_point(data = nodes_left,  aes(x = x, y = y, colour = ct), shape = 16, size = 2.6, show.legend = FALSE) +
    geom_point(data = nodes_right, aes(x = x, y = y, colour = ct), shape = 16, size = 2.6, show.legend = FALSE) +
    geom_point(data = nodes_mid,   aes(x = x, y = y, colour = ct), shape = 21, size = 2.6, fill = "white", stroke = 0.9, show.legend = FALSE) +
    geom_text(data = nodes_left,  aes(x = x - 0.035, y = y, label = lbl), hjust = 1, size = 6.0 / ggplot2::.pt, colour = INK_BLACK) +
    geom_text(data = nodes_right, aes(x = x + 0.035, y = y, label = lbl), hjust = 0, size = 6.0 / ggplot2::.pt, colour = INK_BLACK) +
    annotate("text", x = 0.18, y = k10 + 0.9, label = "Source", colour = "#C8245B", size = 7.0 / ggplot2::.pt, fontface = "bold") +
    annotate("text", x = 0.50, y = k10 + 0.9, label = "Target", colour = "#C8245B", size = 7.0 / ggplot2::.pt, fontface = "bold") +
    annotate("text", x = 0.82, y = k10 + 0.9, label = "Source", colour = "#1E7D74", size = 7.0 / ggplot2::.pt, fontface = "bold") +
    scale_colour_manual(values = pal_cc10, guide = "none") +
    scale_linewidth_continuous(range = c(0.25, 2.2), guide = "none") +
    coord_cartesian(xlim = c(-0.22, 1.22), ylim = c(0.4, k10 + 1.35), clip = "off") +
    theme_void() +
    theme(plot.margin = margin(2, 2, 2, 2))

  draw_fn <- function() {
    pushViewport(viewport(x = 0.49, y = 0.70, width = 0.98, height = 0.60, just = c("center", "center")))
    draw(ht, newpage = FALSE, padding = unit(c(4, 5, 2, 4), "mm"))
    popViewport()

    pushViewport(viewport(x = 0.5, y = 0.405, width = 0.92, height = 0.04, just = c("center", "center")))
    grid.lines(x = c(0.06, 0.48), y = c(0.80, 0.80), gp = gpar(col = "#D62728", lwd = 2.0))
    grid.lines(x = c(0.52, 0.94), y = c(0.80, 0.80), gp = gpar(col = "#1F5CE6", lwd = 2.0))
    grid.text("High glutathione metabolism", x = 0.27, y = 0.22, gp = gpar(col = "#D62728", fontsize = 6.0, fontfamily = FONT_FAMILY))
    grid.text("Low glutathione metabolism",  x = 0.73, y = 0.22, gp = gpar(col = "#1F5CE6", fontsize = 6.0, fontfamily = FONT_FAMILY))
    popViewport()

    pushViewport(viewport(x = 0.5, y = 0.19, width = 0.98, height = 0.38, just = c("center", "center")))
    grid.draw(ggplot2::ggplotGrob(p_hier))
    popViewport()
  }
  draw_fn
}

# ------------------------------------------------------------------------------
# Wave 2 Prim B: Native CellChat::netVisual_bubble Epithelial L-R Bubble Plot
# (Fig 4H & 4I: native CellChat extraction, closed p<=0.01 endpoint, orig bubble
#  diameter ~0.95% frame width, slim colorbar height 56% of data frame, 0% width drift)
# ------------------------------------------------------------------------------
prim_cellchat_epithelia_dotplot <- function(
  cc_obj, source_name, lr_levels,
  box_label, box_colour,
  lp_min, lp_max,
  lock_panel_w_pt = 555.0, lock_panel_h_pt = 102.0
) {
  suppressPackageStartupMessages({
    library(CellChat)
    library(grid)
  })
  ct_targets <- c("B_cell", "Cycling", "Endothelia", "ILC", "Mesenchyme", "MP", "pDC", "Plasma", "T_cell")
  all_targets <- setdiff(levels(cc_obj@idents), c("high_Epithelia", "low_Epithelia"))

  # Native CellChat::netVisual_bubble call on frozen CellChat object (L2 native extraction + Sun 2025 layout)
  bub_res <- CellChat::netVisual_bubble(
    cc_obj,
    sources.use = source_name,
    targets.use = all_targets,
    remove.isolate = TRUE,
    return.data = TRUE
  )
  sub <- bub_res$communication
  sub$target_ct <- sub("^(high|low)_", "", as.character(sub$target))
  sub$lr_name   <- as.character(sub$interaction_name_2)
  sub$prob_raw  <- if ("prob.original" %in% colnames(sub)) sub$prob.original else sub$prob
  sub <- sub[sub$target_ct %in% ct_targets & sub$lr_name %in% lr_levels & is.finite(sub$prob_raw) & sub$prob_raw > 0, , drop = FALSE]

  # CellChat native pval coding: 3 => p <= 0.01 (closed endpoint!), 2 => 0.01 < p < 0.05
  agg <- sub %>%
    group_by(target_ct, lr_name) %>%
    summarise(prob = max(prob_raw, na.rm = TRUE), pval_code = max(pval, na.rm = TRUE), .groups = "drop") %>%
    mutate(
      target_ct = factor(target_ct, levels = rev(ct_targets)),
      lr_pair   = factor(lr_name, levels = lr_levels),
      pval_tier = factor(
        ifelse(pval_code >= 3, "p <= 0.01", "0.01 < p < 0.05"),
        levels = c("0.01 < p < 0.05", "p <= 0.01")
      ),
      prob_norm = if (lp_max > lp_min) pmin(1, pmax(0, (log10(pmax(prob, 1e-12)) - lp_min) / (lp_max - lp_min))) else 0.5
    )

  # Primary bubble size ~5.25 pt diameter (~0.95% of 555 pt frame width, ~29% smaller than R1)
  # Colorbar height = 57 pt (~56% of 102 pt data frame height), slim barwidth = 7.5 pt (aspect ~7.6)
  p <- ggplot(agg, aes(x = lr_pair, y = target_ct)) +
    geom_point(aes(colour = prob_norm, size = pval_tier), shape = 16, alpha = 0.96) +
    scale_x_discrete(position = "top", drop = FALSE) +
    scale_y_discrete(drop = FALSE) +
    scale_colour_gradientn(
      colours = PAL_CC_DOT_GRAD,
      limits = c(0, 1),
      breaks = c(0.04, 0.96),
      labels = c("min", "max"),
      name = "Commun. Prob.",
      guide = guide_colorbar(
        order = 1,
        barwidth = unit(7.5, "pt"),
        barheight = unit(55.5, "pt"),
        ticks = FALSE,
        frame.colour = NA
      )
    ) +
    scale_size_manual(
      values = c("0.01 < p < 0.05" = 1.35, "p <= 0.01" = 2.15),
      labels = c("0.01 < p < 0.05", "p \u2264 0.01"),
      name = "p-value",
      drop = FALSE,
      guide = guide_legend(order = 2, override.aes = list(colour = INK_BLACK))
    ) +
    labs(x = NULL, y = NULL) +
    theme_sun_box() +
    theme(
      panel.grid.major = element_line(colour = "#F0F0F0", linewidth = 0.30),
      axis.text.x.top  = element_text(angle = 90, hjust = 0, vjust = 0.5, size = 6.2, colour = INK_BLACK),
      axis.text.y      = element_text(size = 8.0, colour = INK_BLACK),
      legend.position  = "right",
      legend.justification = c(0, 0.05),
      legend.title     = element_text(size = 7.2, colour = INK_BLACK),
      legend.text      = element_text(size = 6.8, colour = INK_BLACK),
      legend.key.height = unit(9.5, "pt"),
      legend.spacing.y = unit(2.5, "pt"),
      legend.margin    = margin(0, 0, 2, 2),
      plot.margin      = margin(3, 6, 6, 14)
    )

  draw_fn <- function() {
    gt <- ggplot2::ggplotGrob(p)
    p_idx <- which(gt$layout$name == "panel")
    gt$widths[gt$layout$l[p_idx[1]]]  <- grid::unit(lock_panel_w_pt, "pt")
    gt$heights[gt$layout$t[p_idx[1]]] <- grid::unit(lock_panel_h_pt, "pt")
    grid::grid.draw(gt)

    # Crisp dashed Source badge box above colorbar in top-right corridor (zero collision with colorbar)
    pushViewport(viewport(x = unit(1, "npc") - unit(54, "pt"), y = unit(1, "npc") - unit(22, "pt"),
                          width = unit(92, "pt"), height = unit(36, "pt")))
    grid.rect(gp = gpar(fill = "white", col = box_colour, lty = "dashed", lwd = 0.9))
    grid.text(box_label, gp = gpar(col = box_colour, fontsize = 7.5, fontfamily = FONT_FAMILY, lineheight = 1.08))
    popViewport()
  }
  draw_fn
}
