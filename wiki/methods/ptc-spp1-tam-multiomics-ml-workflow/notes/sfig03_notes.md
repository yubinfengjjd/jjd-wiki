# Supplementary Fig. 3 Methodological & Statistical Disclosure Companion (`pmc13788201`)

> **Iron Law 7 Layering**: To keep `runs/sfig03.{pdf,png}` publication-pure (zero grey note blocks, zero top disclaimer banners, and pure original violin topology without internal white boxplots or floating median labels), all cohort nesting details, untruncated UCell color-scale bounds, and exact per-tissue medians are archived verbatim here from frozen tables `data_small/fig02/fig02_mp_umap.tsv` and `data_small/fig02/fig02_mp_ucell_scores.tsv`.

---

## Cohort Structure & Scope (`n = 2,528` Epithelial Cells)
- **Displayed programs**: Panels **A** (UMAP activity gradients) and **B** (tissue-group violin distributions) present epithelial metaprograms **`MP1–MP7`** in a `2 × 4` layout (bottom-right slot intentionally blank). **`MP8`** is presented in **Main Fig. 2C–D**.
- **Cell counts & donor nesting (descriptive cell-level distributions only)**:
  - `ANT`: **`986`** cells
  - `Tumor(LN−)`: **`616`** cells (paired with `ANT` in donors `P01` and `P03`)
  - `Tumor(LN+)`: **`926`** cells (derived from **`n = 1`** donor `P02`; consequently, Panel B displays descriptive cell-level distributions with no donor-level inferential P-values)

---

## Exact Untruncated UCell Score Ranges (Panel A) & Tissue-Group Medians (Panel B)

- **Color scales (Panel A)**: Every UMAP colorbar maps the **full observed UCell score range** of that metaprogram without artificial truncation or 0–20 rescaling.

| Metaprogram | Observed UCell Range (`min .. max`) | `ANT` Median (`n = 986`) | `Tumor(LN−)` Median (`n = 616`) | `Tumor(LN+)` Median (`n = 926`) |
|---|---:|---:|---:|---:|
| `MP1` | `0.0000 .. 0.9043` | `0.3010` | `0.1876` | `0.3725` |
| `MP2` | `0.0000 .. 0.7174` | `0.2236` | `0.3001` | `0.2980` |
| `MP3` | `0.0000 .. 0.4892` | `0.0667` | `0.0432` | `0.0476` |
| `MP4` | `0.0000 .. 0.5932` | `0.3794` | `0.1816` | `0.1735` |
| `MP5` | `0.0000 .. 0.4575` | `0.1921` | `0.2320` | `0.2065` |
| `MP6` | `0.0068 .. 0.4954` | `0.0689` | `0.2756` | `0.1983` |
| `MP7` | `0.0118 .. 0.5350` | `0.0821` | `0.2591` | `0.1825` |
