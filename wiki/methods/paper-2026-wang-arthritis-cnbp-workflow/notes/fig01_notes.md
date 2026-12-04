# Companion Disclosure Notes — `fig01` (`Fig. 1`: Single-cell atlas of peripheral blood and synovium in arthritis)

- **Paper**: Wang et al., *Journal of Translational Medicine* (2026) 24:673 (`PMC13169754`, DOI `10.1186/s12967-026-08075-4`)
- **Provenance JSON**: `figures/fig01_source.json`
- **Canvas Purity Compliance (Iron Law 7A)**: Zero uninvited methodological disclaimers stamped on the figure canvas; all cohort boundaries, exclusions, and exact denominators are recorded here.

## 1. Frozen Discovery Atlas Scope & Approved Cohort Boundaries (`e1286` Partial-Replication Freeze)
- **Included Frozen Discovery Atlas**: 12 deduplicated public discovery cohorts covering **80 samples** and **615,986 quality-controlled single cells** (`runs/b1_b2_qc_label_audit_receipt.json`):
  - **Peripheral Blood (PB)**: 7 cohorts (`E-MTAB-10948`, `E-MTAB-8207`, `GSE159117`, `GSE205095`, `GSE207633`, `GSE211783`, `GSE216883`), **334,914 cells** (`T/NK = 233,323`, `Myeloid = 61,621`, `B = 35,412`, `Other = 4,558`).
  - **Synovium**: 8 cohorts (`E-MTAB-10948`, `E-MTAB-8207`, `GSE152805`, `GSE155527`, `GSE161500`, `GSE181082`, `GSE200815`, `GSE216883`), **281,072 cells** (`Stromal = 189,179`, `T/NK = 49,259`, `Myeloid = 42,634`).
- **Approved Exclusions**: `GSE216884` (100% duplicate of `GSE216883`, `runs/dedup_gse216885_receipt.json`), `SRP330356` (`raw_fastq_only`, Gate 1 Option B), `SCP469` (Broad `HTTP 401`), and `GSE194315` / `E-MTAB-11791` (Owner `e1286` freeze; consequently `IA` is absent from `Fig 1B, 1C, 1H, 1I`).

## 2. Panel-Specific Exact Denominators & Plan A Backfill Upgrade
- **`Fig 1A` (`excluded_schematic`)**: Study-design cartoon illustration honestly excluded and omitted from composed figure.
- **`Fig 1B–C`**: Exact cell counts and percentages across all `615,986` frozen cells (`PB = 334,914`, `Synovium = 281,072`; `Healthy+TNF` displayed as `TNF`).
- **`Fig 1D–F`**: PB lineage UMAP (`1D`, `334,914` cells), 2D KDE density (`1E`), and counts + alluvial lineage proportions (`1F`, exact per-condition cell counts: `Healthy=39,910`, `AS=29,996`, `GA=50,144`, `JIA=164,816`, `JIA+TNF=20,698`, `PsA=14,870`, `RA=10,499`, `TNF=3,981`).
- **`Fig 1G–I`, `1K`**: In the frozen `syn_harmony_thin.rds` (`RNA_snn_res.0.1`), 3 major lineages are assigned (`Stromal = 189,179`, `T/NK = 49,259`, `Myeloid = 42,634`; `B`, `Endothelial`, `Other` are absent in frozen `syn_harmony_thin.rds$meta$cluster`). `Fig 1I` plots exact within-disease proportions across the 3 frozen lineages (`AS, OA, PsA, RA`; `IA` absent per `e1286`). `Fig 1K` compares pooled tissue proportions (`PB` denominator = `334,914` cells; `Synovium` denominator = `281,072` cells), with connecting lines drawn strictly for lineages present in both compartments (`T/NK`, `Myeloid`).
- **`Fig 1J` (`partial_subcluster_max_log2fc_sampled_bg`)**: Directly binds frozen `data_small/s6_major_cluster_volcano.tsv.gz` (`88,800` total rows across PB & Synovium; Synovium subset covers fine subclusters `0..32` including `26,400` sampled background rows [`800` `background_sample` × `33` clusters] plus `top200_up`/`top200_down`). Each Synovium fine subcluster is mapped to its majority `major_lineage` (`T/NK`, `Myeloid`, `Stromal`) via `syn_harmony_thin.rds$meta`, taking the maximum positive subcluster `avg_log2FC` per gene within each lineage (y-axis explicitly labeled `Max subcluster Log2 FC`), highlighting the Top-5 canonical markers per lineage.
