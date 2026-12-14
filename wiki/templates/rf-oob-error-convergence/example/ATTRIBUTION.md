# Example Dataset Attribution and License

- **Dataset**: UCI Machine Learning Repository Dataset 151 — *Connectionist Bench (Sonar, Mines vs. Rocks)*.
- **Creators**: Terry Sejnowski & R. Gorman (1988).
- **Source / DOI**: <https://archive.ics.uci.edu/dataset/151/connectionist+bench+sonar+mines+vs+rocks> (DOI: `10.24432/C5T01Q`).
- **License**: [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)
- **Provenance**: Derived from Pack B v3 frozen public example package (`source_manifest_packageB_v3.json` SHA-256 `5a024d13e83fbd0cdc67c6e03949b8ce165c1cef87cd17eec87be2ec19238cfc`; `packageB_v3_sha256.json` SHA-256 `bb72254d6c8243390dc38661a9b6a86ed8b15c78dc3218cd2653ed8d46128c56`).
- **Modifications / Derivation**: Random forest (ntree = 500, seed = 385) trained on a 144-row stratified training split of UCI 151 Sonar to export OOB and class-wise error curves.
- **Scientific Scope**: OOB error reflects internal training-set convergence only and does not replace held-out external test evaluation.
