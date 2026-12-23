# UE 5.9 验证记录

本文件记录环境事实、阻塞处理、交付状态和实测数据。没有装机实测的内容标为待验证，不用文档描述代替运行结果。

## 2026-12-23 第四轮 1K/2K/4K 帧率红线达标优化

按制作人要求（1K 均 90 / 低 60；2K、4K 均 60 / 低 40–45，保画质），完成地图阴影审计与三轮隔离桌面稳态扫测（`sweep-1440-3fs2d7on`、`sweep2-1440-q1qp2sm3`、`sweep3-1080-zfn6cirm`），切换原生 TAA 并收敛阴影与 Lumen 采样预算（保留松针背光透射与 4096 图集，放弃让远冠略薄的 `NaniteLODBias=4`）。最终完整徒步实测：`1080-zq0a6y71` **115.4 FPS（1% Low 90.4，3232 MB）**、`1440-mkoaj_k6` **80.6 FPS（1% Low 68.2，3522 MB）**、`2160-0_7m55ly` **74.0 FPS（1% Low 62.5，3643 MB）**，11 项 CVar 全部在日志核实生效。终版 1440p 室内截图 `final-lodge-1440-udv886_y` 及桥面/松林截图留档 `docs/verification/perf_target/` 已逐张目视通过。详见[显示与徒步实测](DISPLAY_QA.md)。

## 2026-12-23 翻新垃圾道具与废料筐模型升级

制作人确认 `2401d65` 试玩无异常、植物自然、房间无闪烁。本轮将 `M2_Trash_Box1`、`M2_Trash_Box2`、`M2_Trash_Bag` 与 `M2_TrashBin_Living` 由纯色立方体/圆柱升级为真实模型（运行时按标签软加载，保留基础形状兜底并清空旧材质覆盖）：`Cardboard_Box_Open_1`（0.50 倍）、`Wooden_Crate_1`（0.82 倍）、自绘扎口废料袋 `SM_TrashBag_Tied`（2904 面含简单碰撞，`MI_TrashBag_Dark` 粗糙度 0.54）、`Plastic_Trash_Bin_Bin`（0.50 倍，挪至 `(-368, 150, 36)` 避开 `Plant_Bush_1` 垂叶）。隔离桌面 `-TrashShot` 两轮复验（终轮 `trash-shot2-u30nbmqs`，`EXIT 0`）：4 件均 `minZ=36.00 cm` 贴地，`TrashFlow held=1 cleared=1 reset=1`。3 张实机 GPU 截图留档 `docs/verification/m5_props/`（`trash_boxes.jpg` / `trash_bag.jpg` / `trash_bin.jpg`）已逐张目视无穿模、无锯齿折口，可见 HUD 文案全部自然无分隔符；`check_copy.py` 53 文件 161 条中文字面量通过。

## 2026-12-23 第三轮 Lumen 异步时间线与预算优化

在隔离桌面先后运行 `-BridgeProbe` 三轮（`bridge-probe-kz0_k7o8`、`bridge-gi-78wsp00n`、`bridge-fol-3c36_er1`，均 EXIT 0 且 0 error）定位 Compute 队列软件 Lumen 瓶颈，随后将保留 `TwoSidedFoliageBackfaceDiffuse=1` 与 `SurfaceCache.AtlasSize=4096` 的 High 档采样/缓存/半透明体积预算写入 `Config/DefaultScalability.ini`。复测完整徒步 4 轮：`1440-u0wqyl0t`（3715 帧，本地显存峰值 3670 MB）、`1440-q23cc38b`（`bias=2` 隔离试验，3858 帧，3669 MB）、`2160-c4gnlef1`（3553 帧，3777 MB）、`900-947nbz3a`（6197 帧，3155 MB），均走完 13 路标并按 E 开门进出小屋。另用 `-LodgeShot`（`lodge-shot-vp9pj5us` 与 `lodge-shot2-f48f1n2v`，后者正常退出 EXIT 0）检查 2K 室内朝湖与客厅墙面/地板画面，无明显噪点或斑驳。`check_copy.py` 复核 53 个文件 161 条中文字面量通过。详见[显示与徒步实测](DISPLAY_QA.md)。

## 2026-12-23 原生 2K 徒步对照

首次后台运行与试玩重叠，停止后台进程并排除该轮。随后独立运行 1440-33oyj9h0 和 1440-4rld9790，分别采到 2996 和 3099 帧。UE CSV 的本地显存峰值分别为 3809 和 3802 MB，PhysicalUsedMB 峰值分别为 8803 和 8806 MB。两轮均在 DisplayTrial 走完 13 个路标，按 E 开门后进屋并返回室外。结果为 ok，日志摘要各 0 错误、32 条警告。见[分段记录](DISPLAY_QA.md)。仅修改测试脚本与文档，未更改游戏画面或存档。

## 环境事实

- 工作站显卡为 NVIDIA GeForce RTX 5060 Laptop GPU，显存 8151MiB，驱动版本 616.56。
- 处理器为 Intel Core Ultra 9 285H，总物理内存约 33.8GB（PerfToolset.GetProcessMemory 实测 totalPhysicalBytes）。
- D 盘剩余约 348GB，C 盘剩余约 262GB（安装期记录；本轮 Fab 包导入约 1.58GB）。
- Epic Games Launcher 已安装，位置在 `D:\Epic Games\Launcher`。
- Unreal Engine 5.9.0 已安装，Changelist 61469031，位于 D 盘 ue5.9 文件夹下的 UE_5.9 子目录。官方 Unreal MCP 已启用并通过实测，详见 docs/MCP_SETUP.md。
- Visual Studio 未安装。本工程是纯蓝图工程，不需要 VS 才能打开和运行。
- UE 5.9 正式版于 2026 年 12 月 10 日发布，内置 Unreal MCP、Unreal Assistant、Fab Agent API 和 Unreal Insights MCP 入口。降级到旧版本不符合本轮要求，不做降级。

## 正式开发启动（2026-12-21）

- 编辑器启动命令（仓库根目录执行，必须带工程文件）：
  `& 'D:\ue5.9\UE_5.9\Engine\Binaries\Win64\UnrealEditor.exe' 'D:\Lakeside-Cottage\unreal-lakeside\LakesideCottageUE.uproject' -ModelContextProtocolPort=8090`
- 坑（实测发生并已恢复）：裸启动 `UnrealEditor.exe` 不带工程时，编辑器使用 AppData 伪工程（`C:/Users/markx/AppData/Local/UnrealEngine/5.9/`，`unreal.Paths.project_dir()` 实测），MCP 能连通但导入资产不落仓库。用 MCP 的 ExitEditor 正常退出后按上面命令重启，在仓库工程内重跑导入与建景脚本，全部落盘到 `Content/`。
- 技能加载：经 `ToolsetRegistry.AgentSkillToolset.ListSkills/GetSkills` 实测加载 PlacingActors、DefaultOutdoorLighting、MaterialBasics 三个官方 Agent Skills（路径分别为 `/EditorToolset/Python/editor_toolset/skills/placing_actors_PY.PlacingActorsSkill` 等）。要点已应用：物理物贴地、光照只改组件属性、材质先找现成再建新材质。
- Rotator 坑：UE Python 的 `unreal.Rotator(roll, pitch, yaw)` 位置参数顺序是 roll 在前（实测 `Rotator(10,20,30)` 得到 roll=10, pitch=20, yaw=30）。本工程所有 Rotator 已改用关键字参数，见 `Tools/build_lakeside_v1.py`。

## Fab 核价与下载（Modular Rural Cabins）

- 活页核价（2026-12-21）：Fab 商品页 JSON-LD `price: 0.0`、页面显示 Free 与「FREE FOREVER」；FabToolset.GetFabListingDetails 返回 Personal、Professional 两档 license 均为 free；SearchFabListings 返回 `free: true`，评分 4.83（83 条）。结论：免费，符合下载条件。链接：https://www.fab.com/listings/508fe84a-4976-4cfe-9a40-c2b9533da601
- EULA 门槛：直接 InstallFabListing 被拒（须在编辑器 Fab 页签接受 Fab EULA）。Agent 不能代用户接受许可，未自行点击。
- 制作人将商品加入库后，SearchFabMyLibrary 返回 installable=true，InstallFabListing 返回 handed-to-editor（content）。下载经 %TEMP%\FabLibrary 分块落盘约 1.49GB，日志 `Fab workflow completed`，导入 `Content/Modular_Rural_Cabin/` 共 582 个资产约 1.58GB（含 Maps/Rural_Cabins 等 5 张示例关卡、SM_Pine_Tree_01~05 松树、模块化墙体/门廊蓝图）。
- 该目录为 Fab 标准许可的第三方内容，只留在本地：`.gitignore` 已排除 `Content/Modular_Rural_Cabin/` 与可再生的 `Content/CC0Import/`，不进 Git。仓库只提交自有地图、自建材质与脚本。

## 场景交付（Lakeside_Main，413 Actor；Fab 小屋版）

构建脚本 `Tools/build_lakeside_v1.py`（先跑 `Tools/import_cc0.py` 导入 CC0 模型与贴图）。组成：

- 住宅：Fab Modular Rural Cabins 模块在代码内组装的原木小屋（真实网格，非盒子模型），4m 深 × 8m 长，双坡锈红金属屋顶，门廊朝湖（-X），门洞打开可进屋。模块网格由实测包围盒与探针截图确定（墙体沿 Y、屋顶整段双坡、Bottom_Extender 做地基裙边），组装脚本见 `Tools/build_lakeside_v1.py` 房屋段（迭代 provenance 见 `Tools/assemble_cabin_test.py`）。Mint 湖屋已退役为历史第一版（其截图保留在 git 历史中）。
- 环境：CC0 PBR 草皮/木板/岩石平面（双轴 UV 材质）、自建湖面水材质（粗糙度 0.07 + 大尺度法线扰动）、石砌岸坡与台阶、CC0 散布的灌木/苔石/倒木/树桩（确定性种子，共 236 个散布与远景），以及 Fab 的 5 种松树网格散布 128 棵（屋后 30、南北侧 24、对岸 70、近岸画框 4）。
- 光照：DirectionalLight（大气太阳）+ SkyAtmosphere + SkyLight 实时捕获 + ExponentialHeightFog + 未绑定 PostProcessVolume（默认自动曝光；手动 AEM_MANUAL 会让编辑器/PIE 视口近黑，已实测弃用）。黄昏为临时状态脚本 `Tools/apply_dusk.py`（太阳低角度暖光、门廊灯、蓝调曝光，拍完不落盘）。
- 机位（CineCameraActor 与截图共用）：`Cam_HeroExterior`、`Cam_LakeDusk`、`Cam_TerraceView`、`Cam_Interior`。

### Fab 小屋的取舍

示例关卡自带小屋是锈顶杂物堆积的美式破败乡间小屋（图 `docs/verification/fab_showcase_cabin.png`，机位来自示例关卡 CineCameraActor1），不直接搬用。正确路径是量测模块后自组装：Wall_Door_Windows_8m（下层门窗墙）+ Wall_Window_4m（端墙）+ Wall_Pillar + Bottom_Extender_4m（地基）+ Roof_End_Left/Right_4m（整段双坡屋顶，含山墙端）+ Porch_4x4m/Porch_Roof_4x4m。组装迭代中实测并修正的关键点：墙体沿本地 Y 轴、屋顶整段件跨度 491cm 决定 4m 深网格、Roof_End 的三角面需落在外端、门叶组件 `Door_01` 单独隐藏开门（不得误藏主墙组件）。第一版 Mint 住宅已由该组装小屋取代。

### 室内验收（已达成）

组装小屋为真实可进入结构：`interior_day.png` 为屋内眼高位透过打开的前门望湖（蓝灰木板内墙、门洞、窗框与湖面松林带），PIE 出生点亦在屋内门口（`PlayerStart_Main` 于 (120,0,328) 朝湖）。门叶以隐藏 `Door_01` 组件实现开放（主墙组件保持可见，已用组件清单探针核对），且同步关闭其碰撞（`set_collision_enabled(NO_COLLISION)`；UE 5.9 无 `collision_enabled` 属性，须用方法）。复核：TraceWorld 自屋内向门外水平射线（z=250/300）无命中，门洞可直接走通（2026-12-21）。室内含 Fab 道具松木桌椅（Props 静态网格按包围盒底面贴地）与 3 盏暖色点光源。

## 实机截图（真实 GPU，SceneCaptureToolset 离屏 Lit 模式，1920×1080）

目录 `docs/verification/`，全部由编辑器 GPU 渲染（Forward/D3D12，Lumen 全局光照与反射，TSR）：

| 文件 | 内容 | 状态 |
| --- | --- | --- |
| hero_day.png | 白天外景：住宅、木基座、身后与两侧 Fab 松林 | 已拍 |
| terrace_day.png | 岸边望湖：水面、岩岸、对岸松林带 | 已拍 |
| interior_day.png | 室内透过打开的前门望湖：蓝灰木板内墙、门框、湖面与对岸松林 | 已拍（真实室内） |
| dusk_lake.png | 黄昏湖面回望住宅：蓝调天空、松林剪影、暖灯与灯笼、水面反光 | 已拍 |
| dusk_hero.png | 黄昏近景外貌 | 已拍 |
| fab_showcase_cabin.png | Fab 示例关卡 CineCameraActor1 实拍，用于小屋风格评估 | 评估留档 |

## 性能数据（RTX 5060 Laptop：实测成本 + 帧率估算）

测量方式说明：本轮编辑器窗口位于 OpenCode 之后，Slate 后台节流使引擎主循环锁在 333ms/帧（实测 frameMs 持续 333.33），SetForegroundWindow 被系统前台锁拒绝，实时 PIE 帧率在本会话内无法无侵入测出。因此下表给实测的逐帧 GPU 成本与显存，FPS 只给基于帧成本的估算区间，不冒充实测帧率。

| 指标 | 实测值 | 方法 |
| --- | --- | --- |
| GPU 图形队列每帧 | 2.67ms（SceneRender 2.01ms、延迟光照 0.35ms、后处理 0.39ms、Slate 0.38ms；分层为嵌套结构且队列可重叠，分项不可直接相加） | PerfToolset.GpuProfilerToolset.TriggerGPUProfile，编辑器视口 1520×826（内部工作分辨率 1339×728），外景机位 |
| GPU 每帧（GetFrameTimings 采样） | 0.58–3.61ms（多帧采样区间） | PerfToolset.StatsToolset.GetFrameTimings |
| 游戏线程每帧 | 空闲约 6.5–9.3ms（捕获操作瞬间有 27ms 峰值采样） | 同上 |
| 显存占用 | 1949–1955MiB（整卡，含编辑器进程；会话开始空载编辑器基线 1478MiB，场景增量约 0.48GB）；纹理池上限配置 2500MB | nvidia-smi |
| 内存占用 | 编辑器进程物理内存已用 5.41GB（峰值 6.0GB） | PerfToolset.MemoryToolset.GetProcessMemory |
| 帧率估算（非实测） | 1080p 下 GPU 帧成本按像素比外推约 4–6ms，16.7ms 预算内余量充足，预期可达 60 FPS 上限；须以编辑器前台 PIE 复测为准 | 外推，仅作预算判断 |

结论：渲染管线（Lumen + TSR；Fab 松树为卖家声明的 Nanite-ready，本轮未在资产级单独回读验证）在编辑器视口工作分辨率（1339×728）下 GPU 帧成本约 2.7ms；1080p 数字为像素比外推估算，待编辑器前台 PIE 复测确认后才能下 1080p 结论。当前短板是场景内容上限（湖面为单平面水材质、远景为平面 + 散布而非真实地形起伏、室内家具仍少）。注：帧成本在 Mint 版场景测得；Fab 小屋版为 413 个 Actor、同一材质族，成本量级相同，正式帧率仍以当前版前台 PIE 复测为准。

## 七项交付状态

| 交付项 | 状态 | 说明 |
| --- | --- | --- |
| 可运行的湖景住宅试玩版本 | 已交付（Fab 小屋版） | `Content/Maps/Lakeside_Main.umap`（413 Actor），PIE 出生点在屋内门口，可第一人称走进房间、走出门洞到门廊、绕湖飞行；任务/经济等玩法系统不在本轮范围 |
| 多角度真实 GPU 截图 | 已交付 | 白天外景、岸边望湖、黄昏湖面、黄昏近景、室内望湖共 5 张 1920×1080 离屏实拍 + Fab 评估留档 1 张 |
| 与 Godot 样板间的同类对比 | 待补 | 本轮未在同机位复拍 Godot 画面（两边机位均已命名，待安排同机位双拍后对比） |
| 帧率和显存数据 | 已交付（口径如上） | GPU 帧成本、显存、内存实测齐备；绝对 FPS 受后台节流限制，给出估算与复测方法 |
| 耗时和成本记录 | 已更新 | 资产费用 0 元（CC0 + 免费 Fab）；人工介入共 2 次：引擎安装登录、Fab 加入库接受许可 |
| 自动化工具可用性 | 已实测 | 原生 MCP（list/describe/call）全通；技能加载、Fab 搜索/详情/安装/下载导入、建景 Python、离屏截图、GPU Profiler、Stats 与 Memory 工具集均实测可用 |
| 是否迁移引擎的建议 | 条件性建议 | UE 5.9 + Lumen 的写实湖景路径在本机成立（截图与帧成本为据），建议继续 UE 线；Fab 模块小屋 + 真室内已在本版落地，最终定论还差编辑器前台 PIE 复测帧率 |

## 自动化工作流测试清单（本轮正式开发新增）

- FabToolset 搜索、详情、我的库、安装：通过。免费核价三方一致（活页、详情接口、搜索接口）；EULA 门槛按提示由制作人处理，未代接受。
- Fab 下载并导入工程：通过。582 资产落盘 `Content/Modular_Rural_Cabin`，示例关卡可载入（1151 Actor），松树网格可直接复用作散布（128 棵已进场景）。
- Agent Skills：通过。ListSkills/GetSkills 加载 PlacingActors、DefaultOutdoorLighting、MaterialBasics。
- 1920×1080 实机截图：通过。SceneCaptureToolset.Capture（Lit 模式）+ `Tools/capture_shots.py` 本地落盘 6 张。
- PerfToolset GPU Profiler / Stats / Memory：通过。GPU 帧树、帧时间、进程内存均取回真实数值。
- Unreal Assistant 面板接入：未验证。终端直连路径满足需要，面板方式后续可选。
- Unreal Insights MCP 启停追踪：未验证。本轮以 PerfToolset 代测，Insights 留待性能深挖阶段。

## 成本记录

- 资产费用：0 元。本轮只使用 CC0（Poly Haven、Mint 1.0）和免费 Fab 资产（Modular Rural Cabins，$0）。
- 人工介入：2 次。制作人登录并安装 UE 5.9（此前）；制作人接受 Fab EULA 并将 Modular Rural Cabins 加入库（本轮）。
- Git 边界：`Content/Modular_Rural_Cabin/`（Fab 标准许可，1.58GB）与 `Content/CC0Import/`（可再生导入缓存）已由 `.gitignore` 排除在版本库外；提交包含自有地图、材质、脚本、文档与验收截图。`godot-lakeside/` 本轮零修改（git status 核对干净）。
- Token 消耗：由会话平台统计，本文件不估算。

## 附录：性能原始采样（会话直录，2026-12-21）

以下为工具原始回读的节选，供复核正文表格数字（完整 GPU 帧树由 PerfToolset.GpuProfilerToolset.TriggerGPUProfile 返回，含 Scene/ShadowDepths/LightCompositionTasks 等嵌套项）：

```text
GpuProfilerToolset (Graphics queue): InclusiveMs 2.67
  Frame: SceneRender - ViewFamilies 2.005ms (Scene 1.874ms,
    ShadowDepths 0.202ms, RenderDeferredLighting 0.350ms,
    TranslucencyLightingVolume 0.185ms, DiffuseIndirectAndAO 0.114ms)
  PostProcessing 0.386ms; RenderGraphExecute - Slate 0.381ms
StatsToolset.GetFrameTimings samples:
  {frameMs: 333.33, gameThreadMs: 9.31, gpuMs: 3.61}
  {frameMs: 333.33, gameThreadMs: 6.52, gpuMs: 0.58}
  {frameMs: 333.33, gameThreadMs: 27.10 (捕获操作帧), gpuMs: 2.59}
nvidia-smi (during scene load): 2030 MiB / 1949 MiB / 1955 MiB,
  util 0% (编辑器后台节流，见正文测量说明), power ~10-12W
MemoryToolset.GetProcessMemory:
  usedPhysicalBytes 5406367744 (5.41GB), peak 6002642944 (6.00GB),
  totalPhysicalBytes 33752997888 (33.8GB)
Editor viewport: 1520x826 (ListEditorViewports), camera hero
  (-4600,-3300,1050) pitch -5.75 yaw 35.66
```
