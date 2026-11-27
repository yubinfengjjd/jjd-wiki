# 本机复现工程源码目录 (`src/`)

- `00_cohort_reconciliation.py`：Bulk 队列样本分母对账与预 ComBat 清洗矩阵构建（固定 `seed = 42`）
- `01_*`–`09_*`（及 `04b_epithelial_infercnvpy.py`）：按编号排序的分步生信分析脚本（严禁无编号散落调试文件）
- `figures/figXX.R`、`figures/sfigXX.R`、`figures/theme_npj_po.R`：主图与附图 1:1 复刻脚本与共享主题
- `runtime.json`：最小运行依赖与平替声明

## 环境变量与可复现性说明

- **工作区根目录**：全部脚本默认自动解析 `src/` 的上级目录作为论文工作区根，可通过环境变量 `PAPER_ROOT` 显式覆盖。
- **R / Python 路径注入**：通过 `R_LIBS_USER` 或 `RWIKI_R_LIBS` 注入外部 R 库目录，通过 `RWIKI_PYTHON` 指定含 `infercnvpy` 的 `bio-python` 解释器（`04_epithelial_infercnv_trajectory.R` 会自动过滤微软商店 `WindowsApps` 空壳并校验 `import infercnvpy`），源码内零本机绝对路径。
  - **正式复跑启动示例（PowerShell）**：
    ```powershell
    $env:PAPER_ROOT   = (Get-Location).Path
    $env:RWIKI_R_LIBS = "<r_lib_figureya>;<r_lib_scp>"
    $env:RWIKI_PYTHON = "<bio_python_exe>"
    Rscript src/04_epithelial_infercnv_trajectory.R
    ```
- **Step 09 精确复现区域设置**：`09_ml_111_combinations.R` 的精确复现（独立复算误差 `6.66e-16`）依赖 Windows 简体中文字符排序规则 `LC_COLLATE=Chinese (Simplified)_China.utf8`（影响候选基因符号排序）。
