# Figure 8 Companion Disclosure Notes (Sun et al., *IJBM* 2025 — `2025-sun-hcc-cacnb1`)

> Per Iron Law 7A (Canvas Purity & Layered Disclosure), `runs/fig08.pdf` / `runs/fig08.png` contain zero added canvas disclaimers. All pharmacogenomic cohort definitions, target-screening statistical thresholds, sensitivity analyses, and structural/CADD docking disclosures (including `DrugDesign-Lead`'s complete updated `01_analysis/cadd/figures/fig08j/fig08j_notes.md`, SHA-256 `548f24428cfbfd00...`) are consolidated here and indexed in `runs/wave3_sha256_manifest.json`.

## 1. CTRP2 Drug-Sensitivity Prediction (Panels 8A–8D)
- **Cohort & Sample Size (`n = 371`)**: Predicted drug sensitivity (`estimated_auc`) was computed via `pRRophetic` / ridge regression trained on `CTRP2` (`393` evaluable compounds) across all **`n = 371` primary TCGA-LIHC tumors** (`MBDS-high` vs `MBDS-low` median split). Note: an early stage-plan handoff referenced `359` TCGA samples from an older cohort count; all frozen Stage 5/T2 tables (`data_small/fig08_ctrp_mbds_corr.tsv`, `data_small/fig08_ctrp_top10_auc.tsv`) and Panels 8A–8D use the complete `n = 371` TCGA-LIHC cohort consistently with Figs 6–7.
- **Scale & Interpretation**: `pRRophetic` CTRP2 outputs raw estimated AUC values (`~7–17` scale in our ridge model vs rescaled `[0, 1]` AUC in the original manuscript); lower estimated AUC indicates higher predicted drug sensitivity.
- **Top 5 Negatively Correlated Compounds (`MBDS-high` sensitive, Panels 8A–8B)**:
  - `ML320` (`r = -0.609`, `p = 4.77e-39`, Wilcoxon `FDR = 4.88e-20 ***`)
  - `dasatinib` (`r = -0.593`, `p = 1.48e-36`, Wilcoxon `FDR = 1.15e-17 ***`)
  - `semagacestat` (`r = -0.591`, `p = 2.46e-36`, Wilcoxon `FDR = 2.77e-16 ***`)
  - `sildenafil` (`r = -0.587`, `p = 1.15e-35`, Wilcoxon `FDR = 2.38e-19 ***`)
  - `BRD8958` (`r = -0.585`, `p = 2.06e-35`, Wilcoxon `FDR = 7.21e-17 ***`)
- **Top 5 Positively Correlated Compounds (`MBDS-low` sensitive, Panels 8C–8D)**:
  - `spautin-1` (`r = 0.636`, `p = 2.06e-43`, Wilcoxon `FDR = 8.44e-26 ***`)
  - `BRD4132` (`r = 0.633`, `p = 5.34e-43`, Wilcoxon `FDR = 4.40e-24 ***`)
  - `oligomycin A` (`r = 0.592`, `p = 1.78e-36`, Wilcoxon `FDR = 1.36e-23 ***`)
  - `ML203` (`r = 0.570`, `p = 2.07e-33`, Wilcoxon `FDR = 9.15e-17 ***`)
  - `BRD9876` (`r = 0.566`, `p = 7.67e-33`, Wilcoxon `FDR = 9.72e-20 ***`)

## 2. Druggable Target Screen & `CACNB1` Dependency Calibration (Panels 8E–8I)
- **Two-Step Druggable Universe (`01_analysis/cadd/fig8efghi_target_screen.tsv`)**: Out of `16,362` genes shared across TCGA-LIHC (`n = 371`) and DepMap 21Q1 liver cancer cell lines (`n = 22`), **`4,279`** map to the `DGIdb` druggable genome (`0` genes have `p_value_tcga_expr = 0`; minimum exact `p_value_tcga_expr` is `2.09e-66` across all `16,362` genes and `6.22e-60` across the `4,279` DGIdb genes, plotted directly without clamping in Panel 8F):
  - **Step 1 (TCGA-LIHC expression vs MBDS, `r > 0.5, p < 0.05`)**: **`171`** druggable genes pass (including **`CACNB1`**: Pearson `r = 0.6200`, `p = 8.99e-41`, `df = 369`, `BH FDR = 2.59e-38`).
  - **Step 2 (DepMap 21Q1 HCC CERES vs MBDS, `r < -0.5, p < 0.05`)**: **`48`** druggable genes pass.
  - **Strict Two-Step Overlap (`DGIdb` & `|r| > 0.5` & `p < 0.05` in both)**: **`0`** druggable genes (`5` non-DGIdb genes across the full 16,362-gene universe). Panel 8E transparently displays `n = 171`, `n = 48`, and `Strict |r|>0.5: n = 0` without fabricating an overlap.
- **`CACNB1` Directional & Essentiality Evidence (Panels 8F–8I)**:
  - **TCGA-LIHC Expression (`Panel 8G`, `data_small/fig08g_cacnb1_mbds_points.tsv` & `data_small/fig08g_cacnb1_mbds_ols.tsv`)**: Strongly positively correlated with MBDS (`n = 371`, `r = 0.619973`, `p = 8.9915e-41`, `df = 369`; OLS regression line and 95% pointwise confidence band pre-frozen via `predict(..., interval = "confidence", level = 0.95)`, zero on-the-fly fitting).
  - **DepMap 21Q1 HCC CERES Dependency (`Panel 8I`, `01_analysis/cadd/depmap/depmap_21q1_hcc_celllines.tsv` & `data_small/fig08i_ceres_mbds_ols.tsv`)**: Across all `n = 22` DepMap 21Q1 liver cancer cell lines (`lineage_subtype = hepatocellular_carcinoma` plus 2 primary liver cancer lines retained in the 22-line CCLE/DepMap HCC panel), `CACNB1` exhibits a **negative directional correlation** (`r = -0.371150`, `p = 0.089019`, `df = 20`, `BH FDR = 0.850`, honestly annotated as `r = −0.371, p = 0.089`) and **universally negative CERES dependency scores (`22/22 < 0`, mean `−0.2694`, max `−0.084`)**, supporting cellular vulnerability despite falling short of the `r < −0.5, p < 0.05` threshold in DepMap 21Q1.
  - **Strict `n = 20` HCC Sensitivity Check**: Restricting strictly to the `n = 20` pure HCC-labeled cell lines yields virtually identical results (`r = −0.374`, `p = 0.104`).

## 3. Lossless `[1, 0, 0, 1]` Imposition of Panel 8J
- **Imposition Provenance**: `src/panels/fig08/fig08_J.py` embeds `DrugDesign-Lead`'s updated `01_analysis/cadd/figures/fig08j/fig08j_composite.pdf` (`10.70 × 8.10 in`, SHA-256 `bd3cd6d3adc35488...`, enlarged left 3D receptor overview matching `13.85–13.91%` of card area) into `runs/panels/fig08/fig08_J.pdf` (`10.70 × 8.30 in`) at an exact pure-translation identity transform (`[1, 0, 0, 1]`, `ty = 14.4 pt` top corridor for panel letter `J`), and `compose_figure.py` places `fig08_J.pdf` onto `runs/fig08.pdf` (`10.70 × 14.48 in`) at strict `1.000000` scale with zero rasterization or resampling.

---

## 4. Verbatim Fig 8J Structural & CADD Companion Disclosure Notes (`01_analysis/cadd/figures/fig08j/fig08j_notes.md`)

### 4.1 Receptor Structure, Chain Mapping, and OpenMM Side-Chain Repair
- **Target**: Human voltage-dependent L-type calcium channel subunit beta-1 (`CACNB1`, UniProt `Q02641`).
- **Experimental Template**: RCSB PDB `7VFS` (Cryo-EM, **2.8 Å** resolution), guanylate kinase (GK) domain (`mmCIF label_asym_id = C` / `PDB author_chain_id = D`; **162 resolved residues**, range `227–412`; distal internal loop `277–300` [24 aa] intentionally not modeled, with anchor distances `31.59 Å` [Ala276] and `33.70 Å` [301] from the pocket center).
- **Co-resolved Heteroatom Boundary**: Co-resolved PIP₂ (`PT5`, resseq `2422`) in `7VFS` binds the CaV2.2 α1B subunit (`chain A`, UniProt `Q00975`), **not** `CACNB1` (`label C` / `author D`). Because `7VFS` `CACNB1` is a protein–protein complex subunit (bound to the CaV2.2 α1B AID peptide helix, residues `377–402`) with no native small-molecule co-crystal ligand, target-specific small-molecule redocking is not applicable.
- **AlphaFold Cross-Validation**: Cross-checked against `AF-Q02641-F1-model_v6` (`CA RMSD = 0.698 Å` over the 162-aa GK overlap; GK domain mean `pLDDT = 96.21`, min `84.81`; 23-residue AID-binding pocket [ABP] mean `pLDDT = 97.28`, min `95.19`, `0` residues `< 70`).
- **OpenMM Restrained Side-Chain Relaxation & Hygiene**: Missing heavy side-chain atoms (13 residues including pocket-lining `ILE344` `CG2/CD1`) and terminal `OXT` atoms (`ALA276`, `THR412`) were rebuilt with `PDBFixer 1.12.0` (`pH 7.4`) and locally energy-minimized in `OpenMM 8.6.1` (`amber14-all.xml`) with all **1,259 experimental heavy atoms frozen** (`max drift = 2.7e-5 Å`), relaxing only the 27 rebuilt heavy atoms and 1,330 hydrogens (`potential energy: +65,086.52 → −6,354.15 kJ/mol`). Pre-minimization non-bonded clashes (`3`, worst `ILE344:CG1–CG2 = 0.7123 Å`) dropped to **0 clashes** (`min non-bonded heavy-atom distance = 2.1393 Å`; `ILE344:CG1–CG2 = 2.7245 Å`), passing strict `RDKit sanitize=True` (`2,616` atoms). Frozen receptor PDBQT (`01_analysis/cadd/receptor_cacnb1_7vfs_chainC.pdbqt`, `1,572` atoms, `286` polar H, SHA-256 `a515cc3dfb1806204c8ea5c2d055b24db5b50f75025fa0f5ca65430e706530ac`).
- **Docking Grid (CACNB1 GK-domain ABP)**: Centered at `(219.974, 230.635, 254.767) Å`, grid box `26.0 × 26.0 × 26.0 Å` enclosing the 23 AID-binding pocket lining residues (`VAL244`–`ALA397`).

### 4.2 Independent Co-Crystal Redocking Control & Determinism
- **Independent Pipeline Validation (`01_analysis/cadd/pipeline_redock_control.json`)**: Because `7VFS` `CACNB1` lacks a native small-molecule co-crystal ligand, the full `RDKit ETKDGv3 + MMFF94 + Meeko 0.8.0 + AutoDock Vina v1.2.7` pipeline was validated on human VEGFR2 kinase domain (`PDB 4ASD`, chain A, `2.03 Å`) co-crystallized with sorafenib (`resname BAX`, `seed=42`, `exhaustiveness=16`, box `23.2 × 20.0 × 21.6 Å`).
  - **Strict in-place symmetry-aware heavy-atom RMSD** (no Kabsch superposition): **`0.538 Å`** (`≤ 2.0 Å` threshold, **PASS**; top-1 Vina score `−10.96 kcal/mol`).
  - **Negative translation control (`+9.0 Å` shift)**: **`9.000 Å`**, confirming true in-place coordinate evaluation.
- **Cross-Process Determinism (`01_analysis/cadd/determinism_replay_receipt.json`)**: Independent subprocess replays of `amlodipine_S` (`−5.466 kcal/mol`) and `verapamil_S` (`−5.615 kcal/mol`) under `seed=42, exhaustiveness=16` yielded **`affinity_abs_diff = 0.0`** and **byte-identical PDBQT outputs (`pdbqt_byte_identical = true`)**.

### 4.3 Scoring Boundary, 5-Drug `(R)/(S)` Enantiomer Enumeration, and True H-Bond vs Polar-Contact Separation
- **Critical Scoring Disclaimer**: All reported affinities (`−6.25` to `−4.58 kcal/mol`) are **in silico AutoDock Vina v1.2.7 docking scores** intended strictly for relative pose/compound ranking within the rigid-receptor ABP grid; they are **NOT** experimental binding free energies (`ΔG`), dissociation/inhibition constants (`Kd` / `Ki`), or cellular `IC50` values.
- **Explicit Stereochemistry & `(R)/(S)` Enumeration**: Five of the 10 PubChem compounds carried an unassigned stereocenter in their source SMILES; both `(R)` and `(S)` enantiomers were independently enumerated, 3D-embedded (`RDKit ETKDGv3`, `randomSeed=42`), MMFF94-minimized, and docked (15 stereoisomers total). Fig 8J renders the top-scoring enantiomer per drug (explicitly labeled `(R)` or `(S)` in panel titles), while full paired scores are preserved in `01_analysis/cadd/docking_scores_10drugs.tsv`:

| Drug (Sun 2025 Fig 8J order) | PubChem CID | Chirality Status | `(R)` Score (kcal/mol) | `(S)` Score (kcal/mol) | Rendered Pose (kcal/mol) | ProLIF True H-Bonds (`D–A ≤ 3.50 Å`, `DHA ≥ 130°`) | Non-H-Bond Polar Contacts (`≤ 3.50 Å`) | ProLIF Hydrophobic Contacts |
|---|---:|---|---:|---:|---:|---|---|---|
| Amlodipine | 2162 | Enumerated `(R)/(S)` | −4.954 | −5.466 | `(S)` −5.466 | 0 | 2 (`ASN392:O`, `ASN392:ND2`) | 2 (`LEU394`, `MET248`) |
| Dronedarone | 208898 | Achiral | — | — | −5.938 | 0 | 3 (`LEU394:N`, `ASN392:ND2`, `ASN392:O`) | 7 (`LEU252`, `MET247`, `LEU394`, `MET248`, `VAL244`, `LEU355`, `ILE346`) |
| Gabapentin | 3446 | Achiral | — | — | −4.719 | **1** (`GLU391:O–N1`, `2.81 Å`, `137.5°`) | 3 (`ASN392:O`, `GLN393:O`, `ASN392:O`) | 1 (`LEU394`) |
| Gabapentin-enacarbil | 9883933 | Enumerated `(R)/(S)` | −6.038 | −5.889 | `(R)` −6.038 | **2** (`GLU391:O–O6`, `3.00 Å`, `173.5°`; `ASN392:ND2–O5`, `3.02 Å`, `141.0°`) | 4 (`ASN392:O`, `GLU391:O`, `ASN392:O`, `GLN393:O`) | 2 (`ILE346`, `LEU252`) |
| Ibutilide | 60753 | Enumerated `(R)/(S)` | −5.064 | −4.709 | `(R)` −5.064 | 0 | 5 (`SER358:OG`, `ARG359:NH1 ×3`, `MET247:O`) | 5 (`MET248`, `ILE344`, `MET247`, `LEU394`, `LEU252`) |
| Mibefradil | 60663 | Specified | — | — | −5.724 | 0 | 2 (`ASN392:ND2`, `MET248:O`) | 5 (`LEU394`, `MET248`, `ILE346`, `VAL244`, `MET247`) |
| Nimodipine | 4497 | Enumerated `(R)/(S)` | −5.513 | −4.910 | `(R)` −5.513 | **1** (`ASN392:ND2–O1`, `3.03 Å`, `144.3°`) | 3 (`LEU394:N`, `GLN393:O`, `ASN392:O`) | 2 (`LEU394`, `MET248`) |
| Pregabalin | 5486971 | Specified | — | — | −4.578 | 0 | 4 (`ASN392:O ×2`, `LEU394:N`, `GLU391:O`) | 3 (`LEU252`, `LEU394`, `MET248`) |
| Spironolactone | 5833 | Specified | — | — | −6.255 | 0 | 0 | 3 (`LEU355`, `ASN392`, `VAL351`) |
| Verapamil | 2520 | Enumerated `(R)/(S)` | −5.107 | −5.615 | `(S)` −5.615 | 0 | 2 (`ARG359:NH1`, `GLN393:O`) | 3 (`MET247`, `MET248`, `LEU394`) |

- **Interaction Honesty (`ProLIF 2.2.3`)**: Only true chemical hydrogen bonds verified by `ProLIF 2.2.3` (`HBDonor`/`HBAcceptor`, `D–A ≤ 3.50 Å`, `DHA_angle ≥ 130°`) are drawn with dashed H-bond lines and Å annotations (orange in 3D zoom; green dashed + green residue pill in 2D). The 7 drugs with `0` true chemical H-bonds intentionally show **no** H-bond dashes in 3D or 2D; close polar heavy-atom contacts (`≤ 3.50 Å`) that fail donor–H–acceptor chemistry/angle criteria are kept strictly separate as **steel-blue spoked arcs** (`Polar contact, non-H-bond`), and ProLIF hydrophobic contacts are shown as **crimson LigPlot+-style spoked eyelash arcs**.
- **2D Diagram Consolidation & Peripheral Marker Cap Rules (Print-Legibility Disclosure)**:
  - **Same-Residue Multi-Interaction Consolidation**: Within each compact 2D interaction box (`1.362 × 1.362 in`), residues participating in multiple contact events or classes are consolidated to **one peripheral marker per unique residue** by strict chemical priority: **(1) ProLIF true chemical H-bond** (highest priority; multiple true H-bonds on distinct residues are all retained) **> (2) shortest-distance non-H-bond polar contact (`≤ 3.50 Å`)** **> (3) ProLIF hydrophobic contact**. For example, if a residue forms both a true H-bond and an additional polar/hydrophobic contact (e.g., `ASN392` and `GLU391` in `gabapentin-enacarbil`, or `ASN392` in `nimodipine`), or forms both polar and hydrophobic contacts (e.g., `LEU394` in `dronedarone`/`nimodipine`/`pregabalin`, `MET248` in `mibefradil`, `MET247` in `ibutilide`), the 2D diagram displays its highest-priority class once to prevent duplicate residue labels and symbol collisions.
  - **Peripheral Residue Marker Cap (`max = 8`)**: To guarantee zero text overlap and readable typography at 1:1 journal print scale, each 2D box displays at most **8** peripheral residue markers, selected in strict deterministic priority order: all ProLIF true chemical H-bonds first, followed by unique non-H-bond polar contact residues sorted by ascending heavy-atom distance, followed by remaining unique ProLIF hydrophobic contact residues sorted by ascending distance (among the 10 drugs, `dronedarone` has 8 unique residues total—2 polar + 6 additional hydrophobic—so all 8 fit cleanly within the cap).
  - **Untruncated Raw Interaction Archive**: All complete, unconsolidated, untruncated atom-pair interaction records (every true H-bond with `D–A` distance and `DHA` angle, every non-H-bond polar contact, and every ProLIF hydrophobic contact across all 10 drugs) are preserved intact in `01_analysis/cadd/interactions_10drugs.tsv` (and structured JSON `01_analysis/cadd/interactions_10drugs.json`).

### 4.4 RDKit ADMET / PAINS / Brenk / Lipinski Ro5 Hygiene (`01_analysis/cadd/admet_pains_10drugs.tsv`)
All 10 approved/clinical calcium-channel-related drugs from Sun et al. 2025 were retained for full paper replication with transparent chemical-hygiene annotations:
- **PAINS Alerts**: **0 / 10** compounds triggered PAINS filters.
- **Brenk Structural Alerts (6 / 10)**: `amlodipine` (`Aliphatic_long_chain`), `dronedarone` (`Aliphatic_long_chain`), `gabapentin-enacarbil` (`het-C-het_not_in_ring`, prodrug acyloxyalkyl carbamate linker), `ibutilide` (`Aliphatic_long_chain`), `nimodipine` (`Aliphatic_long_chain; nitro_group; Oxygen-nitrogen_single_bond`), and `spironolactone` (`thioester`).
- **Lipinski Rule-of-5 Violations (3 / 10)**: `dronedarone` (`2` violations: `MW = 556.77`, `cLogP = 7.049`, `QED = 0.133`), `mibefradil` (`1` violation: `cLogP = 5.271`, `QED = 0.367`), and `verapamil` (`1` violation: `cLogP = 5.093`, `QED = 0.420`). All remaining 7 drugs have `0` Lipinski violations.

### 4.5 Open-Source Tooling & Reproducibility Substitutions
- **Ligand 3D & PDBQT prep**: Open-source `RDKit 2026.3.1` (`ETKDGv3`, `MMFF94`) + `Meeko 0.8.0` (`mk_prepare_ligand`), replacing proprietary Chem3D Pro.
- **Docking engine**: Official native Windows CLI `AutoDock Vina v1.2.7` (`seed=42`, `exhaustiveness=16`, serial invocation; no win-64 Python `vina` wheel).
- **3D rendering**: Headless `pymol-open-source 3.1.0` (`QT_QPA_PLATFORM=offscreen`, `ray` 600 DPI equivalents, `orthoscopic=1`, `cartoon_transparency=0.78` in pocket zoom).
- **2D interaction rendering**: `ProLIF 2.2.3` + `RDKit` CoordGen true-vector Matplotlib renderer (replacing GUI LigPlot+/PLIP) imposed losslessly at `1.000000` scale via `PyMuPDF 2.2` (`src/cadd/render_fig08j_panels.py`).
