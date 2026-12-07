# ==============================================================================
# src/theme_tokens_wave4.R — Wave 4 (Fig 9-10) Isolated Visual Tokens
# Strictly isolated from Waves 1-3 signed shared files (zero stale drift).
# ==============================================================================
if (!exists("PAPER_ROOT", envir = .GlobalEnv)) {
  stop("Source src/theme_tokens.R before src/theme_tokens_wave4.R")
}

# Fig 9A 77-ML C-index heatmap palette (teal -> cream -> amber matching original Fig 9A)
PAL_9A_CINDEX <- c("#20B2AA", "#7FD8CF", "#F7F7F0", "#F6C87A", "#E6A23C")
PAL_9A_COHORT <- c(
  "GSE14520"  = "#A8D88A",
  "TCGA-LIHC" = "#7FC3E8",
  "LIRI-JP"   = "#F4A59F"
)

# Fig 9B-D KM & risk-group palette matching original Fig 9B-D (red RS-low, navy RS-high)
PAL_9_RISK <- c(
  "RS-low"  = "#E31A1C",
  "RS-high" = "#1F4E9E"
)

# Fig 9E clinical C-index comparison gradient (deep crimson -> scarlet -> salmon -> blush)
PAL_9E_BARS <- c("#99000D", "#E31A1C", "#FB6A4A", "#FC9272", "#FCBBA1", "#FDE0DD")

# Fig 10A-B RF OOB & Hallmark importance magenta-purple palette
COL_10A_LINE <- "#961496"
PAL_10B_BARS <- c(
  "#8C0F8C", "#A032A0", "#B055B0", "#BD74BD", "#C88EC8",
  "#D0A2D0", "#D6B0D6", "#DBB9DB", "#DFC2DF", "#E3CBE3"
)
COL_10_OLS <- "#246BF5"

# Fig 10C-D 32 TCGA solid-tumor palette matching original Fig 10C/10D colors
PAL_TCGA32 <- c(
  "ACC"  = "#E799F5", "BLCA" = "#F88B85", "BRCA" = "#1A22E6", "CESC" = "#F7B57E",
  "CHOL" = "#F26419", "COAD" = "#8C5A2B", "DLBC" = "#888888", "ESCA" = "#18E6E6",
  "GBM"  = "#BFA66B", "HNSC" = "#1FA61F", "KICH" = "#6BB3F5", "KIRC" = "#8F92F5",
  "KIRP" = "#179A9A", "LGG"  = "#F5699C", "LIHC" = "#6B6BF5", "LUAD" = "#F58FD1",
  "LUSC" = "#9E1616", "MESO" = "#228B57", "OV"   = "#B017D6", "PAAD" = "#CC1B68",
  "PCPG" = "#C284B5", "PRAD" = "#F5E617", "READ" = "#B86B14", "SARC" = "#B8C71E",
  "SKCM" = "#F54747", "STAD" = "#F8A4A4", "TGCT" = "#F57F17", "THCA" = "#82B8F5",
  "THYM" = "#1F6E1F", "UCEC" = "#14147A", "UCS"  = "#F517F5", "UVM"  = "#8B5A3C"
)
