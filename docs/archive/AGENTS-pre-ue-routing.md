> 历史原文，仅供查阅。下文中的任务、命令和路径已过期。请使用 [UE 当前交接](../../unreal-lakeside/HANDOFF.md)。

**玩家文案是验收第一道硬门禁。画面中出现 AI 式分隔符、拼接提示或生硬套话，一律不予验收、提交或推送。** 禁用间隔号、三角符号、竖线、斜杠、破折号等串联文案，不得换个符号规避。用自然短句或分行表达，任务写清眼下动作，对白按人物口吻写。

## 玩家文案（所有 Agent 必读）

新增、修改或审查游戏内文字前，遵循[UE 5.9 权威蓝图的玩家文案规范](unreal-lakeside/docs/UE5_BLUEPRINT.md#3-玩家文案硬门禁所有-agent-必读)。面向成人玩家，参考 GTA 系列的美式任务指引，用直白自然的中文写清当前动作。短提示默认不加句号，禁用间隔号，不堆标点，不哄玩家，不替玩家解说感受。适用于任务、对白、菜单、物品、试玩和临时占位文案。

验收必须检查实际画面中的全部可见文字，包括已有 HUD、字幕、快捷键、工单和临时提示。先运行 `python -B tools/capture/check_copy.py`，再逐张核对受影响的截图。发现违规先修改并复拍，自动检查通过不能替代逐句审读。

# Lakeside Cottage — 多 Agent 开发指南

> **当前唯一主开发目标（2026-12-22 起）**：**`unreal-lakeside/`**（**Unreal Engine 5.9**，C++ Core + Blueprint/UMG 薄壳 + Official Unreal MCP `:8090`）。
> - **新窗口说「继续」「接着做」时**：直接读取 **[unreal-lakeside/HANDOFF.md](./unreal-lakeside/HANDOFF.md)**、[unreal-lakeside/AGENTS.md](./unreal-lakeside/AGENTS.md) 与 **[unreal-lakeside/docs/UE5_BLUEPRINT.md](./unreal-lakeside/docs/UE5_BLUEPRINT.md)**（徒步 + 装修 v3.0 权威蓝图），双击 **[Open-UE-Editor.cmd](./Open-UE-Editor.cmd)** 可一键拉起 UE 5.9 编辑器与 MCP `8090`。
> - **`godot-lakeside/`**：已**冻结为定版参考原型**（保留完整历史代码与自动化回归工具供设计对照，除非制作人明确点名，否则不再往里加新功能）。
> - **`src/`**：旧版 Three.js 网页原型，仅作历史参考。
> - **`style-lakeside/`** 与 **`Play-StyleSlice.cmd`**：已按制作人决定删除（明确不走看火人风格化低模路线）。
>
> **迭代自动提交推送**：每项任务完成并通过相应验证后，自动执行 `git add -A`、`git commit` 并 `git push`（遵守各自目录的 `.gitignore` 与提交前审查门禁）。
>
> **产品愿景红线**：核心定位为 **写实自然徒步 + 《房产达人》式房屋翻新 + 轻度生活剧情 + `Horizon Beacon` 远景亮灯**；彻底放弃废土生存、夜晚防御、燃料扣耗与黄昏施工限时；`unreal-lakeside/` 零历史技术债干净重起。

---

## 以下为已冻结的 Godot 4.8 参考原型说明（保留备查）

## 单人开发与试玩

项目由用户独立开发，目前只有开发者本人试玩。日常开发不要求先试玩或招募其他玩家。Agent 负责后台验证，主观体验以开发者反馈为准。分开记录自动测试与个人体验，不把重复试玩算作多名玩家。Godot 历史蓝图已归档至 [docs/archive/REBOOT_BLUEPRINT.md](docs/archive/REBOOT_BLUEPRINT.md)。

## Game Development Skills 路由规则（按需加载）

本项目在 `.agents/skills/` 下维护一套轻量化游戏开发 Skills。**严禁在会话开始时一次性读取所有 Skill**；仅在当前任务命中下表触发条件时，按需读取对应 `SKILL.md`（单次任务通常只需加载 1–2 个），并仅在需要细节配方/清单时再读取其 `references/` 或 `templates/`。若 Skill 中的通用建议与本项目 `REBOOT_BLUEPRINT.md` v3.0、`AGENTS.md` 玩家文案门禁或 `tools/capture/capture.ps1` 隔离桌面验证纪律冲突，**一律以本项目规范为准**。

| 任务场景 / 触发条件 | 对应 Skill | 核心职责 |
|---|---|---|
| 调整自然光照、PBR 材质、湖水反射、天气雾效、场景氛围、画面发灰/像塑料/闪烁 | `game-visuals` | 将感性画面需求转为 Godot 4.8 Forward+ 渲染/材质/构图方案并对照实机截图 |
| 样板间视觉基准建设、系统性画质升级、翻新前后视觉反差打磨、实机截图打分 | `godot-aaa-graphics-builder` | 实机截图 0–3 分视觉评分卡与分层打磨（先形体→材质→光照→后处理） |
| 打磨清理、擦窗、修补、刷墙、搬运、家具摆放、门窗开关等操作手感与 ASMR 音画反馈 | `game-feel` | 第一人称慢节奏翻新交互手感、缓动、轻量反馈分级与防晕动症核查 |
| 审视“接单→翻新→交付→买家具→归家观景”核心闭环，或开展多轮体验驱动的小步迭代 | `game-loop` | 锚定四层正反馈循环，小步验证、按实机证据保留或回退 |
| 新增玩法/剧情机制/UI 流程，或修改共享状态/存档/跨模块信号**动手前** | `gd-design-review` | 改动前影响面与蓝图支柱/冻结红线审查（含 `system_map.py`），输出 Go/Park/Reject |
| 编写或修改主线引导、委托说明、人物对白、手机短信/来电、电脑邮件或剧情 Flag | `gd-narrative-design` | 轻剧情与环境叙事闭环、人物口吻、Flag 审计（`dialogue_audit.py`）与文案门禁 |
| 调整开局前 5–15 分钟引导（FTUE）、30 分钟垂直切片节奏、教学时机或解锁顺序 | `gd-pacing-progression` | 张弛节奏图、无痕教学复杂度曲线、欲望先行与解锁可达性检查 |
| 拆解《房产达人》等参考游戏、对比竞品玩法/经济/UX 并提炼可执行方案 | `gd-game-analysis` | 结构化拆解参考作品，输出“立刻采纳/原型验证/明确不采纳”决策表 |
| 调整委托报酬、讲究奖金、家具价格梯度（¥160–¥1,600）或工具升级性价比 | `gd-economy-balance` | 单货币来源与消耗建模、阶梯曲线验算（`economy_sim.py`）与防通胀/防死循环 |
| 改完画面/UI/场景/交互/存档后的实机验收、排查引擎报错或准备版本发布 | `godot-qa-release` | 隔离桌面真实 GPU 截图对比、文案门禁、`-Regression all` 与发布风险核查 |

> **体验优先铁律**：视觉优化必须基于 `tools/capture/capture.ps1` 实机截图对比，玩法与剧情优化必须服务真实玩家体验；严禁以代码量、系统数量或自动化全绿替代真实游玩感受。

## 视觉和交互验证

- 存档和剧情也会创建游戏窗口。必须从仓库根目录运行 `pwsh -NoProfile -File tools/capture/capture.ps1 -Regression all`（也可单选 save 或 story；无 `pwsh` 环境时回退系统自带 `powershell`），严禁直接用 Godot 执行测试脚本。Dummy 只静音。
- Windows 自动测试默认在后台运行。所有 Agent 通过下方 capture.ps1 或 review.py 启动图形测试，每次自动创建独立 Win32 桌面。禁止绕过入口直接在用户桌面运行游戏、切换桌面、模拟系统键鼠或自动弹出报告。隔离失败时保留日志，先排查，确需占用前台须用户明确同意。网页自动化默认用独立临时配置的本机 Chrome（Playwright `channel: 'chrome', headless: true`），需要已有登录态时遵循用户指定的会话和验收条件。
- 每次修改画质、模型、材质、灯光、天气、场景或 UI，先用同机位截基线，再复拍并用图片工具检查实际 PNG。使用 Godot 4.8 Forward+ 图形桌面，禁止用 headless 截图。玩家主存档由测试入口隔离。
- 从仓库根目录使用 `.\tools\capture\capture.ps1 -Fixed -Scenario scenarios/biomes/lakeside.json -Output <新目录>`。把示例换成受影响的场景。修改后追加 `-Before <基线目录>`，使用另一个新输出目录。查看 HTML、拼图和关键原图，检查遮挡、穿插、亮度、边缘、倒影、雾和文字。发现问题就修复并复拍。
- 只改局部优先跑对应场景。公共渲染改动用 `-Suite world`，跨系统或版本验收用 `-Suite all`。UI、房屋环绕、交互分别有 `scenarios/ui.json`、`scenarios/orbit.json`、`scenarios/interactions.json`。涉及交互还须验证实际受影响的操作路径，不能把截图或函数级测试当成完整输入验收。
- 性能敏感改动单独用 `-Samples 180 -AllQualities` 同机对照。动态效果用 `-Scenario scenarios/motion.json -VideoSeconds 4`。固定帧、录像与性能测试分开运行。
- 遇到错误、缺图或配置不匹配，先查日志，禁止通过改名补图、放宽阈值或屏蔽新错误来通过验收。交付时提供报告路径、机位、画质、验证结果与限制。工具维护后执行 `python -B tools/capture/test_review.py` 和相关 GPU 场景。详见 [截图和回归指南](tools/capture/README.md)。

## 提交与推送前门禁（Commit & Push Gate）

完成开发与本地验证后，在执行 `git commit` 和 `git push` 之前严格按以下流程执行：

1. **自动触发审查的条件**（满足任一即触发）：
   - 完成一个完整功能模块或任务卡；
   - 改动涉及 **3 个及以上代码脚本**（如 `.gd` / `.py`，不计入纯 `.tscn` / `.tres` / `.json` / 文档等非代码文件）；
   - 修改了核心底层逻辑（如存档序列化、Autoload/全局状态、跨场景节点引用、信号管理或核心状态机）。
   - *免检例外*：纯数值微调、纯场景/资源/文案调整、单脚本小修小补，或用户明确指令“跳过审查”时，直接提交推送。

2. **审查方式（按当前工具能力自动降级）**：
   - **优先**：若当前环境已配置 `reviewer` 只读子代理，直接委派 `reviewer` 审查当前未提交的 `git diff`。
   - **次选**：若无 `reviewer` 但支持派生通用子代理，则派生一个独立只读子代理审查 `git diff`（禁止修改文件）。
   - **兜底**：若当前工具不支持子代理，由主代理直接执行 `git diff`，切换至严格只读审查视角，逐项核对逻辑回归、空引用/边界条件、异常吞噬、状态同步与缺失测试。

3. **分级修复闭环（上限 1 轮）**：
   - 按 `Critical / High / Medium / Low` 分级输出问题（附文件路径与行号）。
   - **Critical / High**：必须全部修复，并在修复后重新执行构建/测试确认通过。
   - **Medium**：仅修复明确且低成本的真实隐患；大范围重构或主观风格建议跳过并在汇报中一句话带过。
   - **Low**：直接忽略。
   - 最多执行 **1 轮** 审查与修复，验证通过后直接 `git commit` + `git push`，禁止多轮循环。

## Godot 4.8 主工程（`godot-lakeside/`）
- **引擎**：Godot 4.8 stable（Forward+，MSAA 4x，ACES 色调映射，Glow 泛光，VolumetricFog 体积雾）
- **语言**：GDScript 2.0（`scripts/**/*.gd`）+ Godot 空间着色器（`shaders/*.gdshader`）
- **运行方式**：在 Godot 4 中打开 `godot-lakeside/project.godot` 按 `F5` 运行（独立可缩放窗口，`F2` 一键置顶，`user://save_data.json` 本地持久化存档）。
- **模块分工（`godot-lakeside/`）**：
  - `project.godot` / `default_bus_layout.tres` / `scenes/main.tscn` — 极简 `format=3` 主场景根节点 + `Master`/`Ambient` 音频总线（含 `AudioEffectLowPassFilter` 低通隔音滤波）
  - `shaders/lake_water.gdshader` — 动态波浪、法线波纹、菲涅尔反射、夜色月光高光与山溪泡沫带
  - `scripts/main.gd` — 全局协调器、程序化节点装配、按键路由、`user://save_data.json` 读写、`F2` 窗口置顶、`Shift+Backspace` 重置存档
  - `scripts/core/player_controller.gd` — `CharacterBody3D` 第一人称移动、重力、走路晃动、深水边界防护
  - `scripts/core/time_weather.gd` — 昼夜循环（`T`）、4 种天气（`R`：`clear` 晴朗 / `rain` 细雨 / `snow` 飘雪 / `mist` 暖雾）、`WorldEnvironment` 体积雾、`GPUParticles3D` 雨雪粒子与 `GPUParticlesCollisionBox3D` 屋顶防穿透遮罩、萤火虫
  - `scripts/world/biome_config.gd` — 3 套生态地形包（`lakeside` 晴雨湖畔、`snowy_mountain` 雪山溪畔、`autumn_valley` 秋日枫谷）与 4 种天气配置（`B` 实时切换）
  - `scripts/world/procedural_textures.gd` — `FastNoiseLite` + `Image.create_empty()` + `bump_map_to_normal_map()` 程序化生成 Albedo 与法线贴图
  - `scripts/world/terrain_lake.gd` — `SurfaceTool` 程序化地形 + 网格物理碰撞、湖面/蜿蜒山溪、拱形木桥、雪峰/秋山环绕、树木与岩石
  - `scripts/world/cabin.gd` — 分阶段木屋（0 骨架 → 1 外墙/屋顶/屋顶积雪 → 2 朝湖落地窗）、可开关实体木门（实时同步 `CollisionShape3D` 碰撞状态）、门廊与室内暖灯 `OmniLight3D`、工作台、分层摆放碰撞掩码
  - `scripts/world/scavenge_points.gd` — 4 处生态适配地标拾荒点、脉冲光圈与 6 种固定材料掉落
  - `scripts/world/placement_system.gd` — 射线表面摆放、0.25m 网格吸附、`Q/E` 旋转 45°、半透明绿色预览
  - `scripts/world/story_relics.gd` — v0.14 叙事遗物：每张生态地图的手写便签与旧磁带、6 个磁带解锁短波频道与 2 个常驻电台文案
  - `scripts/world/visitor_system.gd` — v0.14 轻量活物：可领养的流浪橘猫「橘子」（跟随/篝火旁打盹）与隔天来访以物易物换图纸的旅人「行者阿远」
  - `scripts/audio/ambient_audio.gd` — `AudioStreamGenerator` 程序化风声/雨声/溪流声 + 程序化 WAV 交互音效 + 室内关门低通截止频率平滑切换（`350 Hz` / `1800 Hz` / `12000 Hz`）
  - `scripts/ai_craft/craft_api.gd` — 本地材料、库存与离线蓝图码
  - `scripts/ai_craft/mesh_builder.gd` — 基础几何体拼装 + 底部 `y = 0` 自动贴地 + `OmniLight3D` 挂载 + 碰撞盒生成 + `modelPath` 外部 `.glb` 扩展口（`res://assets/models/`）
  - `scripts/ui/hud.gd` — `CanvasLayer` 毛玻璃 HUD、准星、`[E]` 交互提示、右上角任务卡片、开场/暂停地形天气面板、`Tab` 建造图鉴与我的蓝图与退出按钮
- **Godot 4.8 GDScript 2.0 编码规范（避坑红线）**：
  1. 禁止把非编译期常量表达式（如 `Color.hex(...)`）赋给 `const`，必须使用字面量 `Color(r, g, b, a)` 构造。
  2. 禁止对未声明元素类型的 `Array` 循环变量或含 `null` 的三元表达式使用 `:=`，必须显式标注数组类型（如 `Array[Vector4]`、`Array[float]`）或变量类型。
  3. 保持 `scenes/main.tscn` 极简（`format=3`），所有 3D 几何体、材质、灯光、粒子与 UI 控件均在脚本 `_ready()` 中程序化构建。
  4. 扩展 `res://assets/models/` 外部 `.glb` 模型时，必须通过 `CraftBlueprint.modelPath` 无缝接入，且不得破坏基础几何体降级拼装能力。

## 写实资产自动获取途径与开源插件库（所有 Agent 通用工具箱）
> 凡涉及画质升级、新生态地形、自然植被、建筑材质或 3D 道具扩充，**无需用户提示，直接按以下免鉴权 CC0 途径与已集成插件自主拉取/生成高质量资源**，禁止再用低多边形圆锥树、光滑绿球或纯白圆球敷衍。

### 1. 免鉴权 CC0 真实资产 API（优先 1K/2K，兼顾 Mac 与集显）
- **Poly Haven 公开 API（首选，100% CC0，含 PBR 材质 / HDRI / 3D 模型）**：
  - 检索目录：`GET https://api.polyhaven.com/assets?t=textures|hdris|models`（请求头需带自定义 `User-Agent`）
  - 获取下载直链：`GET https://api.polyhaven.com/files/{asset_id}`
  - **严格规范**：法线贴图**必须下载 OpenGL 格式 `nor_gl`**，严禁下载 DirectX 格式 `nor_dx`；模型返回 `gltf` + `include` 时，使用内置脚本 `tools/fetch_assets.py`（`pack_gltf_to_glb`）自动将 `.bin` 与贴图内嵌打包成单文件 `.glb` 存入 `godot-lakeside/assets/models/nature/`。
  - 当前已拉取清单记录在 `godot-lakeside/assets/polyhaven_manifest.json`（含 `wood_planks` / `roof` / `ground_grass` / `rock` / `bark` 5 组 PBR、`day.hdr` / `night.hdr`、以及 `boulder_rock_1/2.glb`、`bush_shrub.glb`、`fallen_log.glb`）。
- **ambientCG 公开 API（备选 CC0 PBR 贴图库）**：
  - `GET https://ambientcg.com/api/v2/full_json?type=Material&q=<keyword>&limit=10`（同样选择 `NormalGL` + `Color` + `Roughness` 1K/2K 贴图，适合补充雪地、砂石、砖墙、织物、瓷砖、城市雨夜沥青等材质）。
- **3DTextures.me / ShareTextures（CC0 无缝 PBR 贴图补充库）**：适合墙纸、木瓦、布艺地毯、石砖等室内外细节贴图。
- **Quaternius / Kenney / Poly Pizza（免费 CC0 `.glb` 家具、自然与城市道具库）**：
  - **Quaternius**（`quaternius.com`，100% CC0）：成套 `.glb` 家具、露营装备、农作物、自然植被与建筑模块，极适合直接扩充图鉴家具。
  - **Kenney Assets**（`kenney.nl/assets`，100% CC0）：超轻量低面数 `Furniture Kit` / `City Kit` / `Nature Kit`，Mac 与集显零压力。
  - **Poly Pizza**（`poly.pizza`，筛选 CC0）：海量生活小物件 `.glb`（黑胶机、台灯、咖啡具、盆栽、书架、乐器、宠物等），放入 `godot-lakeside/assets/models/` 并挂到 `CraftBlueprint.modelPath` 即可无缝接入。
- **免费 CC0 音效与着色器库**：
  - **Freesound.org（筛选 CC0）** / **Kenney Audio**：壁炉柴火、雨打窗玻璃、林间鸟鸣、风铃、木门开关、踩雪、黑胶底噪、城市雨夜车流等真实环境拟音。
  - **Godot Shaders（`godotshaders.com`，MIT/CC0）**：现成 Godot 4 空间着色器参考（雨滴玻璃、真实火焰、水面焦散、雪面积雪混合、城市建筑伪室内 Parallax Interior Mapping 等）。

### 2. 已集成与推荐的 Godot 4.6+ / 4.8 开源插件
- **`Cosmo Tree Gen`（已集成在 `godot-lakeside/addons/cosmo_tree_gen/`，MIT 开源，仓库 `FrogCosmonaut/cosmo_tree_gen`）**：
  - 黄金角（137.5°）多级递归树干/枝条生成器 + 植物枝叶卡贴图（`branchlet_01~07.png`）+ 带 Canopy Normals / 内部 AO / Limited Mipmap 防远处消失的风吹着色器（`leaves.gdshader`）。
  - **内置 11 套预设**：`presets/`（`ash`、`bush`、`low_poly_bush`、`low_poly_tree`）与 `extra_presets/`（`pine`、`spruce`、`cherry`、`laurel`、`willow`、`winter_oak`、`tree_fern`）。
  - **双模式用法**：
    1. **代码运行时合批（当前默认）**：`terrain_lake.gd` 直接调用 `CosmoTreeGen.new()` + `apply_preset()` + 替换 Poly Haven 树皮 PBR 生成 `ArrayMesh`，再用 `MultiMeshInstance3D` 合批渲染整片森林（每树种仅 2 Draw Calls，保留 `use_colors = false` 以保留顶点 `COLOR.r` 内部 AO）。
    2. **编辑器微调导出**：已在 `project.godot` 启用插件，可在 Godot 编辑器内调参并导出带 3 档 LOD + 自动碰撞的 `.glb`。
- **内容制作阶段按需引入的精选开源插件（均为 MIT / Godot 4 原生）**：
  - **植被交互**：`IcterusGames/SimpleGrassTextured`（支持玩家踩踏压弯草丛、手刷野花与麦田，轻量高效）。
  - **超大无缝地形**：`TokisanGames/Terrain3D`（C++ GDExtension，支持 32 层 PBR 材质笔刷混合、高清高度图与超远视距，适合未来做超大型多生态无缝地图）。
  - **生态/街区批量散布**：`HungryProton/scatter`（按曲线、坡度、排除区自动铺设森林、碎石、花丛、路灯与城市杂物）。
  - **建筑/室内快速搭建**：`blackears/cyclopsLevelBuilder`（编辑器内直接推拉搭建新房型、阁楼、老城街区并贴 PBR 材质）。
  - **电影级运镜**：`ramokz/phantom-camera`（平滑相机切换与景深运镜，适合拍照模式、坐下观景特写、航拍选址与节日过场）。
  - **剧情与访客对话**：`nathanhoad/godot_dialogue_manager`（Godot 4 社区首选轻量化分支对话插件，适合未来拓展旅人手记剧情、邻居/访客互动）。
  - **动态体积云（仅精致档可选）**：`Sunshine Clouds 2` / `Sky3D`（高配档动态 3D 云层，均衡/流畅档保持轻量 HDRI）。
  - **物理引擎**：Godot 4.8 已原生内置 Jolt 物理引擎，无需额外装插件。

### 3. Mac（M 系列）与 Windows 集显画质/性能红线
- **渲染管线**：使用 **ACES Filmic** + **SSAO** + 克制 **Glow（阈值 `≥1.2`）**，**默认关闭 SDFGI 与 SSIL**。
- **植被与草海**：森林必须 `MultiMeshInstance3D` 合批；草地/树叶 Alpha Scissor 必须配合 **Limited Mipmaps（`textureLod` 限级）** 与**相机距离缩隐（Distance Shrink Fade）**防止远处稀疏或过绘。
- **分辨率缩放**：ESC 菜单保留三档预设（`精致` 原生 + 体积雾 / `均衡` 默认 **FSR 2.2 80%** / `流畅` **FSR 1.0 67%**），自动持久化至 `user://save_data.json`。

---

## 旧版 Three.js 网页原型（`src/`）— 仅作历史参考
仅当用户明确要求修改网页版时才允许改动 `src/`。

- **构建命令**：`npm run dev` / `npm run typecheck` / `npm run build`
- **坐标系约定**：右手 Y 轴向上（1 单位 = 1 米），木屋中心位于 `(0, 0, 0)`，地板高度 `y = 0.35`，室内范围 `x ∈ [-3.2, 3.2]`、`z ∈ [-2.6, 2.6]`，水域朝向 `-Z`。
