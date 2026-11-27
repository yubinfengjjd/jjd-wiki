#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 4 Panel A (Atomic Panel Script · Round 2/2 BLOCKER 1 Fix)
# Native Package: CellChat::netVisual_circle on data_small/fig04/fig04_cellchat_list.rds
#                 3-Node Focus (TM4SF1+Malig <-> SPP1+TAM & SPP1-TAM), Zero Self-Loops
# Physical Size : 3.60 x 2.55 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) {
  dirname(dirname(dirname(normalizePath(.this_script))))
} else {
  "src"
}
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig04", "fig04_helpers.R"))

suppressPackageStartupMessages({
  library(CellChat)
  library(igraph)
  library(data.table)
})

cc_list <- readRDS(file.path(DATA_DIR, "fig04", "fig04_cellchat_list.rds"))
cc_cnt  <- data.table::fread(file.path(DATA_DIR, "fig04", "fig04_cellchat_net_counts.tsv"), data.table = FALSE)
stopifnot(all(c("Tumor(LN-)", "Tumor(LN+)") %in% names(cc_list)))

nodes3 <- c("TM4SF1+ Malig", "SPP1+ TAM", "SPP1- TAM")
m_lnm_raw <- cc_list[["Tumor(LN-)"]]@net$count[nodes3, nodes3, drop = FALSE]
m_lnp_raw <- cc_list[["Tumor(LN+)"]]@net$count[nodes3, nodes3, drop = FALSE]

# Hard assertion against frozen fig04_cellchat_net_counts.tsv (100% exact)
for (grp in c("Tumor(LN-)", "Tumor(LN+)")) {
  m_cur <- if (grp == "Tumor(LN-)") m_lnm_raw else m_lnp_raw
  sub_f <- cc_cnt[cc_cnt$ln_group == grp & cc_cnt$sender %in% nodes3 & cc_cnt$receiver %in% nodes3, ]
  for (i in seq_len(nrow(sub_f))) {
    stopifnot(m_cur[sub_f$sender[i], sub_f$receiver[i]] == sub_f$n_interactions[i])
  }
}

# Keep ONLY the 4 true tumor <-> TAM comparison edges (zero self-loops & TAM-TAM edges, matching ORIG Fig 4A!)
keep_tumor_tam_edges <- function(m) {
  out <- matrix(0, nrow = 3, ncol = 3, dimnames = dimnames(m))
  out["TM4SF1+ Malig", "SPP1+ TAM"] <- m["TM4SF1+ Malig", "SPP1+ TAM"]
  out["TM4SF1+ Malig", "SPP1- TAM"] <- m["TM4SF1+ Malig", "SPP1- TAM"]
  out["SPP1+ TAM", "TM4SF1+ Malig"] <- m["SPP1+ TAM", "TM4SF1+ Malig"]
  out["SPP1- TAM", "TM4SF1+ Malig"] <- m["SPP1- TAM", "TM4SF1+ Malig"]
  out
}
m_lnm <- keep_tumor_tam_edges(m_lnm_raw)
m_lnp <- keep_tumor_tam_edges(m_lnp_raw)
stopifnot(
  m_lnm["TM4SF1+ Malig", "SPP1+ TAM"] == 48L, m_lnm["TM4SF1+ Malig", "SPP1- TAM"] == 45L,
  m_lnm["SPP1+ TAM", "TM4SF1+ Malig"] == 25L, m_lnm["SPP1- TAM", "TM4SF1+ Malig"] == 15L,
  m_lnp["TM4SF1+ Malig", "SPP1+ TAM"] == 20L, m_lnp["TM4SF1+ Malig", "SPP1- TAM"] == 14L,
  m_lnp["SPP1+ TAM", "TM4SF1+ Malig"] == 6L,  m_lnp["SPP1- TAM", "TM4SF1+ Malig"] == 3L
)
cat("[VERIFY fig04_A] 3-node tumor<->TAM counts exact: LN- (48,45,25,15), LN+ (20,14,6,3).\n")

min_sym <- intToUtf8(0x2212L)
# Unique whitespace names + vertex.label.color = NA suppress netVisual_circle's colliding internal vertex labels
blank_names <- c(" ", "  ", "   ")
rownames(m_lnm) <- colnames(m_lnm) <- blank_names
rownames(m_lnp) <- colnames(m_lnp) <- blank_names
cols_3 <- stats::setNames(c("#409079", "#C65341", "#52A5C1"), blank_names)
w_max <- max(m_lnm, m_lnp, na.rm = TRUE)

# True mathematical superscript node labels (quoted strings keep digits 1/4 uniform bold in R plotmath)
lbl_malig <- expression(bold("TM4SF1"^"+" * "Malig"))
lbl_tamp  <- expression(bold("SPP1"^"+" * "TAM"))
lbl_tamm  <- bquote(bold("SPP1"^.(min_sym) * "TAM"))

add_radial_node_labels <- function() {
  # igraph::in_circle() rescaled to [-1, 1] places V1=(+1,0), V2=(-1,+1), V3=(-1,-1).
  # Place labels radially outside circles & all curved arcs/arrowheads with >=5 pt canvas margin.
  graphics::text(x = -0.95, y =  1.28, labels = lbl_tamp,  cex = 0.49, adj = c(0.5, 0.0), col = "#111111")
  graphics::text(x = -0.95, y = -1.28, labels = lbl_tamm,  cex = 0.49, adj = c(0.5, 1.0), col = "#111111")
  graphics::text(x =  1.15, y =  0.00, labels = lbl_malig, cex = 0.46, adj = c(0.0, 0.5), col = "#111111")
}

draw_fig04_A <- function() {
  old_par <- graphics::par(no.readonly = TRUE)
  on.exit(graphics::par(old_par), add = TRUE)
  graphics::par(mfrow = c(1, 2), mar = c(0.9, 0.15, 1.5, 1.45), oma = c(0.85, 0.15, 0.20, 0.45), xpd = NA, bg = "white")

  CellChat::netVisual_circle(
    m_lnm,
    color.use          = cols_3,
    weight.scale       = TRUE,
    edge.weight.max    = w_max,
    vertex.weight      = c(22, 20, 20),
    vertex.size.max    = 7.2,
    vertex.label.cex   = 0.01,
    vertex.label.color = NA,
    label.edge         = TRUE,
    edge.label.cex     = 0.56,
    edge.label.color   = "#111111",
    edge.width.max     = 4.2,
    edge.curved        = 0.34,
    alpha.edge         = 0.80,
    arrow.size         = 0.28,
    margin             = 0.52,
    title.name         = NULL
  )
  add_radial_node_labels()
  graphics::mtext(paste0("PTC(LN", min_sym, ")"), side = 3, line = 0.15, cex = 0.72, font = 2, col = "#111111")

  CellChat::netVisual_circle(
    m_lnp,
    color.use          = cols_3,
    weight.scale       = TRUE,
    edge.weight.max    = w_max,
    vertex.weight      = c(22, 20, 20),
    vertex.size.max    = 7.2,
    vertex.label.cex   = 0.01,
    vertex.label.color = NA,
    label.edge         = TRUE,
    edge.label.cex     = 0.56,
    edge.label.color   = "#111111",
    edge.width.max     = 4.2,
    edge.curved        = 0.34,
    alpha.edge         = 0.80,
    arrow.size         = 0.28,
    margin             = 0.52,
    title.name         = NULL
  )
  add_radial_node_labels()
  graphics::mtext("PTC(LN+)", side = 3, line = 0.15, cex = 0.72, font = 2, col = "#111111")
}

export_panel_draw(draw_fig04_A, "fig04", "A", width_in = 3.60, height_in = 2.55, dpi = 300L)
rm(list = ls()); gc()
