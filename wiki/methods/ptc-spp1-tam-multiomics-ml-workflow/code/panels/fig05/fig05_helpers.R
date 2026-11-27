# ==============================================================================
# Iron Law 7 Optical-Scale Helpers for Fig. 5 (Panels A-J ONLY) — pmc13788201
# Canvas = 14.40 x 11.90 in (2.0x standard 7.2 in journal width) -> 1.7-2.0x scale
# Pure #111111 publication typography; ZERO grey QA subtitles/footers on canvas!
# Does NOT modify locked src/figures/theme_tokens.R!
# ==============================================================================

W3_PAL_F5_TCGA4 <- c(
  "Normal_GTEx" = "#7093B6",
  "ANT_TCGA"    = "#48698A",
  "pN0"         = "#A8CF87",
  "pN1"         = "#D67A6E"
)

W3_PAL_F5_META3 <- c(
  "Normal" = "#7093B6",
  "pN0"    = "#A8CF87",
  "pN1"    = "#D67A6E"
)

W3_PAL_F5_KM_OS  <- c("High" = "#CC2E2B", "Low" = "#1D70B8")
# Match ORIG Fig 5H: SPP1+TAM High = dark slate-blue, Low = warm orange
W3_PAL_F5_KM_PFI <- c("High" = "#344E5C", "Low" = "#E58A3C")

# Optical typography constants (pt) calibrated for 14.40 in canvas (2.0x journal width)
F5_PT_TITLE     <- 15.5
F5_PT_AXIS_TIT  <- 13.5
F5_PT_AXIS_TXT  <- 11.5
F5_PT_PVAL      <- 10.5
F5_PT_LEGEND    <- 10.2
F5_PT_KM_LEG    <- 10.5
F5_PT_KM_P      <- 13.2
F5_PT_TBL_HDR   <- 12.4
F5_PT_TBL_ROW   <- 11.0
F5_LWD_AXIS     <- 1.00
F5_LWD_TICK     <- 0.85
F5_LWD_MEDIAN   <- 2.60
F5_LWD_IQR      <- 1.15
F5_LWD_BRACKET  <- 0.80

# Helper: convert points to ggplot2 geom_text / annotate mm size
f5_pt2mm <- function(pt) pt / ggplot2::.pt

# Format P-value as plotmath expression with italic 'P' (e.g., italic(P) == "3.0e-06")
w3_fmt_p_expr <- function(p) {
  if (is.na(p) || !is.finite(p)) return('italic("P") * " = NA"')
  if (p < 2.2e-16) return('italic("P") * " < 2.2e-16"')
  if (p < 0.001)   return(sprintf('italic("P") * " = %.1e"', p))
  if (p < 0.01)    return(sprintf('italic("P") * " = %.4f"', p))
  sprintf('italic("P") * " = %.3f"', p)
}

w3_fmt_p <- function(p) {
  if (is.na(p) || !is.finite(p)) return("P = NA")
  if (p < 2.2e-16) return("P < 2.2e-16")
  if (p < 0.001)   return(sprintf("P = %.1e", p))
  if (p < 0.01)    return(sprintf("P = %.4f", p))
  sprintf("P = %.3f", p)
}

w3_fmt_p_short <- function(p) {
  if (is.na(p) || !is.finite(p)) return("NA")
  if (p < 0.001) return("<0.001")
  if (p < 0.01)  return(sprintf("%.3f", p))
  sprintf("%.2f", p)
}

# Plotmath expressions for axis titles (true superscript +)
w3_ylab_spp1 <- function() {
  parse(text = 'paste("SPP1"^"+"*"TAM Abundance")')
}
w3_ylab_tm4sf1 <- function() {
  parse(text = 'paste("TM4SF1"^"+"*"Malig Abundance")')
}

# Iron Law 7 crisp pure-black theme scaled for 14.4 in canvas
f5_theme <- function(framed = FALSE) {
  th <- ggplot2::theme_classic(base_size = F5_PT_AXIS_TXT, base_family = TOKEN_FONT_FAMILY) +
    ggplot2::theme(
      plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
      panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
      axis.line         = ggplot2::element_line(colour = "#111111", linewidth = F5_LWD_AXIS),
      axis.ticks        = ggplot2::element_line(colour = "#111111", linewidth = F5_LWD_TICK),
      axis.ticks.length = grid::unit(4.2, "pt"),
      axis.text         = ggplot2::element_text(colour = "#111111", size = F5_PT_AXIS_TXT),
      axis.title        = ggplot2::element_text(colour = "#111111", size = F5_PT_AXIS_TIT),
      plot.title        = ggplot2::element_text(colour = "#111111", size = F5_PT_TITLE, face = "bold.italic", hjust = 0.5, margin = ggplot2::margin(b = 4)),
      legend.background = ggplot2::element_blank(),
      legend.key        = ggplot2::element_blank()
    )
  if (framed) {
    th <- th + ggplot2::theme(
      axis.line    = ggplot2::element_blank(),
      panel.border = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 1.05)
    )
  }
  th
}
