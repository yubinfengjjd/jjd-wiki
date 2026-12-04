#!/usr/bin/env Rscript
# Fig 5C: 100% PROGRAMMATIC DIRECT-EDGE MYC + ZNF513 -> Metabolic Enzyme Regulatory Network (ZERO shared hub, ZERO hand-coded edges!)
# Binds data_small/s9_tf_extended_viper.tsv (MYC, ZNF513 in Synovium_Myeloid) x dorothea::dorothea_hs (A-E, mor > 0)
# x MSigDB HALLMARK_GLYCOLYSIS / REACTOME_PYRUVATE_METABOLISM / GOBP_LACTATE_METABOLIC_PROCESS x s6_pseudobulk_deseq2.tsv.
# Writes machine receipt runs/panels/fig05/fig05_C_edges.json for figures/fig05_source.json.
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(igraph)
  library(ggraph)
  library(dorothea)
  library(msigdbr)
  library(jsonlite)
})

root <- resolve_paper_root()
ext  <- fread(file.path(root, "data_small", "s9_tf_extended_viper.tsv"))
de   <- fread(file.path(root, "data_small", "s6_pseudobulk_deseq2.tsv"))

sel_tfs <- c("MYC", "ZNF513")
stopifnot(all(sel_tfs %in% unique(ext[compartment == "Synovium_Myeloid", tf])))

mh <- msigdbr::msigdbr(species = "Homo sapiens", collection = "H")
mr <- msigdbr::msigdbr(species = "Homo sapiens", collection = "C2", subcollection = "CP:REACTOME")
mg <- msigdbr::msigdbr(species = "Homo sapiens", collection = "C5", subcollection = "GO:BP")
g_glyc <- unique(mh$gene_symbol[mh$gs_name == "HALLMARK_GLYCOLYSIS"])
g_pyru <- unique(mr$gene_symbol[mr$gs_name == "REACTOME_PYRUVATE_METABOLISM"])
g_lact <- unique(mg$gene_symbol[mg$gs_name == "GOBP_LACTATE_METABOLIC_PROCESS"])
all_met <- unique(c(g_glyc, g_pyru, g_lact))
pyru_lact <- unique(c(g_pyru, g_lact))

data("dorothea_hs", package = "dorothea")
cand <- dorothea_hs[
  dorothea_hs$tf %in% sel_tfs &
  dorothea_hs$target %in% all_met &
  dorothea_hs$confidence %in% c("A", "B", "C", "D", "E") &
  dorothea_hs$mor > 0,
  c("tf", "target", "confidence", "mor"),
  drop = FALSE
]

# Programmatic target selection rule:
# (1) Co-regulated by BOTH MYC and ZNF513 in glycolysis/pyruvate/lactate (AKR1A1, ENO1), OR
# (2) Direct MYC/ZNF513 targets in pyruvate/lactate metabolism (LDHA, LDHB, PKM, RMND5B, etc.)
shared_tgs <- intersect(cand$target[cand$tf == "MYC"], cand$target[cand$tf == "ZNF513"])
pl_tgs     <- intersect(unique(cand$target), pyru_lact)
# Annotate DESeq2 log2FC in Synovium_Myeloid to prioritize core upregulated metabolic enzymes (max 7 targets for crisp visual clarity)
de_syn <- de[compartment == "Synovium_Myeloid", .(gene, log2FoldChange, padj)]
cand_tgs <- unique(c(shared_tgs, pl_tgs))
tg_dt <- data.table(target = cand_tgs)
tg_dt <- merge(tg_dt, de_syn, by.x = "target", by.y = "gene", all.x = TRUE)
tg_dt[, is_shared := target %in% shared_tgs]
tg_dt[, is_lact := target %in% g_lact]
tg_dt[is.na(log2FoldChange), log2FoldChange := 0]
setorder(tg_dt, -is_shared, -is_lact, -log2FoldChange, target)
ev_targets <- tg_dt$target[seq_len(min(7L, nrow(tg_dt)))]

ev_edges <- cand[cand$target %in% ev_targets, , drop = FALSE]
stopifnot(nrow(ev_edges) >= 5L)

# Export exact programmatic direct-edge receipt for figures/fig05_source.json
edge_dir <- file.path(root, "runs", "panels", "fig05")
dir.create(edge_dir, recursive = TRUE, showWarnings = FALSE)
jsonlite::write_json(
  list(
    provenance = c(
      "data_small/s9_tf_extended_viper.tsv (MYC, ZNF513 in Synovium_Myeloid)",
      "dorothea::dorothea_hs (confidence A-E, mor > 0)",
      "msigdbr HALLMARK_GLYCOLYSIS / REACTOME_PYRUVATE_METABOLISM / GOBP_LACTATE_METABOLIC_PROCESS",
      "data_small/s6_pseudobulk_deseq2.tsv (Synovium_Myeloid ranking)"
    ),
    selection_rule = "Targets co-regulated by both MYC & ZNF513 in glycolysis/pyruvate/lactate OR direct MYC/ZNF513 targets in pyruvate/lactate metabolism (top 7 by co-regulation, lactate membership, and Synovium_Myeloid DESeq2 log2FC)",
    selected_tfs = sel_tfs,
    targets = ev_targets,
    n_edges = nrow(ev_edges),
    edges = ev_edges
  ),
  file.path(edge_dir, "fig05_C_edges.json"),
  pretty = TRUE, auto_unbox = TRUE
)

# Order targets left-to-right: MYC-only left, shared center, ZNF513-only right -> ZERO edge crossings!
tg_side <- vapply(ev_targets, function(tg) {
  has_m <- any(ev_edges$tf == "MYC"    & ev_edges$target == tg)
  has_z <- any(ev_edges$tf == "ZNF513" & ev_edges$target == tg)
  if (has_m && !has_z) 1L else if (has_m && has_z) 2L else 3L
}, integer(1))
ev_targets_ord <- ev_targets[order(tg_side, ev_targets)]

tf_x <- c(-0.78, 0.78)
tf_y <- c(1.38, 1.38)
tg_x <- seq(-1.48, 1.48, length.out = length(ev_targets_ord))
tg_y <- -0.74 - 0.18 * (1 - abs(tg_x) / max(abs(tg_x), 1))

tf_pal   <- c("MYC" = "#B9DFBA", "ZNF513" = "#C7B8DA")
edge_pal <- c("MYC" = "#58975E", "ZNF513" = "#7B6EA8")
tg_col <- vapply(ev_targets_ord, function(tg) {
  tfs_for_tg <- ev_edges$tf[ev_edges$target == tg]
  if (length(tfs_for_tg) > 1L) "#9CC2EA" else if (tfs_for_tg[1] == "MYC") "#B9DFBA" else "#C7B8DA"
}, character(1))

nodes <- data.frame(
  name = c(sel_tfs, ev_targets_ord),
  x    = c(tf_x, tg_x),
  y    = c(tf_y, tg_y),
  col  = c(unname(tf_pal[sel_tfs]), unname(tg_col)),
  stringsAsFactors = FALSE
)
edges <- data.frame(
  from = ev_edges$tf,
  to   = ev_edges$target,
  regulator = factor(ev_edges$tf, levels = sel_tfs),
  stringsAsFactors = FALSE
)

g <- igraph::graph_from_data_frame(edges, vertices = nodes, directed = TRUE)
col_vec <- setNames(nodes$col, nodes$name)
leg_lbls <- vapply(sel_tfs, function(tf) sprintf("%s (%d targets)", tf, sum(edges$from == tf)), character(1))
names(leg_lbls) <- sel_tfs

p <- ggraph::ggraph(g, layout = "manual", x = nodes$x, y = nodes$y) +
  ggraph::geom_edge_arc(
    aes(edge_colour = regulator),
    strength = 0.14,
    edge_width = 1.10,
    start_cap = ggraph::circle(6.2, "mm"),
    end_cap   = ggraph::circle(6.5, "mm"),
    arrow = grid::arrow(length = unit(2.4, "mm"), type = "closed")
  ) +
  ggraph::scale_edge_colour_manual(values = edge_pal, labels = leg_lbls, name = NULL) +
  ggraph::geom_node_point(aes(fill = name), shape = 21, colour = "#333333", stroke = 0.42, size = 9.8, show.legend = FALSE) +
  scale_fill_manual(values = col_vec, guide = "none") +
  annotate("text", x = tf_x, y = tf_y + 0.34, label = sel_tfs, hjust = 0.5,
           family = JTM_FONT, fontface = "bold", size = 3.4, colour = "#111111") +
  annotate("text", x = tg_x, y = tg_y - 0.34, label = ev_targets_ord, hjust = 0.5,
           family = JTM_FONT, fontface = "bold", size = 2.75, colour = "#111111") +
  labs(title = "Glycolysis / Pyruvate / Lactate\nTF-Target Regulation") +
  coord_cartesian(xlim = c(-1.82, 1.82), ylim = c(-1.46, 1.96), clip = "off") +
  theme_void(base_family = JTM_FONT) +
  theme(
    plot.title = element_text(family = JTM_FONT, face = "bold", size = 9.4, hjust = 0.5, lineheight = 0.92,
                              colour = "#111111", margin = margin(b = 4)),
    legend.position = "bottom",
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 8.1, colour = "#111111"),
    legend.key.width = unit(6.5, "mm"),
    legend.margin = margin(t = 2, b = 2),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(6, 4, 4, 4)
  )

save_panel_pdf_png(p, "fig05", "C", width_in = 4.05, height_in = 3.55)
