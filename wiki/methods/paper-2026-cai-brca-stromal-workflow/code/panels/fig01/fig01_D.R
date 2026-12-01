# Atomic Panel Script: Fig 1D — 3-lineage stromal subcluster UMAPs + dashed supergroup envelopes + 4-col legend
# Native pkg: Seurat + ggplot2 (L2); Wiki ref: scrna-celltype-umap

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

suppressPackageStartupMessages({
  library(Seurat)
  library(cowplot)
})

load_umap_df <- function(rds_name, red_name, order_vec, super_map) {
  o <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", rds_name))
  emb <- as.data.frame(Embeddings(o, red_name))
  colnames(emb)[1:2] <- c("u1", "u2")
  emb$paper_label <- factor(to_paper_label(o@meta.data[rownames(emb), "subclusters"]), levels = order_vec)
  emb$num_id <- as.integer(emb$paper_label)
  emb$supergroup <- unname(super_map[as.character(emb$paper_label)])
  rm(o); gc(FALSE)
  emb
}

fib_super <- c(
  "C1_mFib_ACTA2" = "mFib", "C9_mFib_COL12A1" = "mFib",
  "C4_iFib_BNC2" = "iFib", "C5_iFib_CXCL8" = "iFib", "C6_iFib_NFKB1" = "iFib", "C8_iFib_CCL19" = "iFib",
  "C3_lpFib_PLA2G2A" = "lpFib", "C7_lpFib_APOD" = "lpFib", "C10_lpFib_ABCA8" = "lpFib", "C13_lpFib_LUM" = "lpFib",
  "C11_tFib_ENO1" = "tFib", "C14_tFib_A2M" = "tFib",
  "C12_apFib_CD74" = "apFib", "C2_ifnFib_HSPA6" = "ifnFib"
)
ec_super <- c(
  "C1_ArtEC_SEMA3G" = "ArtEC", "C2_ArtEC_DLL4" = "ArtEC",
  "C3_CapEC_CD36" = "CapEC", "C4_TipEC_PGF" = "TipEC",
  "C5_VenEC_HIF1A" = "VenEC", "C6_VenEC_CD74" = "VenEC",
  "C7_tEC_DOCK4" = "tEC", "C8_emtEC_CD24" = "emtEC", "C9_emtEC_COL1A1" = "emtEC",
  "C10_nEC_IL6" = "inflEC", "C11_nEC_HMOX1" = "inflEC", "C12_LEC_CCL21" = "LEC"
)
mural_super <- c(
  "C1_SMC_MLY9" = "SMC", "C2_SMC_FN1" = "SMC", "C3_SMC_MYH11" = "SMC",
  "C1_tPC_COL3A1" = "tPC", "C2_tPC_CCL19" = "tPC", "C3_tPC_CD74" = "tPC",
  "C4_tPC_SEPT7" = "tPC", "C5_tPC_PRKG1" = "tPC",
  "C6_nPC_CXCL8" = "nPC", "C7_nPC_GJA5" = "nPC"
)

make_lineage_panel <- function(df, pal, title_txt) {
  cents <- df %>% group_by(paper_label, num_id) %>%
    summarise(u1 = median(u1), u2 = median(u2), .groups = "drop")

  # Smooth convex hulls per supergroup (trimmed 5%-95% to avoid outlier spikes)
  hulls <- df %>%
    group_by(supergroup) %>%
    filter(
      u1 >= quantile(u1, 0.03) & u1 <= quantile(u1, 0.97),
      u2 >= quantile(u2, 0.03) & u2 <= quantile(u2, 0.97)
    ) %>%
    group_modify(~ .x[chull(.x$u1, .x$u2), ]) %>%
    ungroup()

  scents <- df %>% group_by(supergroup) %>%
    summarise(u1 = median(u1), u2 = median(u2), .groups = "drop")

  # Place EC crimson supergroup labels in clean peripheral corridors so they never collide with cluster numbers or dashed lines
  if (title_txt == "EC") {
    xr <- range(df$u1, na.rm = TRUE); yr <- range(df$u2, na.rm = TRUE)
    dx <- diff(xr); dy <- diff(yr)
    ec_offsets <- data.frame(
      supergroup = c("inflEC", "emtEC", "CapEC", "VenEC", "TipEC", "tEC", "ArtEC", "LEC"),
      ox = c(0.00, -0.22, -0.20, -0.26,  0.22,  0.26,  0.02,  0.00) * dx,
      oy = c(0.11,  0.07,  0.06, -0.02,  0.02, -0.04, -0.12, -0.10) * dy,
      stringsAsFactors = FALSE
    )
    scents <- scents %>%
      left_join(ec_offsets, by = "supergroup") %>%
      mutate(
        u1_orig = u1, u2_orig = u2,
        u1 = u1 + ifelse(is.na(ox), 0, ox),
        u2 = u2 + ifelse(is.na(oy), 0, oy)
      )
    p_base <- ggplot(df, aes(u1, u2)) +
      geom_point(aes(colour = paper_label), size = 1.15, alpha = 0.92, stroke = 0) +
      geom_polygon(data = hulls, aes(group = supergroup), fill = NA, colour = "#C82829",
                   linetype = "dashed", linewidth = 0.72) +
      geom_text(data = cents, aes(label = num_id), colour = "#111111", size = 3.1, fontface = "bold") +
      geom_segment(data = scents, aes(x = u1_orig, y = u2_orig, xend = u1, yend = u2),
                   colour = "#C82829", linewidth = 0.35, alpha = 0.7) +
      geom_label(data = scents, aes(label = supergroup), colour = "#C82829", fill = alpha("#FFFFFF", 0.85),
                 label.size = 0, label.padding = unit(0.08, "lines"), size = 3.2, fontface = "bold") +
      coord_cartesian(xlim = xr + c(-0.18, 0.16) * dx, ylim = yr + c(-0.14, 0.12) * dy, clip = "off")
  } else {
    p_base <- ggplot(df, aes(u1, u2)) +
      geom_point(aes(colour = paper_label), size = 1.15, alpha = 0.92, stroke = 0) +
      geom_polygon(data = hulls, aes(group = supergroup), fill = NA, colour = "#C82829",
                   linetype = "dashed", linewidth = 0.72) +
      geom_text(data = cents, aes(label = num_id), colour = "#111111", size = 3.2, fontface = "bold") +
      geom_text(data = scents, aes(label = supergroup), colour = "#C82829", size = 3.5, fontface = "bold",
                vjust = -0.75)
  }

  p_base +
    scale_colour_manual(values = pal, drop = FALSE) +
    labs(title = title_txt) +
    theme_void(base_size = 10) +
    theme(
      plot.title = element_text(hjust = 0.5, size = 12.5, face = "bold", colour = "#111111", margin = margin(b = 2)),
      legend.position = "none",
      plot.margin = margin(2, 6, 2, 6)
    )
}

df_fib   <- load_umap_df("seurat_caf_display.rds",   "HarmonyUMAP2D", FIB_PAPER_ORDER,   fib_super)
df_ec    <- load_umap_df("seurat_ec_display.rds",    "fastMNNUMAP2D", EC_PAPER_ORDER,    ec_super)
df_mural <- load_umap_df("seurat_mural_display.rds", "HarmonyUMAP2D", MURAL_PAPER_ORDER, mural_super)

p_fib   <- make_lineage_panel(df_fib,   PAL_FIB,   "Fib")
p_ec    <- make_lineage_panel(df_ec,    PAL_EC,    "EC")
p_mural <- make_lineage_panel(df_mural, PAL_MURAL, "Mural cell")

# Clean 4-column unified legend matching original Fig 1D layout
make_col_leg <- function(items) {
  # items: list of list(type="header"|"item", label=..., col=...)
  n <- length(items)
  ys <- rev(seq_len(n))
  df_l <- data.frame(
    y = ys,
    type = vapply(items, `[[`, "", "type"),
    label = vapply(items, `[[`, "", "label"),
    col = vapply(items, function(z) if (is.null(z$col) || is.na(z$col)) NA_character_ else as.character(z$col), "")
  )
  ggplot(df_l, aes(y = y)) +
    geom_point(data = filter(df_l, type == "item"), aes(x = 0.08, colour = col), size = 3.3) +
    scale_colour_identity() +
    geom_text(data = filter(df_l, type == "header"), aes(x = 0.02, label = label),
              hjust = 0, fontface = "bold", size = 3.3, colour = "#111111") +
    geom_text(data = filter(df_l, type == "item"), aes(x = 0.16, label = label),
              hjust = 0, fontface = "plain", size = 3.05, colour = "#111111") +
    coord_cartesian(xlim = c(0, 1.05), ylim = c(0.4, max(10.6, n + 0.6)), clip = "off") +
    theme_void() +
    theme(plot.margin = margin(0, 2, 0, 2))
}

mk_items <- function(hdr, vec, pal) {
  out <- list()
  if (!is.null(hdr)) out[[length(out) + 1]] <- list(type = "header", label = hdr, col = NA)
  for (nm in vec) out[[length(out) + 1]] <- list(type = "item", label = nm, col = unname(pal[nm]))
  out
}

col1 <- mk_items("Fib", FIB_PAPER_ORDER[1:9], PAL_FIB)
col2 <- c(mk_items(NULL, FIB_PAPER_ORDER[10:14], PAL_FIB),
          mk_items("EC", EC_PAPER_ORDER[1:4], PAL_EC))
col3 <- c(mk_items(NULL, EC_PAPER_ORDER[5:12], PAL_EC),
          mk_items("Mural cell", MURAL_PAPER_ORDER[1], PAL_MURAL))
col4 <- mk_items(NULL, MURAL_PAPER_ORDER[2:10], PAL_MURAL)

leg_row <- plot_grid(make_col_leg(col1), make_col_leg(col2), make_col_leg(col3), make_col_leg(col4), ncol = 4)
top_row <- plot_grid(p_fib, p_ec, p_mural, ncol = 3, rel_widths = c(1.02, 0.96, 1.02))
p_all <- plot_grid(top_row, leg_row, ncol = 1, rel_heights = c(0.62, 0.38))

save_panel_outputs(plot_obj = p_all, fig_id = "fig01", panel_id = "D", width_in = 11.34, height_in = 5.65)
cat("[DONE] fig01_D\n")
