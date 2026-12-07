#!/usr/bin/env python3
"""
Deterministic, resume-safe public dataset downloader for Sun et al., IJBM 2025 (2025-sun-hcc-cacnb1).
Runs on big-ram compute workspace; downloads only public, non-gated open-access mirrors verified in Stage 1-3.
"""
import argparse
import concurrent.futures
import hashlib
import json
import os
import re
import sys
import time
import urllib.parse
from pathlib import Path

import requests


SESSION = requests.Session()
SESSION.headers.update({"User-Agent": "Research-Wiki-PaperReplication/1.0"})


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def download_url(url: str, dest: Path, min_bytes: int = 100, retries: int = 3) -> dict:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() and dest.stat().st_size >= min_bytes:
        return {
            "url": url,
            "path": str(dest),
            "status": "cached",
            "bytes": dest.stat().st_size,
            "sha256": sha256_file(dest),
        }
    last_err = None
    for attempt in range(1, retries + 1):
        tmp = dest.with_suffix(dest.suffix + ".part")
        try:
            with SESSION.get(url, stream=True, timeout=(20, 300), allow_redirects=True) as r:
                r.raise_for_status()
                with tmp.open("wb") as f:
                    for chunk in r.iter_content(chunk_size=1 << 18):
                        if chunk:
                            f.write(chunk)
            if tmp.stat().st_size < min_bytes:
                raise RuntimeError(f"Downloaded file too small: {tmp.stat().st_size} bytes")
            os.replace(tmp, dest)
            return {
                "url": url,
                "path": str(dest),
                "status": "downloaded",
                "bytes": dest.stat().st_size,
                "sha256": sha256_file(dest),
            }
        except Exception as exc:
            last_err = str(exc)
            if tmp.exists():
                try:
                    tmp.unlink()
                except OSError:
                    pass
            time.sleep(min(5 * attempt, 15))
    return {"url": url, "path": str(dest), "status": "failed", "error": last_err}


def list_geo_suppl_files(gse: str) -> list[tuple[str, str]]:
    prefix = gse[:-3] + "nnn"
    base = "/".join(["https://ftp.ncbi.nlm.nih.gov/geo/series", prefix, gse, "suppl"]) + "/"
    r = SESSION.get(base, timeout=30)
    if r.status_code != 200:
        return []
    names = sorted(set(re.findall(r'href="([^"?/#][^"]*)"', r.text)))
    return [(n, base + n) for n in names if not n.startswith(("Parent", "http", "ftp", "mailto", ".")) and "/" not in n and ":" not in n and n != "filelist.txt"]


def list_geo_matrix_files(gse: str) -> list[tuple[str, str]]:
    prefix = gse[:-3] + "nnn"
    base = "/".join(["https://ftp.ncbi.nlm.nih.gov/geo/series", prefix, gse, "matrix"]) + "/"
    r = SESSION.get(base, timeout=30)
    if r.status_code != 200:
        return []
    names = sorted(set(re.findall(r'href="([^"?/][^"]*\.txt\.gz)"', r.text)))
    return [(n, base + n) for n in names]


def fetch_cbioportal_mutations(study_id: str, profile_id: str, dest: Path) -> dict:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() and dest.stat().st_size > 1000:
        return {"study": study_id, "path": str(dest), "status": "cached", "bytes": dest.stat().st_size}
    # Fetch sample list and all mutations for CTNNB1/RB1/TP53 + top HCC genes OR all mutations in study
    # First get all samples in study
    rs = SESSION.get("/".join(["https://www.cbioportal.org/api/studies", study_id, "samples"]), timeout=60)
    rs.raise_for_status()
    samples = rs.json()
    sample_ids = [s["sampleId"] for s in samples]
    sample_file = dest.with_name(f"{study_id}_samples.json")
    sample_file.write_text(json.dumps(samples), encoding="utf-8")

    # Fetch mutations in chunks of 200 samples
    all_muts = []
    for i in range(0, len(sample_ids), 200):
        chunk = sample_ids[i : i + 200]
        rm = SESSION.post(
            f"https://www.cbioportal.org/api/molecular-profiles/{profile_id}/mutations/fetch?projection=DETAILED",
            json={"sampleIds": chunk},
            timeout=120,
        )
        rm.raise_for_status()
        all_muts.extend(rm.json())
    dest.write_text(json.dumps(all_muts), encoding="utf-8")
    return {
        "study": study_id,
        "profile": profile_id,
        "n_samples": len(sample_ids),
        "n_mutations": len(all_muts),
        "path": str(dest),
        "status": "downloaded",
        "bytes": dest.stat().st_size,
    }


def fetch_emexp3291(raw_dir: Path) -> list[dict]:
    out = []
    r = SESSION.get("https://www.ebi.ac.uk/biostudies/api/v1/studies/E-MEXP-3291", timeout=30)
    r.raise_for_status()
    meta = r.json()
    d = raw_dir / "E-MEXP-3291"
    d.mkdir(parents=True, exist_ok=True)
    (d / "study.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")
    # Fetch file list from BioStudies Files endpoint
    rf = SESSION.get("https://www.ebi.ac.uk/biostudies/api/v1/studies/E-MEXP-3291/info", timeout=30)
    info = rf.json() if rf.status_code == 200 else {}
    ftp_link = info.get("ftpLink", "")
    # E-MEXP-3291 processed + sdrf files on EBI HTTPS mirror
    base_https = ftp_link.replace("ftp://", "https://") if ftp_link else "https://ftp.ebi.ac.uk/biostudies/fire/E-MEXP-/291/E-MEXP-3291/Files"
    if not base_https.rstrip("/").endswith("Files"):
        base_https = "/".join([base_https.rstrip("/"), "Files"])
    # Get file listing from BioStudies files table API
    rlist = SESSION.get("https://www.ebi.ac.uk/biostudies/files/E-MEXP-3291/E-MEXP-3291.sdrf.txt", timeout=30)
    if rlist.status_code == 200:
        (d / "E-MEXP-3291.sdrf.txt").write_bytes(rlist.content)
        out.append({"file": "E-MEXP-3291.sdrf.txt", "status": "downloaded", "bytes": len(rlist.content)})
    # Also try processed zip or raw zip via biostudies files endpoint
    rfiles = SESSION.get("https://www.ebi.ac.uk/biostudies/api/v1/studies/E-MEXP-3291/files", timeout=30)
    if rfiles.status_code == 200:
        flist = rfiles.json()
        (d / "files.json").write_text(json.dumps(flist, indent=2), encoding="utf-8")
        for item in flist if isinstance(flist, list) else flist.get("data", []):
            fname = item.get("name") or item.get("path") or ""
            if any(k in fname.lower() for k in ["processed", "sdrf", "idf", "raw"]):
                u = f"https://www.ebi.ac.uk/biostudies/files/E-MEXP-3291/{urllib.parse.quote(fname)}"
                out.append(download_url(u, d / Path(fname).name))
    return out


def fetch_gdc_lihc_maf(raw_dir: Path) -> dict:
    """Fetch open-access TCGA-LIHC masked somatic mutation MAF files from GDC API."""
    d = raw_dir / "TCGA-LIHC"
    d.mkdir(parents=True, exist_ok=True)
    dest = d / "TCGA-LIHC.gdc_masked_somatic.maf.gz"
    if dest.exists() and dest.stat().st_size > 10000:
        return {"source": "GDC_LIHC_MAF", "path": str(dest), "status": "cached", "bytes": dest.stat().st_size}
    # Query GDC for TCGA-LIHC open-access Aliqout Ensemble Somatic Variant Merging and Masking MAFs or use Xena MC3
    # Actually Xena pancanatlas mc3.v0.2.8.PUBLIC.xena.gz is one single file (~200MB) OR GDC MuTect2 open MAF!
    # Also download Xena GDC TCGA-LIHC somatic mutation (somaticmutation_snv.tsv.gz) — fast and single-file!
    for url in [
        "https://gdc-hub.s3.us-east-1.amazonaws.com/download/TCGA-LIHC.somaticmutation_wxs.tsv.gz",
        "https://tcga-xena-hub.s3.us-east-1.amazonaws.com/download/mc3/LIHC_mc3.txt.gz",
        "https://tcga-xena-hub.s3.us-east-1.amazonaws.com/download/TCGA.LIHC.sampleMap%2Fmutation_broad.gz",
    ]:
        res = download_url(url, dest, min_bytes=5000, retries=2)
        if res["status"] in ("downloaded", "cached"):
            return res
    return {"source": "GDC_LIHC_MAF", "status": "fallback_to_cbioportal_or_mc3"}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--raw-dir", required=True)
    ap.add_argument("--manifest", required=True)
    ap.add_argument("--group", default="all", choices=["all", "priority_tcga_ctrp", "nafld", "scrna", "hcc_wes", "pancan"])
    args = ap.parse_args()

    raw_dir = Path(args.raw_dir)
    raw_dir.mkdir(parents=True, exist_ok=True)
    manifest = {"started_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), "group": args.group, "items": []}

    tasks = []

    if args.group in ("all", "priority_tcga_ctrp", "hcc_wes"):
        # Priority: TCGA-LIHC expression, survival, clinical, methylation, GISTIC, Thorsson, HCCDB18 LIRI-JP, CTRP2 OSF
        tcga_dir = raw_dir / "TCGA-LIHC"
        tasks.extend([
            ("https://tcga.xenahubs.net/download/TCGA.LIHC.sampleMap/HiSeqV2.gz", tcga_dir / "TCGA.LIHC.HiSeqV2.gz"),
            ("https://tcga.xenahubs.net/download/TCGA.LIHC.sampleMap/LIHC_clinicalMatrix", tcga_dir / "TCGA.LIHC.clinicalMatrix.tsv"),
            ("https://tcga.xenahubs.net/download/TCGA.LIHC.sampleMap/Gistic2_CopyNumber_Gistic2_all_thresholded.by_genes.gz", tcga_dir / "TCGA.LIHC.Gistic2_thresholded.gz"),
            ("https://tcga.xenahubs.net/download/TCGA.LIHC.sampleMap/Gistic2_CopyNumber_Gistic2_all_data_by_genes.gz", tcga_dir / "TCGA.LIHC.Gistic2_all_data.gz"),
            ("https://tcga.xenahubs.net/download/TCGA.LIHC.sampleMap/SNP6_nocnv_genomicSegment.gz", tcga_dir / "TCGA.LIHC.SNP6_nocnv_segment.gz"),
            ("https://tcga.xenahubs.net/download/TCGA.LIHC.sampleMap/HumanMethylation450.gz", tcga_dir / "TCGA.LIHC.HumanMethylation450.gz"),
            ("https://pancanatlas.xenahubs.net/download/probeMap/illuminaMethyl450_hg19_GPL16304_TCGAlegacy", tcga_dir / "illuminaMethyl450_probeMap.tsv"),
            ("https://gdc.xenahubs.net/download/TCGA-LIHC.star_tpm.tsv.gz", tcga_dir / "TCGA-LIHC.star_tpm.tsv.gz"),
            ("https://gdc.xenahubs.net/download/TCGA-LIHC.survival.tsv.gz", tcga_dir / "TCGA-LIHC.survival.tsv.gz"),
            ("https://pancanatlas.xenahubs.net/download/Survival_SupplementalTable_S1_20171025_xena_sp", tcga_dir / "PanCan_Survival_S1.tsv"),
            ("https://pancanatlas.xenahubs.net/download/TCGA.HRD_withSampleID.txt.gz", tcga_dir / "PanCan_HRD.txt.gz"),
            ("https://ars.els-cdn.com/content/image/1-s2.0-S1074761318301213-mmc2.xlsx", tcga_dir / "Thorsson_2018_ImmuneLandscape.xlsx"),
            # HCCDB18 (ICGC-LIRI-JP)
            ("http://lifeome.net/database/hccdb/download/HCCDB18_mRNA_level3.zip", raw_dir / "LIRI-JP" / "HCCDB18_mRNA_level3.zip"),
            ("http://lifeome.net/database/hccdb/download/patient/HCCDB18.patient.zip", raw_dir / "LIRI-JP" / "HCCDB18.patient.zip"),
            ("http://lifeome.net/database/hccdb/download/sample/HCCDB18.sample.zip", raw_dir / "LIRI-JP" / "HCCDB18.sample.zip"),
            # OSF oncoPredict CTRP2 DataFiles.zip
            ("https://osf.io/download/temyk/", raw_dir / "CTRP2" / "DataFiles.zip"),
        ])

    if args.group in ("all", "pancan"):
        tasks.append((
            "https://pancanatlas.xenahubs.net/download/EB++AdjustPANCAN_IlluminaHiSeq_RNASeqV2.geneExp.xena.gz",
            raw_dir / "PanCan" / "EB++AdjustPANCAN_IlluminaHiSeq_RNASeqV2.geneExp.xena.gz",
        ))
        tasks.append((
            "https://pancanatlas.xenahubs.net/download/Survival_SupplementalTable_S1_20171025_xena_sp",
            raw_dir / "PanCan" / "Survival_SupplementalTable_S1_20171025_xena_sp.tsv",
        ))

    if args.group in ("all", "nafld", "hcc_wes"):
        geo_list = []
        if args.group in ("all", "nafld"):
            geo_list += ["GSE135251", "GSE162694", "GSE83452", "GSE59045", "GSE167523", "GSE48452", "GSE61260", "GSE49541", "GSE130970"]
        if args.group in ("all", "hcc_wes"):
            geo_list += ["GSE14520"]
        for gse in geo_list:
            gdir = raw_dir / "GEO" / gse
            for fname, url in list_geo_matrix_files(gse):
                tasks.append((url, gdir / fname))
            # For RNA-seq GEO datasets (GSE135251, GSE162694, GSE167523, GSE130970) and GSE14520 clinical supplement
            if gse in ("GSE135251", "GSE162694", "GSE167523", "GSE130970", "GSE14520"):
                for fname, url in list_geo_suppl_files(gse):
                    if not fname.endswith("_RAW.tar") or gse in ("GSE135251", "GSE167523"):
                        # Skip multi-GB CEL RAW.tar on microarray sets
                        if gse == "GSE14520" and fname.endswith("_RAW.tar"):
                            continue
                        tasks.append((url, gdir / "suppl" / fname))

    if args.group in ("all", "scrna"):
        # GSE136103: download ONLY Cirrhotic1 (GSM4041161, GSM4041162, GSM4041163) + Cirrhotic4 (GSM4041168) from GSM suppl!
        for gsm in ["GSM4041161", "GSM4041162", "GSM4041163", "GSM4041168"]:
            prefix = gsm[:-3] + "nnn"
            base = "/".join(["https://ftp.ncbi.nlm.nih.gov/geo/samples", prefix, gsm, "suppl"]) + "/"
            r = SESSION.get(base, timeout=30)
            if r.status_code == 200:
                names = sorted(set(re.findall(r'href="([^"?/][^"]*)"', r.text)))
                for fname in names:
                    if not fname.startswith("Parent"):
                        tasks.append((base + fname, raw_dir / "GSE136103" / gsm / fname))

    print(f"[download] Total queued file downloads ({args.group}): {len(tasks)}", flush=True)
    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as ex:
        futs = {ex.submit(download_url, u, p): (u, p) for u, p in tasks}
        for fut in concurrent.futures.as_completed(futs):
            res = fut.result()
            manifest["items"].append(res)
            print(f"[{res['status']}] {Path(res['path']).name} ({res.get('bytes', res.get('error'))})", flush=True)

    if args.group in ("all", "nafld"):
        try:
            manifest["emexp3291"] = fetch_emexp3291(raw_dir)
            print(f"[E-MEXP-3291] {len(manifest['emexp3291'])} files processed", flush=True)
        except Exception as exc:
            manifest["emexp3291"] = {"status": "failed", "error": str(exc)}

    if args.group in ("all", "priority_tcga_ctrp", "hcc_wes"):
        cbio_res = []
        for sid, pid in [
            ("hcc_mskimpact_2018", "hcc_mskimpact_2018_mutations"),
            ("hcc_inserm_fr_2015", "hcc_inserm_fr_2015_mutations"),
            ("lihc_tcga", "lihc_tcga_mutations"),
        ]:
            try:
                r = fetch_cbioportal_mutations(sid, pid, raw_dir / "WES" / f"{sid}_mutations.json")
                cbio_res.append(r)
                print(f"[cBioPortal {r['status']}] {sid}: {r.get('n_mutations', r.get('bytes'))}", flush=True)
            except Exception as exc:
                cbio_res.append({"study": sid, "status": "failed", "error": str(exc)})
        manifest["cbioportal_wes"] = cbio_res
        manifest["gdc_lihc_maf"] = fetch_gdc_lihc_maf(raw_dir)

    manifest["finished_at"] = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
    mpath = Path(args.manifest)
    mpath.parent.mkdir(parents=True, exist_ok=True)
    mpath.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    n_fail = sum(1 for x in manifest["items"] if x.get("status") == "failed")
    print(f"[download] DONE. total={len(manifest['items'])}, failed={n_fail}, manifest={mpath}", flush=True)


if __name__ == "__main__":
    main()
