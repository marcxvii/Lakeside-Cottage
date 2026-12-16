# Lakeside Cottage（Godot 4 正式版）— Agent 开发规范

本目录（`godot-lakeside/`）是 *Lakeside Cottage* 当前主开发工程，基于 **Godot 4.8 stable（Forward+，GDScript 2.0）**。请充分利用 Godot 4.8 的最新渲染、着色器与物理优化特性持续打磨游戏品质；每轮版本迭代验证通过后自动 `git commit` 并 `git push` 至远程仓库。

## 产品愿景（设计新功能前请先阅读 `../VISION.md`）
- **核心主题**：末世生存 / 宁静隐居体验——白天出门拾荒收集、搭建木屋骨架与外立面；晚上关上门在温暖、隔音的室内自由装修。
- **反“做题家合成表”原则**：严禁加入繁琐的 `X + Y = Z` 配方记忆或九宫格合成表。始终保持初玩者也能秒沉浸的短链路正反馈：**输入任意愿望 → 系统分配少量明确材料并发布任务 → 出门探索收集 → 回工作台一键打造并摆放**。
- **场景拓展方向**：既支持持续拓展各类大自然生态地形（湖畔、雪山溪畔、秋日枫谷等），也支持未来拓展传统大城市生活 / 都市独居场景。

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
- **Poly Haven CC0 免鉴权 API**：`https://api.polyhaven.com/assets?t=textures|hdris|models` 与 `/files/{id}`；使用仓库根目录 `tools/fetch_assets.py` 可自动拉取 1K/2K PBR（**仅限 OpenGL 法线 `nor_gl`，严禁 `nor_dx`**）、`.hdr` 天空球并把 glTF 打包成单文件 `.glb`。备选 CC0 材质库：`ambientCG` API（`NormalGL`）。
- **已集成插件 `addons/cosmo_tree_gen`（MIT，`FrogCosmonaut/cosmo_tree_gen`）**：支持在编辑器或 GDScript 运行时调用 `CosmoTreeGen` + 11 套预设（`spruce` / `pine` / `ash` / `cherry` / `willow` / `winter_oak` / `laurel` / `bush` 等）生成多级真实分枝树木，配合 `MultiMeshInstance3D` 合批（每树种 2 Draw Calls，注意 `mm.use_colors = false` 以保留顶点内嵌 AO）。
- **轻量写实与性能红线（Mac M 系列 & Windows 集显）**：启用 ACES Filmic + SSAO + 节制 Glow，默认关闭 SDFGI/SSIL；草海与叶片使用 Limited Mipmaps + 相机距离缩隐；保留 `精致 / 均衡(FSR 2.2 80%) / 流畅(FSR 1.0 67%)` 三档预设。
