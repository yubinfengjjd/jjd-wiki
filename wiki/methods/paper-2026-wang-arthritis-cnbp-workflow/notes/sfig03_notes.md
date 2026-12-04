# Supplementary Figure 3 Methodological Disclosure & Companion Notes (`sfig03`)

- **Paper Mapping**: `SFig 3` (`sfig03-12967-2026-8075-moesm1-e`), Wang et al., *Journal of Translational Medicine* (2026) 24:673 (`PMC13169754`)
- **Canvas & Imposition**: `13.60 × 5.85 in` single-page vector PDF (`figures/sfig03.pdf`), 1.000000 pure-translation PyMuPDF imposition of 6 atomic panel PDFs (`sfig03_A/B/C/E/F/G.pdf`), compact 2×3 layout omitting the unavailable external cohort slot (`E-MTAB-8322`) with zero grey placeholder boxes, embedded `Times New Roman`, zero canvas disclaimers (Iron Law 7A & 2026-12-03 Gap Two-Tier Rule).

## Mandatory ROGUE Stratified Sampling, `< 0.9` Entry Count & Cluster-Median Audit (`data_small/rogue_summary.tsv`, 60 rows)
All 6 replicated compartments (`PB_Myeloid`, `Synovium_Myeloid`, `PB_TNK`, `Val_GSE243917`, `Val_GSE134420`, and `Synovium_TNK`) were swept across `resolution = 0.1..1.0` using deterministic stratified subsampling (`seed = 42`, ~6,000 cells cap per compartment). The plotted y-axis counts `cluster × sample` entries with `ROGUE < 0.9` (`n_below_0.9_unit = cluster_x_sample_entries`), accompanied by the cluster-median companion column (`n_clusters_median_below_0.9`) below:

| Compartment | `n_cells_total` | `n_cells_used` | Stratified Sampling Mode | `n_below_0.9` (`cluster×sample`) Range | `n_clusters_median_below_0.9` Max | `median_rogue` Range |
|---|---:|---:|---|---:|---:|---|
| `PB_Myeloid` (S3A) | 61,621 | 6,001 | `stratified_by_dataset_cap_6000_seed42` | 0–1 | 0 | 0.9544–0.9581 |
| `Synovium_Myeloid` (S3B) | 42,634 | 6,019 | `stratified_by_dataset_cap_6000_seed42` | 0–2 | 0 | 0.9436–0.9491 |
| `PB_TNK` (S3C) | 233,323 | 6,021 | `stratified_by_dataset_cap_6000_seed42` | 0–1 | 1 | 0.9599–0.9652 |
| `Val_GSE243917` (S3E) | 7,324 | 6,012 | `stratified_by_donor_cap_6000_seed42` | 0–2 | 0 | 0.9279–0.9402 |
| `Val_GSE134420` (S3F) | 15,483 | 6,000 | `stratified_by_orig.ident_cap_6000_seed42` | 0–2 | 1 | 0.9297–0.9391 |
| `Synovium_TNK` (S3G, res 0.5 boxplot) | 49,259 | 6,044 | `stratified_by_dataset_cap_6000_seed42` | 0–0 | 0 | 0.9560–0.9621 |

## Approved External Cohort Gap (`S3D`)
- **S3D (`E-MTAB-8322`, `excluded_partial_replication_approved`)**: Frozen excluded per Owner `e1286` (0 processed samples in `val_sc_thin.rds`); per the 2026-12-03 Gap Two-Tier Rule for external unavailable cohorts, omitted from the canvas cleanly via compact 2×3 layout (zero grey placeholder box) and transparently disclosed here and in `figures/sfig03_source.json`.
- **S3G (`sfig03_G.R`, `replicated_full`)**: Per-cluster ROGUE boxplot + jitter at resolution `0.5` directly from `data_small/rogue_res_list.rds$Synovium_TNK[["0.5"]]`.
