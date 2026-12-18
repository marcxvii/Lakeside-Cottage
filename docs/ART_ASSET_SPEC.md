# 美术资产规范（v0.26）

> 本规范约束所有进入 `godot-lakeside/assets/` 的贴图、模型与 HDRI，目标是支撑 v0.27–v0.34 的写实画质升级。新增或替换资产前先对照本文件。

## 1. 资产来源（按优先级）

1. **Poly Haven**（CC0）：优先，100% 免费。API 检索：`https://api.polyhaven.com/assets?t=textures|hdris|models`，需要自定义 `User-Agent`。
2. **ambientCG**（CC0）：补充贴图，API：`https://ambientcg.com/api/v2/full_json?type=Material&q=<keyword>&limit=10`。
3. **3DTextures.me / ShareTextures**（CC0）：墙纸、织物、木瓦、砖石等补充贴图。
4. **Blender 自制 / CC0 模型库**（Quaternius、Kenney 仅作低优先备选，风格偏卡通不优先）。
5. **禁止**：来源不明、许可证非 CC0/MIT、需要署名却不能署名的资产。

## 2. PBR 贴图通道规范

| 通道 | 文件命名 | 要求 |
|---|---|---|
| 基础色 | `albedo.jpg` | 1K 或 2K；不含烘焙光照；sRGB |
| 法线（OpenGL） | `nor_gl.jpg` | **必须 `nor_gl` / `NormalGL`**，严禁 DirectX 的 `nor_dx` |
| 粗糙度 | `rough.jpg` | 灰度单通道 |
| 环境遮蔽 | `ao.jpg` | 可选，优先使用资产自带 |
| 高度 / 置换 | `height.jpg` | 可选，用于 v0.28 地形混合与视差 |

- **纹素密度**：室内近景表面（家具、墙面、地板）目标 **512 px/m**，主视觉近景 / 建筑主墙 **1024 px/m**，远景地形与植被 **256 px/m** 即可。超出预算的贴图在导入前降采样，而不是靠运行时缩放。
- **平铺**：无缝贴图需自行检查边缘；单张贴图平铺尺寸控制在 1–2 m，配宏观色差（macro variation）避免重复感。
- **文件名统一**：`albedo.*` / `nor_gl.*` / `rough.*` / `ao.*` / `height.*`，目录名用 `assets/textures/<主题>/`。

## 3. 模型（.glb）规范

- **格式**：统一单文件 `.glb`（`tools/fetch_assets.py` 的 `pack_gltf_to_glb` 可把 Poly Haven 的 glTF+贴图打包）。贴图优先内嵌，避免 `.glb` 外挂散图。
- **比例**：1 单位 = 1 米；Y 轴向上；底部贴合 `y = 0`；正前方统一 `-Z`（摆放系统依赖）。
- **面数预算**：主角建筑模块 ≤ 8k 三角面 / 件；家具 ≤ 4k 三角面 / 件；近景小道具 ≤ 1.5k 三角面；扫描岩石/倒木 ≤ 5k 三角面。超过时先减面或配 LOD。
- **倒角与法线**：硬表面必须带倒角 + 正确法线/切线，禁止裸露直角盒子作为主视觉。
- **LOD**：主视觉资产准备 3 档（L0 100%、L1 ~50%、L2 ~20%），Godot 导入时生成或手工提供。
- **碰撞**：不内嵌碰撞网格，由 Godot 侧按 `CraftBlueprint` / 摆放系统自动生成贴合碰撞盒。

## 4. HDRI 规范

- 格式 `.hdr` 或 `.exr`，1K/2K 足够（夜空可与白昼分开）。
- 天空与太阳方向需与 `time_weather.gd` 的太阳轨迹一致；主光源仍由 `DirectionalLight3D` 提供，HDRI 负责环境光与反射。

## 5. Godot 导入预设（`.import`）

- **贴图**：启用 `VRAM Compressed`（桌面端）+ Mipmap；法线贴图标记 `Normal Map`；粗糙度/遮蔽等灰度图可标记 `Linear`。
- **`.glb`**：启用自动 LOD 生成（如可用）；法线/切线保留；关闭不必要的动画导入（静态资产）。
- **压缩与命名**：所有 `.import` 与 `.uid` 文件随资产一起纳入 git 提交（遵循 `AGENTS.md` 自动提交约定）。

## 6. 资产登记

- 每套新资产在 `godot-lakeside/assets/polyhaven_manifest.json` 对应分区登记（`textures` / `hdri` / `models`，或后续扩展分区），记录 `id`、`name`、`res`、`path`、`size_kb`。
- 运行 `python tools/check_assets.py` 做批量校验：缺通道、法线非 OpenGL、文件缺失都会报错。

## 7. 性能预算

| 画质档 | 目标 | 关键约束 |
|---|---|---|
| 精致（high） | 1080p 中端独显 60 FPS | 全效果开启：SDFGI/SSR/SSIL/体积雾/4 级联阴影/2K 贴图 |
| 均衡（balanced） | 1080p 中端独显 60 FPS | FSR 2.2 80%，关 SDFGI/SSR/体积雾，保留 SSAO+SSIL |
| 流畅（low） | 集显 45+ FPS | FSR 1.0 67%，关 SSAO/SSIL/Glow，阴影正交降级 |

- 任何资产替换后必须执行 `-Samples 180 -AllQualities` 同机对照，确认不跌破上表。
