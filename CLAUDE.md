# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 项目概览

**玩家文案必读**：[玩法蓝图的玩家文案规范](docs/REBOOT_BLUEPRINT.md#玩家文案)。面向成人玩家，参考 GTA 式任务指引，中文直白口语化。少用标点，短提示默认不加句号，禁用间隔号。任务写动作，人物说人话，留给玩家自己感受。

Lakeside Cottage 是一款面向成年玩家的第一人称、写实风格、慢节奏 3D **房屋翻新与生活模拟**游戏（《房产达人》系列 + 沉浸式风景模拟器 + 轻度生活剧情）。仓库内有两套实现：

- **`godot-lakeside/` — 当前唯一主开发工程**（Godot 4.8 stable，Forward+，GDScript 2.0）。所有新功能、Bug 修复、美术/着色器/UI 改动默认针对这里，除非用户明确要求改网页原型。
- **`src/` — 旧版 Three.js/Vite 原型**，仅作历史参考，不要主动改动。
- **`website/`** — 静态官网页面，从 `./version.json` 读取发布版本；由 GitHub Actions 在推送 `main` 后自动更新发布。
- **`docs/REBOOT_BLUEPRINT.md` (v3.0) — 唯一玩法权威文档**。设计新玩法、内容、UI、关卡、经济或存档前必读；`VISION.md` 仅保留总览摘要，两者冲突时以蓝图 v3.0 为准。
  - 核心循环：`接取委托 → 前往客户房屋 → 清理翻新 → 交付验收 → 获得收入 → 装修自己的家 → 解锁更多委托与风景`；核心情绪为宁静、自由、成就感、归属感。
  - 极简经济与成长：完成委托获得现金收入（基础报酬 + 讲究奖金）与工具升级；按 `Tab` 在家具商店选购家具直接摆放改善自家小屋；主菜单保留「自由沙盒」开关（免预算、全图鉴、独立存档）。
  - 核心特色 **Horizon Beacon**：每交付一单，客户真实入住并在自家湖畔远景永久亮起暖光与水面反光。
  - **冻结范围（保留代码、隔离退出主线，不删除）**：废土生存主线、夜晚异常事件（`night_director.gd`）与防御机制、黄昏施工限时、灯油/燃料消耗与耳鸣惩罚；在 P6 30 分钟垂直切片通过制作人试玩验收前，冻结新增生态地图、扩充家具数量与复杂金融/房产交易系统。
  - 路线图 P0–P6 见 `ROADMAP.md` 与蓝图 §4。
- **`AGENTS.md` / `godot-lakeside/AGENTS.md`** — 更详细的多人协作规范、资产来源与验证流程，改动前应先了解。

- **v0.35.0 · M2** 物理第一夜：`day_cycle` 五时段 + `light_network` 光域/油电/门廊灯，手动门闩/窗帘/开关灯同帧同步，`night_director` 实现 `knock_01` 与 `window_stare` 无弹窗物理事件与清晨小结；真人盲测入口 `Play-M2.cmd`（技术验收完成，真人判定见 `docs/HANDOFF.md`）。
- **v0.34.2 · M1** 剩余 5 处以内污渍叠加金色微光，任务卡常驻提示剩余数量、最近区域与方位；清洁进度改为四舍五入。
- **v0.34.1 · M1** 第一人称仅显示工具，旧存档的 `showHands` 继续控制工具显隐。四种挥击按接触时刻重新核对目标，测试冻结物理时需推进工具动画。
- **v0.34.0 · M1** 新开湖畔经典木屋主线直接进入翻新。旧档按原章节恢复。施工进度随场景重建重置，交付照片保存在 `user://screenshots/`。真人五分钟盲测另记在 `docs/HANDOFF.md`。

## 自动接力（每个新会话 / 新 Agent 先做）

- **`docs/HANDOFF.md` 是当前任务的唯一入口**：新会话开场（用户说「接着做」「继续」等）先读 `docs/HANDOFF.md`，把其中的「下一条提示词」与任务卡当作本轮任务直接执行；再读 `docs/REBOOT_BLUEPRINT.md` v3.0 与 `ROADMAP.md` 对应阶段。
- **收尾必须更新接力棒**：本轮完成并验收通过后，必须更新 `docs/HANDOFF.md`（已完成项移入状态表、写好下一条可复制提示词/任务卡）、同步 `ROADMAP.md` 状态，每张任务卡验收通过后自动执行 `git commit` 和 `git push`，核对远程分支，无需等待里程碑收尾。
- 用户不需要每次口述「下一步做什么」——下一步与任务卡由上一个 Agent 在 `docs/HANDOFF.md` 里写好；若 `docs/HANDOFF.md` 缺失或过期，以 `ROADMAP.md` 中第一个「待开始」的里程碑 + 蓝图 §13 为准并补写。

## 常用命令

### Godot 工程（无独立构建命令，由编辑器/CLI 直接运行）

```pwsh
# 在 Godot 4.8 编辑器中打开 godot-lakeside/project.godot 按 F5 运行（主入口 scenes/boot.tscn -> scenes/main.tscn）
# 纯逻辑脚本变更可无头启动验证（仅用于脚本逻辑，禁止用于截图）
godot --path godot-lakeside --headless --quit

# 存档/剧情回归（可选 save、story、all）。Git Bash 也使用这一条命令。
pwsh -NoProfile -File tools/capture/capture.ps1 -Regression all
```

所有图形回归均走隔离桌面，包括存档和剧情。禁止用 Godot 可执行文件或变量直接运行测试脚本，Dummy 只静音。找不到引擎时给 capture.ps1 传 `-Godot` 绝对路径。失败先查日志，禁止循环直接拉起游戏。

### 真实 GPU 截图回归（改画面/场景/UI/交互时必须执行）

统一入口 `tools/capture/capture.ps1`，Windows 下自动在独立后台 Win32 桌面运行，不抢焦点，不弹出报告窗口。禁止用 `--headless` 截图，禁止直接用 `capture.gd` 或前台启动游戏。完整参数见 `tools/capture/README.md`。

```pwsh
# 单场景改动：先截基线，再改后复拍并对比（-Output 必须是新目录）
.\tools\capture\capture.ps1 -Fixed -Scenario scenarios/biomes/lakeside.json -Output <新目录>
.\tools\capture\capture.ps1 -Fixed -Scenario scenarios/biomes/lakeside.json -Output <另一个新目录> -Before <基线目录>

# 其它常用
.\tools\capture\capture.ps1 -Suite quick -Resolution 960x540 -Quality balanced   # 局部快速
.\tools\capture\capture.ps1 -Suite world                                         # 公共材质/天气
.\tools\capture\capture.ps1 -Scenario scenarios/orbit.json                       # 房屋外观角度
.\tools\capture\capture.ps1 -Scenario scenarios/apartment.json                   # 室内光照
.\tools\capture\capture.ps1 -Scenario scenarios/ui.json                          # 设置/背包/图鉴等界面
.\tools\capture\capture.ps1 -Scenario scenarios/interactions.json                # 门/拾荒/摆放/电梯
.\tools\capture\capture.ps1 -Scenario scenarios/decor.json                       # 墙地面换材质/换色/蓝图界面
.\tools\capture\capture.ps1 -Scenario scenarios/letters/flower-mail.json         # 阿远来信专项（单独跑）
.\tools\capture\capture.ps1 -Suite all -Fixed                                    # 全量跨系统验收
.\tools\capture\capture.ps1 -Scenario scenarios/motion.json -Samples 180 -AllQualities  # 性能采样（单独跑）
.\tools\capture\capture.ps1 -Scenario scenarios/motion.json -VideoSeconds 4      # 录像
.\tools\capture\compare.ps1 -Before <基线目录> -After <改后目录>

# 维护截图工具本身后
python -B tools/capture/test_review.py
```

截完后必须用图片查看工具实际打开 PNG 检查（遮挡、穿插、亮度、倒影、雾、文字裁切），统计值不能替代肉眼验证。测试入口继承主游戏但隔离玩家存档；交互改动还需验证实际操作路径，截图/函数测试不等于完整输入验收。

### 官网与旧网页原型

```pwsh
# 旧版 Three.js 原型（仅当明确修改 src/ 时）
npm run dev
npm run typecheck
npm run build

# 官网为纯静态页面（website/index.html + app.js + style.css），发布由 .github/workflows/release-godot.yml 自动同步 version.json
```

### 发布与版本

- `godot-lakeside/version.json` 是版本号与更新说明的唯一源头（`version`、`buildNumber`、`notes` 等）；推送 `main` 触发 `release-godot.yml` 自动导出 Windows/macOS/PCK 并发布 Release。
- 每轮版本迭代验证通过后按项目约定执行 `git add -A`、`git commit`、`git push`（包含新增 `.import`/`.uid` 与资产），提交信息需带版本号，如 `feat(v0.23.0): ...`。
- 游戏内 `AutoUpdater` 读取 `res://version.json` 并在运行时加载 `user://update.pck` 热更新包。

## 大图景架构

### 程序化场景装配（godot-lakeside）

- `scenes/boot.tscn`（`scripts/core/boot_loader.gd`）是主场景：仅负责校验/挂载下载的热更新 PCK（SHA-256 与引擎版本校验，损坏则清理），随后切到 `scenes/main.tscn`。
- `scenes/main.tscn` 极简到只有一个挂 `scripts/main.gd` 的根 `Node3D`。**所有 3D 节点、材质、灯光、粒子、音频、UI 均在脚本 `_ready()` 中以代码构建**（保持此约定，不要往 `.tscn` 里堆节点）。
- `scripts/main.gd` 是全局协调器：持有玩家进度状态（库存、当前打造任务 `active_wish`、已摆放 `placed_items`、剧情章节、游戏模式 `story`/`free_build`、引导/选址/建房阶段 `app_phase`、画质档位等），实例化并连接各子系统信号，处理全局输入路由、存档读写与 `F2` 置顶、`Shift+Backspace` 重置。v2.0 新增状态以独立模块 + 信号接入，不继续往 `main.gd` 堆逻辑。
- 核心子系统脚本（`scripts/` 下按领域分目录）：
  - `core/`：`player_controller.gd`（第一人称移动/跳跃/观景坐下）、`time_weather.gd`（昼夜与天气、体积雾、雨雪粒子、萤火虫）、`save_store.gd`（原子写入 + `.bak`/`.damaged` 恢复、拒绝旧版覆盖新版存档、v1/v2/v3 读取与校验）、`journey_profile.gd`（剧情章节/房型/开局配置）、`cozy_journal.gd`（温馨度、里程碑、心愿单）、`backpack_data.gd`、`keybindings.gd`、`auto_updater.gd`、`boot_loader.gd`。
  - `world/`：`biome_config.gd`（6 套生态：`lakeside`/`snowy_mountain`/`autumn_valley`/`coastal_lighthouse`/`bamboo_valley`/`rainy_rooftop`，5 种天气含 `heavy_rain`）、`terrain_lake.gd`（程序化地形/水体/植被/碰撞）、`cabin.gd`（分阶段木屋 + 扩建 + 房型）、`placement_system.gd`（射线摆放、吸附、旋转）、`scavenge_points.gd`、`story_relics.gd`、`visitor_system.gd`、`mailbox_system.gd`、`fishing_system.gd`、`festival_system.gd`、`snow_footprints.gd`、`harbor_vista.gd`、`mist_lights.gd`、`procedural_textures.gd`。
  - `ai_craft/`：`craft_catalog.gd`（内置图鉴，主路径；每件含 `catalog_tags` 五标签）、`craft_api.gd`（本地材料、库存、离线蓝图码）、`mesh_builder.gd`（程序化几何拼装，支持 `CraftBlueprint.modelPath` 挂载 `res://assets/models/` 下 `.glb`，缺失自动回退，底部对齐 `y=0` 并挂 `OmniLight3D`/碰撞）。
  - `ui/hud.gd`（`CanvasLayer` HUD、面板、蓝图/背包/图鉴/设置等）、`ui/touch_controls.gd`、`ui/item_icons.gd`。
  - `audio/ambient_audio.gd`（`AudioStreamGenerator` 程序化环境音与交互音效；主总线 `Master`/`Ambient` 的 `AudioEffectLowPassFilter` 随关门状态切换截止频率实现隔音效果）。
- `data/`：`commission_data.json`（客户委托库，M0 先含老顾第 1 单）、`night_events.json`（物理化夜晚事件库，M0 先含 `knock_01` / `window_stare`），由 `scripts/core/reboot_data.gd` 加载校验。
- 着色器在 `shaders/`（湖水、雨窗、植被风动、城市/海港建筑与天空等）。

### 关键约定

- **坐标系**：右手系 Y 轴向上，1 单位 = 1 米；木屋中心 `(0, 0, 0)`，地板顶面 `y = 0.35`，室内 `x ∈ [-3.2, 3.2]`、`z ∈ [-2.6, 2.6]`，水域朝 `-Z`。
- **存档**：`user://save_data.json`（当前写入 `version = 3`，兼容读取 v1/v2 并自动迁移新字段），通过 `save_store.gd` 写入；v3 预留 `properties` / `commissions` / `active_buffs` / `horizon_lights` / `night_flags` / `tool_tiers`；自由沙盒使用独立 `user://sandbox_data.json`（M7 落地）。测试通过 `tools/capture` 入口隔离，禁止碰玩家真实存档。
- **GDScript 2.0 陷阱**：`const` 不能使用 `Color.hex()` 等非编译期调用（用 `Color(r,g,b,a)`）；遍历无类型数组或含 `null` 的三元表达式不要用 `:=`，显式声明 `Array[float]`/`Array[Vector4]` 等类型；空白图像用 `Image.create_empty()`。
- **性能红线**：森林等大面积植被用 `MultiMeshInstance3D` 合批（`addons/cosmo_tree_gen` 已集成，注意 `mm.use_colors = false` 保留顶点 AO）；默认 ACES + SSAO + 克制 Glow，关闭 SDFGI/SSIL；保留「精致 / 均衡（FSR 2.2 80%）/ 流畅（FSR 1.0 67%）」三档画质并持久化。
- **CC0 资产**：Poly Haven / ambientCG 拉取材质时法线必须用 OpenGL 的 `nor_gl` / `NormalGL`（禁止 DirectX 格式）；`tools/fetch_assets.py` 可把 glTF + 贴图打包成单文件 `.glb` 存入 `godot-lakeside/assets/models/`，并在 `godot-lakeside/assets/polyhaven_manifest.json` 登记。
- **测试隔离**：`tools/capture/capture.ps1` 在独立后台桌面运行真实 GPU 渲染，避免占用用户桌面；失败时查日志/环境，不要自动改前台运行或放宽验收阈值。
