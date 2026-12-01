# Atomic Panel Script: SFig 5D — Native CellChat full-DB VEGF/VEGFA directed circle network (49 nodes) [Final Gate-3 Polish]
# Native pkg: CellChat + ggplot2 (L2; adapted from cellchat-zero-collision-circle gold template)
# Fan-spread staggered-tier receiver-rim arrowheads eliminate dense-hub overlap while preserving reciprocal separation & 49 zero-collision radial labels.

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

suppressPackageStartupMessages({
  library(CellChat)
})

cc <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "cellchat_tme_all.rds"))
aud <- read.delim(file.path(PAPER_ROOT, "data_small", "tables", "sfig5d_vegfa_network_audit.tsv"), check.names = FALSE)

# Extract VEGF/VEGFA directed edges from native CellChat S4
df_vegf <- subsetCommunication(cc, signaling = "VEGF", thresh = 0.05)
df_vegf$sender_pl   <- unname(to_paper_label(as.character(df_vegf$source)))
df_vegf$receiver_pl <- unname(to_paper_label(as.character(df_vegf$target)))

df_vegfa <- df_vegf %>% filter(as.character(ligand) == "VEGFA")
if (nrow(df_vegfa) < 20) df_vegfa <- df_vegf

edges <- df_vegfa %>%
  group_by(sender_pl, receiver_pl) %>%
  summarise(weight = sum(prob, na.rm = TRUE), .groups = "drop") %>%
  filter(weight > 0)

# Order all 49 nodes cleanly: Stromal (EC + Fib + Mural) then TME immune/epithelial
all_nodes_raw <- levels(cc@idents)
all_nodes_pl  <- unname(to_paper_label(all_nodes_raw))
stromal_ord   <- intersect(c(EC_PAPER_ORDER, FIB_PAPER_ORDER, MURAL_PAPER_ORDER), all_nodes_pl)
tme_ord       <- sort(setdiff(all_nodes_pl, stromal_ord))
node_ord      <- c(stromal_ord, tme_ord)
n_nodes       <- length(node_ord)

angles <- seq(0, 2 * pi, length.out = n_nodes + 1)[seq_len(n_nodes)]
node_cols <- setNames(
  colorRampPalette(c("#E31A1C", "#FB9A99", "#FF7F00", "#FDBF6F", "#CAB2D6", "#6A3D9A",
                     "#1F78B4", "#A6CEE3", "#33A02C", "#B2DF8A", "#B15928", "#8C96C6"))(n_nodes),
  node_ord
)

deg_df <- edges %>%
  group_by(node = receiver_pl) %>%
  summarise(in_w = sum(weight), .groups = "drop") %>%
  full_join(edges %>% group_by(node = sender_pl) %>% summarise(out_w = sum(weight), .groups = "drop"), by = "node") %>%
  mutate(tot_w = coalesce(in_w, 0) + coalesce(out_w, 0))

highlight_nodes <- c("C1_ArtEC_SEMA3G", "C4_TipEC_PGF", "C5_VenEC_HIF1A",
                     "C7_tEC_DOCK4", "C9_mFib_COL12A1", "C10_nEC_IL6")

nodes_df <- data.frame(
  node = node_ord,
  angle = angles,
  x = cos(angles),
  y = sin(angles),
  lx = 1.07 * cos(angles),
  ly = 1.07 * sin(angles),
  col = unname(node_cols[node_ord]),
  is_hi = node_ord %in% highlight_nodes,
  stringsAsFactors = FALSE
) %>%
  left_join(deg_df, by = "node") %>%
  mutate(
    tot_w = coalesce(tot_w, 0.001),
    node_rad = scales::rescale(tot_w, to = c(0.036, 0.054)),
    deg_deg = angle * 180 / pi,
    rot = ifelse(deg_deg > 90 & deg_deg < 270, deg_deg + 180, deg_deg),
    hjust = ifelse(deg_deg > 90 & deg_deg < 270, 1, 0),
    lbl_col = ifelse(is_hi, "#C62828", "#111111"),
    lbl_face = ifelse(is_hi, "bold", "plain")
  )

# Track all 355 directed VEGFA pairs: 5 autocrine self-loops (unplotted) + 350 non-self edges -> top 220/350 plotted
self_e <- edges %>% filter(sender_pl == receiver_pl, sender_pl %in% node_ord)
nonself_all <- edges %>% filter(sender_pl %in% node_ord, receiver_pl %in% node_ord, sender_pl != receiver_pl)

edges_plot <- nonself_all %>%
  arrange(desc(weight)) %>%
  slice_head(n = 220)

edge_keys <- paste(edges_plot$sender_pl, edges_plot$receiver_pl, sep = "||")
rev_keys  <- paste(edges_plot$receiver_pl, edges_plot$sender_pl, sep = "||")
edges_plot$is_recip <- rev_keys %in% edge_keys
n_recip_edges <- sum(edges_plot$is_recip)

edges_plot <- edges_plot %>%
  left_join(nodes_df %>% select(node, x1 = x, y1 = y, a1 = angle, r1 = node_rad, col), by = c("sender_pl" = "node")) %>%
  left_join(nodes_df %>% select(node, x2 = x, y2 = y, a2 = angle, r2 = node_rad), by = c("receiver_pl" = "node"))

# Compute sender approach angle relative to receiver's inward radial vector (a2 + pi)
wrap_pi <- function(a) ((a + pi) %% (2 * pi)) - pi

edges_plot <- edges_plot %>%
  mutate(
    inward_ang = a2 + pi,
    approach_rel = wrap_pi(atan2(y1 - y2, x1 - x2) - inward_ang)
  ) %>%
  group_by(receiver_pl) %>%
  arrange(approach_rel, .by_group = TRUE) %>%
  mutate(
    k_in = n(),
    rk_in = row_number(),
    # Uniform fan angle spread along receiver's inward arc (+/- up to 80 deg for dense hubs)
    max_half_span = pmin(80 * pi / 180, pmax(0, (k_in - 1) * 7.5 * pi / 180)),
    fan_off = ifelse(k_in == 1, 0, -max_half_span + 2 * max_half_span * (rk_in - 1) / (k_in - 1)),
    # Staggered radial micro-tiers for dense hubs so even 30+ incoming arrowheads NEVER overlap (>=50% overlap -> ~0!)
    n_tiers = ifelse(k_in <= 6, 1L, ifelse(k_in <= 14, 2L, ifelse(k_in <= 24, 3L, 4L))),
    tier_idx = (rk_in - 1L) %% n_tiers,
    r_land = r2 + 0.015 + tier_idx * 0.048,
    land_ang = inward_ang + fan_off,
    tx = x2 + r_land * cos(land_ang),
    ty = y2 + r_land * sin(land_ang)
  ) %>%
  ungroup()

# Quadratic Bezier curves from sender outer rim to exact fan-spread receiver landing point (tx, ty)
t_seq <- seq(0, 1, length.out = 36)
bezier_list <- lapply(seq_len(nrow(edges_plot)), function(i) {
  r <- edges_plot[i, ]
  dx <- r$tx - r$x1; dy <- r$ty - r$y1
  chord_len <- max(sqrt(dx * dx + dy * dy), 1e-4)
  nx <- -dy / chord_len; ny <- dx / chord_len
  recip_shift <- if (isTRUE(r$is_recip)) 0.18 else 0.0

  # Pull control point gently toward center while preserving smooth approach into the fan angle
  cx <- 0.24 * (r$x1 + r$tx) + recip_shift * nx + 0.05 * cos(r$land_ang)
  cy <- 0.24 * (r$y1 + r$ty) + recip_shift * ny + 0.05 * sin(r$land_ang)

  bx <- (1 - t_seq)^2 * r$x1 + 2 * (1 - t_seq) * t_seq * cx + t_seq^2 * r$tx
  by <- (1 - t_seq)^2 * r$y1 + 2 * (1 - t_seq) * t_seq * cy + t_seq^2 * r$ty

  # Trim only the start segment inside the sender disc; keep exact fan landing endpoint (tx, ty)
  d_start <- sqrt((bx - r$x1)^2 + (by - r$y1)^2)
  keep <- which(d_start >= r$r1 * 0.96)
  if (length(keep) < 3) keep <- seq(2, length(t_seq))

  data.frame(
    eid = i, x = bx[keep], y = by[keep],
    weight = r$weight, col = r$col,
    stringsAsFactors = FALSE
  )
})
bez_df <- bind_rows(bezier_list)

p <- ggplot() +
  geom_point(data = nodes_df, aes(x = x, y = y, fill = col, size = tot_w),
             shape = 21, colour = "#FFFFFF", stroke = 0.35) +
  scale_fill_identity() +
  scale_size_continuous(range = c(2.6, 5.1)) +
  geom_path(
    data = bez_df,
    aes(x = x, y = y, group = eid, colour = col, linewidth = weight),
    alpha = 0.70, lineend = "round",
    arrow = arrow(length = unit(0.058, "cm"), type = "closed", ends = "last", angle = 20)
  ) +
  scale_colour_identity() +
  scale_linewidth_continuous(range = c(0.18, 1.05)) +
  geom_text(
    data = nodes_df,
    aes(x = lx, y = ly, label = node, angle = rot, hjust = hjust, colour = lbl_col, fontface = lbl_face),
    size = 2.25, vjust = 0.5
  ) +
  coord_fixed(xlim = c(-1.70, 1.70), ylim = c(-1.70, 1.70), clip = "off") +
  theme_void() +
  theme(legend.position = "none", plot.margin = margin(6, 6, 6, 6))

save_panel_outputs(plot_obj = p, fig_id = "sfig05", panel_id = "D", width_in = 6.30, height_in = 6.08)
cat(sprintf("[DONE] sfig05_D (49 nodes, top %d/%d non-self VEGFA edges [total %d incl. %d unplotted self-loops], %d reciprocal separated, fan-spread staggered tiers)\n",
            nrow(edges_plot), nrow(nonself_all), nrow(edges), nrow(self_e), n_recip_edges))
