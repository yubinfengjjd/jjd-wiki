# Supplementary Figure 13 Methodological Disclosure & Companion Notes (`sfig13`)

- **Paper**: Wang et al., *Journal of Translational Medicine* (2026) 24:673 (`PMC13169754`)
- **Canvas & Imposition**: `12.80 × 10.30 in` single-page vector PDF (`figures/sfig13.pdf`), 1.000000 pure-translation PyMuPDF imposition of 3 atomic panel PDFs (`sfig13_A..C.pdf`), embedded `Times New Roman`, panel letters strictly in outer left white margin, zero canvas disclaimers (Iron Law 7A).

## Panel-by-Panel Data Contract & Strict Non-Fabrication Disclosures
1. **S13A (`data_small/s13_visium_spots_c2l.tsv.gz`, `GSM7146857` [1,389 spots] & `GSM7146858` [1,368 spots])**:
   - Displays compact `1×2` public PsA Visium spatial abundance pairs in verified horizontal tissue orientation (`x = -spatial_y, y = -spatial_x`, `coord_fixed(ratio = 1)`).
   - **Honest Cell2location Subtype Naming**: In the frozen 6-group Cell2location deconvolution (`c2l_CD56pos_CD16neg_NK`, `c2l_CNBP_pos_Mac`, `c2l_Other_Myeloid`, `c2l_Other_TNK`, `c2l_RGS10_pos_T`, `c2l_Stromal`), `RGS10⁺ T` is mapped directly (`c2l_RGS10_pos_T`), while `IL7R⁺ T` is grouped inside `c2l_Other_TNK`; accordingly, the left map of each slide is honestly labeled `Other T/NK` rather than mislabeling a pooled compartment as pure `IL7R⁺ T`.
   - ImmPort `SDY2213` 4 RA Visium slides (`RA3A`, `RA3B`, `RA6A`, `RA6B`) are externally excluded per Gate 1 Option B.
2. **S13B (`data_small/s14_spottedpy_native_distances_raw.tsv` + `data_small/s14_spottedpy_distances.tsv`)**:
   - Directly renders native `SpottedPy 0.1.3` spot-level minimum distances (`9,450` raw rows; `no_padding`) contrasting `CNBP⁺ macrophage hotspots` (gold left half-violin) vs `CNBP⁺ macrophage coldspots` (mint-teal right half-violin) toward `CD56⁺CD16⁻ NK hotspots` and `ANXA1_FPR3 hotspots` on `GSM7146857` (`n_hot = 383`, `n_cold = 439`) and `GSM7146858` (`n_hot = 234`, `n_cold = 294`).
   - Exact Wilcoxon P values are read directly from frozen `data_small/s14_spottedpy_distances.tsv` (zero inline stat calls): `GSM7146857` (`CD56⁺CD16⁻ NK`: `P = 6.94e-138` -> `P < 2.2e-16`; `ANXA1_FPR3`: `P = 5.91e-92` -> `P < 2.2e-16`), `GSM7146858` (`CD56⁺CD16⁻ NK`: `P = 1.02e-15`; `ANXA1_FPR3`: `P = 2.63e-32` -> `P < 2.2e-16`).
3. **S13C (`data_small/s14_perm_1000_null.tsv.gz` + `runs/s14_perm_1000_summary.json`)**:
   - Directly renders the frozen 1,000-iteration label-permutation null distributions (`null_3group_std`) for `ANXA1_FPR3` spatial co-localization difference (`CD56_Mye5` vs non-colocalized parent `Mye_NK`) under author parent-set rules (`upstream_repo/arthritis/###Cell2location.r:268-326`), with vertical dashed red observed lines and honest non-significant P values:
     - `GSM7146857`: `obs_diff = +0.091`, `P_std = 0.073`, `P_torus = 0.200` (`694` valid 2D toroidal shifts).
     - `GSM7146858`: `obs_diff = -0.116`, `P_std = 0.937`, `P_torus = 0.791` (`788` valid 2D toroidal shifts).
   - Zero inline stat calls; exact consistency with `Fig 8A`.
