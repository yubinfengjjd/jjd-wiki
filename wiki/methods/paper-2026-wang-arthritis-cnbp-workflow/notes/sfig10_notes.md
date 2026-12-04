# Supplementary Figure 10 Methodological Disclosure & Companion Notes (`sfig10`)

- **Paper**: Wang et al., *Journal of Translational Medicine* (2026) 24:673 (`PMC13169754`)
- **Canvas & Imposition**: `13.40 × 12.90 in` single-page vector PDF (`figures/sfig10.pdf`), 1.000000 pure-translation PyMuPDF imposition of all 10 computable panel PDFs (`sfig10_E, F, G, H, I, J, K, L, M, N`, fully aligned with `01_analysis/panel_data_contract.yaml:195`), embedded `Times New Roman`, panel letters strictly in outer white margin, zero canvas disclaimers (Iron Law 7A).

## Panel-by-Panel Data Contract & Strict Non-Fabrication Disclosures
1. **S10A–S10D (`E-MTAB-8322`) — Approved External Exclusion (`e1286`)**:
   - Explicitly approved as `excluded_partial_replication_approved` per Owner `e1286` (`01_analysis/panel_data_contract.yaml`). Omitted compactly from the canvas without grey placeholder boxes (Iron Law 7A + 2026-12-03 Gap Triage Policy).
2. **S10E & S10F (`data_small/val_gse243917_thin.tsv.gz`, `7,324` synovial myeloid cells, `11` donors `BRI-1281..BRI-1611`)**:
   - `10E`: Donor-colored UMAP (`tidydr::theme_dr` + `ggrastr::geom_point_rast`).
   - `10F`: Myeloid subtype (`>= 40` cells per subtype) × all 8 frozen marker columns (`CD14, CD163, LYZ, S100A8, S100A9, MYC, ANXA1, CD86`) in JTM sage-green bubble ramp.
3. **S10G–S10J (`data_small/val_sc_thin.rds$GSE134420`, `15,483` mouse SIA cells across `SIA_0/1/2/5` & `15` Seurat clusters `0..14`; frozen `expr_key` matrix = `18 × 15,483`, `97,353` non-zero entries)**:
   - **Verified 18 Frozen Mouse Genes in `GSE134420$expr_key`**: `Cnbp, Cd68, Cd14, Lyz2, S100a8, S100a9, Itgam, Cd163, Cd86, Myc, Eno1, Pkm, Ldha, Ldhb, Anxa1, Fpr2, Cd3d, Nkg7`.
   - `10G`: Mouse SIA UMAP colored by condition (`SIA_5, SIA_0, SIA_2, SIA_1`) with 2D density contours.
   - `10H`: Descriptive right half-violin + inner boxplot (`outlier.shape = NA`) + red dashed global median line of the frozen `Cnbp⁺` myeloid/glycolytic module (`mean(Cnbp, Cd68, Cd14, Myc, Eno1, Pkm, Ldha, Ldhb)`) across `SIA_5`, `SIA_2`, `SIA_1`, and `SIA_0` (zero inline statistical tests).
   - `10I`: All 15 frozen `seurat_clusters` (`0..14`) × all 18 frozen mouse markers in `GSE134420$expr_key` rendered in the exact JTM terracotta bubble ramp (`#FBF2ED -> #B95A3A`). Note: original `SFig 10I` displayed a full-transcriptome 33-gene mouse cluster marker panel (`Pf4, Aqp1, ...`); our thin-object replication strictly plots the 18 retained frozen markers without fabricating unretained genes.
   - `10J`: All 15 frozen `seurat_clusters` (`0..14`) vertical violins + inner white boxplots + dashed median trendline + blue dotted overall median reference line for the frozen `Cnbp⁺` inflammatory/glycolytic activation module (`mean(Cnbp, Cd14, S100a8, Itgam, Cd86, Eno1, Pkm, Ldha, Anxa1)`, descriptive, zero inline statistical tests; transparently reflects the retained 18-gene `expr_key` module rather than a full-transcriptome GOBP AUCell score).
4. **S10K–S10N (`data_small/val_sc_thin.rds$GSE211584`, `20,419` mouse ACLR/Sham cells, `6` samples `GSM6481125..GSM6481130`, `18 × 20,419` `expr_key`)**:
   - `10K`: Sample-colored UMAP across all 6 mouse samples.
   - `10L`: Broad lineage UMAP annotated factually from frozen mouse markers in `expr_key`.
   - `10M`: Descriptive violin + inner white boxplot (`outlier.shape = NA`) of the myeloid `Cnbp⁺` module score across `ACLR_7d`, `ACLR_28d`, and `Sham` with red dashed Sham median reference line (zero inline stat tests).
   - `10N`: Lineage × all 18 frozen mouse markers in JTM blue bubble ramp.
