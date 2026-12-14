# Example Dataset Attribution and License

- **Dataset**: UCI Machine Learning Repository Dataset 151 — *Connectionist Bench (Sonar, Mines vs. Rocks)*.
- **Creators**: Terry Sejnowski & R. Gorman (1988).
- **Source / DOI**: <https://archive.ics.uci.edu/dataset/151/connectionist+bench+sonar+mines+vs+rocks> (DOI: `10.24432/C5T01Q`).
- **License**: [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)
- **Provenance**: Derived from Pack B v3 frozen public example package (`source_manifest_packageB_v3.json` SHA-256 `5a024d13e83fbd0cdc67c6e03949b8ce165c1cef87cd17eec87be2ec19238cfc`; `packageB_v3_sha256.json` SHA-256 `bb72254d6c8243390dc38661a9b6a86ed8b15c78dc3218cd2653ed8d46128c56`).
- **Modifications / Derivation**: Real non-synthetic kernelshap dependence table (20 test rows x 60 Sonar features) computed from the 144-row training-set random forest model predicting P(M).
- **Scientific Scope**: All 20 example rows have true label R and target P(M); demonstrates real non-synthetic SHAP dependence rendering, not two-class population distribution.
