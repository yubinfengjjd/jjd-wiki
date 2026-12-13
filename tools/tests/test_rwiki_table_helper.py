"""Contracts for the portable R table helper shared by opt-in templates."""
import json
import os
import shutil
import subprocess
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
HELPER = ROOT / "wiki/templates/_shared/rwiki_table.R"
DRIVER = ROOT / "tools/tests/fixtures/check_rwiki_table.R"
DOC = ROOT / "docs/template-authoring.md"


def find_rscript():
    candidates = []
    if os.environ.get("RWIKI_RSCRIPT"):
        candidates.append(Path(os.environ["RWIKI_RSCRIPT"]))
    found = shutil.which("Rscript")
    if found:
        candidates.append(Path(found))
    candidates.append(Path(r"D:\R-4.5.0\bin\Rscript.exe"))
    return next((path for path in candidates if path.is_file()), None)


def valid_dev_root(path):
    return path and (
        (path / "skills/research-wiki/wiki.py").is_file()
        or (path / "staged/research-wiki/wiki.py").is_file()
    )


def find_dev_root():
    candidates = []
    if os.environ.get("RWIKI_DEV_ROOT"):
        candidates.append(Path(os.environ["RWIKI_DEV_ROOT"]))
    candidates.extend([
        ROOT / "开发",
        ROOT.parent / "jjd-wiki-dev",
        Path(r"E:\research-wiki\开发"),
    ])
    return next((path for path in candidates if valid_dev_root(path)), None)


def test_shared_helper_has_discoverable_docs():
    assert HELPER.is_file()
    assert DOC.is_file()
    text = DOC.read_text(encoding="utf-8")
    assert 'source(file.path(tpl_root, "code", "rwiki_table.R"))' in text
    assert "code/rwiki_table.R" in text
    assert "rwiki use" in text


@pytest.mark.local
def test_rwiki_table_helper_contracts_with_r():
    assert HELPER.is_file()
    assert DRIVER.is_file()
    rscript = find_rscript()
    if rscript is None:
        pytest.skip("Rscript is not available on this machine")
    result = subprocess.run(
        [str(rscript), str(DRIVER), str(HELPER)],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=30,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert "OK rwiki_table helper contracts" in result.stdout


def write_fixture_template(wiki):
    template = wiki / "templates" / "i376-portable-fixture"
    code = template / "code"
    example = template / "example"
    code.mkdir(parents=True)
    example.mkdir(parents=True)
    (wiki / "templates" / "i376-portable-fixture.md").write_text(
        "---\n"
        "id: i376-portable-fixture\n"
        "title: 便携校验夹具\n"
        "type: template\n"
        "status: draft\n"
        "license: MIT\n"
        "language: r\n"
        "---\n\n"
        "## 适用\n\n"
        "仅用于便携副本测试。\n",
        encoding="utf-8",
        newline="\n",
    )
    spec = {
        "entry": "code/render.R",
        "language": "r",
        "tables": {
            "main": {
                "filename": "main.csv",
                "description": "对称配对便携性夹具表",
                "required": True,
                "columns": {
                    "id": {"type": "str", "required": True},
                    "row": {"type": "str", "required": True},
                    "column": {"type": "str", "required": True},
                    "prob": {"type": "float", "required": True},
                    "ord": {"type": "int", "required": True},
                    "value": {"type": "float", "required": True},
                },
            }
        },
        "style": {},
    }
    (template / "spec.json").write_text(
        json.dumps(spec, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n"
    )
    (template / "runtime.json").write_text("{}\n", encoding="utf-8", newline="\n")
    shutil.copy2(HELPER, code / "rwiki_table.R")
    (code / "render.R").write_text(
        "parse_cli <- function() {\n"
        "  args <- commandArgs(trailingOnly = TRUE)\n"
        "  res <- list(data = NULL, out = NULL)\n"
        "  i <- 1L\n"
        "  while (i <= length(args)) {\n"
        "    k <- args[[i]]\n"
        "    if (k == \"--data\" && i < length(args)) { res$data <- args[[i + 1L]]; i <- i + 2L; next }\n"
        "    if (k == \"--out\" && i < length(args)) { res$out <- args[[i + 1L]]; i <- i + 2L; next }\n"
        "    i <- i + 1L\n"
        "  }\n"
        "  stopifnot(!is.null(res$data), !is.null(res$out))\n"
        "  res\n"
        "}\n\n"
        "cli <- parse_cli()\n"
        "script_arg <- grep(\"^--file=\", commandArgs(FALSE), value = TRUE)\n"
        "stopifnot(length(script_arg) == 1L)\n"
        "script_path <- normalizePath(sub(\"^--file=\", \"\", script_arg[[1L]]), mustWork = FALSE)\n"
        "tpl_root <- dirname(dirname(script_path))\n"
        "source(file.path(tpl_root, \"code\", \"rwiki_table.R\"))\n\n"
        "df <- rwiki_read_table(\n"
        "  file.path(cli$data, \"main.csv\"),\n"
        "  required_cols = c(\"id\", \"row\", \"column\", \"prob\", \"ord\", \"value\"),\n"
        "  char_cols = c(\"id\", \"row\", \"column\")\n"
        ")\n"
        "rwiki_check_prob(df$prob, \"prob\")\n"
        "rwiki_check_int_order(df$ord, \"ord\", unique = TRUE)\n"
        "rwiki_check_finite_range(df$value, \"value\", min = -10, max = 10)\n"
        "rwiki_check_symmetric_pairs(df, \"row\", \"column\", \"value\")\n"
        "dir.create(cli$out, recursive = TRUE, showWarnings = FALSE)\n"
        "writeLines(c(\"ok\", paste(sort(unique(df$id)), collapse = \",\")),\n"
        "           file.path(cli$out, \"result.txt\"), useBytes = TRUE)\n",
        encoding="utf-8",
        newline="\n",
    )
    (example / "main.csv").write_text(
        "id,row,column,prob,ord,value\n"
        "01,A,A,0.5,1,1\n"
        "1,A,B,0.2,2,2\n"
        "02,B,A,0.2,3,2\n"
        "03,B,B,0.8,4,3\n",
        encoding="utf-8",
        newline="\n",
    )


@pytest.mark.local
def test_exported_copy_is_portable_after_moving_and_clearing_wiki_env(tmp_path):
    rscript = find_rscript()
    dev_root = find_dev_root()
    if rscript is None:
        pytest.skip("Rscript is not available on this machine")
    shell = shutil.which("bash") or shutil.which("sh")
    if dev_root is None or (shell is None and shutil.which("powershell.exe") is None):
        pytest.skip("the local rwiki development checkout and a CLI shell are required")

    wiki = tmp_path / "fixture-wiki"
    write_fixture_template(wiki)
    project = tmp_path / "project"
    project.mkdir()
    environment = {key: value for key, value in os.environ.items() if not key.startswith("RWIKI")}
    environment["RWIKI_DEV_ROOT"] = str(dev_root)
    use_arguments = [
        "--wiki-root", str(wiki), "use", "i376-portable-fixture",
        "--project", str(project), "--name", "portable-copy",
    ]
    if shell is not None:
        use_command = [shell, str(ROOT / "tools/bin/rwiki").replace("\\", "/"), *use_arguments]
    else:
        use_command = [
            "powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass",
            "-File", str(ROOT / "tools/machine-paths.ps1"), *use_arguments,
        ]
    use_result = subprocess.run(
        use_command,
        env=environment,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=90,
    )
    assert use_result.returncode == 0, use_result.stdout + use_result.stderr

    copied = project / "wiki-use" / "portable-copy"
    assert (copied / "code/rwiki_table.R").read_bytes() == HELPER.read_bytes()
    moved_home = tmp_path / "moved-away"
    moved_home.mkdir()
    moved = moved_home / "portable-copy"
    shutil.move(str(copied), str(moved))

    executable_text = "\n".join(
        (moved / relative).read_text(encoding="utf-8", errors="replace")
        for relative in ("code/render.R", "code/rwiki_table.R")
    )
    metadata_text = "\n".join(
        (moved / relative).read_text(encoding="utf-8", errors="replace")
        for relative in ("rwiki-origin.json", "RWIKI-USE.md")
    )
    original_paths = (ROOT, wiki, project)
    original_spellings = {
        spelling
        for path in original_paths
        for spelling in (str(path), str(path).replace("\\", "/"))
    }
    root_spellings = {str(ROOT), str(ROOT).replace("\\", "/")}
    assert all(spelling not in executable_text for spelling in original_spellings)
    assert all(spelling not in metadata_text for spelling in root_spellings)

    clean_environment = {key: value for key, value in os.environ.items() if not key.startswith("RWIKI")}
    outside_cwd = tmp_path / "outside-cwd"
    outside_cwd.mkdir()
    positive = subprocess.run(
        [str(rscript), str(moved / "code/render.R"),
         "--data", str(moved / "example"), "--out", str(moved / "out")],
        cwd=outside_cwd,
        env=clean_environment,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=30,
    )
    assert positive.returncode == 0, positive.stdout + positive.stderr
    result_lines = (moved / "out/result.txt").read_text(encoding="utf-8").splitlines()
    ids = result_lines[1].split(",")
    assert result_lines[0] == "ok"
    assert len(ids) == len(set(ids)) == 4
    assert {"01", "1"}.issubset(set(ids))
    assert all(spelling not in positive.stdout + positive.stderr for spelling in original_spellings)

    conflict_data = tmp_path / "conflict-data"
    conflict_data.mkdir()
    (conflict_data / "main.csv").write_text(
        "id,row,column,prob,ord,value\n"
        "01,A,A,0.5,1,1\n"
        "1,A,B,0.2,2,2\n"
        "02,B,A,0.2,3,9\n"
        "03,B,B,0.8,4,3\n",
        encoding="utf-8",
        newline="\n",
    )
    conflict = subprocess.run(
        [str(rscript), str(moved / "code/render.R"),
         "--data", str(conflict_data), "--out", str(moved / "conflict-out")],
        cwd=outside_cwd,
        env=clean_environment,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=30,
    )
    assert conflict.returncode != 0
    assert "reverse pair conflict" in conflict.stdout + conflict.stderr
