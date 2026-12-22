# 自动接力棒（HANDOFF · UE 5.9 主项目唯一入口）

> **致任意新会话 / 新 Agent**：当制作人只说「**继续**」或「**接着做**」时，你**只需读本文件** → [AGENTS.md](./AGENTS.md) → [docs/UE5_BLUEPRINT.md](./docs/UE5_BLUEPRINT.md) → [docs/ROADMAP.md](./docs/ROADMAP.md)，然后直接执行下方「**一、下一条任务**」。
> **制作人协作契约**：制作人专注规划愿景、提出感受与做最终试玩验收；**不要抛出一堆技术选项让制作人做决定**。技术实现、编译、截图、日志分诊、修复与推送由 Agent 全自动闭环，仅在需要制作人亲手点一下（如 Fab EULA 许可、前台 PIE 试玩体感）时用大白话清楚告知。

---

## 一、下一条任务（新窗口说“继续”直接开干）

**当前目标：完成 `M1` — 海岛抵达徒步动线与自然环境升级**

1. **开场 10 秒自检**：
   - 运行 `python unreal-lakeside/Tools/check_env.py`，确认 UE 5.9、VS 2022 Build Tools、Win11 SDK、`NetFx SDK 4.8`、`unreal-mcp :8090` 状态（若编辑器未开，运行根目录 `Open-UE-Editor.cmd`）。
   - 加载 `.agents/skills/ue59-lumen-visuals/SKILL.md` 与 `.agents/skills/ue59-mcp-workflow/SKILL.md`。
2. **本轮要交付的东西**（按 [UE5_BLUEPRINT.md](./docs/UE5_BLUEPRINT.md) §2.4 落实开局 8 分钟体验流）：
   - 规划海湖小岛地形骨架（预留 World Partition 扩展至海滨小镇），**先做精 M1 核心带**：海岸私人飞机降落点 → 120–220m 海岸林间徒步动线 → 高处观景豁口 Reveal → 自家湖景小屋 → 老顾棚屋/栈桥。
   - 通过 `FabToolset` 搜索并核价引入免费 **Quixel Megascans**（木石 PBR、礁石/苔石、倒木、碎石、翻新用污渍 Decals）、**Quixel Megaplants**（开启 `ProceduralVegetationEditor` + `Nanite Foliage`）及免费私人飞机/水上飞机资产（若需 Fab EULA，先提示制作人本人点击）。
   - 用 `Water` 插件替换单平面湖水，用 `PCG` 驱动森林/灌木/倒木/岩石散布，并同步修复现有小屋门廊屋顶悬空梁与山墙三角缝隙。
   - 小范围试点 UE 5.9 `DynamicWind`（角色 Push Capsule 实时拨开草木），用 `PerfToolset` 核查 RTX 5060 8GB 帧成本（异常则回退轻量 WPO 风吹）。
   - 固化白天 / 黄昏 / 蓝调暮夜 3 套无 `AEM_MANUAL` 黑屏问题的光影预设。
3. **M1 完成判据（Definition of Done）**：
   - 海岸出生回头可见飞机/停靠坪，沿步道 1.5–2.5 分钟徒步可在高处豁口完整 Reveal 自家小屋与内湖；
   - `SceneCaptureToolset.Capture` 1920×1080 离屏实拍涵盖海岸降落点、林间步道、豁口 Reveal、自家小屋（白天/黄昏）；
   - `PerfToolset` 帧成本与显存可控，`ue_log_digest.py` 无新增 Fatal/Error。
4. **本轮收尾必须做**：
   - 用通俗中文向制作人汇报：改了什么、怎么双击/按 ▶ 试玩、实际截图与发现的限制（提醒制作人顺便反馈前台 1080p Play 真实帧率）。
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
| **已有场景** | **可用底座** | `Content/Maps/Lakeside_Main.umap`（已接入 `ALakesideGameMode`、`Door_Front`/`Door_Back`、`Switch_Interior`/`Switch_Porch`、`Seat_TerraceBench`、`M_SwitchPlate`；见 `docs/verification/m0_*.png`） |
| **待制作人补测** | 待办 | 前台 1080p Play（PIE）真实帧率实测与 M0 步行/开关门/开关灯/坐下观景体感反馈 |

---

## 三、M0–M6 进度看板

| 里程碑 | 目标 | 状态 |
|---|---|---|
| **Env** | UE 5.9 + VS BuildTools + SM6 + MCP `8090` + 文档/技能迁移 | **已完成** |
| **M0** | C++ 工程骨架 + EnhancedInput 第一人称徒步 + 门/灯/座椅交互 | **已完成**（待制作人前台 PIE 试玩补测 FPS） |
| **M1** | 海岸飞机降落点 + 徒步 Reveal 动线 + Megascans/Megaplants/PCG + DynamicWind 试点 | **下一步（待开干）** |
| **M2** | 翻新六动词（清理/污渍 Decal/修补/刷漆/搬运/家具摆放） | 未开始 |
| **M3** | 极简经济 `¥` + 原子存档 + 老顾首单 + Horizon Beacon 亮灯 | 未开始 |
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
