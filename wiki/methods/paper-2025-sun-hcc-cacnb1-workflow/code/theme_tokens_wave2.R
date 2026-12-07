# ==============================================================================
# src/theme_tokens_wave2.R — Wave 2 (Fig 4-6) Isolated Visual Tokens
# Keeps Wave 1 signed src/theme_tokens.R 100% byte-immutable (zero stale drift).
# ==============================================================================
if (!exists("PAPER_ROOT", envir = .GlobalEnv)) {
  stop("Source src/theme_tokens.R before src/theme_tokens_wave2.R")
}

PAL_CELLTYPE10 <- c(
  Epithelia  = "#E76F51",
  MP         = "#2A52BE",
  Cycling    = "#58B957",
  Mesenchyme = "#9E6B52",
  Endothelia = "#F4A261",
  pDC        = "#4AC6C4",
  ILC        = "#E6842A",
  Plasma     = "#BFA97A",
  B_cell     = "#7A7A7A",
  T_cell     = "#D995E8"
)

PAL_GM_GRAD <- c("#0D2481", "#0088FF", "#37D68C", "#F6E029", "#E52B1E")
PAL_MES_STATE <- c(
  "State 1" = "#1FB835",
  "State 2" = "#F8766D",
  "State 3" = "#5C9EFF"
)
PAL_MES_CELLSTATE <- c(
  "HSC-like"     = "#1FB835",
  "Intermediate" = "#F8766D",
  "MFB-like"     = "#5C9EFF",
  "HSC"          = "#1FB835",
  "MFB"          = "#5C9EFF"
)
PAL_FEAT_PLASMA <- c("#FDE725", "#F89540", "#CC4778", "#7E03A8", "#0D0887")
PAL_DYN_HM_GRAD <- c("#1E3FA3", "#3DB4E6", "#E8F57B", "#F98B2A", "#D7191C")
PAL_CC_PROB_HM  <- c("#FFFFFF", "#FCD6C2", "#EB7A57", "#B81D24", "#67000D")
PAL_CC_DOT_GRAD <- c("#2E2E8E", "#3B9AB2", "#9DD48E", "#F8E16C", "#F07838", "#D11A2A")
PAL_WGCNA_COR   <- c("#49B6FF", "#D8F0FF", "#FFFFFF", "#FFD8C2", "#FF7F50")
PAL_GO_POS      <- c("#FADBD8", "#DF7E7E", "#A61111")
PAL_GO_NEG      <- c("#D6DAFA", "#7D85EE", "#1317C8")
