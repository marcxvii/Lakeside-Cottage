> 历史原文，仅供查阅。下文中的任务、命令和路径已过期。请使用 [UE 当前交接](../../unreal-lakeside/HANDOFF.md)。

# Lakeside Cottage（Godot 4 正式版）— Agent 开发规范

本目录（`godot-lakeside/`）是 *Lakeside Cottage* 当前主开发工程，基于 **Godot 4.8 stable（Forward+，GDScript 2.0）**。请充分利用 Godot 4.8 的最新渲染、着色器与物理优化特性持续打磨游戏品质；每项任务（含单张任务卡）验证通过后自动 `git commit` 并 `git push` 至远程仓库。

## 产品愿景（设计新功能前请先阅读 `../VISION.md`）
- **核心主题**：末世生存 / 宁静隐居体验——白天出门拾荒收集、搭建木屋骨架与外立面；晚上关上门在温暖、隔音的室内自由装修。
- **反“做题家合成表”原则**：严禁加入繁琐的 `X + Y = Z` 配方记忆或九宫格合成表。始终保持初玩者也能秒沉浸的短链路正反馈：**输入任意愿望 → 系统分配少量明确材料并发布任务 → 出门探索收集 → 回工作台一键打造并摆放**。
- **场景拓展方向**：既支持持续拓展各类大自然生态地形（湖畔、雪山溪畔、秋日枫谷等），也支持未来拓展传统大城市生活 / 都市独居场景。

## 玩家文案

所有玩家可见文字遵循[蓝图文案规范](../docs/REBOOT_BLUEPRINT.md#玩家文案)。面向成人，参考 GTA 的任务指引。直接写「把蓄电池送到棚屋」。短提示默认不加句号，禁用间隔号。检查脚本拼接、数据表和界面最终显示，保留必要的操作前提。

## 视觉和交互验证

- 遵循[根目录 AGENTS.md](../AGENTS.md) 的验证流程。视觉、场景、UI 改动前后必须用 `..\tools\capture\capture.ps1 -Fixed` 配合对应场景进行真实 GPU 截图并目视检查，禁止用 headless 截图。交互改动另测实际操作。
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
