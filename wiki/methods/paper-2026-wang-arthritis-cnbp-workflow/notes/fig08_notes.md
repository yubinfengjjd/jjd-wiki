# Figure 8 Methodological Disclosure & Companion Notes (`fig08`)

- **Paper**: Wang et al., *Journal of Translational Medicine* (2026) 24:673 (`PMC13169754`)
- **Canvas & Imposition**: `12.80 × 5.55 in` compact single-page vector PDF (`figures/fig08.pdf`), 1.000000 pure-translation PyMuPDF imposition of `fig08_A.pdf` (`12.50 × 5.30 in`, compact `1×2` side-by-side cards via `src/figures/jtm_primitives.R::plot_jtm_visium_card()` with `~1.18:1` card aspect and `~0.85:1` vertical boxplot), embedded `Times New Roman`, zero canvas disclaimers (Iron Law 7A).
- **Verified Horizontal Visium Orientation (`runs/visium_orientation_check.json`)**: Applied exact horizontal transform `x_plot = -spatial_y`, `y_plot = -spatial_x`, `coord_fixed(ratio = 1)` matching Original `Fig 4A`/`5F`/`8A` (`GSM7146858` horizontal `109 × 46` array layout, `bbox_w > bbox_h`).

## Spatial Co-Localization & Permutation Test Audit (`8A`)
- **Data Provenance**: `data_small/s13_visium_spots_c2l.tsv.gz`, `data_small/st_perm_1000.rds`, and `runs/s14_perm_1000_summary.json` (2 public `GSE228972` PsA Visium slides: `GSM7146857` and `GSM7146858`; 4 ImmPort `SDY2213` RA slides excluded per Gate 1 Option B).
- **Exact Author Parent-Set 3-Group Spot Counts & Co-Sourced Geometric-Mean Differences (Verified by `stopifnot()` directly on `data_small/s13_visium_spots_c2l.tsv.gz`)**:
  - `GSM7146857` (`1,389` spots): 共定位组 `CD56_Mye5`（`CNBP⁺ mac + NK`）= `198`、母集内非共定位组（`Mye_NK = (Mye_nod ∩ T_nod) \ CD56_Mye5`）= `309`、`Others` = `882`；几何均值组间差 `obs_diff = +0.090793`（与 `runs/s14_perm_1000_summary.json` 零偏差对齐）。
  - `GSM7146858` (`1,368` spots): 共定位组 `CD56_Mye5`（`CNBP⁺ mac + NK`）= `86`、母集内非共定位组（`Mye_NK = (Mye_nod ∩ T_nod) \ CD56_Mye5`）= `204`、`Others` = `1,078`；几何均值组间差 `obs_diff = -0.115910`（与 `runs/s14_perm_1000_summary.json` 零偏差对齐）。
- **Honest Non-Significant 1,000× Spatial Permutation *P* Values (ZERO Fabricated Significance Stars!)**:
  - `GSM7146857`：标准标签置换 `P_std = 0.0729`，二维环移空间自相关保持置换 `P_torus = 0.200`，有效环移次数（`n_valid_torus_shifts = 694`）。
  - `GSM7146858`：标准标签置换 `P_std = 0.937`，二维环移空间自相关保持置换 `P_torus = 0.791`，有效环移次数（`n_valid_torus_shifts = 788`）。
  - Note: Full-gene Visium spatial `ANXA1` and `FPR3` expression are both present in `GSE228972` (unlike the 11,530-gene 8-cohort scRNA intersection), enabling exact evaluation of `ANXA1 × FPR3` spatial co-expression; both PsA slides show non-significant spatial permutation *P* values, reported verbatim without exaggeration.

## Strict Clinical Imaging & PII Exclusion (`8B`)
- **Excluded Panel**: `8B` (`excluded_imaging`) contains clinical patient multiplex immunofluorescence (mIF) microscopy panels and hospital patient case identifiers (redacted per PII hygiene policy).
- **PII Hygiene Enforcement**: `8B` is strictly excluded from replication, and `src/figures/compose_fig08.py` crops official `intake/figures_official/Fig8.png` strictly to `y <= 0.585` (`8A` only) when generating `review/fig08_side_by_side.png` and `review/panels/fig08_contact_sheet.png`, verified by zero pixel-OCR hits in `runs/pii_gate_wave2_viz_receipt.json`.
