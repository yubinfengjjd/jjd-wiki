---
type: interface
slug: clinical-continuous-outcome-table
title: 患者级连续临床结局与协变量表
columns:
  sample_id:
    type: str
    description: 独立受试者或患者级去重样本唯一键（用于与通路/亚群评分表按键联接）
    required: true
  outcome_name:
    type: str
    description: 连续临床结局指标名称（如 DAS28_CRP、TJC28、SJC28、ESR），宽表模式下可直接作为多列
    required: true
  outcome_value:
    type: float
    description: 连续临床结局测量值（数值有限）
    required: true
  age:
    type: float
    description: 临床协变量：年龄（声明纳入校正时不可缺失该列）
    required: false
  sex:
    type: str
    description: 临床协变量：性别（声明纳入校正时不可缺失该列）
    required: false
---
# 患者级连续临床结局与协变量表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| sample_id | str | 必需 | 独立受试者或患者级去重样本唯一键（用于与通路/亚群评分表按键联接） |
| outcome_name | str | 必需 | 连续临床结局指标名称（如 DAS28_CRP、TJC28、SJC28、ESR），宽表模式下可直接作为多列 |
| outcome_value | float | 必需 | 连续临床结局测量值（数值有限） |
| age | float | 可选 | 临床协变量：年龄（声明纳入校正时不可缺失该列） |
| sex | str | 可选 | 临床协变量：性别（声明纳入校正时不可缺失该列） |

- 产出方法：无
- 读取方法：无
- 使用的模板：无
<!-- facts:end -->

## 含义

独立患者/受试者级连续临床活动度与协变量表（每例患者唯一一行，重复访视须在建模前去重），通过唯一 `sample_id` 键与 `pathway-score-table`（`entity_id`）精确联接后输入 `multivar-lm-hc3-clinical-forest`，严禁按行序拼接。声明纳入校正的协变量（如 `age`、`sex`）必须真实存在，缺列立即报错拦截。

<!-- user:start -->
<!-- user:end -->
