# 模板编写：可携带 R 表格校验

`wiki/templates/_shared/rwiki_table.R` 是新 R 模板可选的本地表格校验助手。它只用 base R / `utils::read.csv`，不新增依赖。

## 使用方法

1. 需要校验时，把 `wiki/templates/_shared/rwiki_table.R` 复制为模板内的 `code/rwiki_table.R`；不需要的模板不变。
2. 在 `code/render.R` 解析出 `tpl_root` 后加入一行导入：

```r
source(file.path(tpl_root, "code", "rwiki_table.R"))
```

`rwiki use <template> --project <课题目录>` 会连同 `code/` 一起复制这份本地助手；课题副本被移动到其他目录、清空 `RWIKI_*` 环境变量、离开知识库后，仍可直接用 Rscript 运行。不要改成 Wiki 绝对路径或依赖环境变量寻找助手。

## 可用校验

- `rwiki_read_table(path, required_cols, char_cols = NULL)`：先拒绝重复 CSV 表头，再检查必需列存在且每行非空；`char_cols` 保持字符型，`"01"` 与 `"1"` 不会被合并。
- `rwiki_check_prob(vec, name, allow_na = FALSE)`：有限 `[0,1]` 概率；缺失只有显式 `allow_na = TRUE` 才允许。
- `rwiki_check_int_order(vec, name, unique = FALSE)`：有限整数值，可选唯一性。
- `rwiki_check_finite_range(vec, name, min = -Inf, max = Inf)`：有限数值与含端点范围。
- `rwiki_check_symmetric_pairs(df, row_col, col_col, value_cols, tol = 1e-6)`：行、列唯一标签集合完全相同时按同变量方阵检查已存在的反向配对；否则按跨轴矩形表处理，不臆造对称约束。

本助手服务 R 模板；当前没有发现多个 Python 模板重复实现同一组表头、字符 ID 与对称配对校验，因此不提供 Python 复制品。
