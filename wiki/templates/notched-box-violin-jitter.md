---
type: template
id: notched-box-violin-jitter
title: 凹口箱线小提琴与黑框抖动散点对比图
status: ready
layouts: []
sources:
- sources/figureya
panels: []
language: r
license: CC-BY-NC-SA-4.0
primary_method: set-intersection-and-group-stats
style_tier: default
craft_tier: gold
journal_style: Clinical Epigenetics / Classic
tags:
- experimental-statistics
chart_types:
- violin
- boxplot
keywords:
- violin
- boxplot
- notched-boxplot
- jitter
- box-violin
- ggplot2
- two-group
- multi-group
- classic-axis
summary: 直接复用 FigureYa162boxViolin 原生 ggplot2 组合层适配的单图模板：同图保留全小提琴（黑轮廓 0.8、填色 alpha
  0.4）、凹口箱线与中位线（notch=TRUE、alpha 0.7）、固定种子黑框抖动散点（shape=21）及可选分离式预计算 P 值文字/多组比较括号，兼容
  2 组金蓝与多组原配色，零内联统计检验并防旧统计沿用。
favorite: false
---
# 凹口箱线小提琴与黑框抖动散点对比图

> 本模板适配自固定版本的 FigureYa162boxViolin（Rmd blob `b7dc4adfcbb1859788791a856d66566864546f1f`），原作者 **Xiaofan Lu**，审校 **Ying Ge、Junyi Shen**，沿用署名－非商业－相同方式共享许可。适配保留全小提琴、凹口箱线及中位线、黑框抖动散点、classic 轴和原配色，固定抖动种子并移除绘图中的统计检验与安装器。R1 增加原始示例内容校验、换表时的统计选择规则、中性轴题与顶部文字留白。[固定版本的 FigureYa162boxViolin](https://github.com/ying-ge/FigureYa/tree/8d7a02c7d00467c45471139b63620571afebbeba/FigureYa162boxViolin) · [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/) · [Xiaofan Lu et al., iMetaMed, 2025;1:e70005](https://doi.org/10.1002/imm3.70005)

![[templates/notched-box-violin-jitter/preview.png]]

<!-- facts:start -->
- 来源：[[sources/figureya|FigureYa 生物医学可视化开源仓库（FigureYa162boxViolin 单目录摘录）]]
- 语言：r
- 许可证：CC-BY-NC-SA-4.0
- 标签：experimental-statistics
- 图型：[[chart-types/violin]] · [[chart-types/boxplot]]
- 输入接口：[[interfaces/group-continuous-values|单因素分组连续观测数值表]] · [[interfaces/slice-group-stats|切片与分面预计算统计注记表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/drug-sensitivity-repositioning|药物敏感性预测、CMap 重定位与靶点关联分析]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-12-13 核对逐样本药敏语义与模板接口契约，并已用两组 est.ic50 真实示例与同源预计算 Wilcoxon 统计通过回放；尚未执行方法→绘图端到端课题联调。
    - 依据：按分组比较逐样本预测药敏指标（如 pRRophetic/oncoPredict 预测 IC50/AUC，对应上游两组示例 est.ic50 × DNAmAge）时，可将逐样本值映射为 group-continuous-values 并可选附上游预计算 slice-group-stats，由本模板同图展示小提琴、凹口箱线、逐样本黑框散点与 P 值标注；模板不重算预测值或检验，不接受聚合摘要表 subgroup-effect-table。；前提：须导出逐样本原尺度预测药敏值（非聚合效应量摘要），在 style.ylab / style.unit 注明指标口径，不把体外细胞系回归预测等同于临床给药有效率。；适配：将逐样本预测表的分组列与单药物敏感性列经 rwiki render --bindings 映射为 (group, value)，可选附同源预计算 slice-group-stats.csv。
    - 关系证据：methods/drug-sensitivity-repositioning.md#输出；templates/notched-box-violin-jitter/spec.json；interfaces/group-continuous-values.md；interfaces/slice-group-stats.md；运行证据：无
  - [[methods/gene-set-scoring|基因集与通路签名打分]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-12-13 核对方法输出与模板接口契约，并已用上游多组富集得分真实 CSV + 同源预计算统计通过 bindings 回放测试；尚未执行完整方法→绘图课题联调。
    - 依据：单一通路/基因集在 2 组或多组中的逐观测富集得分分布（对应上游多组示例 Enrichscore × TGFBcluster）可同图展示小提琴密度、凹口箱线、黑框抖动观测与可选预计算多组比较括号及 Kruskal-Wallis 注记；模板不重算打分或检验。；前提：同一打分算法与尺度下的单指标逐观测分数；明确细胞级或样本级采样单位，不把细胞级检验当独立样本推断。；适配：从 pathway-score-table 筛选单一通路，经 rwiki render --bindings 映射为 group-continuous-values，可选附上游预计算 slice-group-stats.csv。
    - 关系证据：methods/gene-set-scoring.md#输出；templates/notched-box-violin-jitter/spec.json；interfaces/group-continuous-values.md；interfaces/slice-group-stats.md；运行证据：无
  - [[methods/set-intersection-and-group-stats|集合交集与通用组间统计分析]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-12-13 核对方法输出语义与接口及模板 spec.json 契约；模板已用真实两组/四组示例与同源预计算统计通过回放，尚未执行方法→绘图端到端课题联调。
    - 依据：本方法覆盖的 2 组或多组连续变量分布比较与非参检验（Wilcoxon / Kruskal-Wallis）可将逐观测值导出为 group-continuous-values、将上游检验结果导出为可选 slice-group-stats，由本模板同图展示全小提琴、凹口箱线、固定抖动散点与预计算 P 值/括号，不引入新统计。；前提：明确独立观测单位与原尺度量纲，各组具备非恒定观测（默认 n >= 3）；如附统计标注，slice-group-stats 必须由同一批观测在上游计算并携带匹配组名与样本量。；适配：经 rwiki render --bindings 将分组列与连续值列映射为 (group, value)，并将上游 Wilcoxon / Kruskal-Wallis 结果整理为可选 slice-group-stats.csv（无统计表时省略标注并披露）。
    - 关系证据：methods/set-intersection-and-group-stats.md#输出；templates/notched-box-violin-jitter/spec.json；interfaces/group-continuous-values.md；interfaces/slice-group-stats.md；运行证据：无
<!-- facts:end -->

## 适用

适用于单因素 **2 组或多组** 连续变量在同图内联合展示**概率密度（全小提琴）+ 稳健五数与置信凹口（凹口箱线与中位线）+ 原始逐点观测（黑框抖动点）+ 可选预计算统计标注**的经典发表风格对比图（如预测药物敏感性 `est.ic50`、基因集/通路富集得分 `Enrichscore`、临床或实验连续指标）：

- **保留上游视觉组合层**：
  - 全小提琴：`ggplot2::geom_violin(alpha = 0.4, linewidth = 0.8, color = "black")`
  - 凹口箱线与中位线：`ggplot2::geom_boxplot(notch = TRUE, outlier.shape = NA, linewidth = 0.8, alpha = 0.7, color = "black")`
  - 固定种子黑框抖动观测点：`ggplot2::geom_point(shape = 21, size = 2, position = position_jitterdodge(seed = 42), color = "black", alpha = 1)`
  - 经典开放双轴（`theme_classic`、`0.2 cm` 黑色刻度、负号真减号 `−`、无图例），双组默认金蓝 `["#EABF00", "#2874C5"]`（`4.5 × 4.0 in`）、3–4 组默认原多组四色 `["#5bc0eb", "#8693ab", "#FF7FBF", "#F2042C"]`（`6.0 × 6.0 in`），5–12 组顺延无重复区分色且绝不静默循环。
- **统计与绘制严格分离**：
  - 绘图脚本零内联统计检验；2 组顶部 P 值文本（如 `P = 0.001`）与多组成对比较括号 + 底部全局检验标注（如 `Kruskal-Wallis, p = 0.00019`）均严格读取可选 `slice-group-stats.csv`。
  - 只有原始示例观测和原始示例统计都通过文件内容校验，才自动标注。其他数据须显式选择同源统计表。组名和可选的 `n_a/n_b` 会与实绘观测核对，使用者负责确认显式选表的来源和检验口径。省略统计、样本量偏小或凹口越出箱体铰链时，在 `render-summary.json` 和 R 的 stderr 中说明。
- **诚实边界护栏**：显式 `group`/`value` 映射，支持自定义 `group_levels`、标题与单位配置；对缺失分组、非数值/非有限值、默认缺失值（`na_action="error"`）、极小样本（`n < 2` 强制阻断，默认 `min_group_n = 3`）、常量零方差组、未列出组及色板不足均如实报错，绝不静默丢组或伪造抖动。

## 不适用

- **单细胞超大样本量（如每组数千至数万细胞）**：逐点叠加黑框散点会严重过绘并掩盖分布，请改用无散点的 [[templates/borderless-violin-pointrange]]、[[templates/split-half-violin-pointrange]] 或 [[templates/split-half-violin-raincloud-box]]。
- **双条件并置半小提琴或多算法零间距堆叠小提琴**：请分别使用 [[templates/split-half-violin-pointrange]]、[[templates/split-half-violin-raincloud-box]] 或 [[templates/stacked-zero-gap-multi-method-violin]]。
- **极小样本（`n < 3`）或常量零方差组、仅持聚合摘要而无逐观测值、或商业用途场景**：极小样本下核密度与凹口置信区间失真（若需小样本保留逐点箱线请设 `box_notch = false` 或改用 [[templates/beeswarm-median-iqr-brackets]]）；本模板受上游 `CC-BY-NC-SA-4.0` 非商业限制，禁止商业使用。

## 知识关联检查

2026-12-13：
- **查重与拓扑区分**：已通过 `rwiki check-dup` 核查既有全部小提琴与箱线模板，仅收本套完整组合模板（已彻底废弃先前误拆的空轮廓纯小提琴草稿，不单独拆分箱线或散点模板）：
  - 与 [[templates/borderless-violin-pointrange]]（无外描边高饱和小提琴 + 内嵌黑圆点 `mean±SD` 点须 + 顶中位数数字、无箱线无散点）几何与画风完全不同；
  - 与 [[templates/split-half-violin-pointrange]] / [[templates/split-half-violin-raincloud-box]]（`gghalves` 单侧半提琴，无对称全小提琴与叠加凹口箱线+黑框抖动点）拓扑完全不同；
  - 与 [[templates/beeswarm-median-iqr-brackets]] / [[templates/classic-grouped-boxplot-outliers-bh]]（无全小提琴密度层与凹口箱线叠加）明显区分。
- **主归属与跨方法语义对接**：主归属 [[methods/set-intersection-and-group-stats]]（`(set-intersection-and-group-stats, violin)` 槽位唯一 `default`，零新增统计）；同时在 [[methods/gene-set-scoring]]（对应多组 `Enrichscore × TGFBcluster` 示例）与 [[methods/drug-sensitivity-repositioning]]（对应两组 `est.ic50 × DNAmAge` 示例）建立 `adaptable` 语义配图关系，明确上游检验与下游绘图分离边界。
- **接口与来源溯源**：观测表绑定新建最小标准接口 [[interfaces/group-continuous-values]]（`group, value`, 可选 `sample_id`），统计注记复用既有标准接口 [[interfaces/slice-group-stats]]（可选表）；来源登记为 [[sources/figureya]]（固定提交 `8d7a02c7d00467c45471139b63620571afebbeba`，单目录摘录）。

## 数据要求

### observations（group-continuous-values.csv）：单因素分组连续观测数值长表（group, value；可选 sample_id），兼容 2 组与多组，支持经 rwiki render --bindings 或 style.group_col/style.value_col 显式映射 [[interfaces/group-continuous-values|单因素分组连续观测数值表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| group | str | 必需 | 离散分组标签（2组或多组比较的 x 轴类别；不允许缺失或空字符串） |
| value | float | 必需 | 单个观测的连续数值（原尺度有限浮点数；采样单位与量纲由课题在 ylab/unit 显式说明，模板不做换算或统计检验） |
| sample_id | str | 可选 | 可选独立样本或观测唯一标识（便于去重与溯源审计，不参与核密度计算） |

### stat_notes（slice-group-stats.csv）（可选表）：仅自动使用与原始观测文件一同匹配原始字节的示例统计。换表请显式绑定 stat_notes，或在未用 bindings 时以 style.stats_file 选择同源预计算表。绘图只校验组名及可选的 n_a/n_b，统计来源和检验口径由使用者确认。省略注记时在 render-summary.json 披露。 [[interfaces/slice-group-stats|切片与分面预计算统计注记表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| slice_id | str | 必需 | 切片或分面唯一标识（与空间表 slice_id 或分组表 celltype 一一对应） |
| feature | str | 必需 | 所检验的基因、通路或指标名称 |
| group_a | str | 必需 | 比较组 A 名称 |
| group_b | str | 必需 | 比较组 B 名称（单组全局检验可填 All） |
| p_value | float | 必需 | 上游预计算原始或校正检验 P 值（绘图模板严禁重算） |
| stat_label | str | 可选 | 可选预格式化展示文本（如 "P < 2.2e-16" 或 "Global KW P = 1.2e-05"） |
| n_a | int | 可选 | 可选比较组 A 样本/Spot 数 |
| n_b | int | 可选 | 可选比较组 B 样本/Spot 数 |

### 可覆盖的 style

- `title`：`""`
- `xlab`：`""`
- `ylab`：`null`
- `unit`：`""`
- `input_file`：`"group-continuous-values.csv"`
- `stats_file`：`null`
- `group_col`：`"group"`
- `value_col`：`"value"`
- `group_levels`：`null`
- `group_order`：`"alphabetical"`
- `palette`：`"auto"`
- `palette_two_group`：`["#EABF00", "#2874C5"]`
- `palette_multi_group`：`["#5bc0eb", "#8693ab", "#FF7FBF", "#F2042C"]`
- `outline_color`：`"#000000"`
- `violin_linewidth`：`0.8`
- `violin_alpha`：`0.4`
- `box_notch`：`true`
- `box_linewidth`：`0.8`
- `box_alpha`：`0.7`
- `point_size`：`2.0`
- `point_alpha`：`1.0`
- `jitter_seed`：`42`
- `show_stats`：`true`
- `stat_display`：`"auto"`
- `stat_slice_id`：`null`
- `stat_feature`：`null`
- `stat_text_y`：`null`
- `stat_text_size`：`6.0`
- `bracket_text_size`：`3.88`
- `omnibus_y`：`null`
- `panel_border`：`false`
- `x_text_angle`：`null`
- `axis_title_size`：`null`
- `axis_text_size`：`10`
- `x_text_size`：`null`
- `title_size`：`13`
- `font_family`：`"sans"`
- `na_action`：`"error"`
- `min_group_n`：`3`
- `width_in`：`null`
- `height_in`：`null`
- `max_width_in`：`null`
- `max_height_in`：`null`
- `dpi`：`300`

## 示例与换表说明

> 默认示例取自真实上游 `FigureYa162boxViolin/easy_input.csv`（252 行，`DNAmAge-ACC` n=148，`DNAmAge-DCC` n=104）与同源本地 R 4.5.0 核验的双侧 Wilcoxon 秩和检验结果（`p = 0.00119680284150167` → `P = 0.001`）；多组真实示例 `easy_input_multi.csv`（193 行，4 组）与同源 6 对 Wilcoxon + 全局 Kruskal-Wallis（`p = 0.000192381945287666` → `0.00019`）亦已通过 `rwiki render --bindings` 原生回放核验。

### 换表

- 使用规范 CSV 时，将新观测写入课题目录的 `group-continuous-values.csv`，通过 `rwiki render notched-box-violin-jitter --data <数据目录> --out <输出目录>` 或 `Rscript code/render.R --data <数据目录> --out <输出目录>` 绘图。直接替换副本 `example/` 的观测表也会触发同样的校验。只改数值、保留原组名和样本量，仍会停用旧示例统计。
- 需要注记时，先用当前实绘观测在上游计算。使用 `--bindings` 时显式绑定 `stat_notes`。只绑定 `observations` 时，统计表不会被带入。直接用 `--data` 或独立 Rscript 时，可通过 `--style` 传 JSON，例如 `{"stats_file":"my-stats.csv","ylab":"Score","unit":"AU"}`。沿用规范统计文件名时也须显式选择。
- 原始观测文件保留 Paclitaxel 默认轴题。换表默认使用绘图入口的数值列名（bindings 的规范列为 `value`），纵轴标题及单位可用 `ylab` / `unit` 设置。默认两组统计文字位于新数据上方，必要时可用 `stat_text_y` 调整。
- 多个成对比较请用 `stat_display = "auto"` 或 `"brackets"`。`"text"` 仅支持一个成对比较。上游四组示例使用 `width_in = 6`、`height_in = 6`。`Blue-TGFB` 的 n=19，凹口越出箱体铰链时保留上游图层并在图外披露。

### 可覆盖的 style

- `title` / `xlab` / `ylab` / `unit`：主标题、轴标题与可选单位（非空 `unit` 自动拼为 `"<ylab> (<unit>)"`）
- `input_file` / `stats_file` / `group_col` / `value_col`：独立调用时的显式文件与列名映射
- `group_levels` / `group_order`：显式组序数组（缺漏实测组即报错）或 `"alphabetical"` / `"appearance"`
- `palette`：`"auto"`（2 组默认金蓝 `["#EABF00", "#2874C5"]`，3–4 组默认 `["#5bc0eb", "#8693ab", "#FF7FBF", "#F2042C"]`，5–12 组顺延无重复扩展色）或自定义颜色向量/命名映射（不足组数即报错）
- `violin_linewidth` (`0.8`)、`violin_alpha` (`0.4`)、`box_notch` (`true`)、`box_linewidth` (`0.8`)、`box_alpha` (`0.7`)、`point_size` (`2.0`)、`point_alpha` (`1.0`)、`jitter_seed` (`42`)
- `show_stats` (`true`)、`stat_display` (`"auto"` | `"text"` | `"brackets"`)、`stat_slice_id` / `stat_feature` / `stat_text_y` / `omnibus_y`
- `panel_border` (`false`)、`x_text_angle`、`axis_title_size`、`axis_text_size`、`x_text_size`
- `na_action` (`"error"` | `"drop_with_disclosure"`)、`min_group_n` (`3`)、`width_in` / `height_in` / `max_width_in` / `max_height_in`、`dpi` (`300`)

## 使用记录

2026-12-13：在原隔离工作树使用本地 R 4.5.0（`ggplot2 4.0.3`）完成 2 组示例（`easy_input.csv` + 同源 Wilcoxon 预计算统计）原生 `verify-template` 回放（退出码 0，导出 PNG/PDF/SVG 与 `render-summary.json`）、4 组示例（`easy_input_multi.csv` + 6 对 Wilcoxon + 全局 Kruskal-Wallis 预计算统计）`rwiki render --bindings` 回放、无统计省略披露测试、固定种子位级一致确定性回放、防旧统计（组名/样本数不匹配）拦截测试、6 组自定义组序长标签换数据测试、异目录独立可移植运行及缺失/极小样本/常量组/短色板/超宽限边界测试。

R1 换表回归复现了同组名、同样本量误用旧统计的情形。返修后，未选择同源统计时使用中性轴题并省略旧注记，显式选择换表统计时在数据上方绘制注记。四组 6 × 6 英寸回放保留六个成对括号与总体注记。本次 Windows R 4.5.0 在写完图和摘要后异常退出（`0xC0000005`），原生验证状态为 `not_completed`，待成功回放。

<!-- user:start -->
<!-- user:end -->
