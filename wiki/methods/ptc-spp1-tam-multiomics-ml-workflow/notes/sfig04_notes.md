# Supplementary Fig. 4 Methodological & Statistical Disclosure Companion (`pmc13788201`)

> **Iron Law 7 Layering**: To keep `runs/sfig04.{pdf,png}` publication-pure (clean `Z-score` colorbar title without parenthetical range text, clean `Cluster 0 .. Cluster 15` pie titles without crowded `(n=...)` / `*` / `†`, and zero red/grey footer notes), all exact RCTD deconvolution bounds, per-cluster spot counts, top-enriched cluster identifications, and single-slice scope boundaries are archived verbatim here from frozen tables `data_small/fig04/sfig04_rctd_cluster_zscore.tsv`, `sfig04_rctd_spot_props.tsv`, and `sfig04_rctd_cluster_pie.tsv`.

---

## Study Scope & Deconvolution Parameters
- **Dataset (4 Visium slices, `n = 16,293` total spots)**: Panels A–C pool all **`4` Visium spatial transcriptomics slices** (`16` spatial clusters `Cluster 0`–`Cluster 15`, `11` reference cell types), comprising **`3` LN− slices (`n = 11,738` spots)** and **`1` LN+ slice (`n = 4,555` spots)**. The `n = 1` single-donor boundary applies **specifically to the `LN+` stratum** (not to the pooled 4-slice cohort); all panels represent descriptive spatial niche characterization.
- **Panel A (Uncapped Z-score heatmap)**: Drawn natively via `ComplexHeatmap::Heatmap` using the full uncapped observed Z-score range **`−1.8892` to `+3.7419`** (color ramp anchored at `0`, mapping `[−1.90, +3.75]`). Column labels **`SPP1⁺TAM`** and **`TM4SF1⁺Malig`** and top enriched spatial clusters (`1, 9, 10, 15`) are highlighted in red (`#C63B2B`).
- **Panel B (Spot-level RCTD proportion violins)**: Spot-level inferred proportion distributions for `SPP1⁺ TAM` and `TM4SF1⁺ malignant` across `Cluster 0`–`Cluster 15` with black median dots.
- **Panel C (4×4 cluster pie grid)**: Mean RCTD cell-type composition per cluster; red callout arrows mark the top `SPP1⁺TAM` enriched cluster (**`Cluster 10`**, `z = +3.7046`, mean proportion `4.26%`) and the top `TM4SF1⁺Malig` enriched clusters (**`Cluster 9`**, `z = +2.3722`, `27.85%`; **`Cluster 1`**, `z = +1.4798`, `21.47%`; **`Cluster 13`**, `z = +1.3197`, `20.32%`).

---

## Exact Per-Cluster Spot Counts, Proportions & Z-Scores (`n = 16,293` Spots)

| Spatial Cluster | Spot Count (`n`) | `SPP1⁺ TAM` Mean Prop | `SPP1⁺ TAM` Z-score | `TM4SF1⁺ Malig` Mean Prop | `TM4SF1⁺ Malig` Z-score | Enrichment Highlight |
|---:|---:|---:|---:|---:|---:|---|
| `Cluster 0` | `3,089` | `0.0041` | `−0.2577` | `0.0961` | `−0.1786` | — |
| `Cluster 1` | `2,167` | `0.0023` | `−0.4460` | `0.2147` | `+1.4798` | Top-2 `TM4SF1⁺Malig` |
| `Cluster 2` | `1,925` | `0.0058` | `−0.0818` | `0.1245` | `+0.2187` | — |
| `Cluster 3` | `1,756` | `0.0021` | `−0.4673` | `0.0219` | `−1.2154` | — |
| `Cluster 4` | `1,650` | `0.0057` | `−0.1011` | `0.1179` | `+0.1262` | — |
| `Cluster 5` | `1,140` | `0.0046` | `−0.2102` | `0.0643` | `−0.6230` | — |
| `Cluster 6` | `970` | `0.0063` | `−0.0381` | `0.1101` | `+0.0172` | — |
| `Cluster 7` | `790` | `0.0046` | `−0.2146` | `0.0392` | `−0.9734` | — |
| `Cluster 8` | `663` | `0.0022` | `−0.4556` | `0.0518` | `−0.7984` | — |
| `Cluster 9` | `526` | `0.0028` | `−0.3955` | `0.2785` | `+2.3722` | Top-1 `TM4SF1⁺Malig` |
| `Cluster 10` | `442` | `0.0426` | `+3.7046` | `0.1299` | `+0.2947` | Top-1 `SPP1⁺TAM` |
| `Cluster 11` | `367` | `0.0044` | `−0.2312` | `0.0853` | `−0.3297` | — |
| `Cluster 12` | `299` | `0.0025` | `−0.4301` | `0.0561` | `−0.7377` | — |
| `Cluster 13` | `184` | `0.0045` | `−0.2164` | `0.2032` | `+1.3197` | Top-3 `TM4SF1⁺Malig` |
| `Cluster 14` | `168` | `0.0049` | `−0.1836` | `0.1159` | `+0.0980` | — |
| `Cluster 15` | `157` | `0.0069` | `+0.0247` | `0.0323` | `−1.0703` | Top-2 `SPP1⁺TAM` |
