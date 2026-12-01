"""
Serial single-process panel renderer + lossless PyMuPDF compositor for 16 GB RAM discipline.
Usage: python run_fig.py fig01 [fig03 ...]
"""
import os, sys, time, subprocess, shutil, yaml

PAPER_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
# Paths are resolved relative to PAPER_ROOT (<env_root>/sources/papers/<paper_id>) unless overridden by env vars.
ENV_ROOT = os.path.abspath(os.path.join(PAPER_ROOT, "..", "..", ".."))
RSCRIPT = os.environ.get("RSCRIPT") or shutil.which("Rscript") or "Rscript"
PYEXE = sys.executable

env = os.environ.copy()
env["PAPER_ROOT"] = PAPER_ROOT
env["RWIKI_ROOT"] = os.environ.get("RWIKI_ROOT") or os.path.abspath(os.path.join(ENV_ROOT, "..", "research-wiki"))
env["RWIKI_R_LIBS"] = os.environ.get("RWIKI_R_LIBS") or ";".join([
    os.path.join(ENV_ROOT, "R-lib", "figureya").replace("\\", "/"),
    os.path.join(ENV_ROOT, "R-lib-scp", "4.5").replace("\\", "/"),
])
env["R_LIBS_USER"] = env["RWIKI_R_LIBS"]
for k in ("OPENBLAS_NUM_THREADS", "OMP_NUM_THREADS", "MKL_NUM_THREADS", "NUMEXPR_NUM_THREADS"):
    env[k] = "1"

with open(os.path.join(PAPER_ROOT, "src", "figures", "panel_spec.yaml"), "r", encoding="utf-8") as f:
    spec = yaml.safe_load(f)

def run_one_fig(fig_id):
    fcfg = spec["figures"][fig_id]
    print(f"========== RENDERING {fig_id} ({len(fcfg['panels'])} panels) ==========")
    for pid, pcfg in fcfg["panels"].items():
        script_path = os.path.join(PAPER_ROOT, pcfg["script"])
        t0 = time.time()
        cmd = [RSCRIPT, script_path] if script_path.endswith(".R") else [PYEXE, "-X", "utf8", script_path]
        p = subprocess.run(cmd, env=env, capture_output=True, text=True, encoding="utf-8", errors="replace")
        dt = time.time() - t0
        if p.returncode != 0:
            print(f"[FAIL] {fig_id}_{pid} (rc={p.returncode}, {dt:.1f}s)")
            print("STDOUT:", p.stdout[-1500:])
            print("STDERR:", p.stderr[-1500:])
            sys.exit(p.returncode)
        print(f"[OK] {fig_id}_{pid} ({dt:.1f}s) {p.stdout.strip().splitlines()[-1] if p.stdout.strip() else ''}", flush=True)

    comp = os.path.join(PAPER_ROOT, "src", "figures", f"compose_{fig_id}.py")
    t0 = time.time()
    p = subprocess.run([PYEXE, "-X", "utf8", comp], env=env, capture_output=True, text=True, encoding="utf-8", errors="replace")
    dt = time.time() - t0
    if p.returncode != 0:
        print(f"[FAIL] compose_{fig_id} (rc={p.returncode})")
        print("STDOUT:", p.stdout[-1500:])
        print("STDERR:", p.stderr[-1500:])
        sys.exit(p.returncode)
    print(f"[COMPOSED] {fig_id} ({dt:.1f}s) {p.stdout.strip()}")

if __name__ == "__main__":
    for fid in sys.argv[1:]:
        run_one_fig(fid)
