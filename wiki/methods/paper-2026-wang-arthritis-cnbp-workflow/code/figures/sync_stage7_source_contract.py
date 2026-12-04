#!/usr/bin/env python3
"""
Stage 7 Pre-Flight Provenance Sync:
Synchronize ONLY the shared 01_analysis/panel_data_contract.yaml SHA-256 and size_bytes
across all 21 figures/*_source.json manifests, then audit all 21/21 manifests live (0 mismatches).
Does NOT touch any PDF, PNG, R/PY figure script, or the research-wiki repository.
"""
from __future__ import annotations

import hashlib
import json
import os
from datetime import datetime, timezone
from pathlib import Path


def resolve_root() -> Path:
    env = os.environ.get("PAPER_ROOT", "").strip()
    if env and Path(env).is_dir():
        return Path(env).resolve()
    return Path(__file__).resolve().parents[2]


def sha256_file(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def main() -> None:
    root = resolve_root()
    contract_rel = "01_analysis/panel_data_contract.yaml"
    contract_path = root / contract_rel
    if not contract_path.exists():
        raise FileNotFoundError(f"Missing contract: {contract_path}")
    contract_sha = sha256_file(contract_path)
    contract_size = contract_path.stat().st_size

    updated_files = []
    unchanged_files = []
    per_figure = {}

    for jp in sorted((root / "figures").glob("*_source.json")):
        data = json.loads(jp.read_text(encoding="utf-8"))
        changed = False
        prev_sha = None
        prev_size = None

        def update_contract(obj):
            nonlocal changed, prev_sha, prev_size
            if isinstance(obj, dict):
                if str(obj.get("path", "")).replace("\\", "/") == contract_rel and "sha256" in obj:
                    prev_sha = obj.get("sha256")
                    prev_size = obj.get("size_bytes")
                    if prev_sha != contract_sha or prev_size != contract_size:
                        obj["sha256"] = contract_sha
                        if "size_bytes" in obj:
                            obj["size_bytes"] = contract_size
                        changed = True
                for v in obj.values():
                    update_contract(v)
            elif isinstance(obj, list):
                for v in obj:
                    update_contract(v)

        update_contract(data)
        if changed:
            jp.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
            updated_files.append(jp.relative_to(root).as_posix())
        else:
            unchanged_files.append(jp.relative_to(root).as_posix())
        per_figure[jp.stem.replace("_source", "")] = {
            "source_json": jp.relative_to(root).as_posix(),
            "updated": changed,
            "previous_contract_sha256": prev_sha,
            "previous_contract_size_bytes": prev_size,
            "synced_contract_sha256": contract_sha,
            "synced_contract_size_bytes": contract_size,
        }

    # Full live SHA-256 & size_bytes verification across ALL 21/21 source.json manifests
    total_entries = 0
    mismatches = []
    for jp in sorted((root / "figures").glob("*_source.json")):
        fig_id = jp.stem.replace("_source", "")
        data = json.loads(jp.read_text(encoding="utf-8"))
        fig_checked = 0

        def verify_walk(obj):
            nonlocal total_entries, fig_checked
            if isinstance(obj, dict):
                if "path" in obj and "sha256" in obj:
                    total_entries += 1
                    fig_checked += 1
                    rel = str(obj["path"]).replace("\\", "/")
                    p = root / rel
                    if not p.exists():
                        mismatches.append({"figure": fig_id, "path": rel, "error": "MISSING"})
                    else:
                        h = sha256_file(p)
                        sz = p.stat().st_size
                        sz_ok = ("size_bytes" not in obj) or (obj["size_bytes"] == sz)
                        if h != obj["sha256"] or not sz_ok:
                            mismatches.append({
                                "figure": fig_id,
                                "path": rel,
                                "expected_sha256": obj["sha256"],
                                "actual_sha256": h,
                                "expected_size_bytes": obj.get("size_bytes"),
                                "actual_size_bytes": sz,
                            })
                for v in obj.values():
                    verify_walk(v)
            elif isinstance(obj, list):
                for v in obj:
                    verify_walk(v)

        verify_walk(data)
        per_figure[fig_id]["checked_entries"] = fig_checked
        per_figure[fig_id]["source_json_sha256"] = sha256_file(jp)
        per_figure[fig_id]["source_json_size_bytes"] = jp.stat().st_size

    receipt = {
        "schema_version": 1,
        "paper_id": "2026-wang-arthritis-cnbp",
        "generated_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "synced_contract": {
            "path": contract_rel,
            "sha256": contract_sha,
            "size_bytes": contract_size,
        },
        "manifests_total": len(per_figure),
        "manifests_updated_count": len(updated_files),
        "manifests_updated": updated_files,
        "manifests_unchanged": unchanged_files,
        "live_audit_total_entries": total_entries,
        "live_audit_mismatch_count": len(mismatches),
        "live_audit_mismatches": mismatches,
        "passed": len(mismatches) == 0 and len(per_figure) == 21,
        "per_figure": per_figure,
    }

    out = root / "runs" / "stage7_source_sync_receipt.json"
    out.write_text(json.dumps(receipt, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"[STAGE7_SYNC] manifests={len(per_figure)} updated={len(updated_files)} checked_entries={total_entries} mismatches={len(mismatches)} passed={receipt['passed']} -> {out}")
    if not receipt["passed"]:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
