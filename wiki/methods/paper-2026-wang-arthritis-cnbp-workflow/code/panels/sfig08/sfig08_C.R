#!/usr/bin/env Rscript
# SFig 8C: DoRothEA/VIPER MYC normalized enrichment score across all 8 Synovium Myeloid subclusters
# Directly binds frozen data_small/dorothea_viper_nes.rds ($Synovium_Myeloid$sfig8c_nes_none, n=42,634).
# Purely descriptive unscaled NES distribution (0 inline stat calls; zero cross-source P-value overlay).
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
})

root <- resolve_paper_root()
v_rds <- readRDS(file.path(root, "data_small", "dorothea_viper_nes.rds"))
df <- as.data.table(v_rds[["Synovium_Myeloid"]][["sfig8c_nes_none"]])

# Frozen 8-subcluster biological names matching Fig 3 / Fig 5 / SFig 8C
cl_map <- c(
  "SynMye_0" = "PRG4+ mac",
  "SynMye_1" = "APOBEC3A+ mono",
  "SynMye_2" = "CD163+ mac",
  "SynMye_3" = "CCL4+ mono",
  "SynMye_4" = "CNBP+ macrophage",
  "SynMye_5" = "TIMD4+ mac",
  "SynMye_6" = "EML4+ mono",
  "SynMye_7" = "HLA-DOB+ DC"
)
cl_ord <- c("SynMye_0", "SynMye_1", "SynMye_2", "SynMye_3", "SynMye_4", "SynMye_5", "SynMye_6", "SynMye_7")
df <- df[subcluster %in% cl_ord & is.finite(MYC)]
df[, label := factor(unname(cl_map[subcluster]), levels = unname(cl_map[cl_ord]))]

pal_8 <- c(
  "PRG4+ mac"        = "#F4F2BA",
  "APOBEC3A+ mono"   = "#D4E8C1",
  "CD163+ mac"       = "#98D19A",
  "CCL4+ mono"       = "#DEDBED",
  "CNBP+ macrophage" = "#F6E299",
  "TIMD4+ mac"       = "#F4CCB8",
  "EML4+ mono"       = "#B3DEF0",
  "HLA-DOB+ DC"      = "#C9C0E2"
)
x_expr <- make_sup_expr_vec(levels(df$label), bold_face = TRUE)
names(x_expr) <- levels(df$label)

ymax_box <- max(df[, quantile(MYC, 0.99, na.rm = TRUE), by = label]$V1)

p <- ggplot(df, aes(x = label, y = MYC, fill = label)) +
  geom_boxplot(width = 0.56, outlier.shape = NA, colour = "#333333", linewidth = 0.42) +
  scale_fill_manual(values = pal_8, guide = "none") +
  scale_x_discrete(labels = x_expr) +
  scale_y_continuous(limits = c(-0.8, ymax_box + 0.90), breaks = c(0, 3, 6, 9)) +
  labs(x = NULL, y = "MYC normalized\nenrichment score") +
  theme_jtm_open(base_size = 8.8) +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1, size = 7.8, face = "bold", colour = "#111111"),
    axis.text.y = element_text(size = 8.2, face = "bold", colour = "#111111"),
    axis.title.y = element_text(size = 9.0, face = "bold", colour = "#111111"),
    plot.margin = margin(6, 8, 4, 8)
  )

save_panel_pdf_png(p, "sfig08", "C", width_in = 5.55, height_in = 2.78)
