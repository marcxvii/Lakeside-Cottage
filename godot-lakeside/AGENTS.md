**玩家文案是验收第一道硬门禁。画面中出现 AI 式分隔符、拼接提示或生硬套话，一律不予验收、提交或推送。** 禁用间隔号、三角符号、竖线、斜杠、破折号等串联文案，不得换个符号规避。用自然短句或分行，任务写清眼下动作，对白按人物口吻写。短提示默认不加句号。

# Godot 4.8 冻结原型

仅在用户明确指定原型维护时使用。新功能和默认开发见 [UE 交接](../unreal-lakeside/HANDOFF.md)。历史设计见[归档蓝图](../docs/archive/REBOOT_BLUEPRINT.md)。

## 隔离验证

所有命令从仓库根目录运行。先执行 python -B tools/capture/check_copy.py。存档和剧情使用 pwsh -NoProfile -File tools/capture/capture.ps1 -Regression all，局部可选 save 或 story。Windows 图形测试必须经该入口在独立桌面使用真实 GPU，禁止直接前台启动。失败保留日志，禁止改用玩家存档。人工试玩脚本在 [launchers](../tools/capture/launchers/)，仅供人工启动。
历史技能参考位于 [原型资料](../docs/archive/godot-skills/)，脚本路径以实际目录为准。交付前核对本次差异，涉及核心逻辑或三个以上脚本先做只读审查并修复严重问题。

## 玩家文案

所有玩家可见文字遵循[蓝图文案规范](../docs/archive/REBOOT_BLUEPRINT.md)。面向成人，参考 GTA 的任务指引。直接写「把蓄电池送到棚屋」。短提示默认不加句号，禁用间隔号。检查脚本拼接、数据表和界面最终显示，保留必要的操作前提。

## 视觉和交互验证

- 视觉、场景、UI 改动前后必须用 `tools\capture\capture.ps1 -Fixed` 配合对应场景进行真实 GPU 截图并目视检查，禁止用 headless 截图。交互改动另测实际操作。
- 复拍时用 `-Before <基线目录>`。专项、全量、性能和短视频命令见[回归指南](../tools/capture/README.md)。测试逻辑放在工程外的 `tools/capture`，不要改游戏启动入口或使用玩家真实进度。

## 架构与编码规范
- **极简 `.tscn` 原则**：保持 `scenes/main.tscn` 极简（仅 `format=3` 根节点 `Node3D` 挂载 `res://scripts/main.gd`），所有 3D 模型、材质、光照、粒子、音频节点与 HUD/UI 均在各模块 `.gd` 脚本的 `_ready()` 中通过代码构建。
- **坐标系约定**：右手 Y 轴向上（1 单位 = 1 米）。木屋中心 `(0, 0, 0)`，地板顶面 `y = 0.35`，室内范围 `x ∈ [-3.2, 3.2]`、`z ∈ [-2.6, 2.6]`，水域位于 `-Z` 方向。
- **本地存档**：保存至 `user://save_data.json`（`version = 1` JSON 结构），按 `Shift+Backspace` 重置存档。
- **外部 `.glb` 模型扩展口**：将开源 `.glb` 模型放入 `res://assets/models/`，并在 `CraftBlueprint` JSON 中配置 `modelPath`，`MeshBuilder.build_blueprint()` 会自动加载实例化并对齐底部 `y = 0`；文件不存在时自动回退至程序化基础几何体拼装。
- **GDScript 2.0 严格类型规范（Godot 4.8）**：
  - 禁止在 `const` 中使用 `Color.hex()` 等非编译期常量调用，请使用 `Color(r, g, b, a)`。
  - 遍历数组或编写含 `null` 的三元表达式时，务必使用强类型数组（如 `Array[float]`、`Array[Vector4]`）或显式声明变量类型，避免 `:=` 触发 `Variant` 推断报错。
  - 创建空白图像请使用 `Image.create_empty()`，避免已废弃的 `Image.create()`。
  - 每次改动完成后核查所有 `res://` 路径确保有效。

## 写实资产途径与已集成插件（可直接自主调用）
- **CC0 免费资产源**：
  - **材质 & HDRI**：Poly Haven API（`tools/fetch_assets.py`，仅用 `nor_gl`）、ambientCG API（`NormalGL`，适合雪地/砖墙/织物/雨夜沥青）、3DTextures.me / ShareTextures。
  - **`.glb` 家具与道具**：Quaternius（成套家具/自然/建筑）、Kenney（超轻量家具/城市套件）、Poly Pizza（生活小物件），均挂载至 `res://assets/models/` + `CraftBlueprint.modelPath`。
  - **音效 & 着色器**：Freesound（CC0 真实雨雪/柴火/鸟鸣/城市白噪音）、Godot Shaders（`godotshaders.com`）。
- **已集成与推荐 Godot 4.8 开源插件（MIT）**：
  - **已集成**：`addons/cosmo_tree_gen`（`FrogCosmonaut/cosmo_tree_gen`，11 套真实分叉树预设 + `MultiMeshInstance3D` 合批，注意 `mm.use_colors = false` 保留顶点 AO）。
  - **内容制作按需引入**：`SimpleGrassTextured`（踩踏交互草海）、`Terrain3D`（超大无缝地形）、`ProtonScatter`（生态/街区批量散布）、`Cyclops Level Builder`（快速搭房型与老城街区）、`Phantom Camera`（拍照/坐下观景/过场运镜）、`Dialogue Manager`（旅人手记/访客剧情对话）。
- **轻量写实与性能红线（Mac M 系列 & Windows 集显）**：启用 ACES Filmic + SSAO + 节制 Glow，默认关闭 SDFGI/SSIL；草海与叶片使用 Limited Mipmaps + 相机距离缩隐；保留 `精致 / 均衡(FSR 2.2 80%) / 流畅(FSR 1.0 67%)` 三档预设。

## 旧版发布

版本与更新说明见 version.json。只有 main 分支上的原型或官网内容变动自动触发 release-godot.yml。Markdown、原型技能与环境示例排除。手动入口保留。该流程同时打包、发布并在凭证可用时部署官网，推送前核对授权范围。
