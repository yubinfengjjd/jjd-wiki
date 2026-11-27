# ==============================================================================
# Wave 3A Local Helpers for Fig. 4 (Panels A-K ONLY)
# Does NOT modify locked src/figures/theme_tokens.R!
# ==============================================================================

W3_PAL_SP_CL16 <- c(
  "0"  = "#E5B93C", "1"  = "#D66A34", "2"  = "#91323A", "3"  = "#69B7CE",
  "4"  = "#4A6D8C", "5"  = "#00A0B0", "6"  = "#87A9C2", "7"  = "#7A989A",
  "8"  = "#B1DB87", "9"  = "#409079", "10" = "#C8E5ED", "11" = "#E6C89E",
  "12" = "#EB6841", "13" = "#CA8298", "14" = "#5E4FA2", "15" = "#DBCFBC"
)

W3_PAL_CC7 <- c(
  "SPP1+ TAM"     = "#C65341",
  "SPP1- TAM"     = "#52A5C1",
  "TM4SF1+ Malig" = "#409079",
  "IGSF1+ Malig"  = "#92B9DA",
  "C3+ Malig"     = "#B1DB87",
  "FN1+ Malig"    = "#D6873C",
  "APOE+ Malig"   = "#8A8D91"
)

W3_SLICE_META <- data.frame(
  sample_id = c("PTC_1", "PTC_2", "PTC_3", "PTC_4"),
  gsm       = c("GSM7980864", "GSM7980865", "GSM7980866", "GSM7980867"),
  ln_label  = c("PTC (LN-)", "PTC (LN-)", "PTC (LN-)", "PTC (LN+)"),
  stringsAsFactors = FALSE
)

# True Unicode minus for LN-
w3_fmt_ln <- function(x) {
  gsub("LN-", paste0("LN", intToUtf8(0x2212L)), as.character(x), fixed = TRUE)
}

# Load downsampled Visium H&E raster with memory hygiene
w3_load_he_raster <- function(gsm, step = 3L) {
  img_path <- file.path(DATA_DIR, "spatial_images", paste0(gsm, "_hires.png"))
  stopifnot(file.exists(img_path))
  im <- png::readPNG(img_path)
  h0 <- dim(im)[1]; w0 <- dim(im)[2]
  r_idx <- seq(1L, h0, by = as.integer(step))
  c_idx <- seq(1L, w0, by = as.integer(step))
  ras <- grDevices::as.raster(im[r_idx, c_idx, 1:3])
  rm(im); gc(FALSE)
  list(raster = ras, w = w0, h = h0)
}
