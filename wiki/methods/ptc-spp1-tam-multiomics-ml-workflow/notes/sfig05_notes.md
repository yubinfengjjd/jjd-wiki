# Supplementary Fig. 5 Methodological & Statistical Disclosure Companion (`pmc13788201`)

> **Iron Law 7 Layering**: To keep `runs/sfig05.{pdf,png}` publication-pure (matching the original zero-gap stacked pure-violin `Seurat::VlnPlot(stack = TRUE, flip = TRUE)` aesthetic with zero grey subtitles and zero bottom disclaimer footnotes), all cell-level nesting boundaries, algorithm naming provenance, and exact 5×5 subtype medians are archived verbatim here from `data_small/fig02/sfig05_metastasis_5methods.tsv` (`9,680` rows = `1,936` malignant epithelial cells × `5` scoring methods).

---

## Methodological & Scope Disclosures
- **Cell-level descriptive scope**: `n = 1,936` malignant epithelial cells nested within PTC donors; displayed distributions are descriptive cell-level pathway scores without single-cell pseudoreplicated Kruskal–Wallis P-values.
- **Row 5 scoring method (`AddModuleScore`)**: The frozen upstream table `sfig05_metastasis_5methods.tsv` computes Seurat's `AddModuleScore` as the fifth gene-set scoring method (in place of the original figure's `zscore` label), and is reported transparently verbatim on Row 5.
- **Directionality transparency (`C3⁺Malig` vs `TM4SF1⁺Malig`)**: In this small-scale replication dataset, `TM4SF1⁺Malig` achieves the highest median under `AddModuleScore` (`0.2620` vs `C3⁺Malig` `0.2400`) and ranks second-highest under `AUCell` (`0.1254` vs `0.1321`), `UCell` (`0.1428` vs `0.1560`), and `ssGSEA` (`0.4488` vs `0.5190`), whereas `C3⁺Malig` holds the highest median across `AUCell`, `UCell`, `singscore`, and `ssGSEA`.

---

## Exact Subtype Medians Across All 5 Scoring Algorithms (`n = 1,936` Cells)

| Scoring Method | `APOE⁺Malig` | `C3⁺Malig` | `FN1⁺Malig` | `IGSF1⁺Malig` | `TM4SF1⁺Malig` |
|---|---:|---:|---:|---:|---:|
| `AUCell` | `0.0956` | `0.1321` | `0.0963` | `0.0892` | `0.1254` |
| `UCell` | `0.1133` | `0.1560` | `0.1154` | `0.1090` | `0.1428` |
| `singscore` | `−0.3525` | `−0.2273` | `−0.3638` | `−0.3090` | `−0.3204` |
| `ssGSEA` | `0.3764` | `0.5190` | `0.3665` | `0.3840` | `0.4488` |
| `AddModuleScore` | `0.1569` | `0.2400` | `0.1953` | `0.0988` | `0.2620` |
