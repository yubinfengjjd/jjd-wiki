# Supplementary Figure 8 Methodological Disclosure & Companion Notes (`sfig08`)

- **Paper**: Wang et al., *Journal of Translational Medicine* (2026) 24:673 (`PMC13169754`)
- **Canvas & Imposition**: `12.80 × 10.60 in` single-page vector PDF (`figures/sfig08.pdf`), 1.000000 pure-translation PyMuPDF imposition of 4 atomic panel PDFs (`sfig08_A..D.pdf`), embedded `Times New Roman`, panel letters strictly in outer left white margin, zero canvas disclaimers (Iron Law 7A).

## Panel-by-Panel Data Contract & Strict Non-Fabrication Disclosures
1. **S8A (`data_small/s13_visium_spots_spatial_ssgsea.tsv.gz`, 2,757 spots across `GSM7146858` [1,368] & `GSM7146857` [1,389])**:
   - Compact `1×2` green-header PsA Visium metabolic cards in verified horizontal tissue orientation (`x = -spatial_y, y = -spatial_x`, `coord_fixed(ratio = 1)`), pairing `GSM7146858` (the primary public PsA card shown in Original `SFig 8A`) alongside companion `GSM7146857`.
   - **External Cohort Exclusion**: ImmPort `SDY2213` 4 RA Visium slides (`RA3A`, `RA3B`, `RA6A`, `RA6B`) are login-gated and excluded per Owner Gate 1 Option B; compact native layout with zero grey placeholder boxes.
   - **Strict Zero Inline Stat Policy (Plan A Hardening)**: Because `MYC`/`ENO1` spot-level Wilcoxon P values were not frozen as a separate Stage 5 summary table, `MYC expression` and `ENO1 expression` are shown honestly as descriptive boxplots (`outlier.shape = NA`) with zero inline `wilcox.test()` calls.
2. **S8B (`data_small/s13_visium_spots_spatial_ssgsea.tsv.gz`, `GSM7146857` & `GSM7146858`)**:
   - Top row displays descriptive `PKM expression` & `LDHA expression` boxplots (`CNBP⁺ macrophage` vs `Other myeloid`); bottom row displays vertical raincloud plots (`gghalves::geom_half_violin(side = "r")` + left vertical boxplot) for `Glucose metabolism` (`ssgsea_HALLMARK_GLYCOLYSIS`) and `Pyruvate metabolism` (`ssgsea_REACTOME_PYRUVATE`) with a single shared bottom legend and zero inline statistical test calls.
   - `SDY2213` RA slides (`RA3A/RA3B/RA6A/RA6B`) are externally excluded per Gate 1 Option B.
3. **S8C (`data_small/dorothea_viper_nes.rds` `$Synovium_Myeloid$sfig8c_nes_none`, `n = 42,634` cells)**:
   - Renders native unscaled DoRothEA/VIPER `MYC` normalized enrichment score (`sfig8c_nes_none`, unscaled mean difference `CNBP⁺ macrophage vs other myeloid = +2.4533`) distributions across all 8 frozen synovial myeloid subclusters (`SynMye_0..7`: `PRG4⁺ mac`, `APOBEC3A⁺ mono`, `CD163⁺ mac`, `CCL4⁺ mono`, `CNBP⁺ macrophage`, `TIMD4⁺ mac`, `EML4⁺ mono`, `HLA-DOB⁺ DC`).
   - **Strict Zero Cross-Source P-Value Overlay**: No `P` value is printed on the unscaled `sfig8c_nes_none` canvas (zero inline statistical calls; the globally z-score-standardized VIPER MYC test in `data_small/s9_tf_extended_viper.tsv`, `cnbp_vs_other_diff = +1.72562`, `P < 2.2e-16`, is reported separately in the main figures and Stage 5 frozen tables rather than overlaid onto the unscaled distribution).
4. **S8D (`runs/s9_myc_hypergeom.json`)**:
   - Proportional borderless ellipse Venn diagram bound directly to the frozen hypergeometric test receipt (`universe_n = 11,530`, `myc_targets_n = 320` [315 unique + 5 overlap], `metabolic_cnbp_degs_n = 28` [23 unique + 5 overlap], `overlap_genes = [LDHA, LDHB, PKM, TXN, UBA52]`, `phyper_p = 0.000927`).
   - Transparently discloses that Stage 5 froze a single combined MYC-target × metabolic CNBP⁺ DEG hypergeometric test rather than two separate Pyruvate/Glucose pathway Venns; no inline `phyper()` calls or fabricated splits were added.
