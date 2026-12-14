> Designer-credit parsing was corrected on 2 Dec. [Correction audit](../docs/DESIGNER_CORRECTION_AUDIT.md).

# P3 复现说明

## 当前交付范围

交付包含数据准备、主模型、后验分析、先验敏感性、报告生成及验证脚本。`data_clean.csv` 是 P1 的输入文件，不重复放入 P3 文件包。运行前需将 P3 文件放回完整仓库，或手动把 P1 的 `data_clean.csv` 放在仓库根目录。

当前正式 P3 后验来自校正数据上的原始预条件 MALA 重跑。根据 PR #21 的收敛意见，Poisson 保留原有 4,000 抽不变，NB 主模型以 `2000 12000 6 4` 重跑并保留 8,000 抽。宽先验 NB 在 4,000 抽时最大 rank-normalized split R-hat 为 1.01243，因此按同一采样算法把每链从 24,000 延至 48,000 次迭代并保留 8,000 抽。三个模型均为 4 条链。输入提交、实际命令、结果和诊断见 [P3 重跑记录](P3_RERUN_2026-12-11.md)。`outputs/designer_correction/` 中的 6,000 抽 MH 结果只作为独立附录交叉验证，不是当前 P3 表格的来源。

保存的主模型后验、敏感性后验、PPC 模拟数据、表格和图片均已包含。无需重新抽样即可查看数值结果。英文报告和演示稿作为单独文档交付，不放入 GitHub；`05_write_report.R` 可根据结果表在本地生成 `report/sections/P3_M2_popularity.md` 和 `slides/P3/P3_presentation.md`。

两个全量 `M2_*_pointwise_loglik.rds` 缓存只保留在本地，不进入 GitHub。Poisson 缓存约 430 MiB；NB 使用 8,000 抽后缓存约为其两倍。它们不是原始数据或独立后验，运行 `03_analyze_M2.R` 时会根据已包含的正式后验重新计算，因此不影响从头复现，但首次计算会耗时并需要较多内存。

## 环境与依赖

使用 R 和 `coda` 包。JAGS 与 `rjags` 只在运行 JAGS 版本时需要；已保存结果重建、实际 MALA 来源脚本和敏感性脚本不需要安装 JAGS。

`validate_rerun.R` 调用 `posterior_diagnostics.R` 计算 rank-normalized split R-hat、bulk/tail ESS 和 MCSE。脚本优先使用 `posterior` 包；本机 Windows 应用程序控制策略阻止其依赖 DLL 时，使用同一文件内的 base R 实现。该实现按 posterior 1.8.1 的 rank normalization、split-chain 和 Geyer ESS 公式计算，并已用 ArviZ 在模拟四链数据上交叉核对 R-hat、bulk/tail ESS 和均值 MCSE。实际使用的方法写入 `P3_rerun_validation.txt` 和报告，不会将回退实现声称为已成功加载 R 包。

R 会话信息记录在 `outputs/P3/P3_session_info.txt`。并行使用 R 自带的 `parallel`，主模型默认四条链。抽样脚本使用固定随机种子，但不同 R、BLAS、操作系统或并行环境可能产生数值差异，不承诺跨平台逐位一致。本次重跑使用 Windows 11 和 R 4.6.2。

## 安全重建

在完整仓库根目录运行：

```sh
Rscript code/P3/run_all.R . saved
```

`saved` 是默认模式，不会重新拟合模型。它根据现有后验重建表格和图片，并生成英文报告和展示稿。大型逐点似然与 PPC 文件可能被覆盖，运行前需要保存其他版本时应先备份。

需要重新计算完整诊断、后验摘要、效应表、WAIC 稳定性表和验证记录时，在上述命令后单独运行：

```sh
Rscript code/P3/validate_rerun.R .
```

该脚本要求 `03_analyze_M2.R` 已在本次会话或此前运行中生成两个本地逐点似然缓存；这些缓存不需要提交到 GitHub。运行验证后，可再次运行 `05_write_report.R` 让报告使用增强诊断。

## 从头运行

与 [重跑总说明](RERUN_JAGS.md) 及 PR #21 的更新要求一致，按以下顺序执行：

```sh
Rscript code/P3/01_prepare_data.R .
Rscript code/P3/02b_fit_M2_source.R . poisson 2000 6000 6 4
Rscript code/P3/02b_fit_M2_source.R . negbin 2000 12000 6 4
Rscript code/P3/03_analyze_M2.R .
Rscript code/P3/04_prior_sensitivity.R .
Rscript code/P3/validate_rerun.R .
Rscript code/P3/05_write_report.R .
```

`02b_fit_M2_source.R` 是原始预条件 MALA 实现，模型、先验、截断和采样算法未改；本次只把 NB 的 `n_samples` 从 6,000 增为 12,000。若已有符合要求的 Poisson 后验，不需要重跑 Poisson。`04_prior_sensitivity.R` 读取新 NB 后验并拟合宽先验模型；`03_analyze_M2.R` 使用两个模型各自的全部保留抽样导出 WAIC、DIC、效应、PPC 和图形。完整重跑会覆盖已有后验及下游结果，请先备份。

也可使用同一模型的 JAGS 实现：

```sh
Rscript code/P3/02_fit_M2.R . poisson
Rscript code/P3/02_fit_M2.R . negbin
```

这是独立的同模型实现，并不声称生成当前主后验中的同一组随机抽样。若选择 JAGS 结果，应统一重跑两种模型及其下游分析，再替换报告。全量截断 JAGS 在本机耗时较长，不是本次重跑采用的方法。

## 运行入口

`run_all.R` 的第二个参数决定运行范围：

| 参数 | 行为 |
|---|---|
| `saved` | 使用保存的主后验重建分析、报告与展示稿，不重新抽样 |
| `jags` | 重跑两个 JAGS 主模型，再重建下游结果 |
| `source` | 用原始 MALA 重跑 Poisson 6,000 和 NB 12,000，再重建下游结果 |
| `sensitivity` | 重跑替代先验敏感性，再重建主模型分析和报告 |

除 `saved` 外，其他模式可能耗时较长并覆盖已有结果。`validate_rerun.R` 是独立的补充检查步骤，不改变上述入口的拟合行为。

## 配对 WAIC 标准误与稳定性

`03_analyze_M2.R` 对每个模型先计算逐点 `elpd_waic_i = lppd_i - Var_draw(loglik_i)`，再计算 `difference_i = elpd_waic_NB_i - elpd_waic_Poisson_i`。`M2_WAIC_difference.csv` 中 `se_delta_waic = 2 * sqrt(N * var(difference_i))`，并校验 `delta_waic = -2 * sum(difference_i)` 与 WAIC 汇总表一致。

`validate_rerun.R` 另外从每条链等距取 100 个保留抽样，合计 400 抽，重新计算 WAIC，并与每个模型各自的全部保留抽样比较。输出列使用 `waic_full_draws`、`p_waic_full_draws` 和 `posterior_draws`，不再把 NB 误标为 4,000 抽。小样本对照只用于稳定性检查，不替代正式结果。

## 系数解释与结果边界

指数化回归系数表示在其他变量不变时，截断前均值参数 `mu` 的比率；它们不是左截断后实际观测评分人数期望的比率，也不是因果效应。

当前结果来自全量清洗数据，属于 M2 内部比较，不是独立 holdout 验证。Poisson 的 WAIC 和 DIC 使用全部 4,000 个保留抽样，NB 使用全部 8,000 个保留抽样，均按四条链等量保留。PPC 使用 50 组复制数据，极端 NB 长尾的预测仍可能有较大随机波动。

主结论仅为 NB 相对 Poisson 更受支持，以及若干特征与评分人数之间的条件关联。NB 的中位数、低评分区间和部分比例仍有失配，不能解释为因果或泛化到所有桌游。M2 的 WAIC 不与 M0/M1a/M1b 评分模型的 WAIC 直接比较。
