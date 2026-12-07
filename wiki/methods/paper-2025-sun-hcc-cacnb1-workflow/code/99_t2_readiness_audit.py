#!/usr/bin/env python3
"""
Automated T2-Panel-Readiness verification & sampling_receipt.json aggregator for 2025-sun-hcc-cacnb1.
Asserts 100% presence, non-empty rows, exact required columns, and SHA-256 provenance for every Bioinfo-Lead
computable asset declared in 01_analysis/panel_data_contract.yaml.
"""
import argparse
import gzip
import hashlib
import json
import sys
import time
from pathlib import Path

import pandas as pd
import yaml


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def check_tsv(path: Path, req_cols: list[str] | None = None) -> dict:
    if not path.exists():
        return {"ok": False, "error": "missing_file"}
    sz = path.stat().st_size
    if sz == 0:
        return {"ok": False, "error": "empty_file"}
    try:
        df = pd.read_csv(path, sep="\t", nrows=50000)
    except Exception as exc:
        return {"ok": False, "error": f"read_error:{exc}"}
    if len(df) == 0:
        return {"ok": False, "error": "zero_rows"}
    missing_cols = [c for c in (req_cols or []) if c not in df.columns]
    # Note: relax minor column name differences only if explicitly documented; flag missing strictly!
    return {
        "ok": len(missing_cols) == 0,
        "rows": int(len(df)),
        "cols": list(df.columns),
        "missing_cols": missing_cols,
        "bytes": int(sz),
        "sha256": sha256_file(path),
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", default=str(Path(__file__).resolve().parent.parent))
    args = ap.parse_args()
    root = Path(args.root)
    contract_path = root / "01_analysis" / "panel_data_contract.yaml"
    contract = yaml.safe_load(contract_path.read_text(encoding="utf-8"))

    checks = []
    missing_files = []
    col_errors = []

    # 1. Check handoff_drugdesign interface
    h_cfg = contract.get("handoff_interfaces", {}).get("drugdesign_lead", {})
    h_dir = root / h_cfg.get("dir", "01_analysis/handoff_drugdesign")
    for fname in h_cfg.get("files", []):
        fp = h_dir / fname
        if not fp.exists() or fp.stat().st_size == 0:
            missing_files.append(str(fp.relative_to(root)))
            checks.append({"scope": "handoff_drugdesign", "file": str(fp.relative_to(root)), "ok": False, "error": "missing_or_empty"})
        else:
            checks.append({
                "scope": "handoff_drugdesign",
                "file": str(fp.relative_to(root)),
                "ok": True,
                "bytes": int(fp.stat().st_size),
                "sha256": sha256_file(fp),
            })

    # 2. Check all Bioinfo-Lead figures & panels
    file_keys = ["file", "stats_file", "manifest_file", "sensitivity_file", "rf_file", "net_file",
                 "pathway_file", "heatmap_file", "top10_file", "roc_file", "mm_gs_file", "lollipop_file",
                 "profile_file", "load_file", "corr_file", "diagnostics_file", "cutpoint_file", "importance_file", "oob_file",
                 "coverage_file", "oof_file", "audit_file", "empirical_roc_file",
                 "loess_file", "dendro_file", "dendro_seg_file", "dendro_leaf_file", "kde_file", "ols_file",
                 "cacnb1_points_file", "cacnb1_ols_file", "ceres_ols_file", "violin_density_file", "marginal_density_file", "ols_lines_32_file"]
    rds_keys = ["native_rds", "row_dendro_rds"]

    for fig_id, fspec in contract.get("figures", {}).items():
        for panel_id, pspec in fspec.get("panels", {}).items():
            if pspec.get("owner") == "DrugDesign-Lead":
                checks.append({"scope": f"{fig_id}:{panel_id}", "owner": "DrugDesign-Lead", "ok": True, "note": "delegated_to_cadd"})
                continue
            eo = pspec.get("export_object_and_cols", {})
            req_cols = eo.get("cols", [])
            for fk in file_keys:
                rel = eo.get(fk)
                if not rel:
                    continue
                fp = root / rel
                res = check_tsv(fp, req_cols if fk == "file" else None)
                entry = {"scope": f"{fig_id}:{panel_id}:{fk}", "file": rel, **res}
                checks.append(entry)
                if not res["ok"]:
                    if res.get("error") in ("missing_file", "empty_file", "zero_rows"):
                        missing_files.append(rel)
                    else:
                        col_errors.append({"file": rel, "missing_cols": res.get("missing_cols")})
            for rk in rds_keys:
                rel = eo.get(rk)
                if not rel:
                    continue
                fp = root / rel
                if not fp.exists() or fp.stat().st_size < 100:
                    missing_files.append(rel)
                    checks.append({"scope": f"{fig_id}:{panel_id}:{rk}", "file": rel, "ok": False, "error": "missing_rds"})
                else:
                    checks.append({"scope": f"{fig_id}:{panel_id}:{rk}", "file": rel, "ok": True, "bytes": int(fp.stat().st_size), "sha256": sha256_file(fp)})

    # 3. Aggregate per-step receipts into runs/sampling_receipt.json
    runs_dir = root / "runs"
    step_receipts = {}
    for rname in ["fig01_03_receipt.json", "fig04_05_receipt.json", "fig06_07_receipt.json",
                  "fig08a_d_receipt.json", "fig09_receipt.json", "fig10_receipt.json"]:
        rp = runs_dir / rname
        if rp.exists():
            step_receipts[rname] = json.loads(rp.read_text(encoding="utf-8"))

    sampling_receipt = {
        "schema_version": 1,
        "paper_id": contract.get("paper_id", "2025-sun-hcc-cacnb1"),
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "seed": 42,
        "tier": "Tier_M_plus_Fig2_all5_plus_Fig10_full32",
        "max_cells": 20000,
        "max_samples_single_cohort": 400,
        "include_supp_figures": False,
        "excluded_figures": ["supp-fig-s4c"],
        "excluded_panels": {"fig02": ["2A (excluded_schematic)"]},
        "step_receipts": step_receipts,
    }
    (runs_dir / "sampling_receipt.json").write_text(json.dumps(sampling_receipt, indent=2, ensure_ascii=False), encoding="utf-8")

    passed = (len(missing_files) == 0 and len(col_errors) == 0)
    report = {
        "paper_id": contract.get("paper_id"),
        "checked_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "passed": passed,
        "total_checks": len(checks),
        "passed_checks": sum(1 for c in checks if c.get("ok")),
        "missing_files": sorted(set(missing_files)),
        "column_errors": col_errors,
        "checks": checks,
    }
    (runs_dir / "t2_panel_readiness_report.json").write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[T2-Panel-Readiness] passed={passed} ({report['passed_checks']}/{report['total_checks']}) | missing={len(report['missing_files'])} | col_errors={len(col_errors)}")
    if missing_files:
        print("MISSING:", missing_files)
    if col_errors:
        print("COL_ERRORS:", col_errors)
    sys.exit(0 if passed else 1)


if __name__ == "__main__":
    main()
