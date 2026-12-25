# Lakeside Cottage — UE 5.9 (`unreal-lakeside/`) 主项目开发指南

**玩家文案是验收第一道硬门禁。画面中出现 AI 式分隔符（间隔号、三角符号、竖线、斜杠、破折号）、拼接提示或生硬套话，一律不予验收、提交或推送。** 完整规则见 [docs/UE5_BLUEPRINT.md](./docs/UE5_BLUEPRINT.md#3-玩家文案硬门禁所有-agent-必读)。

## 0. 自动接力与制作人协作契约（所有新 Agent 必读）
- **唯一入口**：新窗口收到「**继续**」「**接着做**」时，依次阅读：
  1. [HANDOFF.md](./HANDOFF.md)（直接执行其中「二、下一条任务」）
  2. 本文件（`unreal-lakeside/AGENTS.md`）
  3. [docs/UE5_BLUEPRINT.md](./docs/UE5_BLUEPRINT.md)（v3.0 徒步 + 装修唯一权威蓝图）
  4. [docs/ROADMAP.md](./docs/ROADMAP.md)
- **面向零技术背景制作人**：制作人只需规划愿景、表达感受与最终试玩拍板。Agent **不要抛出一堆技术选项**，直接按最佳方案落地、编译、截图、查日志、修问题；仅在必须由制作人本人点击的外部授权（如 Fab EULA 许可）时用通俗大白话说明，不主动催促前台试玩或阶段性确认。
- **收尾纪律**：每轮完成后更新 [HANDOFF.md](./HANDOFF.md) 与 [docs/ROADMAP.md](./docs/ROADMAP.md)，通过门禁审查后自动 `git add -- <本次文件>`、`git commit`、`git push` 并核对远程已同步；单轮任务单另有先审后推等明确指令时以该轮指令为准。
- **Turbo 双线扩建（2026-12-25 制作人授权）**：不再以 M6 试玩作为扩建前置，不再原地微打磨，每次「继续」按「装修加徒步」双线并行大步推进新内容；主观手感与美感留待制作人自然试玩反馈，不代签。文案门禁、隔离测试、真实存档保护与资产授权红线不变。
- **建筑审美规范**：设计新房屋与室内硬装/软装前必先检索真实设计师参考图并遵循 [docs/ARCHITECTURAL_AESTHETIC_GUIDE.md](./docs/ARCHITECTURAL_AESTHETIC_GUIDE.md)。
- **Blender 资产协作规矩**：开发新家具、灯具或定制建筑构件时，若遇到 ① 商城缺少单体可摆网格（如合并灯座与灯罩的暖灯）② 构件靠基础几何体拼装过粗糙 ③ 现成 CC0/Fab 模型轴心、比例、材质槽或 `UCX_` 碰撞体不合规，优先通过官方 **Blender Lab MCP** 在 Blender 中建模、合并或修整并视觉核验渲染图，再导出导入 UE 5.9；严禁调用 `read_factory_settings()` 或安装非官方第三方同名包。若当前会话尚未连上 Blender，不阻塞双线开发，先用现成合规资产推进并在汇报中提醒制作人打开 Blender 并启动插件。
- **交接与文档卫生规则**：[HANDOFF.md](./HANDOFF.md) 与 [docs/ROADMAP.md](./docs/ROADMAP.md) 禁止追加大段回忆性流水账、微修复日记或等待确认类废话，只维护精确基线、关键路径与坐标参数、硬约束和下一波可直接执行的指令。Turbo 双线授权下，完成里程碑或收尾后直接同步文档并推进下一波，不向制作人索取阶段性确认或试玩前置门禁；若已规划波次全部完成且收到「继续」，必须自动依据 [docs/UE5_BLUEPRINT.md](./docs/UE5_BLUEPRINT.md) 与核心主题（慢节奏湖畔徒步加写实装修归家）规划并启动下一波双线内容，不得原地打转。技术验证与主观体验分开记账，主观项留待制作人自然试玩。文案门禁、入口校验、后台隔离测试、真实存档保护、差异审查和资产边界等现有硬门禁一字不弱化。

## 验证范围

命令以仓库根目录为起点。默认后台执行，保护用户桌面、真实存档与他人改动。仅限制作人本人给出试玩结论。
- 文案先运行 `python -B unreal-lakeside/Tools/check_copy.py`。它只查 C++ 中文字符串。另查 UMG、蓝图、字符串表与运行时拼接，实际打开含 UI 的游戏画面逐句审读。纯场景截图不覆盖 HUD。
- C++ 按编译技能验证，画面改动核对受影响的离屏实机截图，交互检查真实操作与状态恢复。重要改动遵循蓝图第 6 节，无法实测的部分明确留待验证。
- 入口或技能变动运行 `python -B unreal-lakeside/Tools/check_routes.py`，纯文档维护不改变试玩进度。

## 1. 本机已就绪工具链（2026-12-22 核验）
- **引擎**：Unreal Engine `5.9.0`（Changelist `61469031`），路径 `D:\ue5.9\UE_5.9\`
- **C++ 工具链**：VS 2022 Build Tools `17.14.38010.16`（MSVC `14.44.35230.0`，Windows 11 SDK `10.0.26100.0`，`.NET 4.8 Targeting Pack`），`UBT Win64 VALID`
- **渲染管线**：默认 RHI `DirectX 12`，目标着色器格式 `SM6`（`PCD3D_SM6`），Nanite + 软件 Lumen + TSR；基准 **RTX 5060 Laptop 8GB**，纹理池 `2500MB`（`1080p` 目标白天 ≥60 FPS、黄昏 ≥45 FPS）
- **架构路线**：**C++ Core（`Source/LakesideCottageUE/`）+ Blueprint/UMG 薄壳 + Official Unreal MCP（`8090`）**，零历史技术债
- **一键自检**：`python unreal-lakeside/Tools/check_env.py`
- **一键启动编辑器**：双击仓库根目录 [Open-UE-Editor.cmd](../Open-UE-Editor.cmd)

## 2. UE 5.9 Skills 按需路由表（严禁开场全读）

仅在命中对应任务时读取该 `SKILL.md`（优先加载 1–2 个，不浪费上下文）：

| 触发场景 | Skill 路径 / 名称 | 核心职责 |
|---|---|---|
| 家具、道具摆放与穿模 | `ue59-spatial-layout` | 测支撑面、轴心、包围盒与实际接触 |
| 室内外构图、生活感、空间分区 | `ue59-environment-art` | 对照十张参考图排主次 |
| 徒步路线、门洞、迷路或卡关 | `ue59-level-design` | 实测净空、往返与顺序 |
| 选择模型或替换占位物 | `ue59-asset-curation` | 核对授权、风格、尺度和成本 |
| 检查截图、翻新对比、指出画面问题 | `ue59-visual-review` | 分辨可见问题与推测原因 |
| 新增/修改 C++、`.Build.cs`、`.Target.cs`、`.uproject` 或排查编译 | `ue59-cpp-build`（`../.agents/skills/ue59-cpp-build/SKILL.md`） | 内存/GC/头文件规范、分级 `Build.bat` 编译阶梯 |
| 通过 MCP 操作运行中的编辑器、Python 建景、Fab 下载 | `ue59-mcp-workflow`（`../.agents/skills/ue59-mcp-workflow/SKILL.md`） | 端口 `8090`、发现模式、`Rotator`/碰撞/属性红线 |
| 调整光照、后处理、材质、Water、PCG 植被、复刻参考图氛围 | `ue59-lumen-visuals`（`../.agents/skills/ue59-lumen-visuals/SKILL.md`） | RTX 5060 Lumen/Nanite/SM6 调优与防黑屏规范 |
| 制作 HUD、手机、窗前家用电脑（Lakeside OS）或改玩家文字 | `ue59-ui-umg`（`../.agents/skills/ue59-ui-umg/SKILL.md`） | C++ ViewModel + 委托驱动 UMG + 文案硬门禁 |
| 无头运行、日志/崩溃分诊、离屏 GPU 截图、提交验收 | `ue59-qa-triage`（`../.agents/skills/ue59-qa-triage/SKILL.md`） | `-AgentMode`、`ue_log_digest.py`、`SceneCaptureToolset`、Git 边界 |
| 深度编译诊断 / 无头运行 / 日志分诊 / 包体与着色器瘦身（UE 5.9 官方内置） | `D:\ue5.9\UE_5.9\Engine\Extras\AgentTools\Skills\` | `unreal-build-diagnosis`、`unreal-headless-run`、`unreal-log-triage`、`unreal-trim` |
| 玩法改动前设计审查 / 经济平衡 / 剧情口吻 / 节奏规划 / 竞品分析 | `gd-design-review` / `gd-economy-balance` / `gd-narrative-design` / `gd-pacing-progression` / `gd-game-analysis` | 按 UE 当前实现核对的策划 Skills（仍在 `../.agents/skills/`） |
| 交互手感与玩法闭环 | `game-feel`、`game-loop` | 实际操作反馈与节奏 |

技能文件都在仓库根目录 `.agents/skills/<技能名>/SKILL.md`。先读与当前问题最接近的一份，到下一个步骤再切换。例如“客厅太挤”先测通行和家具间隙，通行没问题再检查构图，改后复核画面。只调曝光直接读光照技能。具体测量命令见[场景检查](docs/SCENE_CHECKS.md)。

## 3. 官方 Unreal MCP 启动与红线
- **固定地址**：`http://127.0.0.1:8090/mcp`（Streamable HTTP，避开 `8000` 冲突；Antigravity / OpenCode / Codex 全对齐）。
- **必带工程参数启动**（禁止裸启动 `UnrealEditor.exe` 落入 AppData 伪工程）：
  ```powershell
  & 'D:\ue5.9\UE_5.9\Engine\Binaries\Win64\UnrealEditor.exe' 'D:\Lakeside-Cottage\unreal-lakeside\LakesideCottageUE.uproject' -ModelContextProtocolPort=8090
  ```
- **已踩坑红线**：
  1. 先复核 `unreal.Paths.project_dir()` 指向 `D:/Lakeside-Cottage/unreal-lakeside/`。
  2. `unreal.Rotator(roll=, pitch=, yaw=)` 一律用关键字参数。
  3. 关碰撞用 `set_collision_enabled(unreal.CollisionEnabled.NO_COLLISION)`，`SetVisibility` 不关碰撞。
  4. `PostProcessVolume` 禁用 `AEM_MANUAL` + bias（会让视口近黑，离屏截图却正常）。
  5. `ObjectToolset.SetProperties` 的 `values` 是 JSON 字符串；材质父级路径须带同名对象后缀。
  6. 验收截图用 `SceneCaptureToolset.Capture` 离屏 Lit 模式，不用带 UI 的 `CaptureEditorImage`。
  7. 关闭编辑器优先调 MCP `ExitEditor`；重链编辑器 DLL 前必须先关编辑器（或走 Live Coding）。
  8. 第三方 Fab 包（`Content/Modular_Rural_Cabin/`）、`Content/CC0Import/`、`Intermediate/`、`Saved/`、`Binaries/`、`DerivedDataCache/` 严禁提交 Git；接受 Fab EULA 必须由制作人本人点击。
  9. 二进制 `.uasset` / `.umap` 严禁用文本工具直接编辑。
  10. 涉及 **3 个及以上代码脚本（`.h`/`.cpp`/`.py`）** 或核心底层改动，提交前必须执行 1 轮只读 `git diff` 审查（修完 `Critical/High` 再推）。
