# Supplementary Fig. 2 Methodological & Statistical Disclosure Companion (`pmc13788201`)

> **Iron Law 7 Layering**: To keep `runs/sfig02.{pdf,png}` publication-pure (zero grey subtitles or QA disclaimers across Panels `A–E`), all GeneNMF sensitivity parameters, exact cross-`nMP` medians, and the rationale for selecting `nMP = 8` are archived verbatim here from the frozen table `data_small/fig02/sfig02_nmp_sensitivity.tsv` (`72` metaprogram rows across `nMP = 4..12`, `min_confidence_used = 0.8`).

---

## Sensitivity Evaluation Across `nMP = 4..12` (`sfig02_nmp_sensitivity.tsv`)

- **Panels A–E**: Each panel plots the per-metaprogram distribution across `nMP = 4..12` (pastel-filled boxplots, jittered open circles, solid black diamond medians; `n = 4, 5, ..., 12` metaprograms per column, summing to `72` total rows):
  - **Panel A**: `Sample coverage` (fraction of samples contributing to each consensus metaprogram)
  - **Panel B**: `Average silhouette width` (cluster separation stability)
  - **Panel C**: `Within-metaprogram similarity` (mean pairwise cosine similarity among constituent NMF programs)
  - **Panel D**: `Number of consensus genes` (size of consensus signature per metaprogram)
  - **Panel E**: `Number of constituent NMF programs` (supporting per-sample NMF factors per metaprogram)

| `nMP` | Sample Coverage (Median) | Silhouette Width (Median) | Within-MP Cosine Similarity (Median) | Consensus Genes (Median) | Constituent NMF Programs (Median) |
|---:|---:|---:|---:|---:|---:|
| `4` | `1.000` | `0.345` | `0.421` | `10.5` | `27.0` |
| `5` | `1.000` | `0.413` | `0.500` | `11.0` | `21.0` |
| `6` | `0.833` | `0.466` | `0.545` | `12.5` | `18.5` |
| `7` | `0.667` | `0.408` | `0.500` | `23.0` | `16.0` |
| **`8`** | **`0.667`** | **`0.445`** | **`0.545`** | **`18.0`** | **`15.0`** |
| `9` | `0.667` | `0.391` | `0.500` | `23.0` | `11.0` |
| `10` | `0.500` | `0.484` | `0.605` | `30.5` | `11.0` |
| `11` | `0.333` | `0.482` | `0.620` | `29.0` | `9.0` |
| `12` | `0.333` | `0.479` | `0.639` | `24.5` | `9.0` |

## Selection Rationale for `nMP = 8`
- At **`nMP = 8`**, observed per-metaprogram ranges are: `sample_coverage = [0.333, 1.000]` (median `0.667`), `silhouette = [0.069, 0.723]` (median `0.445`), `within_similarity = [0.224, 0.765]` (median `0.545`), `n_consensus_genes = [10, 37]` (median `18.0`), and `n_constituent_programs = [8, 22]` (median `15.0`).
- Increasing `nMP` beyond `8`–`9` causes median `sample_coverage` to drop sharply from `0.667` down to `0.500` (`nMP = 10`) and `0.333` (`nMP = 11–12`), indicating over-splitting into sample-specific programs; `nMP = 8` preserves balanced cross-sample recurrence (`0.667`), strong silhouette separation (`0.445`), high within-MP cosine cohesion (`0.545`), and sufficient constituent NMF program support (`15.0`).
