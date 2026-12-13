---
type: source
id: figureya
title: FigureYa 生物医学可视化开源仓库（FigureYa162boxViolin 单目录摘录）
url: https://github.com/ying-ge/FigureYa
commit: 8d7a02c7d00467c45471139b63620571afebbeba
license: CC-BY-NC-SA-4.0
license_notice: 上游仓库 ying-ge/FigureYa 采用 CC-BY-NC-SA-4.0（署名-非商业性使用-相同方式共享 4.0 国际许可，根
  LICENSE blob cbe5ad1670406e4402217edfb82d2c56af7e8631）：仅限非商业学术研究与个人学习，保留原作者 Xiaofan
  Lu（审校 Ying Ge, Junyi Shen）署名与引用，派生修改须按相同方式共享；本次仅单目录参考 FigureYa162boxViolin，禁止整库抓取或自动执行上游装包脚本。
cite:
- 'Xiaofan Lu, et al. (2025). FigureYa: A Standardized Visualization Framework for
  Enhancing Biomedical Data Interpretation and Research Efficiency. iMetaMed, 1: e70005.
  https://doi.org/10.1002/imm3.70005'
adapter: figureya
trusted: false
snapshot: figureya
tags:
- experimental-statistics
keywords:
- FigureYa
- FigureYa162boxViolin
- ggplot2
- violin
- boxplot
- jitter
- CC-BY-NC-SA-4.0
summary: 上游开源仓库 ying-ge/FigureYa 在固定提交 8d7a02c7d004 的最小来源登记；本次仅单目录按需核验 FigureYa162boxViolin 的原生 ggplot2 凹口箱线+小提琴+黑框抖动散点绘图代码、双组金蓝/多组原配色、classic 轴、两份 PDF 与两份示例 CSV，未整库抓取且未执行上游装包脚本。
---
# FigureYa 生物医学可视化开源仓库（FigureYa162boxViolin 单目录摘录）

<!-- facts:start -->
- 上游：https://github.com/ying-ge/FigureYa · commit `8d7a02c7d004`
- 许可证：CC-BY-NC-SA-4.0；白名单：否（获取前先问作者）
- 适配器：figureya；快照：`<sources_root>/figureya`（不进 Wiki）
- L0 目录：0 项（`sources/figureya/items.jsonl`）；自动领域分布：
- L1 配方：0 个
<!-- facts:end -->

## 这是什么

`ying-ge/FigureYa` 为生物医学数据可视化开源模块仓库。本次按最小来源登记原则，**仅经 GitHub API 单目录核验** `FigureYa162boxViolin`（目标路径 `https://github.com/ying-ge/FigureYa/tree/main/FigureYa162boxViolin`，固定提交 `8d7a02c7d00467c45471139b63620571afebbeba`，提交时间 `2026-09-24T07:17:43Z`），**未执行整库克隆/稀疏扫描，亦未运行 `install_dependencies.R`**。

核验的上游单目录关键文件与摘要（保留权属与字节溯源）：

| 文件 | 大小 | Git Blob SHA-1 | SHA-256 | 实际表头 / 用途核验 |
|---|---|---|---|---|
| `LICENSE` | 20,849 B | `cbe5ad1670406e4402217edfb82d2c56af7e8631` | `1349a4b6148492b44f629e64eed676612e234fe9a839e4f3b277c1482c8849f1` | CC-BY-NC-SA-4.0 全文 |
| `FigureYa162boxViolin/FigureYa162boxViolin.Rmd` | 7,691 B | `b7dc4adfcbb1859788791a856d66566864546f1f` | `1f6f3e39c8ee2916b30a0fd94e1e14e0a9e4f670cd74f34f9083071fd0d18d3d` | 上游作者 Xiaofan Lu；审校 Ying Ge, Junyi Shen；原生 `ggplot2` 全小提琴 + 凹口箱线 + 黑框抖动散点 + classic 轴与两组/四组配色 |
| `FigureYa162boxViolin/easy_input.csv` | 7,816 B | `97863bb13569fc5a3ec7f64fad74dd087a74d840` | `fe74ec3212a3bf4ae2e5793f18807faaf2c7b0faf99ea83fa6698006f6be67a2` | 实际表头 `est.ic50,DNAmAge`（252 行：`DNAmAge-ACC` n=148，`DNAmAge-DCC` n=104；上游 Wilcoxon `p=0.00119680284150167` → `P = 0.001`；注：Rmd 说明文字误称首列为 DNAmAge，实测首列为 `est.ic50`、次列为 `DNAmAge`） |
| `FigureYa162boxViolin/easy_input_multi.csv` | 5,423 B | `60ae39403c372a99b21ceaa45f0c2eb1da2fbeb4` | `878284a8bffb13228463cdb119af5bb53c834008a7d745c27908f823dbf6621a` | 实际表头 `Enrichscore,TGFBcluster`（193 行：`Blue-TGFB` n=19，`Grey-TGFB` n=59，`Pink-TGFB` n=87，`Red-TGFB` n=28；Kruskal-Wallis `p=0.000192381945287666` → `0.00019`） |
| `FigureYa162boxViolin/boxViolin.pdf` | 31,562 B | `53ef69be1c8e4caa71706716d7700a8c30e88eb5` | `dd66b88e92ac1bf9a717105855a4f4b58b28a0508fa216757eb1721eb12f6cb2` | 上游 2 组输出矢量参考图（`4.5 × 4.0 in`） |
| `FigureYa162boxViolin/boxViolin_multipleGroups.pdf` | 38,599 B | `7cc3b27f39f7ded3248facd127d33a525b1652f5` | `18e81ed3e316aeadaf877443ae16290efd701fc11d49707246f4c37414d65d23` | 上游 4 组输出矢量参考图（`6.0 × 6.0 in`） |

## 怎么用

- 当前 `trusted: false`，禁止未经作者同意对该来源执行整库 `source fetch`、`source scan` 或批量 `promote`。
- 本来源当前唯一适配的独立可调用单图模板为 [[templates/notched-box-violin-jitter|凹口箱线小提琴与黑框抖动散点对比图]]，直接复用原绘图代码并完成统计与绘制分离。调用示例见模板页 `rwiki render` / `rwiki use` 说明。

## 许可与引用

- **许可证与限制**：仓库根目录 `LICENSE` 声明采用 **Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International (`CC-BY-NC-SA-4.0`)**。
  - **署名（BY）**：须保留原作者 **Xiaofan Lu**（审校 **Ying Ge, Junyi Shen**）及仓库 `ying-ge/FigureYa`（`FigureYa162boxViolin`）署名。
  - **非商业限制（NC）**：仅限非商业学术研究与个人学习使用，禁止商业用途；保存入 Git 不改变或放宽原许可条款。
  - **相同方式共享（SA）**：基于该目录适配的派生模板 [[templates/notched-box-violin-jitter]] 延续 `CC-BY-NC-SA-4.0` 许可，并明确列出相对上游的改动说明（完整保留全小提琴+凹口箱线+黑框抖动散点+classic 轴与原配色，固定抖动种子，剥离内联 `wilcox.test`/`kruskal.test`/`ggpubr::stat_compare_means` 与 `install_dependencies.R`，改为读取可选预计算 `slice-group-stats.csv`）。
- **学术引用**：
  - Xiaofan Lu, et al. (2025). *FigureYa: A Standardized Visualization Framework for Enhancing Biomedical Data Interpretation and Research Efficiency*. iMetaMed, 1: e70005. https://doi.org/10.1002/imm3.70005
- **原图出处与数据权属说明**：
  - `FigureYa162boxViolin.Rmd` 说明两组原图样式参考 *Clinical Epigenetics* (2020) DOI `10.1186/s13148-020-0822-y` Fig. 1c–e（原文称 `DNAmAge-DEC`，示例表 `easy_input.csv` 分组标签写作 `DNAmAge-DCC`，数值列 `est.ic50` 未在表头声明对数底数或物理浓度单位，换数据使用时须按实际量纲填写 `ylab`/`unit`）。
  - `easy_input.csv` 与 `easy_input_multi.csv` 随仓库在 `CC-BY-NC-SA-4.0` 下公开分发，无患者身份标识，仅作模板软件回放与格式演示示例。

## 知识关联检查

2026-12-13：本来源仅登记 `FigureYa162boxViolin` 单目录并服务唯一派生模板 [[templates/notched-box-violin-jitter|凹口箱线小提琴与黑框抖动散点对比图]]；已核对现有来源 [[sources/ks-wechat]] 无重叠，已按规则排除整库扫描与历史 L1 `recipes/` 建页。

<!-- user:start -->
<!-- user:end -->
