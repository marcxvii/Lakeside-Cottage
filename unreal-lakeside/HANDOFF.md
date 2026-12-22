# 自动接力棒（HANDOFF · UE 5.9 主项目唯一入口）

> **致任意新会话 / 新 Agent**：当制作人只说「**继续**」或「**接着做**」时，你**只需读本文件** → [AGENTS.md](./AGENTS.md) → [docs/UE5_BLUEPRINT.md](./docs/UE5_BLUEPRINT.md) → [docs/ROADMAP.md](./docs/ROADMAP.md)，然后直接执行下方「**一、下一条任务**」。
> **制作人协作契约**：制作人专注规划愿景、提出感受与做最终试玩验收；**不要抛出一堆技术选项让制作人做决定**。技术实现、编译、截图、日志分诊、修复与推送由 Agent 全自动闭环，仅在需要制作人亲手点一下（如 Fab EULA 许可、前台 PIE 试玩体感）时用大白话清楚告知。

---

## 一、下一条任务（新窗口说“继续”直接开干）

**制作人试玩反馈（2026-12-22，优先于下方旧场景描述）**

本轮先处理 2K 性能、过亮、断路、家具穿模、工具和入屋引导。双击根目录 Play-UE-2K.cmd 可直接进游戏，Alt+F4 退出。M 查看老顾短信和家务，回车回复。书房内 F 看邮件，回车接委托，接单后在手机用 Tab 切换清单。两份清单来自同一套实际目标，家里 11 件，棚屋 2 件。当前通信和接单仅限本次游戏，后续 M3 需把状态迁到存档，打通交付和报酬。未完成 M3，不得重复发奖或增设第二套任务计数。

场景现为两把餐椅、单显示器、四扇木门，地形材质直接绘路。重建整图时在已有 M2 生成步骤之后执行 Tools/refine_arrival.py。日常验证使用现有地图，勿重建。Fab 工具本地恢复见 [FAB_TOOLS](docs/FAB_TOOLS.md)。后台测试见 [2K 试玩回归](docs/ARRIVAL_QA.md)，实际 PIE 帧率与审美待制作人复核。

**当前目标：完成 `M3` — 极简经济 `¥`、原子存档与老顾首单闭环**

1. **开场 10 秒自检**：
   - 运行 `python unreal-lakeside/Tools/check_env.py`，确认 UE 5.9、VS 2022 Build Tools、Win11 SDK、`NetFx SDK 4.8`、`unreal-mcp :8090` 状态。
   - 加载 `.agents/skills/ue59-cpp-build/SKILL.md` 与 `.agents/skills/gd-economy-balance/SKILL.md`。
2. **本轮要交付的东西**（按 [UE5_BLUEPRINT.md](./docs/UE5_BLUEPRINT.md) §2.3 落实闭环）：
   - 实现 `ULakesideWalletSubsystem`（单货币 `¥`）与 `ULakesideSaveGameSubsystem`（原子写盘：余额、委托状态、家具布局与实付价、工具等级、远景亮灯 `Horizon Beacon`）；
   - 完成 **老顾栈桥棚屋首单完整闭环**（接单 → 徒步抵达 → 清理翻新 → 交付验收 Before/After → 基础报酬 `¥1,200` + 讲究奖金 `¥300` + 二级工具升级）；
   - 实现 **Horizon Beacon** 持久化亮灯（交付后对岸老顾棚屋永久亮起暖灯与湖面反光）；
   - 顺手把 M2 露台翘板 `M2_Repair_Deck` 往东微调 45cm 完全避开户外木凳边缘，并将纸箱/废料袋替换为真实 CC0/Fab 模型。
3. **M3 完成判据（Definition of Done）**：
   - 存档重启后余额、已购家具、工具等级与对岸亮灯状态完全保留；
   - 首单交付后能在自家小屋远眺亮起暖灯的老顾棚屋；
   - `Build.bat LakesideCottageUEEditor Win64 Development` 0 Error 编译通过，离屏截图展示亮灯前后反差且文案硬门禁通过。
4. **本轮收尾必须做**：
   - 用通俗中文向制作人汇报：改了什么、怎么双击/按 ▶ 试玩、实际截图与发现的限制。
   - 更新本文件与 [docs/ROADMAP.md](./docs/ROADMAP.md)，执行门禁审查后自动 `git add -A`、`git commit`、`git push`。

---

## 二、当前环境与资产现状（2026-12-22 核验）

| 项 | 状态 | 说明 |
|---|---|---|
| **主工程目录** | `unreal-lakeside/` | `godot-lakeside/` 已冻结为参考原型；`style-lakeside/` 已按制作人决定删除 |
| **引擎与渲染** | **就绪** | UE `5.9.0`（CL `61469031`）+ `D3D12` + `SM6`（Nanite 可用）+ 软件 Lumen + TSR |
| **C++ 工具链** | **就绪** | VS 2022 Build Tools `17.14.38010.16`（MSVC `14.44.35230.0`）+ Win11 SDK `10.0.26100.0` + **`.NET Framework 4.8 SDK`** + `UnrealEditor-LakesideCottageUE.dll` 编译 `0 Error` |
| **官方 MCP** | **就绪** | 统一空闲端口 **`http://127.0.0.1:8090/mcp`**（Antigravity / OpenCode / Codex 全对齐） |
| **快捷启动** | **就绪** | 根目录双击 [Open-UE-Editor.cmd](../Open-UE-Editor.cmd) 一键启动带 `.uproject` 与 `8090` 端口的编辑器 |
| **已有场景** | **M1.5 大宅与密林升级完成（含 Fab 主卧 + 电竞房 + 显存/Lumen 调优）** | `Content/Maps/Lakeside_Main.umap`（海岸新月形海湾与木栈道 → 白蓝涂装 `Cessna 172` 降落点 → 1,767+ 棵茂密高松 + 16 株 Quixel `Megaplants Baltic Pine` + 55 株 `Bracken Fern` 遮天蔽日森林步道 + `TidewatchLite` 跨溪木栈道 → 高处 Reveal 豁口 → **100.8 m² 现代北欧木石湖畔大宅**【**2026-12-22 精修**：`r.LumenScene.SurfaceCache.AtlasSize=4096` + `CardMaxTexelDensity=0.15` + `r.Streaming.PoolSize=1800` 同时解决 Lumen 图集超量与显存告警；不锈钢法式双门冰箱移至北台柜东侧并加顶柜、后门 `Door_Back` 改为北铰链向北墙内平开，留出 149cm 净空通道（注：Fab `Infinity Refrigerator` 卖家包含 uproject/uplugin 被编辑器拒导，保留自建精修不锈钢法式冰箱）；主卧换装 Fab `Modern Luxury Bed 3` 全套 7 件高模床具 + Poly Haven `ClassicNightstand_01` 与亚麻陶瓷台灯 + 竖纹木格栅；书房升级为 Fab `L-Shaped Corner Desk` + `Gaming Chair White` + 双屏 `Realistic Computer Monitor` + `Gaming Keyboard 60 Percent` + Dekogon `Apartment Tech Props`（主机/音箱/鼠标/鼠标垫/耳机/台灯）+ 克制青紫氛围灯；客厅/餐厅/厨房换装 Poly Haven `sofa_03` / `modern_coffee_table_01` / `mid_century_lounge_chair` / `dining_chair_02` / `bar_chair_round_01`】+ 内湖 + 对岸老顾棚屋与栈桥；`T` 键切换白天/黄昏/蓝调暮夜） |
| **本地 Fab 资产** | **已就绪（Git 忽略）** | `Cessna 172 Aircraft`（CC-BY）、`TidewatchLite` 木栈道套件、`Megaplants: Baltic Pine / Bracken Fern / Common Bulrush`、`Modular_Rural_Cabin`；`ProceduralVegetationEditor` + `DynamicWind` + `r.Nanite.Foliage=1` 已启用 |
| **待制作人补测** | 待办 | 前台 1080p Play（PIE）真实帧率实测、从海岸徒步走到小屋的节奏体感，以及 `T` 键切换白天/黄昏/蓝调暮夜观感 |

---

## 三、M0–M6 进度看板

| 里程碑 | 目标 | 状态 |
|---|---|---|
| **Env** | UE 5.9 + VS BuildTools + SM6 + MCP `8090` + 文档/技能迁移 | **已完成** |
| **M0** | C++ 工程骨架 + EnhancedInput 第一人称徒步 + 门/灯/座椅交互 | **已完成**（待制作人前台 PIE 试玩补测 FPS） |
| **M1** | 海岸飞机降落点 + 徒步 Reveal 动线 + Megaplants/木栈道 + DynamicWind 试点 + 3 时段光影 | **已完成**（待制作人前台 PIE 试玩补测 FPS 与徒步体感；`Megaplants Baltic Pine` 成树待 M2 替换） |
| **M2** | 翻新六动词（清理/污渍 Decal/修补/刷漆/搬运/家具摆放） | **已完成**（7 张 1920×1080 Before/Half/After 截图留档 `docs/verification/m2_renovation/`；待制作人前台 PIE 试玩体感） |
| **M3** | 极简经济 `¥` + 原子存档 + 老顾首单 + Horizon Beacon 亮灯 | **下一步（待开干）** |
| **M4** | 简洁现代 UI（HUD + 手机 + 窗前电脑 Lakeside OS） | 未开始 |
| **M5** | 真实 CC0 自然声学（低通隔音）+ 微动态粒子 + 审美收口 | 未开始 |
| **M6** | 30 分钟垂直切片制作人完整试玩验收（Go/No-Go） | 未开始 |

---

## 四、给新 Agent 的必查链接
- 开发与 MCP 红线：[AGENTS.md](./AGENTS.md)
- 产品与架构蓝图：[docs/UE5_BLUEPRINT.md](./docs/UE5_BLUEPRINT.md)
- 详细里程碑：[docs/ROADMAP.md](./docs/ROADMAP.md)
- 10 张室内外视觉基准图：[../docs/references/interior_vision/README.md](../docs/references/interior_vision/README.md)
- 场景设计目标：[docs/SCENE_DESIGN.md](./docs/SCENE_DESIGN.md)
- MCP 实测与避坑日志：[docs/MCP_SETUP.md](./docs/MCP_SETUP.md)
- 实测性能与验收记录：[docs/VERIFICATION.md](./docs/VERIFICATION.md)
- 一键环境自检：`python unreal-lakeside/Tools/check_env.py`
