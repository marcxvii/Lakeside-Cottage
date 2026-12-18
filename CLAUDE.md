# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 项目概览

Lakeside Cottage 是一款第一人称 3D 隐居建造/生活模拟游戏。仓库内有两套实现：

- **`godot-lakeside/` — 当前唯一主开发工程**（Godot 4.8 stable，Forward+，GDScript 2.0）。所有新功能、Bug 修复、美术/着色器/UI 改动默认针对这里，除非用户明确要求改网页原型。
- **`src/` — 旧版 Three.js/Vite 原型**，仅作历史参考，不要主动改动。
- **`website/`** — 静态官网页面，从 `./version.json` 读取发布版本；由 GitHub Actions 在推送 `main` 后自动更新发布。
- **`VISION.md` / `ROADMAP.md`** — 设计新玩法、地形或 UI 前必读；核心红线是「许愿 → 任务 → 出门收集 → 一键打造摆放」，禁止引入配方表/九宫格合成等机制。
- **`AGENTS.md` / `godot-lakeside/AGENTS.md`** — 更详细的多人协作规范、资产来源与验证流程，改动前应先了解。

## 常用命令

### Godot 工程（无独立构建命令，由编辑器/CLI 直接运行）

```powershell
# 在 Godot 4.8 编辑器中打开 godot-lakeside/project.godot 按 F5 运行（主入口 scenes/boot.tscn -> scenes/main.tscn）
# 纯逻辑脚本变更可无头启动验证（仅用于脚本逻辑，禁止用于截图）
godot --path godot-lakeside --headless --quit

# 存档/剧情回归（可选 save、story、all）。Git Bash 也使用这一条命令。
powershell -NoProfile -File tools/capture/capture.ps1 -Regression all
```

所有图形回归均走隔离桌面，包括存档和剧情。禁止用 Godot 可执行文件或变量直接运行测试脚本，Dummy 只静音。找不到引擎时给 capture.ps1 传 -Godot 绝对路径。失败先查日志，禁止循环直接拉起游戏。

### 真实 GPU 截图回归（改画面/场景/UI/交互时必须执行）

统一入口 `tools/capture/capture.ps1`，Windows 下自动在独立后台 Win32 桌面运行，不抢焦点，不弹出报告窗口。禁止用 `--headless` 截图，禁止直接用 `capture.gd` 或前台启动游戏。完整参数见 `tools/capture/README.md`。

```powershell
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
.\tools\capture\capture.ps1 -Scenario scenarios/decor.json                       # 墙地面换材质/换色/许愿界面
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

```powershell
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
- `scripts/main.gd` 是全局协调器：持有玩家进度状态（库存、当前许愿 `active_wish`、已摆放 `placed_items`、剧情章节、游戏模式 `story`/`free_build`、引导/选址/建房阶段 `app_phase`、画质档位等），实例化并连接各子系统信号，处理全局输入路由、存档读写与 `F2` 置顶、`Shift+Backspace` 重置。
- 核心子系统脚本（`scripts/` 下按领域分目录）：
  - `core/`：`player_controller.gd`（第一人称移动/跳跃/观景坐下）、`time_weather.gd`（昼夜与天气、体积雾、雨雪粒子、萤火虫）、`save_store.gd`（原子写入 + `.bak`/`.damaged` 恢复、拒绝旧版本覆盖新版本存档）、`journey_profile.gd`（剧情章节/房型/开局配置）、`cozy_journal.gd`（温馨度、里程碑、心愿单）、`backpack_data.gd`、`keybindings.gd`、`auto_updater.gd`、`boot_loader.gd`。
  - `world/`：`biome_config.gd`（6 套生态：`lakeside`/`snowy_mountain`/`autumn_valley`/`coastal_lighthouse`/`bamboo_valley`/`rainy_rooftop`，5 种天气含 `heavy_rain`）、`terrain_lake.gd`（程序化地形/水体/植被/碰撞）、`cabin.gd`（分阶段木屋 + 扩建 + 房型）、`placement_system.gd`（射线摆放、吸附、旋转）、`scavenge_points.gd`、`story_relics.gd`、`visitor_system.gd`、`mailbox_system.gd`、`fishing_system.gd`、`festival_system.gd`、`snow_footprints.gd`、`harbor_vista.gd`、`mist_lights.gd`、`procedural_textures.gd`。
  - `ai_craft/`：`craft_catalog.gd`（内置图鉴，主路径）、`craft_api.gd`（OpenAI 兼容接口，读取项目根/可执行文件旁 `.env` 的 `VITE_LLM_API_KEY` 等，缺失时降级离线 Mock 蓝图）、`mesh_builder.gd`（程序化几何拼装，支持 `CraftBlueprint.modelPath` 挂载 `res://assets/models/` 下 `.glb`，缺失自动回退，底部对齐 `y=0` 并挂 `OmniLight3D`/碰撞）。
  - `ui/hud.gd`（`CanvasLayer` HUD、面板、许愿/背包/图鉴/设置等）、`ui/touch_controls.gd`、`ui/item_icons.gd`。
  - `audio/ambient_audio.gd`（`AudioStreamGenerator` 程序化环境音与交互音效；主总线 `Master`/`Ambient` 的 `AudioEffectLowPassFilter` 随关门状态切换截止频率实现隔音效果）。
- 着色器在 `shaders/`（湖水、雨窗、植被风动、城市/海港建筑与天空等）。

### 关键约定

- **坐标系**：右手系 Y 轴向上，1 单位 = 1 米；木屋中心 `(0, 0, 0)`，地板顶面 `y = 0.35`，室内 `x ∈ [-3.2, 3.2]`、`z ∈ [-2.6, 2.6]`，水域朝 `-Z`。
- **存档**：`user://save_data.json`（当前 `version` 为 1 或 2），通过 `save_store.gd` 写入；测试通过 `tools/capture` 入口隔离，禁止碰玩家真实存档。
- **GDScript 2.0 陷阱**：`const` 不能使用 `Color.hex()` 等非编译期调用（用 `Color(r,g,b,a)`）；遍历无类型数组或含 `null` 的三元表达式不要用 `:=`，显式声明 `Array[float]`/`Array[Vector4]` 等类型；空白图像用 `Image.create_empty()`。
- **性能红线**：森林等大面积植被用 `MultiMeshInstance3D` 合批（`addons/cosmo_tree_gen` 已集成，注意 `mm.use_colors = false` 保留顶点 AO）；默认 ACES + SSAO + 克制 Glow，关闭 SDFGI/SSIL；保留「精致 / 均衡（FSR 2.2 80%）/ 流畅（FSR 1.0 67%）」三档画质并持久化。
- **CC0 资产**：Poly Haven / ambientCG 拉取材质时法线必须用 OpenGL 的 `nor_gl` / `NormalGL`（禁止 DirectX 格式）；`tools/fetch_assets.py` 可把 glTF + 贴图打包成单文件 `.glb` 存入 `godot-lakeside/assets/models/`，并在 `godot-lakeside/assets/polyhaven_manifest.json` 登记。
- **测试隔离**：`tools/capture/capture.ps1` 在独立后台桌面运行真实 GPU 渲染，避免占用用户桌面；失败时查日志/环境，不要自动改前台运行或放宽验收阈值。
