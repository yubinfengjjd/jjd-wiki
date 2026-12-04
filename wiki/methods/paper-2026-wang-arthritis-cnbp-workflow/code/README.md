# 本机复现工程源码目录 (`src/`)

- `00_sample_data.R / .py`：小规模数据抽样脚本（固定 `seed = 42`）
- `01_<step_slug>.R / .py`：按编号排序的分步生信分析脚本（严禁无编号散落调试文件）
- `panels/<fig>/<fig>_<P>.R / .py`：逐 Panel 独立原子脚本（输出精确物理尺寸真矢量 PDF + PNG）
- `figures/panel_spec.yaml` & `figures/theme_tokens.R`：物理尺寸/画风设计令牌与共享主题
- `figures/compose_<fig>.py`（或 `figures/<fig>.R`）：整图无损矢量薄拼版器
- `runtime.json`：本机最小运行依赖声明
