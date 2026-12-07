# ==============================================================================
# src/theme_tokens_wave3.R — Wave 3 (Fig 7-8) Isolated Visual Tokens
# Strictly isolated from Wave 1/2 signed shared files (zero stale drift).
# ==============================================================================
if (!exists("PAPER_ROOT", envir = .GlobalEnv)) {
  stop("Source src/theme_tokens.R before src/theme_tokens_wave3.R")
}

# MBDS binary group palette (Sun et al. IJBM 2025 Fig 7 & 8)
PAL_MBDS_W3 <- c(
  "MBDS-low"  = "#2B6A99",
  "MBDS-high" = "#E56B24",
  "low"       = "#2B6A99",
  "high"      = "#E56B24"
)

# Fig 8A-D CTRP drug-sensitivity two-blue palette (matching original Fig 8B/8D)
PAL_CTRP_BLUE <- c(
  "MBDS-high" = "#1E74C9",
  "MBDS-low"  = "#6ECBF5"
)

# Fig 7F SBS-96 6-substitution base colors (classic COSMIC / sigminer palette)
PAL_SBS6 <- c(
  "C>A" = "#9E5A3E",
  "C>G" = "#555555",
  "C>T" = "#D62778",
  "T>A" = "#D96A32",
  "T>C" = "#66AA33",
  "T>G" = "#4A90D9"
)

# Fig 7G 4 COSMIC signatures palette
PAL_COSMIC4 <- c(
  "COSMIC_5"  = "#8E24AA",
  "COSMIC_12" = "#E66101",
  "COSMIC_6"  = "#2E7D32",
  "COSMIC_22" = "#00B8D4"
)

# Fig 7B/C variant classification palette (maftools standard)
PAL_MAF_VAR <- c(
  "Missense_Mutation" = "#2CA02C",
  "Nonsense_Mutation" = "#D62728",
  "Frame_Shift_Del"   = "#1F77B4",
  "Frame_Shift_Ins"   = "#9467BD",
  "In_Frame_Del"      = "#E6D800",
  "In_Frame_Ins"      = "#E377C2",
  "Splice_Site"       = "#FF7F0E",
  "Translation_Start_Site" = "#8C564B"
)

# Fig 7N multi-omics unified blue-white-red palette (matching original Fig 7N tracks; 4 legend boxes carry track key colors)
PAL_7N_DIV    <- c("#2B5EA7", "#7DA9D8", "#F0F0F0", "#E58B73", "#B81D24")
PAL_7N_TRACK_KEYS <- c(
  expr   = "#38D900",
  methyl = "#F018E8",
  amp    = "#F5EB00",
  del    = "#26F0F0"
)
PAL_7N_LEG_BG <- c(
  expr   = "#9AF278",
  methyl = "#F58CF0",
  amp    = "#FAF68E",
  del    = "#9CF7F7"
)

# Fig 7M CIBERSORT 22 immune cell palette & canonical order matching original Fig 7M 1:1
PAL_CIBERSORT22 <- c(
  "Mast_cells_activated"         = "#9E3434",
  "B_cells_naive"                = "#FFEE00",
  "B_cells_memory"               = "#C4F200",
  "Plasma_cells"                 = "#8AF200",
  "T_cells_CD8"                  = "#4CE800",
  "T_cells_CD4_naive"            = "#18E000",
  "T_cells_CD4_memory_resting"   = "#00DC1C",
  "T_cells_CD4_memory_activated" = "#00D858",
  "T_cells_follicular_helper"    = "#00D898",
  "T_cells_regulatory_(Tregs)"   = "#00D8D8",
  "T_cells_gamma_delta"          = "#00C8FF",
  "NK_cells_resting"             = "#009CFF",
  "NK_cells_activated"           = "#0066FF",
  "Monocytes"                    = "#0033FF",
  "Macrophages_M0"               = "#1A00FF",
  "Macrophages_M1"               = "#5800FF",
  "Macrophages_M2"               = "#8C00FF",
  "Dendritic_cells_resting"      = "#C000FF",
  "Dendritic_cells_activated"    = "#F000FF",
  "Mast_cells_resting"           = "#FF00C0",
  "Eosinophils"                  = "#FF0070",
  "Neutrophils"                  = "#FF0024"
)
DISP_CIBERSORT22 <- c(
  "Mast_cells_activated"         = "Mast.cell.activated",
  "B_cells_naive"                = "B.cell.naive",
  "B_cells_memory"               = "B.cell.memory",
  "Plasma_cells"                 = "B.cell.plasma",
  "T_cells_CD8"                  = "T.cell.CD8",
  "T_cells_CD4_naive"            = "T.cell.CD4.naive",
  "T_cells_CD4_memory_resting"   = "T.cell.CD4.memory.resting",
  "T_cells_CD4_memory_activated" = "T.cell.CD4.memory.activated",
  "T_cells_follicular_helper"    = "T.cell.follicular.helper",
  "T_cells_regulatory_(Tregs)"   = "Tregs",
  "T_cells_gamma_delta"          = "T.cell.gamma.delta",
  "NK_cells_resting"             = "NK.cell.resting",
  "NK_cells_activated"           = "NK.cell.activated",
  "Monocytes"                    = "Monocyte",
  "Macrophages_M0"               = "M0",
  "Macrophages_M1"               = "M1",
  "Macrophages_M2"               = "M2",
  "Dendritic_cells_resting"      = "Myeloid.dendritic.cell.resting",
  "Dendritic_cells_activated"    = "Myeloid.dendritic.cell.activated",
  "Mast_cells_resting"           = "Mast.cell.resting",
  "Eosinophils"                  = "Eosinophil",
  "Neutrophils"                  = "Neutrophil"
)

# Fig 7L CIBERSORT cell-family colors matching original Fig 7L legend
PAL_7L_FAMILY <- c(
  "B cell"     = "#F2A900",
  "T cell"     = "#2472C8",
  "NK"         = "#E3342F",
  "Mono/Macro" = "#8B5A2B",
  "MDC"        = "#9B59B6",
  "Mast cell"  = "#9E9E9E",
  "Eosino"     = "#48C9B0",
  "Neutro"     = "#B03A2E"
)
