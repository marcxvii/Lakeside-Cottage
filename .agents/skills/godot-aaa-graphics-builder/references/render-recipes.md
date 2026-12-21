# Godot 4.8 Forward+ 写实渲染与光照配方（Lakeside Cottage）

**前置原则**：先保证空间比例、建筑结构与家具模型本身正确，再调材质、光照与后处理。

## 1. 渲染管线与色调映射（硬约束）

- **渲染器**：Godot 4.8 **Forward+**。
- **色调映射**：`Environment.tonemap_mode` 使用 **ACES Filmic**（或必要时对比 AgX）；`tonemap_exposure` 必须对着实机第一人称室内外切换画面调校，严禁只在室外或标题页调参。
- **后处理红线**：开启 **SSAO** 与克制 **Glow**（`glow_hdr_threshold >= 1.2`，仅让灯丝/暖光/Horizon Beacon 微泛光，不让白墙和天空泛光）；**默认关闭 SDFGI 与 SSIL**，保护 Mac M 系列与 Windows 集显帧率。
- **分辨率缩放**：保留三档预设——`精致`（原生 + VolumetricFog）、`均衡`（默认 FSR 2.2 80%）、`流畅`（FSR 1.0 67%）。

## 2. 光照层次（室外自然光 + 室内温馨暖光）

- **主光（`DirectionalLight3D`）**：负责太阳/月光方向与主投影；调好 `directional_shadow_max_distance` 与 split 距离，用 `shadow_bias` / `shadow_normal_bias` 消除阴影痤疮与悬浮漏光。
- **室内实用光（`OmniLight3D` / `SpotLight3D`）**：壁炉、台灯、落地灯与门廊灯给暖色层次；控制动态投射阴影的点光源数量，避免无节制堆叠导致掉帧。
- **冷暖对比**：黄昏/雨夜/雪天保持室外天光偏冷、室内与对岸 Horizon Beacon 灯光偏暖，用色温差建立归属感与远景视线焦点。
- **局部反射**：对水面、玻璃窗与抛光木面优先检查 `ReflectionProbe` 与湖水着色器菲涅尔反射，镜头转动时不能出现明显屏幕空间裁切黑边。

## 3. PBR 材质与贴图纪律

- **法线格式**：所有外部法线贴图**必须为 OpenGL 格式（`nor_gl` / `NormalGL`）**，严禁混入 DirectX 法线导致凹凸反转。
- **粗糙度层次**：区分哑光（织物、原木、墙漆 `0.75–0.95`）、半哑（打蜡地板、陶瓷 `0.35–0.55`）与高光（玻璃、金属五金 `0.05–0.25`），避免全场景塑料反光。
- **污渍与翻新反差**：翻新前污渍 `Decal` 与破损贴片应降低局部反射并增加视觉噪点，清理与刷漆后立刻呈现干净、均匀的材质高光与明度提升。
- **植被与草海**：森林使用 `Cosmo Tree Gen` + `MultiMeshInstance3D` 合批（保留 `use_colors = false` 以维持顶点内部 AO）；树叶与草地 Alpha Scissor 必须配合 **Limited Mipmaps（`textureLod`）** 与距离缩隐，防止远处闪烁或稀疏消失。

## 4. 雾效与深度层次

- 深度雾与体积雾（`VolumetricFog`，仅精致档）用于拉开前景木屋、中景湖面与远景山脉的空气透视，绝不能把 15 米内的建筑和交互物糊成灰片。
- 调雾后必须同时核对白天、黄昏、雨天与夜景四种状态下的对岸 Horizon Beacon 可见度。

## 5. 性能定位顺序

出现帧率下降时，严格按以下顺序排查与优化：
1. 先查 `Performance` 单例（FPS、Draw Calls、Primitives、VRAM）与 `-Samples 180 -AllQualities` 对比；
2. 优先削减多余的动态阴影光源、过高体积雾/后处理开销与透明过绘；
3. 再检查合批（`MultiMeshInstance3D`）、LOD / `visibility_range_*` 与超大未压缩贴图（优先 1K/2K）；
4. 最后才考虑在不影响视线焦点的区域降低道具密度。
