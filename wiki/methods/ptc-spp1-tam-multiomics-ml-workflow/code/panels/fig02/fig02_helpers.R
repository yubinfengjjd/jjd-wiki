# ==============================================================================
# Wave 2 Local Palettes & Plotmath Helpers (Fig 1 & Fig 2 ONLY)
# Does NOT modify Wave-1-locked src/figures/theme_tokens.R!
# ==============================================================================

W2_PAL_FIG1_CT8 <- c(
  "T cell"     = "#425785",
  "B cell"     = "#409079",
  "Throcytes"  = "#9F2B39",
  "Thyrocytes" = "#9F2B39",
  "Fib"        = "#B2DB87",
  "NK cell"    = "#92B8DA",
  "Plasma"     = "#D6873B",
  "Myeloid"    = "#C65341",
  "Endo"       = "#52A5C1"
)

W2_PAL_UPSET_CT8 <- c(
  "B cell"    = "#4D53F5",
  "Endo"      = "#CD2B27",
  "Fib"       = "#619344",
  "Myeloid"   = "#F0DC6C",
  "NK cell"   = "#3F607D",
  "Plasma"    = "#AF5926",
  "T cell"    = "#52AEE0",
  "Throcytes" = "#781A61"
)

W2_PAL_TISSUE3 <- c(
  "ANT"        = "#92B8DA",
  "Tumor(LN-)" = "#296098",
  "Tumor(LN+)" = "#B1DB87"
)

W2_PAL_FIG2_MP <- c(
  "MP1" = "#00468B",
  "MP2" = "#EC0000",
  "MP3" = "#42B540",
  "MP4" = "#0099B3",
  "MP5" = "#925EA0",
  "MP6" = "#D6873C",
  "MP7" = "#C75240",
  "MP8" = "#AD002B"
)

W2_PAL_EPI_SUBTYPE <- c(
  "IGSF1+ Malig"  = "#92B9DA",
  "C3+ Malig"     = "#B1DB87",
  "TM4SF1+ Malig" = "#7CC07A",
  "APOE+ Malig"   = "#8A8D91",
  "FN1+ Malig"    = "#296098",
  "nTFCs"         = "#408F79"
)

W2_PAL_EPI_CLUSTERS <- c(
  "C00" = "#408F79", "C01" = "#51A5C1", "C02" = "#B1DB87", "C03" = "#C75240",
  "C04" = "#92B9DA", "C05" = "#D6873C", "C06" = "#435786", "C07" = "#9F2B38",
  "C08" = "#B6AA82", "C09" = "#E5C64B", "C10" = "#6AB89A", "C11" = "#CA8298",
  "C12" = "#88A8C8", "C13" = "#A66A8A"
)

# Clean tissue display labels with true Unicode minus
w2_fmt_tissue <- function(x) {
  gsub("LN-", paste0("LN", intToUtf8(0x2212L)), as.character(x), fixed = TRUE)
}
