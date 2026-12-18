# Lakeside Cottage — 多 Agent 开发指南

> **当前默认主开发目标**：**`godot-lakeside/`**（**Godot 4.8 stable** 标准版，Forward+，GDScript 2.0）。
> 除非用户明确提到旧版 Three.js 网页原型（`src/`），否则**所有新功能开发、Bug 修复、美术/着色器升级与 UI 改动都必须直接针对 `godot-lakeside/` 进行**，不要再询问要修改哪个版本。
>
> **引擎与发布约定**：
> - **面向 Godot 4.8 最新特性开发**：优先充分利用 Godot 4.8 Forward+ 引擎的最新画质与性能能力（如 Vulkan 1.4、AgX/ACES 色调映射、VolumetricFog、SSAO/SSIL/SDFGI、Jolt 物理引擎、GPUParticles3D、MultiMeshInstance3D 等）持续提升游戏质感，无需为了兼容旧版 4.0–4.3 而妥协。
> - **迭代自动提交推送（附带版本号 · 全量纳入未跟踪资产）**：每完成一轮版本迭代并静态核查无误后，**自动执行 `git add -A`、`git commit` 并 `git push` 推送到远程仓库**，无需用户额外提醒；必须将所有新增/未接入版本管理的贴图、模型、`.import` / `.uid` 等资产一并纳入提交（忽略项由 `.gitignore` 过滤）；**凡涉及游戏版本更新（与官网实时同步），提交信息必须附带当前版本号**（如 `feat(v0.6.8): ...`）。
>
> **产品愿景红线**：在设计任何新玩法、新地形或新 UI 之前，必须先阅读 [VISION.md](./VISION.md)。核心定位：末世余生 / 主动隐居体验（白天出门拾荒与搭建房屋外部结构，晚上关门在温暖隔音的室内装修）；**零门槛「许愿 → 发布任务 → 出门收集 → 一键打造摆放」循环**（严禁引入繁琐的配方记忆或九宫格合成表）；未来同时拓展更多自然生态地形与传统大城市生活场景。

## 视觉改动必做：实际 GPU 渲染截图验证
凡涉及画质、模型、材质、灯光、天气、场景或 UI 的修改，**必须用 `tools/capture/` 实际渲染截图并查看图片验证**，不能只靠 headless 日志或主观推断（逻辑/脚本校验仍可用 `godot --headless --quit`）。
1. 使用 Godot 4.8 Forward+ 实际 GPU 渲染：`godot --path godot-lakeside --script ...`，**严禁用 `--headless` 截图**（`--audio-driver Dummy` 仅用于音频）。
2. 统一入口：`.\tools\capture\capture.ps1 [-Scenario <json>] [-Hud] [-Output <新目录>] [-Resolution 960x540] [-Quality low|balanced|high]`；默认输出到 `%TEMP%\Lakeside-<guid>\` 并打印路径。固定机位库在 `tools/capture/scenarios/`（6 个生态 + 公寓 + 房型外观）。自定义机位/时间/天气/画质写在 Scenario JSON（见 [tools/capture/README.md](./tools/capture/README.md)）。
2b. 前后对比：`.\tools\capture\compare.ps1 -Before <基线目录> -After <新目录>` 生成 `BEFORE | AFTER | DIFF x4` 拼图与亮度/RGB/RMSE 报告，用图片读取工具查看拼图即可定位变化。
3. 脚本通过 `reset_pose` 控制玩家位置/朝向，修改 `time_of_day`、`set_weather`、画质与 HUD；等待 `RenderingServer.frame_post_draw` 12 帧后用 `root.get_texture().get_image().save_png()` 存盘；不覆盖玩家真实存档（`user://save_data.json` 的读写/重置均被覆盖为空操作）。
4. **修改前后用同一机位各跑一次**，用图片读取工具逐张查看 PNG，检查遮挡、穿插、亮度、边缘、倒影、雾效与 UI；发现问题就改，改完重截，循环至符合预期。只有全部 PNG 生成且日志无脚本/着色器错误才算完成。
5. 涉及操作交互的功能（按键、拾荒、摆放、菜单、门、访客等）另做真实交互测试。
6. 交付时展示实际渲染截图路径、机位、画质与验证结论。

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
  - `scripts/ai_craft/craft_api.gd` — `HTTPRequest` 调用 OpenAI 兼容大模型接口（自动读取 `.env`）+ 5 套离线精选 Mock 蓝图
  - `scripts/ai_craft/mesh_builder.gd` — 基础几何体拼装 + 底部 `y = 0` 自动贴地 + `OmniLight3D` 挂载 + 碰撞盒生成 + `modelPath` 外部 `.glb` 扩展口（`res://assets/models/`）
  - `scripts/ui/hud.gd` — `CanvasLayer` 毛玻璃 HUD、准星、`[E]` 交互提示、右上角任务卡片、开场/暂停地形天气面板、`Tab` AI 许愿弹窗与退出按钮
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
