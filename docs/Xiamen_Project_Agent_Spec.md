# 厦门共享单车潮汐失衡分析 — 完整实现规格（一次性执行到底）

> 给 coding agent 的任务书。**不中断、不问问题**。所有可能的异常都在「§3 异常自动处置」里给了 if-then 规则，遇到就按规则走，继续往下做，最后在报告里记录即可。

---

## §0 任务概述

| 项 | 内容 |
|---|---|
| 项目 | CISC7204 学期项目，Class B - Team 02 |
| 数据集 | `Shared bicycle data.zip`，**已放在工作目录根下**（与本文档同级），96 MB（98,626 KB），来源 Zenodo `10.5281/zenodo.17415891`，许可 CC BY-NC 4.0 |
| 交付 | 一键可复现 pipeline + 分析 notebook + ≥10 张图 + Folium 地图 + Dash 仪表盘 |
| 现有代码 | **无。全部从零实现。** 工作目录里只有数据集 zip，后续会补 README，**不要假设任何已有 Python 代码可用** |
| 运行环境 | Python 3.11 / Anaconda，环境名 `CISC7204_SugEx10_ENV`，内存 16 GB |

### 四个研究问题

- **RQ1** 全市电子围栏的净流入/净流出如何分布？潮汐强度如何空间聚集、如何随 30 分钟时段演化？
- **RQ2** 用 284 万 GPS 轨迹点估计**实测绕行系数 ω**（实际路径长 ÷ 直线距离），检验它是否随功能区与时段系统性变化
- **RQ3** 用 OD 流网络做社区发现，与论文的「距离 + 需求相关性」K-Means++ 结果对比
- **RQ4** 围栏级短期需求预测：梯度提升 + **时空交叉验证**，对比论文 BPNN

### ⚠️ 两条铁律

1. **天气只作控制变量**。数据仅 5 天、其中 1 天有雨，天气效应与星期几完全混淆，因果不可识别。所有天气相关代码注释必须写 `control variable only; not causal`，所有天气结论只报关联。
2. **不得宣称论文结论是我们的发现**。论文已发表「雨天需求降约 60%」「跨日相关 >0.90」「峰值 8:00–9:00」「[60,3600]秒行程 212,630」。复现这些只用于**验证 pipeline 正确**，代码注释与报告中必须标明 `reproduction check, not our finding`。

### 我们的原创贡献在哪

- 论文的区域聚类只在 **lat[24.461,24.478]、lon[118.086,118.110]** 一小块内、基于 **418 个围栏**做。我们扩展到**全市 14,071 个围栏**。
- 论文的调度距离换算直接**借用 Ballou (2002) 的 ω=1.529**，从未用本数据集实测。我们用 **284 万轨迹点实测 ω**，并检验它是否恒定 —— 这是最核心的原创点。
- 论文的 BPNN 只有 **152 个训练样本 / 8 个测试样本**。我们用梯度提升 + 时空交叉验证重做。

---

## §1 环境硬约束

```
必需：pandas numpy scipy matplotlib seaborn scikit-learn folium plotly dash
```

| 约束 | 原因 |
|---|---|
| ❌ 禁用 geopandas / shapely | 统一环境装不了。用 `matplotlib.path.Path` 做点在多边形内判定 + 包围盒预筛 |
| ❌ 不依赖 statsmodels | 若未装，**自行实现带 HC1 稳健标准误的 OLS**（输出系数、标准误、p 值、95% CI） |
| ❌ 不依赖 networkx（可选） | 若未装，用 `sklearn.cluster.SpectralClustering` |
| ✅ 16 GB 内存上限 | 284 万轨迹点必须**分块读取**，禁止一次性全量载入后做笛卡尔积 |
| ✅ 随机种子固定 | 全局 `RANDOM_SEED = 42` |

**开工第一条命令**：检测依赖，缺什么**先尝试 `pip install`**，装不上才走替代方案，并把替代方案记录到报告。

---

## §1.5 输出语言规则（强制，贯穿全部产物）

**所有面向人阅读的文本必须是英文**，包括但不限于：

| 产物 | 要求 |
|---|---|
| Python 代码注释 | 全部英文 |
| `print()` / 日志输出 | 全部英文 |
| 图表标题、坐标轴标签、图例、刻度、注释文字 | 全部英文 |
| 图例中的分组名（如 cluster / zone 名称） | 英文 |
| 生成的 `.md` / `.json` / `.csv` 报告与表头 | 英文 |
| Folium 弹窗文字、Dash 界面文案 | 英文 |
| notebook 的 markdown 叙述 | 英文 |

**唯一例外**：本规格文档是中文的任务说明，不需要翻译。

**图表字体**：禁用任何需要额外下载的中文字体；统一使用英文无衬线字体（如 DejaVu Sans）。若某处必须出现中文（如地名拼音），用拼音或英文拼写代替。

---

## §2 数据准备（M0）

### M0-1 定位并解压数据集

工作目录根下已存在 `Shared bicycle data.zip`（96 MB），与本文档 `Xiamen_Project_Agent_Spec.md` 同级。目录里**没有其他 Python 代码**，一切从零实现。**不要重新下载数据集。**

```python
# 1) 在工作目录根（含两层子目录）扫描所有 .zip，
#    找到名称含 "bicycle"（大小写不敏感）的那个
# 2) 解压到 <workdir>/raw/，保留 zip 内部的原始目录结构
# 3) 打印解压后的文件树（两级即可）
```

- 若根目录找不到 zip → 递归搜索整个工作目录及其子目录；仍找不到则报告错误并**停止**（这是唯一允许停止的情况，因为没数据什么都做不了）。
- 解压失败（密码/损坏）→ 尝试 `7z` 或 `unzip -O gbk`（中文文件名可能是 GBK 编码），仍失败则停止。

### M0-2 发现并分类数据文件

**自行实现**文件发现逻辑：递归扫描 `raw/` 下所有 CSV 及表格文件，按**列名特征**自动分类，不要依赖固定文件名：

| 类别 | 识别依据（列名特征，大小写不敏感） |
|---|---|
| 订单 order | 同时含 `LATITUDE`/`LAT`、`LONGITUDE`/`LNG`/`LON`、`LOCK_STATUS`、`BICYCLE_ID`、`UPDATE_TIME` |
| 围栏 fence | 含 `FENCE_ID`，且含 `FENCE_LOC` 或四个角点坐标列 |
| 轨迹 trajectory | 含 `BICYCLE_ID` + 时间戳 + 坐标，但**不含** `LOCK_STATUS` |
| 天气 weather | 含 `Temperature`/`TEMP`、`Precipitation`/`PRCP`、`Wind`、`Humidity`、`Visibility` 等气象字段 |
| 其他 | 无法归类的，打印出来供人工判断 |

分类结果打印成表，并写入 `figures/data_inventory.md`。

> 后续若工作目录中新增 README、数据字典或任何说明文档，**优先读取它**来确认字段含义、目录结构与文件命名规则，与上面的启发式分类交叉验证；文档与启发式冲突时**以文档为准**。

### 已知字段（来自论文，用于校验解析是否正确）

| 数据 | 字段 |
|---|---|
| 订单 | `BICYCLE_ID, LATITUDE, LONGITUDE, LOCK_STATUS, UPDATE_TIME, TIME`<br>`LOCK_STATUS`: 0=解锁(行程开始)，1=上锁(行程结束)<br>`UPDATE_TIME` 格式 `YYYY/MM/DD`，`TIME` 格式 `HH:MM:SS` |
| 轨迹 | 自行车ID、纬度、经度、时间戳（30秒–2分钟间隔） |
| 围栏 | `FENCE_ID`、`FENCE_LOC`（四角坐标，可能是字符串或序列） |
| 天气 | 逐小时：Temperature(°C)、Precipitation(mm)、Wind speed(km/h)、Humidity(%)、Visibility(km) |

坐标系统 WGS84，时区 UTC+8。

---

## §3 异常自动处置（遇到就按规则走，不要停下来问）

| # | 情况 | 自动处置 |
|---|---|---|
| A1 | 时间戳解析失败/格式不符 | 依次尝试：`%Y/%m/%d %H:%M:%S` → `%Y-%m-%d %H:%M:%S` → `pd.to_datetime(errors='coerce')` → 分离日期列+时间列再拼。把**实际生效的格式**写进报告 |
| A2 | M2 行程数与 212,630 差 >5% | **先修时间戳**（A1），重跑。仍不符则记录实际值 + 差异分析（筛选阈值/配对逻辑哪个环节丢得多），继续往下，不停止 |
| A3 | 隐含速度中位数 >8 m/s | 说明配对有误。检查：是否跨天配对、是否未按 bike 分组排序、单位是否错。修正后重跑；仍是则把速度分布画出来并在报告标注，继续 |
| A4 | 围栏实际行数不是 14,071 | 论文自身矛盾（摘要写 14,071，Methods 写 10,522）。**如实记录实际数**，报告里说明这是论文的数据不一致，是我们核查发现的问题 |
| A5 | `FENCE_LOC` 解析失败 | 依次尝试：JSON 解析 → 分号/竖线/空格分隔 → 正则提取所有浮点数后按 (lat,lng) 两两配对。记录实际解析方式 |
| A6 | 围栏匹配率 <70% | 不停止。统计落在围栏外的端点占比、画分布图，报告里作为数据质量发现呈现 |
| A7 | 天气保留比例 <95% | 检查时区与键粒度（应为小时级）。记录实际保留率，继续 |
| A8 | 轨迹点数不足或无法按 trip 分组 | 退化方案：用**相邻点累计距离 / 首尾直线距离**，按 `bicycle_id` + 时间连续性切段。标注方法变更后继续 |
| A9 | 某模块报内存错误 | 立即改为分块（chunk=200,000 行）+ 增量聚合。 |
| A10 | 某个可选依赖装不上 | 走替代方案（见 §1），记录后在报告说明 |
| A11 | 某张图生成失败 | 记录错误，**跳过该图继续**，最后在报告列出未生成的图 |
| A12 | 面板某围栏-时段样本极少 | 已在 M5 用 `total_flow >= 10` 过滤，符合规则即可 |

---

## §4 模块规格

### M1 · 数据盘点与质量报告
**输出**：`figures/data_quality_report.md`

内容：
- 每个 CSV：路径、行数、列数、列名与 dtype、前 3 行样例
- 订单表：缺失值统计、坐标范围（厦门应为 lat≈24.4–24.6、lng≈118.0–118.2）、完全重复行数、`LOCK_STATUS` 取值分布
- 围栏表：**实际行数**（对照 A4）、`FENCE_ID` 是否唯一、`FENCE_LOC` 解析后的顶点数
- 轨迹表：总点数、能识别出的独立行程数、采样间隔分布（中位数/分位数）
- 天气表：行数、时间粒度、缺失值
- 时区与坐标合理性检查结论

### M2 · 行程重构（OD 构建）
**逻辑**：
1. 按 `BICYCLE_ID` 分组，组内按时间戳排序
2. `LOCK_STATUS` 0→1 相邻配对为一次行程
3. 时长筛选 **[60, 3600] 秒**
4. 计算 haversine 直线距离、隐含速度

**输出**：`figures/od_trips.csv`
列：`bicycle_id, o_lat, o_lng, d_lat, d_lng, start_time, end_time, duration_s, dist_m, speed_mps`

**验收对照（论文 Table 2）**：
| 区间 | 论文值 |
|---|---|
| <60 秒 | 6,301 |
| [60, 3600] 秒 | **212,630（97.12%）** |
| >3600 秒 | 1,744 |

不符按 A2 处理。

### M3 · 电子围栏匹配
**实现**：`matplotlib.path.Path.contains_point` + 包围盒预筛（先按 bbox 粗筛再精确判定，避免 14,071 个多边形全量遍历）

**输出**：OD 表新增 `o_fence_id`、`d_fence_id`；`figures/fence_match_rate.json`

**必须统计**：匹配率、未匹配端点数、未匹配端点的空间分布（画散点图）

### M4 · 天气关联（控制变量）
**实现**：自行实现 `prep_weather()` 与 `link_weather()`（无现成代码可复用）
**输出**：面板新增 `temp, precip, wind, humidity, visibility`；打印**关联保留比例**
**注释**：所有相关代码与输出加 `control variable only; not causal`

### M5 · 面板构建
**输出**：`figures/panel_fence_halfhour.csv`

列：`fence_id, date, halfhour, n_pickup, n_return, net_flow, total_flow, tidal_index, temp, precip, wind, humidity, visibility`

- **潮汐指数**：`tidal_index = (n_pickup - n_return) / (n_pickup + n_return)`，范围 [-1, 1]
- **过滤**：仅保留 `total_flow >= 10` 的围栏-时段组合
- `halfhour` 取值：6:00–10:00 切成 8 个 30 分钟段

### M6 · 流程验证（复现论文，非我们的发现）
**输出**：`figures/validation.json` + 报告段落

| 检查 | 论文值 | 容差 |
|---|---|---|
| [60,3600] 秒行程数 | 212,630 | ±5% |
| 跨日需求曲线 Pearson r | >0.90 | 需达标 |
| 使用高峰时段 | 8:00–9:00 | 需落在 |
| 雨天(12-23)总量降幅 | ~60% | 只验方向（须为下降） |

输出四项的实际值与论文值对照表。代码注释：`reproduction check for pipeline validation, not our finding`。

### M7 · 潮汐结构（RQ1）核心
**输出**：
- `figures/fig_tidal_map.png` — 围栏级潮汐指数地图（红=净流出源，蓝=净流入汇，点大小=流量）
- `figures/fig_tidal_evolution.png` — 8 个 30 分钟时段演化（2×4 子图）
- `figures/fig_tidal_box.png` — 按时段的潮汐指数箱线图
- `figures/tidal_top_fences.csv` — 净流出 TOP 20 / 净流入 TOP 20 围栏

**分析**：
- 空间自相关 Moran's I（若 scikit-learn 无现成实现，用简单的邻接距离带法手算，可选）
- 识别早高峰「源」（居住区，净流出）与「汇」（商务/地铁枢纽，净流入），结合坐标描述

**要求**：地图覆盖**全市围栏**，不是论文那 418 个的小区域。每图有标题、坐标轴标签、图例、dpi≥150。

### M8 · 实测绕行系数 ω（RQ2）最关键
**方法**：
1. 轨迹点按 `bicycle_id` + 时间连续性切分成 trip（与 M2 的 OD 用 `bicycle_id + 时间窗` 关联）
2. trip 内按时间排序，逐点累加 haversine → `path_len`
3. 起终点直线距离 → `straight_len`
4. `ω_trip = path_len / straight_len`
5. **过滤**：点数 ≥5、`straight_len` ≥200 m、`ω ∈ [1.0, 4.0]`

**统计**：
- 总体 ω：均值、中位数、95% CI（**bootstrap 1000 次**）
- 按功能区（用 M7 源/汇分类或 M9 社区）分组
- 按小时分组
- **Welch ANOVA 或 Kruskal-Wallis** 检验组间是否系统性不同 → 输出 p 值

**输出**：
- `figures/omega_overall.json` — ω 估计值 + CI + n
- `figures/omega_by_zone.csv`
- `figures/fig_omega_dist.png` — 分布直方图（标出论文借用的 1.529 作为参考竖线）
- `figures/fig_omega_by_zone.png` — 功能区箱线图
- `figures/fig_omega_by_hour.png` — 小时箱线图

**结论逻辑**：若组间差异显著（p<0.05）→ 论文直接借用 1.529 不充分，这是我们的贡献。若不显著 → 也要如实报告，结论是「1.529 在本数据集上得到支持」。**两种结果都算完成，不许为了显著而调参。**

**性能**：284 万点分块处理，`chunksize=200000`，单模块 <10 分钟。

### M9 · OD 流网络社区发现（RQ3）
**方法**：
1. 构建围栏级 OD 流量矩阵（行=起点围栏，列=终点围栏，值=流量）
2. 对称化：`W = OD + OD.T`
3. 社区发现：优先 `networkx` Louvain；未装则用 `sklearn.cluster.SpectralClustering`
4. 对比论文方法：论文 affinity = `S^γ · K(d) · M`（需求互补性 × 距离核 × 量级因子），我们也实现一版 K-Means++ 作为基线

**输出**：
- `figures/fig_community_map.png` — 社区着色地图
- `figures/community_comparison.csv` — 社区数、模块度、各社区净流量平衡性
- 对比表：本方法 vs 论文方法的轮廓系数、区域内净流量平衡度

**验收**：社区数落在 3–8；模块度 >0.3（若用 Louvain）；与论文方法有明确对比

### M10 · 需求预测（RQ4）
**特征**：围栏聚类标签、hour、day_of_week、该围栏历史同时段需求（lag 特征）、天气变量
**模型**：`HistGradientBoostingRegressor` 或 `GradientBoostingRegressor`
**验证**：**必须按日期切分的时空交叉验证**（如 Leave-One-Day-Out）。**禁止随机 K-fold** —— 会造成时间泄漏。代码注释写明原因。

**输出**：
- `figures/fig_pred_scatter.png` — 预测 vs 实际散点
- `figures/fig_feature_importance.png`
- `figures/model_metrics.json` — MAE、RMSE、R²、Pearson r（分训练/验证/测试）

**对比说明**：论文 BPNN 是 152 训练 / 8 测试、相关性 0.979。我们的样本量与验证方案不同，**报告里必须注明不可直接类比**。

### M11 · 可视化与仪表盘
**输出**：
- `figures/folium_tidal_map.html` — 交互式潮汐地图（围栏着色 + 弹窗显示净流量/潮汐指数）
- `dash_app.py` — Plotly-Dash 仪表盘：时段滑块、围栏筛选、需求曲线、潮汐排行

**验收**：`python dash_app.py` 能启动在 8050 端口；Folium HTML 能在浏览器打开（文件大小控制在 20 MB 内，必要时抽稀围栏）

---

## §5 全局工程要求

| 要求 | 说明 |
|---|---|
| **一键入口** | `run_pipeline.py`，从原始 CSV 跑到全部产物；支持 `--skip-to M8` 断点续跑 |
| **模块化** | 每个 M 是 `xm_core.py` 里的独立函数（**全部从零编写**），可被 notebook 单独调用 |
| **性能日志** | 每模块打印耗时与内存峰值（`psutil` 未装则用 `resource`） |
| **中间产物** | 全部落 `figures/`，CSV/JSON 便于核对 |
| **图标准** | 标题、坐标轴标签、图例（如适用）、dpi≥150 |
| **注释** | 关键阈值（60/3600 秒、200 m、total_flow≥10）必须注释理由 |
| **Notebook** | `Xiamen_SharedBicycle_Analysis.ipynb`，Markdown 叙述 + 代码 + 图，按 M1–M11 顺序，每节有结论段落 |
| **最终报告** | `figures/FINAL_REPORT.md`：四问逐条回答 + 全部数字 + 局限声明 |

## §6 交付清单

```
<workdir>/                            # 即 code/ 目录，本文档所在处
├── Shared bicycle data.zip           # 输入数据集（已有，勿删勿重新下载）
├── Xiamen_Project_Agent_Spec.md      # 本文档
├── raw/                              # 解压产出（保留 zip 内部结构）
├── xm_core.py                        # 核心模块，全部从零实现
├── run_pipeline.py                   # 一键入口
├── dash_app.py
├── Xiamen_SharedBicycle_Analysis.ipynb
└── figures/
    ├── data_quality_report.md        # M1
    ├── od_trips.csv                  # M2
    ├── fence_match_rate.json         # M3
    ├── panel_fence_halfhour.csv      # M5
    ├── validation.json               # M6
    ├── omega_overall.json            # M8 ★核心
    ├── omega_by_zone.csv             # M8
    ├── community_comparison.csv      # M9
    ├── model_metrics.json            # M10
    ├── fig_*.png  (≥10 张)
    ├── folium_tidal_map.html
    └── FINAL_REPORT.md
```

> 除 zip 与本文档外，上述文件全部由本次任务新生成。原始数据与 `raw/` 不进 git。

## §7 执行顺序

**串行**：M0 → M1 → M2 → M3 → M5 → M6
**可并行**：M4（与 M3 并行）、M7/M8/M9（M5 后并行）、M10（依赖 M4+M5）、M11（最后）

**结束条件**：全部模块跑完 或 遇到 §3 中唯一允许停止的情况（M0 找不到或解压不了 zip）。

---

## §8 报告必须包含的三段声明

1. **天气局限**：数据仅 5 个工作日、1 个雨日，天气效应与星期几混淆，不可作因果解释。
2. **复现声明**：M6 的四项复现仅用于验证 pipeline，非本研究发现。
3. **观察性局限**：单城市、5 天、仅早高峰、无个体追踪，所有结论为关联而非因果。

---

## 可直接粘贴的开场指令

> 请阅读同目录下的 `Xiamen_Project_Agent_Spec.md`，并按该规格一次性完成 M0–M11 全部模块，中途不要停下来向我确认，全部完成后再汇报。
>
> 四条前提请特别注意：
> 1. **工作目录里没有现成 Python 代码**，只有两个文件：`Shared bicycle data.zip`（96 MB 数据集）和本文档。所有函数（包括 `build_od()`、`assign_points_to_fence()`、`tidal_table()`、`panel_fence_halfhour()`、HC1 稳健标准误 OLS）都必须**从零实现**，不要 import 任何不存在的本地模块。
> 2. **不要重新下载数据集**。直接扫描工作目录根找到那个 zip，解压到 `raw/`，再按 §2 的列名特征启发式自动分类文件（后续若目录里新增 README 或数据字典，优先以它为准）。
> 3. **所有输出一律英文**：代码注释、print 日志、图表标题与坐标轴标签与图例、CSV/JSON/Markdown 报告、Folium 弹窗与 Dash 界面文案，全部用英文。不要使用任何中文字体，图表字体统一 DejaVu Sans。
> 4. **不要为了让结果好看而修改筛选阈值或反复调参**。若某假设未被数据支持（例如绕行系数在不同功能区间无显著差异），如实报告即是有效结论。
>
> 执行时每个模块开头打印进度，例如 `[M3/11] Assigning OD endpoints to fences ...`。
> 遇到异常按文档 §3 的 if-then 规则自动处置，并在最终报告里记录实际采取的处理方式与原因。
> 全部完成后输出 `figures/FINAL_REPORT.md`，包含四个研究问题各自的答案、关键数字，以及所有偏离规格预设之处。
