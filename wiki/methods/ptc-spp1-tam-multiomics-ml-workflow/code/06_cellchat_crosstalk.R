# 06_cellchat_crosstalk.R — pmc13788201
# Fig. 4A-D: CellChat v2.2.0 ligand-receptor crosstalk between malignant
# epithelial subtypes and SPP1+/- TAMs, separately in Tumor(LN-) and Tumor(LN+).
# Inputs : data_small/step04_epi_annotated.rds (epi_subtype)
#          data_small/step05_myeloid_annotated.rds (mye_subtype, macrophage subtypes)
# Outputs: data_small/fig04/{fig04_cellchat_net_counts, fig04_cellchat_net_weights,
#                           fig04_cellchat_lr_tm4sf1_to_spp1,
#                           fig04_cellchat_lr_spp1_to_tm4sf1}.tsv
#          runs/step06_cellchat_preflight.json, runs/step06_receipt.json

.rwiki_libs <- strsplit(Sys.getenv("RWIKI_R_LIBS", ""), .Platform$path.sep, fixed = TRUE)[[1]]
.rwiki_libs <- .rwiki_libs[nzchar(.rwiki_libs)]
if (length(.rwiki_libs) > 0L) .libPaths(c(.rwiki_libs, .libPaths()))
set.seed(42)

suppressPackageStartupMessages({
  library(Seurat)
  library(Matrix)
  library(dplyr)
  library(data.table)
  library(jsonlite)
  library(CellChat)
})
summarise <- dplyr::summarise; mutate <- dplyr::mutate; arrange <- dplyr::arrange; select <- dplyr::select; rename <- dplyr::rename; filter <- dplyr::filter; group_by <- dplyr::group_by; count <- dplyr::count; ungroup <- dplyr::ungroup; desc <- dplyr::desc

.resolve_paper_root <- function() {
  env_root <- Sys.getenv("PAPER_ROOT", "")
  if (nzchar(env_root)) return(normalizePath(env_root, winslash = "/", mustWork = FALSE))
  fa <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
  if (length(fa) > 0L) return(normalizePath(file.path(dirname(sub("^--file=", "", fa[1])), ".."), winslash = "/", mustWork = FALSE))
  normalizePath(".", winslash = "/", mustWork = FALSE)
}
ROOT <- .resolve_paper_root()
DSM  <- file.path(ROOT, "data_small")
RUNS <- file.path(ROOT, "runs")
FIG  <- file.path(DSM, "fig04")
dir.create(FIG, showWarnings = FALSE, recursive = TRUE)
dir.create(RUNS, showWarnings = FALSE, recursive = TRUE)

MACRO_SUBTYPES <- c("SPP1+ TAM", "C1Q+ TAM", "APOC1+ TAM", "Cycling Mye")
LN_GROUPS <- c("Tumor(LN-)", "Tumor(LN+)")
MIN_CELLS <- 10L
TARGET_CELLS <- 20L

write_tsv <- function(x, path) data.table::fwrite(as.data.frame(x), file = path, sep = "\t", quote = FALSE)
write_receipt <- function(name, obj) jsonlite::write_json(obj, file.path(RUNS, name), auto_unbox = TRUE, pretty = TRUE, digits = NA)
msg <- function(...) message(sprintf("[%s] %s", format(Sys.time(), "%H:%M:%S"), sprintf(...)))

## ================================================================ A. assemble epithelial + macrophage cell groups
msg("Loading step04 epithelial + step05 myeloid objects")
epi <- readRDS(file.path(DSM, "step04_epi_annotated.rds"))
mye <- readRDS(file.path(DSM, "step05_myeloid_annotated.rds"))
epi <- JoinLayers(epi); mye <- JoinLayers(mye)

epi_keep <- colnames(epi)[as.character(epi$epi_subtype) != "nTFCs"]
mac_keep <- colnames(mye)[as.character(mye$mye_subtype) %in% MACRO_SUBTYPES]

# TAM reclassification per Methods (p.14): SPP1 UMI > 0 -> SPP1+ TAM, else SPP1- TAM
cts_m <- LayerData(mye, assay = "RNA", layer = "counts")
if ("SPP1" %in% rownames(cts_m)) {
  spp1_counts <- cts_m["SPP1", mac_keep, drop = TRUE]
} else {
  msg("SPP1 absent from myeloid counts; all TAMs classified SPP1- TAM")
  spp1_counts <- setNames(rep(0, length(mac_keep)), mac_keep)
}
tam_group <- ifelse(spp1_counts > 0, "SPP1+ TAM", "SPP1- TAM")

cell_group <- c(setNames(as.character(epi$epi_subtype)[match(epi_keep, colnames(epi))], epi_keep),
                setNames(tam_group, mac_keep))

comb <- merge(epi[, epi_keep], y = mye[, mac_keep])
comb <- JoinLayers(comb)
comb$cell_group <- cell_group[colnames(comb)]
comb$ln_group <- ifelse(as.character(comb$tissue_group) %in% LN_GROUPS,
                        as.character(comb$tissue_group), NA_character_)
stopifnot(!any(is.na(comb$cell_group)))

## ================================================================ B. preflight guard (plan.md 2.1)
pf <- comb@meta.data %>%
  filter(!is.na(ln_group)) %>%
  count(ln_group, cell_group, name = "n_cells") %>%
  mutate(estimable_min10 = n_cells > MIN_CELLS, target20 = n_cells >= TARGET_CELLS)
non_est <- pf[!pf$estimable_min10, ]
if (nrow(non_est) > 0) {
  msg("Non-estimable ln x cell_group strata (n<=%d): %s", MIN_CELLS,
      paste(sprintf("%s|%s n=%d", non_est$ln_group, non_est$cell_group, non_est$n_cells), collapse = "; "))
}
preflight <- list(
  rule = "use ALL QC cells of involved epithelial/macrophage subsets; group needs n > min.cells=10 (target >=20)",
  min_cells = MIN_CELLS, target_cells = TARGET_CELLS,
  strata = pf,
  non_estimable = non_est,
  spp1_split = list(n_spp1_pos = sum(tam_group == "SPP1+ TAM"),
                    n_spp1_neg = sum(tam_group == "SPP1- TAM")),
  n_epithelial = length(epi_keep), n_macrophage = length(mac_keep))
write_receipt("step06_cellchat_preflight.json", preflight)

## ================================================================ C. CellChat per LN group
CellChatDB <- CellChatDB.human

run_cellchat <- function(grp) {
  cells <- colnames(comb)[!is.na(comb$ln_group) & comb$ln_group == grp]
  obj <- comb[, cells]
  data.input <- LayerData(obj, assay = "RNA", layer = "data")
  meta <- data.frame(labels = obj$cell_group, row.names = cells)
  cc <- CellChat::createCellChat(object = data.input, meta = meta, group.by = "labels")
  cc@DB <- CellChatDB
  cc <- CellChat::subsetData(cc)
  cc <- CellChat::identifyOverExpressedGenes(cc)
  cc <- CellChat::identifyOverExpressedInteractions(cc)
  cc <- CellChat::computeCommunProb(cc, type = "triMean", population.size = TRUE)
  cc <- CellChat::filterCommunication(cc, min.cells = MIN_CELLS)
  cc <- CellChat::computeCommunProbPathway(cc)
  cc <- CellChat::aggregateNet(cc)
  cc
}

net_count <- list(); net_weight <- list(); lr_f <- list(); lr_r <- list()
cc_objs <- list()
for (grp in LN_GROUPS) {
  msg("CellChat for %s", grp)
  cc <- tryCatch(run_cellchat(grp), error = function(e) e)
  if (inherits(cc, "error")) {
    msg("CellChat failed for %s: %s", grp, conditionMessage(cc))
    next
  }
  cc_objs[[grp]] <- cc
  cm <- cc@net$count
  net_count[[grp]] <- data.frame(sender = rep(rownames(cm), ncol(cm)),
                                 receiver = rep(colnames(cm), each = nrow(cm)),
                                 n_interactions = as.vector(cm), ln_group = grp)
  wm <- cc@net$weight
  net_weight[[grp]] <- data.frame(sender = rep(rownames(wm), ncol(wm)),
                                  receiver = rep(colnames(wm), each = nrow(wm)),
                                  weight = as.vector(wm), ln_group = grp)
  lv <- levels(cc@idents)
  src1 <- if ("TM4SF1+ Malig" %in% lv) "TM4SF1+ Malig" else NULL
  tgt1 <- if ("SPP1+ TAM" %in% lv) "SPP1+ TAM" else NULL
  if (!is.null(src1) && !is.null(tgt1)) {
    f <- CellChat::subsetCommunication(cc, sources.use = src1, targets.use = tgt1)
    if (nrow(f) > 0) { f$ln_group <- grp; lr_f[[grp]] <- f }
    r <- CellChat::subsetCommunication(cc, sources.use = tgt1, targets.use = src1)
    if (nrow(r) > 0) { r$ln_group <- grp; lr_r[[grp]] <- r }
  } else {
    msg("TM4SF1+ Malig or SPP1+ TAM absent in %s idents", grp)
  }
}

empty_lr <- data.frame(interaction_name = character(), pathway_name = character(),
                       ligand = character(), receptor = character(),
                       prob = numeric(), pval = numeric(), ln_group = character())
empty_net <- data.frame(sender = character(), receiver = character(), ln_group = character())

nc_df <- if (length(net_count)) dplyr::bind_rows(net_count) else cbind(empty_net, n_interactions = numeric())
nw_df <- if (length(net_weight)) dplyr::bind_rows(net_weight) else cbind(empty_net, weight = numeric())
write_tsv(nc_df, file.path(FIG, "fig04_cellchat_net_counts.tsv"))
write_tsv(nw_df, file.path(FIG, "fig04_cellchat_net_weights.tsv"))
f_df <- if (length(lr_f)) dplyr::bind_rows(lr_f) else empty_lr
r_df <- if (length(lr_r)) dplyr::bind_rows(lr_r) else empty_lr
write_tsv(f_df, file.path(FIG, "fig04_cellchat_lr_tm4sf1_to_spp1.tsv"))
write_tsv(r_df, file.path(FIG, "fig04_cellchat_lr_spp1_to_tm4sf1.tsv"))

## ================================================================ D. receipt
write_receipt("step06_receipt.json", list(
  step = "06_cellchat_crosstalk",
  engine = "CellChat 2.2.0", db = "CellChatDB.human",
  params = list(min.cells = MIN_CELLS, population.size = TRUE, type = "triMean"),
  cell_groups = list(epithelial = "5 malignant subtypes (non-nTFCs)",
                     macrophage = "SPP1+ TAM (SPP1 UMI>0) / SPP1- TAM (SPP1 UMI==0)"),
  groups_run = names(cc_objs),
  failed_groups = setdiff(LN_GROUPS, names(cc_objs)),
  net_dims = lapply(cc_objs, function(cc) dim(cc@net$count)),
  lr_tm4sf1_to_spp1 = nrow(f_df), lr_spp1_to_tm4sf1 = nrow(r_df),
  outputs = paste0("data_small/fig04/", c("fig04_cellchat_net_counts.tsv",
      "fig04_cellchat_net_weights.tsv", "fig04_cellchat_lr_tm4sf1_to_spp1.tsv",
      "fig04_cellchat_lr_spp1_to_tm4sf1.tsv")),
  session = list(r_version = R.version.string, cellchat = as.character(packageVersion("CellChat")))))
msg("Step 06 done.")
