#!/usr/bin/env python3
"""
Item #133 Plan A — Automated Machine Assertion for 01_analysis/panel_data_contract.yaml:
Verifies that 100% of internal_computable files, required columns, required genes, and required TFs
across all 21 target figures (Fig 1-8 + SFig 1-13) exist and are non-empty on disk!
Zero hardcoded paths: uses WORK_ROOT env var or script parent directory.
"""
import gzip
import json
import os
from pathlib import Path
import yaml

WORK_ROOT = Path(os.environ.get("WORK_ROOT", Path(__file__).resolve().parents[1]))


def read_header_and_vals(path: Path, check_col: str | None = None) -> tuple[list[str], set[str]]:
    opener = gzip.open if path.name.endswith(".gz") else open
    cols = []
    vals = set()
    with opener(path, "rt", encoding="utf-8", errors="ignore") as f:
        header = f.readline().rstrip("\r\n").split("\t")
        cols = [c.strip('"') for c in header]
        if check_col and check_col in cols:
            idx = cols.index(check_col)
            for line in f:
                parts = line.rstrip("\r\n").split("\t")
                if len(parts) > idx:
                    vals.add(parts[idx].strip('"'))
    return cols, vals


def main():
    contract = yaml.safe_load((WORK_ROOT / "01_analysis" / "panel_data_contract.yaml").read_text(encoding="utf-8"))
    figs = contract["figures"]
    assert len(figs) == 21, f"Expected 21 figures, got {len(figs)}"

    total_checks = 0
    passed_checks = 0
    failures = []

    for fig_id, spec in figs.items():
        for item in spec.get("internal_computable", []):
            panel = item["panel"]
            files = item.get("files", [])
            for rel in files:
                total_checks += 1
                p = WORK_ROOT / rel
                if p.exists() and p.stat().st_size > 0:
                    passed_checks += 1
                else:
                    failures.append(f"{fig_id} [{panel}] MISSING/EMPTY FILE: {rel}")

            # Check required columns in first matching tsv/tsv.gz
            req_cols = item.get("required_columns", [])
            if req_cols:
                tsv_files = [WORK_ROOT / rel for rel in files if rel.endswith((".tsv", ".tsv.gz")) and (WORK_ROOT / rel).exists()]
                union_cols = set()
                for tf in tsv_files:
                    c, _ = read_header_and_vals(tf)
                    union_cols.update(c)
                for rc in req_cols:
                    total_checks += 1
                    if rc in union_cols:
                        passed_checks += 1
                    else:
                        failures.append(f"{fig_id} [{panel}] MISSING COLUMN '{rc}' in {files}")

            # Check required genes in 'gene' column
            req_genes = item.get("required_genes_in_col_gene", [])
            if req_genes:
                tsv_files = [WORK_ROOT / rel for rel in files if rel.endswith((".tsv", ".tsv.gz")) and (WORK_ROOT / rel).exists()]
                found_g = set()
                for tf in tsv_files:
                    _, v = read_header_and_vals(tf, "gene")
                    found_g.update(v)
                for rg in req_genes:
                    total_checks += 1
                    if rg in found_g:
                        passed_checks += 1
                    else:
                        failures.append(f"{fig_id} [{panel}] MISSING GENE '{rg}' in {files}")

            # Check required TFs in 'tf' column
            req_tfs = item.get("required_tfs", [])
            if req_tfs:
                tsv_files = [WORK_ROOT / rel for rel in files if rel.endswith((".tsv", ".tsv.gz")) and (WORK_ROOT / rel).exists()]
                found_t = set()
                for tf in tsv_files:
                    _, v = read_header_and_vals(tf, "tf")
                    found_t.update(v)
                for rt in req_tfs:
                    total_checks += 1
                    if rt in found_t:
                        passed_checks += 1
                    else:
                        failures.append(f"{fig_id} [{panel}] MISSING TF '{rt}' in {files}")

    receipt = {
        "figures_checked": len(figs),
        "total_assertions": total_checks,
        "passed_assertions": passed_checks,
        "failed_assertions": len(failures),
        "all_internal_computable_ready": len(failures) == 0,
        "failures": failures,
    }
    (WORK_ROOT / "runs" / "panel_data_contract_assertion.json").write_text(
        json.dumps(receipt, indent=2, ensure_ascii=False), encoding="utf-8"
    )
    print(json.dumps(receipt, indent=2, ensure_ascii=False))
    assert len(failures) == 0, f"Panel data contract failed with {len(failures)} missing items!"


if __name__ == "__main__":
    main()
