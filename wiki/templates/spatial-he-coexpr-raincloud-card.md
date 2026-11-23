---
type: template
id: spatial-he-coexpr-raincloud-card
title: Visium 切片横幅+反卷积分布+通路热图+镜像雨云组合卡
status: ready
layouts: []
sources:
- methods/spatial-transcriptomics-microenvironment
panels: []
language: r
primary_method: spatial-transcriptomics-microenvironment
style_tier: variant
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- spatial-map
keywords:
- visium
- spatial-card
- rctd
- coexpression
- raincloud
- jtm
favorite: false
---
# Visium 切片横幅+反卷积分布+通路热图+镜像雨云组合卡

![[templates/spatial-he-coexpr-raincloud-card/preview.png]]

<!-- facts:start -->
- 来源：[[methods/spatial-transcriptomics-microenvironment|空间转录组空间域识别、微生态定位与微环境解析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/spatial-map]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

将单张 10x Visium 切片整合为完整出版级卡片：顶部彩色队列横幅、左上 RCTD 细胞域蜂窝分布图、右上核心基因箱线图、中行双通路空间梯度热图及底部双组镜像密度+箱线统计图。对应 Wang et al. (*J. Transl. Med.*, 2026) Fig. 4A、Fig. 5F 与 Fig. 8A 风格。

## 不适用

仅需并排展示多基因单通道空间表达网格时，改用 [[templates/spatial-feature-grid]]。

## 知识关联检查

2026-11-23：归属主方法 [[methods/spatial-transcriptomics-microenvironment]]，槽位 `(spatial-transcriptomics-microenvironment, spatial-map)` 设为 `style_tier: variant`（`journal_style: J. Transl. Med. (2026)`），示例数据取自 Paper #4 (`PMC13169754`) 真实实跑输出表。

## 数据要求

### spots（visium_card_spots.csv）：Visium spot 坐标、RCTD 分类、关键基因与通路打分表 （模板内联表结构）

- 按模板示例表格式提供 CSV 输入。

## 使用记录

<!-- user:start -->
<!-- user:end -->
