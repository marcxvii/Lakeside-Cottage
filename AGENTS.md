# Lakeside Cottage — 多 Agent 开发指南

> **当前默认主开发目标**：**`godot-lakeside/`**（**Godot 4.8 stable** 标准版，Forward+，GDScript 2.0）。
> 除非用户明确提到旧版 Three.js 网页原型（`src/`），否则**所有新功能开发、Bug 修复、美术/着色器升级与 UI 改动都必须直接针对 `godot-lakeside/` 进行**，不要再询问要修改哪个版本。
>
> **引擎与发布约定**：
> - **面向 Godot 4.8 最新特性开发**：优先充分利用 Godot 4.8 Forward+ 引擎的最新画质与性能能力（如 Vulkan 1.4、AgX/ACES 色调映射、VolumetricFog、SSAO/SSIL/SDFGI、Jolt 物理引擎、GPUParticles3D、MultiMeshInstance3D 等）持续提升游戏质感，无需为了兼容旧版 4.0–4.3 而妥协。
> - **迭代自动提交推送（附带版本号）**：每完成一轮版本迭代并静态核查无误后，**自动执行 `git commit` 并 `git push` 推送到远程仓库**，无需用户额外提醒；**凡涉及游戏版本更新（与官网实时同步），提交信息必须附带当前版本号**（如 `feat(v0.6.8): ...`）。
>
> **产品愿景红线**：在设计任何新玩法、新地形或新 UI 之前，必须先阅读 [VISION.md](./VISION.md)。核心定位：末世余生 / 主动隐居体验（白天出门拾荒与搭建房屋外部结构，晚上关门在温暖隔音的室内装修）；**零门槛「许愿 → 发布任务 → 出门收集 → 一键打造摆放」循环**（严禁引入繁琐的配方记忆或九宫格合成表）；未来同时拓展更多自然生态地形与传统大城市生活场景。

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
  - `scripts/audio/ambient_audio.gd` — `AudioStreamGenerator` 程序化风声/雨声/溪流声 + 程序化 WAV 交互音效 + 室内关门低通截止频率平滑切换（`350 Hz` / `1800 Hz` / `12000 Hz`）
  - `scripts/ai_craft/craft_api.gd` — `HTTPRequest` 调用 OpenAI 兼容大模型接口（自动读取 `.env`）+ 5 套离线精选 Mock 蓝图
  - `scripts/ai_craft/mesh_builder.gd` — 基础几何体拼装 + 底部 `y = 0` 自动贴地 + `OmniLight3D` 挂载 + 碰撞盒生成 + `modelPath` 外部 `.glb` 扩展口（`res://assets/models/`）
  - `scripts/ui/hud.gd` — `CanvasLayer` 毛玻璃 HUD、准星、`[E]` 交互提示、右上角任务卡片、开场/暂停地形天气面板、`Tab` AI 许愿弹窗与退出按钮
- **Godot 4.8 GDScript 2.0 编码规范（避坑红线）**：
  1. 禁止把非编译期常量表达式（如 `Color.hex(...)`）赋给 `const`，必须使用字面量 `Color(r, g, b, a)` 构造。
  2. 禁止对未声明元素类型的 `Array` 循环变量或含 `null` 的三元表达式使用 `:=`，必须显式标注数组类型（如 `Array[Vector4]`、`Array[float]`）或变量类型。
  3. 保持 `scenes/main.tscn` 极简（`format=3`），所有 3D 几何体、材质、灯光、粒子与 UI 控件均在脚本 `_ready()` 中程序化构建。
  4. 扩展 `res://assets/models/` 外部 `.glb` 模型时，必须通过 `CraftBlueprint.modelPath` 无缝接入，且不得破坏基础几何体降级拼装能力。

---

## 旧版 Three.js 网页原型（`src/`）— 仅作历史参考
仅当用户明确要求修改网页版时才允许改动 `src/`。

- **构建命令**：`npm run dev` / `npm run typecheck` / `npm run build`
- **坐标系约定**：右手 Y 轴向上（1 单位 = 1 米），木屋中心位于 `(0, 0, 0)`，地板高度 `y = 0.35`，室内范围 `x ∈ [-3.2, 3.2]`、`z ∈ [-2.6, 2.6]`，水域朝向 `-Z`。
