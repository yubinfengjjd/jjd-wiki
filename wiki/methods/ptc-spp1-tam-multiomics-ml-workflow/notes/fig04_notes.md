# Fig. 4 Methodological & Statistical Disclosure Companion (`pmc13788201`)

> **Iron Law 7 Layering**: To keep `runs/fig04.{pdf,png}` publication-pure (zero grey subtitles, captions, or QA disclaimers on Panels `A–K`), all single-donor / single-slice boundaries, CellChat network filtering rules, spatial pathway quantile caps, `phenoptr` nearest-neighbor definitions, and SpaGene saturation thresholds are archived verbatim here from the frozen files under `data_small/fig04/`.

---

## 1. Donor & Spatial Slice Boundaries (Global Disclosure)

- **scRNA-seq CellChat panels (`4A–4D`)**: Derived from `data_small/fig04/fig04_cellchat_list.rds` and `fig04_cellchat_merged.rds`; `Tumor(LN+)` represents **`n = 1` donor (`P02`)**, while `Tumor(LN−)` combines `n = 2` donors (`P01`, `P03`).
- **Visium spatial transcriptomics panels (`4E–4K`)**: Derived from **`GSE250521`** 10x Visium **`55 μm` diameter spots** across 4 PTC tissue sections — **`GSM7980864_PTC_1`**, **`GSM7980865_PTC_2`**, **`GSM7980866_PTC_3`** (`LN−`, `n = 3` slices) and **`GSM7980867_PTC_4`** (**`LN+`, `n = 1` slice**). Spatial UMAP clustering (`4E–4F`), co-enrichment (`4G–4H`), cross-spot nearest-neighbor (`4I–4J`), and SpaGene activity (`4K`) are descriptive spot-level observations (not single-cell resolution).

---

## 2. Panel-by-Panel Methodological & Exact Numeric Disclosures

- **Panel A (CellChat 3-Node Interaction Count Networks: `PTC(LN−)` vs `PTC(LN+)`)**:
  - Focused 3-node network (`TM4SF1+ Malig` ↔ `SPP1+ TAM` & `SPP1− TAM`), retaining strictly the 4 cross-lineage tumor ↔ TAM edges (self-loops and TAM–TAM edges excluded to match original Fig. 4A topology):
    - `TM4SF1+ Malig` → `SPP1+ TAM` / `SPP1+ TAM` → `TM4SF1+ Malig`: **`48` / `25`** in `LN−` vs **`20` / `6`** in `LN+`.
    - `TM4SF1+ Malig` → `SPP1− TAM` / `SPP1− TAM` → `TM4SF1+ Malig`: **`45` / `15`** in `LN−` vs **`14` / `3`** in `LN+`.
  - In the frozen small-data recompute, absolute edge counts are lower in `LN+` (`n = 1` donor `P02`) than `LN−` (`n = 2` donors), documented transparently here.
- **Panel B (CellChat `PTC(LN+)` Interaction Strength Network, ×10⁻²)**:
  - Retains all cross-node TAM-involved edges with weight ≥ `0.001` (`FN1+ Malig` has `0` TAM-connected edges and is omitted; diagonal self-loops excluded from the circle diagram to prevent `netVisual_circle` label overlap).
  - Exact excluded diagonal TAM self-loop weights (×10⁻²): **`SPP1+ TAM = 3.70`**, **`SPP1− TAM = 0.17`**.
- **Panels C & D (CellChat Ligand–Receptor Bubble Plots)**:
  - Native `CellChat::netVisual_bubble()` log-scaled communication probabilities; all displayed interactions satisfy `p < 0.05` (dot size encodes `p`-value tier):
    - **Panel C (`TM4SF1+ Malig` → `SPP1+ TAM` / `SPP1− TAM`)**: **`68` records / `49` unique ligand–receptor pairs**.
    - **Panel D (`SPP1+ TAM` / `SPP1− TAM` → `TM4SF1+ Malig`)**: **`31` records / `25` unique ligand–receptor pairs**.
- **Panels E & F (Visium Spatial Spot UMAPs — `GSE250521`)**:
  - Spot-level UMAP embeddings of all 4 Visium tissue slices (`GSM7980864–GSM7980867`) colored by 16 spatial clusters (`4E`) and lymph-node status `PTC(LN−)` vs. `PTC(LN+)` (`4F`).
- **Panel G (2×4 Visium H&E Sections: Spatial Clusters & Enriched Spots)**:
  - `55 μm` Visium spots (`GSE250521`); top row shows 16 spatial clusters, bottom row highlights `SPP1+ TAM`, `TM4SF1+ Malig`, and same-spot co-enriched spots across 3 `LN−` slices (`GSM7980864_PTC_1`–`GSM7980866_PTC_3`) and 1 `LN+` slice (`GSM7980867_PTC_4`).
- **Panel H (3×4 Spatial Pathway Maps — Inferno/Magma Scale)**:
  - Color scales are clipped at the **`q2–q98` percentile range** across all 4 Visium slices (`data_small/fig04/fig04_spatial_pathways.tsv`); exact clipped and uncapped global ranges:
    - **`CancerSEA - Hypoxia`**: `q2–q98` = **`0.03` to `0.12`** (`0.0344`–`0.1225`); full uncapped range = **`0.02` to `0.18`** (`0.0184`–`0.1837`).
    - **`Stem Cell Markers (EPCAM / CAV1 / CD44)`**: `q2–q98` = **`0.00` to `0.75`** (`0.0000`–`0.7479`); full uncapped range = **`0.00` to `0.91`** (`0.0000`–`0.9123`).
    - **`Hallmark - TNFα Signaling via NF-κB`**: `q2–q98` = **`0.03` to `0.13`** (`0.0302`–`0.1291`); full uncapped range = **`0.01` to `0.23`** (`0.0095`–`0.2250`).
- **Panel I (Spatial Nearest-Neighbor Distance Probability Density)**:
  - Cross-spot Euclidean nearest-neighbor distances on **`55 μm` Visium spots** (`self` excluded); programmatically verified exact match (`< 1e-9`) against `phenoptr` (`data_small/fig04/fig04_phenoptr_nn_reconciliation.tsv`).
- **Panel J (`GSM7980867_PTC_4` Zoomed H&E Nearest-Neighbor Insets)**:
  - Enriched Visium `55 μm` spots in `GSM7980867_PTC_4` (`LN+`, `n = 1` slice); white arrows denote cross-spot nearest-neighbor vectors (excluding self-spot co-enrichment); axis coordinates are Visium spot positions (not single-cell centroids).
- **Panel K (`SpaGene` `SPP1–CD44` Spatial Ligand–Receptor Activity in `GSM7980867_PTC_4`)**:
  - Computed on `data_small/fig04/fig04_spagene_spp1_cd44_ptc4.tsv` (`4,555` total spots; **`n = 865` positive spots** with `SPP1_CD44_activity > 0`; `GSM7980867_PTC_4` `LN+ n = 1` slice).
  - Colorbar is **saturated at positive-spot `q99 = 4.75`** (`4.752629`; labeled `≥4.75` on colorbar top tick); **all-spot `q99 = 2.96`** (`2.963823`); **global uncapped maximum = `7.98`** (`7.977397`).
