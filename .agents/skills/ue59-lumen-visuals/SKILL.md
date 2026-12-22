---
name: ue59-lumen-visuals
description: UE 5.9 写实湖畔自然环境与室内光影打磨指南（RTX 5060 8GB、SM6/Nanite/软件 Lumen/TSR、Water、PCG、室内外冷暖反差与性能预算）。在调整光照、后处理、材质、地形水体、PCG 植被或复刻参考图氛围时使用。
---

# UE 5.9 写实画质与性能调优（Lumen / Nanite / PCG / Water）

硬件基准：**RTX 5060 Laptop 8GB**｜目标：**`1920×1080` 白天 ≥60 FPS、黄昏 ≥45 FPS**｜纹理池：`2500MB`。
审美基准：必看 [10 张室内外参考图](../../../docs/references/interior_vision/README.md) 与 [SCENE_DESIGN.md](../../../unreal-lakeside/docs/SCENE_DESIGN.md)。

## 1. 管线基线（已启用，勿随意改坏）
- **D3D12 + `SM6`（`PCD3D_SM6`）**：Nanite 已可用（开发期只保留 D3D12 SM6，打包前再评估兼容老卡回退）。
- **软件 Lumen 全局光照与反射 + TSR 抗锯齿**：暂保持 `r.Lumen.HardwareRayTracing=0` 与级联阴影（`r.Shadow.Virtual.Enable=0`），待前台 1080p PIE 帧率确认余量后再评估开启 VSM 或硬件光追。
- **材质贴图**：CC0 PBR（Poly Haven / ambientCG）法线**必须用 OpenGL 格式（`NormalGL`）**，严禁 `NormalDX`。

## 2. 室内外光影与防黑屏红线
1. **曝光陷阱**：`PostProcessVolume` 设为 `AEM_MANUAL` + bias 会让编辑器/PIE 视口近黑（离屏截图却正常）！视口默认保留自动直方图；任何曝光改动必须同时核查视口客户端。
2. **禁止小面积高自发光当主光**：会导致 Lumen 噪点闪烁；主照明用 `DirectionalLight`（太阳）+ `SkyAtmosphere` + 实时捕获 `SkyLight` + 室内合理半径的 `PointLight` / `RectLight`。
3. **冷暖庇护反差**：白天靠大面落地窗框入湖光、树影和远山；黄昏/蓝调暮夜压低室外天光色温，点亮壁炉、吊灯与门廊暖灯（形成湖面暖光倒影）。
4. **空间尺度**：起居室避免逼仄小黑屋，保持开阔挑高感与通透观景面；窗前不要放遮挡湖景的家具。

## 3. 自然环境（徒步核心体验）
- **真实资产优先（2026-11-05 起 Quixel Megascans 在 Fab 永久免费）**：
  - 首选 `FabToolset` 搜索并导入 **Quixel Megascans**（木石 PBR、苔石、倒木，以及翻新玩法专用的水渍/霉斑/泥印/青苔 **Decals**）。
  - 森林与灌木优先在 M1 引入 **Quixel Megaplants**（需启用 `ProceduralVegetationEditor` 插件 + Project Settings 开启 `Nanite Foliage`），享受原生 Nanite 植被细节。
  - 禁止用基础几何体圆锥树/方块沙发冒充成品；第三方 Fab 大包务必保持 `.gitignore` 排除，接受 Fab EULA 须制作人本人点击。
- **Dynamic Wind（UE 5.9 极早期实验性功能 · 须试点兜底）**：
  - `Engine/Plugins/Experimental/DynamicWind`（被 PVE 依赖）支持 Nanite Skinning GPU 骨骼解算与角色 **Push Capsule 推进胶囊体**实时拨草。
  - **禁止一上来全图硬上**：先在 M1 小片徒步草地验证，配合 `PerfToolset` 核查显存/帧率与稳定性；若出现崩溃、闪屏或掉帧超预算，立即回退传统轻量 WPO 风吹材质。
- **PCG 散布原则**：用模块化子图分离采样、坡度/高度过滤与实例生成，暴露确定性 `Seed`，优先使用 Static Mesh Instancing 而非大量独立 Actor；严禁挡住主视野和徒步步道。
- **Water 插件湖岸**：结合真实高差地形做出岸边缓坡、碎石滩、倒木与伸入水面的木栈道，确保岸线过渡自然无漂浮。
- **渲染瘦身参考**：需要排查显存/帧率/冗余着色器时，同步读取 UE 5.9 官方 `D:\ue5.9\UE_5.9\Engine\Extras\AgentTools\Skills\unreal-trim\SKILL.md`。
