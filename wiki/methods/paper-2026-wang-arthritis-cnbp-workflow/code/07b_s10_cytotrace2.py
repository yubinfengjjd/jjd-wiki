#!/usr/bin/env python3
"""
Item #133 Stage 5 Wave 2 — S10 Native Python cytotrace2-py (species='human')
on PB Myeloid and Synovium Myeloid exported expression matrices.
Zero hardcoded paths: uses WORK_ROOT env var or script parent directory.
"""
import os
from pathlib import Path
import pandas as pd
from cytotrace2_py.cytotrace2_py import cytotrace2

WORK_ROOT = Path(os.environ.get("WORK_ROOT", Path(__file__).resolve().parents[1]))
CT2_DIR = WORK_ROOT / "tmp" / "cytotrace2_in"
OUT_DIR = WORK_ROOT / "transfer_wave2"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def main():
    frames = []
    for tag in ["pb_mye", "syn_mye"]:
        exp_p = CT2_DIR / f"{tag}_exp.txt"
        ann_p = CT2_DIR / f"{tag}_anno.txt"
        if not exp_p.exists():
            print(f"[SKIP] {exp_p.name} not found")
            continue
        print(f"[CytoTRACE2] Running native cytotrace2-py on {tag}...")
        import inspect
        sig_params = set(inspect.signature(cytotrace2).parameters.keys())
        kw = {"input_path": str(exp_p), "species": "human", "seed": 14}
        if "batch_size" in sig_params:
            kw["batch_size"] = 2000
        if "smooth_batch_size" in sig_params:
            kw["smooth_batch_size"] = 1000
        if "max_cores" in sig_params:
            kw["max_cores"] = 4
        if "output_dir" in sig_params:
            kw["output_dir"] = str(CT2_DIR / f"out_{tag}")
        res = cytotrace2(**kw)
        res = res.reset_index().rename(columns={"index": "cell"})
        if ann_p.exists():
            ann = pd.read_csv(ann_p, sep="\t")
            res = res.merge(ann, on="cell", how="left")
        res["compartment"] = tag
        frames.append(res)
        print(f"  [CytoTRACE2 OK] {tag}: n={len(res)}, median_score={res['CytoTRACE2_Score'].median():.4f}")
    if frames:
        out_df = pd.concat(frames, ignore_index=True)
        out_df.to_csv(OUT_DIR / "s10_cytotrace2_scores.tsv", sep="\t", index=False)
        print(f"[S10 CytoTRACE2 DONE] Wrote s10_cytotrace2_scores.tsv ({len(out_df)} rows)")


if __name__ == "__main__":
    main()
