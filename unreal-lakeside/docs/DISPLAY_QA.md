# 试玩窗口与徒步性能

双击根目录的 Play-UE-2K.cmd。默认 1600×900，可拖动窗口。按 Esc 释放鼠标。F6 回到小窗，F7 选择 2560×1440，F8 在当前屏幕无边框全屏。目标窗口达到屏幕宽度或高度时直接铺满当前屏幕。重新双击始终从小窗开始。

游戏模式按显示器物理像素输出。默认场景在 16:9 下到 1440p 为止使用原生分辨率，之后由 TSR 从约 369 万像素重建到目标尺寸。文字按窗口像素绘制。保留 Epic 间接光和纹理池，将 Epic 级联阴影从 3 级调至 2 级，距离系数从 0.7 降到 0.35，分辨率上限从 2048 调至 1536。检查远树阴影切换时留意有无明显跳变。

## 后台复测

从仓库根目录编译 Editor Development 后运行。测试使用 tools/capture/desktop.py 的隔离桌面、UE AgentMode、独立用户目录和 DisplayTrial 存档。结果在 unreal-lakeside/Saved/DisplayQA 内，按轮次隔离。

- `python -B unreal-lakeside/Tools/check_display.py modes` 在离屏平台模拟 4K 桌面，注入游戏内按键，检查四次视口尺寸、窗口模式和含 HUD 的 PNG。不能覆盖真实 Windows 窗框、跨屏拖动或实际呈现延迟。
- `python -B unreal-lakeside/Tools/check_display.py 1440` 从出生点步行，过桥下坡，按 E 开门，进入屋内，转身走回室外。参数可改为 900、1080、2160。独立运行，不与其他 GPU 测试重叠。
- 路线使用角色移动与碰撞，按 13 个路标记录 CSV。只统计开始行走到回到室外之间的帧。平均帧率为 1000 除以平均帧耗时，1% Low 为 1000 除以最慢 1% 帧的平均耗时。显存取 UE 报告的本地显存用量峰值。场景为默认时段。

### 分段排查

启动前若发现 UnrealEditor.exe 已在运行，脚本会跳过测试。测试开始后再打开游戏仍会争用 GPU，重叠的轮次作废。

- 在原命令后加 `--read 轮次目录` 可直接重算已有报告。目录选包含 Saved 的那一级。此模式不会启动引擎或改写报告。
- `python -B unreal-lakeside/Tools/check_display.py 1440 --shadow-bias 2` 仅在测试进程覆盖 r.Shadow.NaniteLODBias。UE 5.9 引擎默认值为 1。调大后，Nanite 向阴影贴图绘制较粗的几何细节。脚本检查日志中的实际设置值。省略该参数测项目原配置。
- 每段报告列出 GPU 时间、阴影深度、延迟光照、TSR、预深度、基础着色、Nanite 可见性和基础着色耗时，单位为毫秒。各项可能重叠，不能相加推算总耗时。绘制调用和图元数量取 RHI 全场景均值，不能据此单独归因给某棵树或某个材质。

## 2026-12-23 第四轮 1K 90/60 与 2K/4K 60/45 达标优化

制作人明确最低性能红线：**1K（1080p）日常 ≥90 FPS / 最低 ≥60 FPS**，**2K（1440p）/ 4K（2160p）日常 ≥60 FPS / 最低 ≥40–45 FPS**，同时保持高画质。

先用 `-nullrhi` 审计地图：全场景仅 `Sun_Main` 投射动态阴影，共 2,401 个 Nanite ISM 阴影实例（1,766 棵松树至 150m、458 株灌木至 35m、177 块岩石倒木），DrawCalls 仅 ~325，GameThread 仅 ~3.3 ms，100% 为 GPU 瓶颈。分轮稳态 A/B 对照（RTX 5060 Laptop 8GB，隔离桌面）：

- **第一轮桥面 1440p 10 档扫测（`sweep-1440-3fs2d7on`）**：原生 TSR 占 **4.56 ms**（Async Compute 1.51 ms + Graphics 2.53 ms），切换 **原生 TAA (`r.AntiAliasingMethod=2`)** 直接从 **41.9 → 50.4 FPS**（+8.5 FPS），画面锐度与 TSR 一致；叠加 `NaniteLODBias=3` + `RadiusThreshold=0.08` + `MaxCSMResolution=1024` 后 `ShadowDepths` **6.33 → 2.10 ms**，桥面达 **60.3 FPS**。
- **第二轮桥面 1440p Lumen 探针扫测（`sweep2-1440-q1qp2sm3`）**：`ScreenProbeGather.DownsampleFactor=48` + `NumAdaptiveProbes=8` + `Reflections.DownsampleFactor=2`（**继续保留 `TwoSidedFoliageBackfaceDiffuse=1` 与 `SurfaceCache.AtlasSize=4096`**），桥面稳态 **66.0 FPS（1% Low 50.8）**，室内无噪点/斑驳。
- **第三轮松林 1080p 阴影与 Nanite 扫测（`sweep3-1080-zfn6cirm`）**：`r.Shadow.RadiusThreshold=0.12` + `r.Shadow.DistanceScale=0.30` + `r.Nanite.MaxPixelsPerEdge=1.5`（**放弃 `NaniteLODBias=4`**，因截图发现远景松冠阴影略偏薄；保留 `bias=3`），松林稳态 **98.7 → 106.6 FPS（1% Low 77.7 → 81.7）**。

### 最终落地配置（11 项 CVar 均已在 `1440-mkoaj_k6` 日志确认生效）

- `Config/DefaultEngine.ini`：`r.AntiAliasingMethod=2`、`r.Nanite.MaxPixelsPerEdge=1.5`
- `Config/DefaultScalability.ini`：`r.Shadow.MaxCSMResolution=1024`、`r.Shadow.DistanceScale=0.30`、`r.Shadow.RadiusThreshold=0.12`、`r.Shadow.NaniteLODBias=3`、`r.Lumen.ScreenProbeGather.DownsampleFactor=48`、`r.Lumen.ScreenProbeGather.NumAdaptiveProbes=8`、`r.Lumen.Reflections.DownsampleFactor=2`、`r.Tonemapper.Sharpen=0.50`（保留 `TwoSidedFoliageBackfaceDiffuse=1` 与 `SurfaceCache.AtlasSize=4096`）

### 最终完整徒步实测（2026-12-23，全部 13 路标 + 开门进出小屋）

| 档位 | 目标（均 / 低） | 帧数 | 全程 FPS | 1% Low | 峰值 MB | GPU ms | 阴影深度 | 延迟光照 | 松林 | 木桥 | 下坡 | 小屋往返 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1K（1080p 原生） | 90 / 60 | 9258 | **115.4** | **90.4** | 3232 | 8.23 | 1.47 | 0.83 | 114.0 (93.9) | 113.2 (93.5) | 115.5 (86.6) | 123.1 (100.6) |
| 2K（1440p 原生） | 60 / 40–45 | 6470 | **80.6** | **68.2** | 3522 | 11.97 | 1.57 | 1.78 | 80.0 (68.2) | 78.4 (67.6) | 80.8 (68.2) | 85.3 (70.7) |
| 4K（2160p，2K→4K） | 60 / 40–45 | 5945 | **74.0** | **62.5** | 3643 | 13.08 | 1.58 | 1.78 | 74.0 (62.9) | 72.6 (62.0) | 73.7 (62.0) | 77.4 (66.6) |

相比第三轮优化后（2K 46.2 / 38.9，4K 44.1 / 37.0），2K 提升 **+34.4 FPS（+74%）**、4K 提升 **+29.9 FPS（+68%）**，峰值显存再降 134–148 MB；三档的 **1% Low 甚至均高于各自平均帧率目标**。4 张关键视角截图（桥面 1440p、松林 1080p、室内朝湖与室内墙面 1440p）留档 `docs/verification/perf_target/`，已逐张目视清晰无噪点无穿模。仍待制作人前台试玩确认动态 TAA 拖影/闪烁与 4K 观感。

## 2026-12-23 第三轮 GPU 时间线破案与 Lumen 预算优化

用 `ProfileGPU`（含 Graphics 与 Async Compute 双队列）和 `LakesideDisplayQA -BridgeProbe` 稳态对照定位了上一轮“木桥降低 Nanite 阴影细节反而没提速”的根因：

- **默认 Epic 软件 Lumen（`r.Lumen.AsyncCompute=1`）时**：Compute 异步队列耗时 **19.7–21.2 ms**（其中 `LumenScreenProbeGather` **14.7–15.2 ms**、`LumenSceneLighting` **2.2–2.5 ms**、`TranslucencyVolumeLighting` **1.0–1.6 ms**），反超或持平 Graphics 队列（19.8–23.2 ms）。因此把 `ShadowDepths` 缩短 1.5–1.9 ms 后，省下的时间被 `RenderDeferredLighting` 等待异步 Lumen 栅栏吃掉。
- **关闭 `r.Lumen.AsyncCompute=0` 验证**：独立成本为 `LumenScreenProbeGather` 7.83 ms、`LumenSceneLighting` 0.81 ms、`TranslucencyVolumeLighting` 1.39 ms、`ShadowDepths` 3.82 ms；并行时双方争抢计算资源与带宽（整帧仍约 28.1 ms）。
- **稳态交错对照（2560×1440 原生木桥，各 120 帧）**：

| 阶段 | 配置 | 平均 FPS | 1% Low | GPU ms | 阴影深度 | 延迟光照 |
| --- | --- | --- | --- | --- | --- | --- |
| `epic_a` / `epic_b` | Epic GI 默认 | 34.7 / 34.0 | 31.6 / 28.9 | 28.04 / 28.60 | 6.61 / 6.77 | 6.03 / 6.18 |
| `tv_off`（前轮） | Epic GI 仅关半透明体积追踪 | 36.5 | 32.7 | 26.59 | 6.37 | 5.89 |
| `high_a` / `high_b`（前轮） | 官方 High GI 默认 | 46.7 / 45.5 | 41.7 / 36.6 | 20.50 / 20.87 | 6.10 / 6.19 | 1.67 / 1.70 |
| `high_fol_a` / `high_fol_b` | High GI 保留 `TwoSidedFoliageBackfaceDiffuse=1` | 45.2 / 44.4 | 38.9 / 37.7 | 21.28 / 21.55 | 6.30 / 6.23 | 1.89 / 2.04 |
| `high_fol_b2` | 同上叠加 `r.Shadow.NaniteLODBias=2` | 46.4 | 39.0 | 20.65 | 4.87 | 2.46 |

- **画质取舍**：官方 High GI（`sg.GlobalIlluminationQuality 2`）默认把 `TwoSidedFoliageBackfaceDiffuse` 关为 `0`，木桥截图里顶部背光松针明显发暗。保留该项为 `1` 并保留 `SurfaceCache.AtlasSize=4096` 后，木桥松针透光感与 Epic 一致，2K 室内朝湖与室内墙面/地板截图也无明显噪点或漏光斑驳。已写入 `Config/DefaultScalability.ini` 的 `[GlobalIlluminationQuality@3]`。
- **暂未改默认值**：`r.Shadow.NaniteLODBias=2` 在解除 Lumen 瓶颈后已转为全段正向收益，但涉及远树阴影细节动态跳变，留待制作人试玩确认后再决定是否启用。

### 优化后完整徒步实测（2026-12-23）

RTX 5060 Laptop 8GB，UE 5.9.0 Development，D3D12 SM6，非打包版。每档均在隔离桌面走完约 80 秒 13 路标并按 E 开门进出小屋。

| 档位 | 帧数 | 全程 FPS | 1% Low | 峰值 MB | GPU ms | 阴影深度 | 延迟光照 | 松林 | 木桥 | 下坡 | 小屋往返 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 900p（默认小窗） | 6197 | 77.2 | 60.3 | 3155 | 12.24 | 5.20 | 0.46 | 71.4 | 73.9 | 81.3 | 84.0 |
| 1440p 原生 | 3715 | 46.2 | 38.9 | 3670 | 20.89 | 5.75 | 1.51 | 44.7 | 44.3 | 47.3 | 48.7 |
| 1440p 叠加 `bias=2`（隔离试验） | 3858 | 48.0 | 39.4 | 3669 | 19.98 | 4.45 | 1.97 | 46.2 | 45.6 | 49.1 | 52.1 |
| 2160p（TSR 2K→4K 重建） | 3553 | 44.1 | 37.0 | 3777 | 21.90 | 5.85 | 1.50 | 42.8 | 42.5 | 45.0 | 47.5 |

相比优化前第一轮：900p 全程 **67.6 → 77.2 FPS**（1% Low **51.3 → 60.3**），1440p 全程 **40.7 → 46.2 FPS**（比第二轮默认 37.2 高 **+9.0 FPS**，1% Low **29.6 → 38.9**），2160p 全程 **37.0 → 44.1 FPS**（1% Low **28.3 → 37.0**），峰值显存下降 139–249 MB。2K/4K 仍未到 60 FPS。2026-12-23 制作人试玩确认：未发现异常，植物自然，房间无闪烁；远树阴影细节（是否启用 `NaniteLODBias=2`）留待后续需要继续冲帧时再定。

## 2026-12-23 第二轮 2K 阴影对照

原生 2560×1440，按原配置、阴影偏差 2 的顺序各走一次。仅覆盖测试进程的 Nanite 阴影细节。时间列单位为毫秒。

| 路段 | 偏差 | 平均 FPS | 1% Low | GPU | 阴影深度 | 延迟光照 | TSR | Nanite 可见性 | Nanite 基础着色 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 全程 | 默认 | 37.2 | 29.6 | 26.29 | 5.95 | 4.97 | 4.09 | 2.64 | 2.76 |
| 全程 | 2 | 38.5 | 30.7 | 25.39 | 4.47 | 5.78 | 4.09 | 2.59 | 2.71 |
| 松林 | 默认 | 35.4 | 29.4 | 27.68 | 7.58 | 5.14 | 4.15 | 3.05 | 2.95 |
| 松林 | 2 | 36.7 | 30.9 | 26.64 | 5.89 | 5.80 | 4.16 | 2.99 | 2.91 |
| 木桥 | 默认 | 35.4 | 25.9 | 27.70 | 6.19 | 5.77 | 4.22 | 2.83 | 3.29 |
| 木桥 | 2 | 35.1 | 29.6 | 27.82 | 4.70 | 7.30 | 4.34 | 2.92 | 3.31 |

木桥阴影深度少了 1.49 ms，延迟光照多了 1.53 ms。两次 Nanite 主视图的两项耗时差均不超过 0.1 ms。单轮差异不能证明因果，且本次原配置全程帧率与第一轮相差 3.5 FPS。保留默认画质。下一步在木桥拆看光照、阴影投射和异步计算的 GPU 时间线，交错重复采样，再决定是否调整。没有验证偏差 2 的动态观感。

## 2026-12-23 第一轮实测

RTX 5060 Laptop 8GB，UE 5.9.0 Development，D3D12 SM6，非打包版。每档各跑一遍，均按 E 开门并走完约 80 秒的路线。各段最后四列为平均 FPS。

| 输出高度 | 帧数 | 平均 FPS | 1% Low | 峰值 MB | 松林 | 木桥 | 下坡 | 小屋往返 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 900 | 5429 | 67.6 | 51.3 | 3404 | 63.4 | 64.3 | 70.6 | 73.5 |
| 1440 | 3273 | 40.7 | 34.4 | 3804 | 39.5 | 38.3 | 41.6 | 43.8 |
| 2160 | 2979 | 37.0 | 28.3 | 4011 | 35.5 | 35.0 | 37.8 | 40.8 |

2K 全程 GPU 平均 24.02 ms，其中阴影深度 5.39 ms、延迟光照 4.50 ms、TSR 3.74 ms。4K 分别为 26.51、5.90、4.77、4.47 ms。4K 开前门附近出现一帧 76.7 ms 的尖峰，附近也记录到 FlushAsyncLoading，尚不能断定原因。优先复查木桥和林地的阴影与植被开销。2K 和 4K 尚未达到 60 FPS。

F7、F8、F6 顺序切换后，视口和含 HUD 的截图依次为 1600×900、2560×1440、3840×2160、1600×900。已检查余额、路线、手机快捷键和短信提示。制作人确认的是此前独立入口的清晰度，统一入口的跨屏表现、动态画质和主观流畅度待试玩。

本机未安装厂商超分插件。[NVIDIA 下载页](https://developer.nvidia.com/rtx/dlss)注明该版 5.9 Beta 仅兼容 Preview 2。[AMD 的发布说明](https://gpuopen.com/learn/amd-fsr-plugin-updated-for-unreal-engine-58/)确认支持 5.8，未确认支持 5.9 正式版。本轮保留内置 TSR，没有在旧显卡或实体 2K 屏上验证。
