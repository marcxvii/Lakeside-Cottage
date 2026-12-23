# Lakeside Cottage — UE 5.9 开发路线图（v3.0）

> 唯一权威设计见 [UE5_BLUEPRINT.md](./UE5_BLUEPRINT.md)。实时交接与下一轮唯一任务见 [../HANDOFF.md](../HANDOFF.md)。

### 显示与性能专项（2026-12-23）

- [x] 合并制作人确认清晰的三种显示方案。统一入口、高 DPI、窗口切换、4K 场景重建和第一轮级联阴影优化已接入。
- [x] 加入[窗口切换与徒步回归](DISPLAY_QA.md)，复核 UE 5.9 正式版的插件支持情况。玩法里程碑未推进。
- [x] 分段复核松林和木桥的 GPU 耗时，完成原生 2K 阴影细节对照。木桥平均帧率未改善，保留默认设置。
- [x] 查清木桥 GPU 双队列时间线：Epic 软件 Lumen 异步 Compute 队列（~20 ms）盖过 Graphics 队列吞掉阴影收益。已落地保留双面树叶透光与 SurfaceCache 图集的 High 档 Lumen 预算，完整徒步 900p **77.2 FPS** / 1440p **46.2 FPS**（`bias=2` 隔离试验 48.0）/ 2160p **44.1 FPS**，木桥与室内截图目视无退化。
- [x] **第四轮帧率红线达标优化（2026-12-23）**：原生 TAA + `Nanite.MaxPixelsPerEdge=1.5` + 阴影/Lumen 预算调优（保留松针透光与 4096 图集）。完整 80 秒徒步实测：1K **115.4 / 90.4 FPS**、2K **80.6 / 68.2 FPS**、4K **74.0 / 62.5 FPS**，全部超额达成目标；截图留档 `docs/verification/perf_target/`。
- [x] **制作人试玩四项体验打磨（2026-12-23）**：防闪光弹快速自动曝光与白天光照回调 + Lakeside OS「显示」页亮度/对比度/时段设置（存档持久化）；移除内湖/家门口误放海浪声源并重做 CC0 淡水湖涟漪 `S_Amb_LakeLap`；纯 C++ Slate 图形化手机（聊天/任务/家具）与 Lakeside OS（邮件/委托双栏/商城卡片/财务 KPI/显示）及 `L` 键可折叠魔兽世界式任务追踪器；修复棚屋浮空穿模并重做修补木板（未修：真实木纹贴地翘板+三钢钉；钉牢：完全隐藏恢复原状），14 张隔离桌面 GPU 截图归档 `docs/verification/polish_20261223/`。
- [x] **开局松林曝光紧急修正（2026-12-23）**：修复 `MinBrightness=0.38` 锁死林荫暗处的问题（调至 `0.09..2.20`、`Sun=4.8 / Sky=2.6`、`bias=+0.10`、快速双向收敛 `SpeedUp=12 / SpeedDown=8`、`ColorGammaShadows=1.06`）；新增 `-LightQA` 实拍 8 视角（出生点松林 `mean=0.235 / dark<4%=2.5%`，转身看海前后 `0.293→0.291` 零闪光弹，出林看湖 `white>94%=0.1%`），留档 `docs/verification/light_qa_20261223/`。
- [ ] 待制作人试玩确认出生点松林与海面/湖面光影、淡水湖听感、图形化手机/电脑与修补木板手感。
- [x] 资产打磨：翻新垃圾与废料筐升级为真实模型（`Cardboard_Box_Open_1`、`Wooden_Crate_1`、`Plastic_Trash_Bin_Bin` 与自绘扎口废料袋 `SM_TrashBag_Tied`），废料筐避开绿植垂叶，隔离桌面实测落地与拾取抛投复位全通，截图留档 `docs/verification/m5_props/`。

### 开发进度

- [x] **Env — 工具链与官方 MCP 就绪**
  - [x] UE 5.9.0 正式版 + D3D12 `SM6`（Nanite 可用）
  - [x] VS 2022 Build Tools `17.14.38010.16`（MSVC `14.44.35230.0`）+ Windows 11 SDK `10.0.26100.0` + `UBT Win64 VALID`
  - [x] 官方 `unreal-mcp` 统一空闲端口 `8090`（Antigravity / OpenCode / Codex 全对齐）
  - [x] 第一版 `Lakeside_Main.umap` 湖景场景（Fab 模块小屋 + 128 棵松树 + 离屏实拍验收）
  - [x] 清理 `style-lakeside/`，建立 `unreal-lakeside/` 主工程规范、蓝图、技能与接力棒

- [x] **M0 — 干净 C++ 核心骨架与第一人称徒步地基**
  - [x] 将 `LakesideCottageUE.uproject` 升级为带 `Source/LakesideCottageUE/` 的 C++ 工程并完成编辑器 DLL 编译（补装 `.NET Framework 4.8 SDK`，`0 Error`）
  - [x] 接入 `EnhancedInput` 第一人称角色（身高 166cm、走路微晃、`Shift` 慢跑、按地面材质区分脚步声钩子、平滑交互射线）
  - [x] 实现通用交互接口、委托驱动极简 HUD 与首批实体：可开关木门（同步碰撞）、开关暖灯（`M_SwitchPlate` 象牙哑光开关板）、可坐下观景木凳
  - [x] 通过 `wire_m0_cpp.py` 装配 `Lakeside_Main.umap` 默认 `GameMode` 并完成 `TraceWorld` 门洞碰撞、灯光开关（`50.0->0.0->50.0`）与 3 张 1920×1080 离屏截图验收
  - [ ] 待制作人前台 1080p PIE 试玩补测真实帧率并记录到 `docs/VERIFICATION.md`

- [x] **M1 — 海岛抵达徒步动线与自然环境升级**
  - [x] 生成 520m×440m 确定性海湖小岛地形 `SM_IslandTerrain`（外海浅湾、海岸碎石坪、206.9m 徒步坡道、浅溪谷、高处 Reveal 豁口、内湖盆地、远山环抱）与 `M_IslandTerrain` / `M_OceanLakeWater` / `M_TrailGravel`
  - [x] 通过 `FabToolset` 免费拉取并本地接入 **`Cessna 172 Aircraft`**（CC-BY）、**`TidewatchLite`** 木栈道套件、**`Quixel Megaplants`（`Baltic Pine` / `Bracken Fern` / `Common Bulrush`）**；已启用 `ProceduralVegetationEditor`、`DynamicWind`、`PCGWaterInterop`、`WaterExtras` 与 `r.Nanite.Foliage=1`
  - [x] 搭建海岸出生（背对稳稳贴地的 `Cessna 172`）→ 温暖琥珀岸灯步道 → 30m `TidewatchLite` 跨溪木栈道 → 高处 Reveal 豁口 → 自家小屋（**修复山墙三角缝隙 + 门廊抬高并补齐右前柱**）→ 对岸老顾棚屋与木栈桥
  - [x] 试点摆放 24 株 `Megaplants Bracken Fern` 与 24 株 `Bulrush` 骨骼网格体（DynamicWind + Nanite Foliage），并实测进程内存 `5.23 GB`、`gpuMs 1.32 ms`（空闲视口）
  - [x] 新增 C++ `ULakesideTimeOfDaySubsystem`（`T` 键切换白天 / 黄昏 / 蓝调暮夜，修复 `unreal.Color` 关键字色温，无 `AEM_MANUAL` 黑屏）+ `ALakesideHUD` 开场 3 行黑屏短文字演绎与老顾 3 段地标轻短讯
  - [x] 完成 12 张 1920×1080 离屏 GPU 验收截图（`m1_*.png`）。当时的脚本只扫描旧原型，未证明 UE 文案通过
  - [x] **M1.5 制作人试玩反馈升级**：雕塑海岸出生点背后的新月形开阔海湾与登岸木栈道（修复 `Cessna 172` 黑机身，改为白蓝航空涂装）；森林加密至 1,767+ 棵满冠高松（自动过滤枯杆 `SM_Pine_Tree_04`）+ 16 株 `Megaplants Baltic Pine` + 55 株 `Bracken Fern` + 草丛灌木落木，修复暗部天空反光；将原 32 m² 破旧小屋升级为 **100.8 m² 现代北欧木石大宅**（悬挑无柱大露台 + 两级 18cm 缓坡宽台阶轻松步行上台、客厅毛石壁炉/餐厅/厨房岛台/木格栅卧室/双屏电脑房 5 大功能区，门扇与座椅精确贴地 Z=36cm 零穿模），留档 10 张 1920×1080 离屏截图至 `docs/verification/lodge_v2/`
  - [ ] 待后续迭代：接入 `Water` 插件 `WaterBody` 与 `PCG` 动态规则散布、进一步引入写实室内家具 Fab 包替换精雕几何家具，以及待制作人前台 PIE 实测帧率与体感

- [x] **M2 — 翻新六动词与手感打磨**
  - [x] 垃圾抓取抛投（投偏自动回手，含废料筐接收弹动与入筐消融）
  - [x] 污渍 Decal 扫擦消融（`M_Reno_Dirt` 径向噪点羽化，≥90% 自动连锁全清，剩余 ≤5 处柔和微光引导）
  - [x] 损坏点锤击分步修补（3 击矫正 + 木屑粒子爆发 + 单次轻点动镜头反馈）
  - [x] 墙面滚筒竖条刷漆（6 条无缝动态材质竖条，`C` 键实时切换 5 种莫兰迪/北欧漆色）
  - [x] 大件搬运安装（柴火木架 + 0.68x 负重慢走 + 壁炉旁安装位）与家具射线摆放（12.5cm 吸附、45°/15° 旋转、`M_Reno_Preview` 红绿合法高亮、`Z` 撤销、`X`/`E` 全额退款）
  - [x] 新建 3 个参数化主材质（`M_Reno_Solid` / `M_Reno_Dirt` / `M_Reno_Preview`），完成 7 张 1920×1080 Before/Half/After 离屏截图验收（`docs/verification/m2_renovation/`）、文案硬门禁与 1 轮只读代码审查修复（High/Medium 全清）

- [x] 制作人试玩反馈的技术回归（[测试记录](ARRIVAL_QA.md)）
  - [x] 2K 默认档调优、日间照明、贴地林道，整理餐厅、书房和壁炉区，升级四扇门及冰箱
  - [x] 本机 Fab 三件工具，摆放时核对模型边界与四角支撑，复核初始摆设间距
  - [x] 分区清单、老顾短信、书房邮件和单局接单
  - [ ] 制作人实际试玩确认流畅度、住宅布局、引导和工具手感
- [x] **M3 — 极简经济、存档与首个委托闭环**
  - [x] 原子 `SaveGame` 持久化（临时文件写完再覆盖正式存档；文件头带魔数、长度与 CRC，损坏文件隔离为 `.corrupt` 不再反序列化崩溃；余额 `¥` 起始 160、委托状态、家具布局与实付价、工具等级、翻新进度、远景亮灯 `Horizon Beacon`；预览一键完成不写存档防污染；测试槽位用 `-LakesideSave=` 启动参数切换）
  - [x] 老顾第一份完整装修委托（书房邮件接单 → 徒步抵达棚屋清理翻新 → 回书房交房 → 基础报酬 `¥1,200`，小屋与棚屋都收拾利索再交房讲究奖金 `¥300`，只付一次；交房后工具升二级，拖把与锤子提速）
  - [x] 交房后对岸建筑永久亮灯，未交付前黄昏和蓝调时段也不亮；亮灯前后离屏截图留档 `docs/verification/m3_beacon/`
  - [x] 买家具扣钱包、收起与撤销全额退款；重启后余额、家具、工具等级、翻新进度与亮灯全部恢复（PIE 实测）
  - [x] 露台翘板 `M2_Repair_Deck` 往东微调 45cm 避开户外长凳边缘并存入地图；纸箱与废料袋替换真实模型留待后续资产轮次
  - [ ] 待制作人双击 `Play-UE-2K.cmd` 完整试玩一单并反馈手感与节奏

- [x] **M4 — 现代简洁 UI（委托驱动 HUD，手机与 Lakeside OS 正式化）**
  - [x] 极简 HUD（中心微准星、短动词交互提示、任务卡常驻余额，无禁用符号）
  - [x] 随身手机（老顾短信、余额、进度清单双份切换、家居商城入口提示；相册留待后续）
  - [x] 窗前书桌家用电脑 Lakeside OS 四页（邮件接单交房、委托进度、家居商城目录价与余额判断、财务），Tab 换页，Esc 或 F 离开；房产照片墙与作品集未做假页面，留待有内容后接入
  - [x] PIE 实测手机开合与电脑四页循环、非邮件页回车不触发接单、测试槽位隔离（M4QA01 已清理）；界面截图留档 `docs/verification/m4_ui/`；提交前只读审查无 Critical 与 High
  - [ ] 待制作人双击 `Play-UE-2K.cmd` 试玩手机与电脑四页并反馈

- [x] **M5 — 真实自然声学与生活氛围微打磨**
  - [x] 引入 CC0 写实自然拟音（林风、湖浪拍岸、炉火、溪流、虫鸣、鸟鸣、木梁轻响、四类地面脚步声与全套翻新/交互/UI 音效，共 38 条（2 条未接线的循环床已删除），授权清单见 `docs/ASSET_LICENSES.md`）+ 室内与开关门平滑低通隔音滤波（2026-12-23 复核修正：统一曲线后无头实测室外 18000Hz → 强制室内全部 11 路外景循环 650Hz → 恢复室外 18000Hz；旧口径 760/4639Hz 为公式回读值，已作废）
  - [x] 浮尘光束微尘、炊烟柔雾柱、蓝调/黄昏萤光点缀、炉火舌与火星、暖光灯丝微闪与炉火呼吸光（池化 ISM + 软贴图材质；首验 4 张在 `docs/verification/m5_ambience/`，复核修正后 2 张离屏截图与无头诊断摘录在 `docs/verification/m5_fix/`）
  - [x] 纸箱/木箱/废料袋/废料筐真实模型替换完成（2026-12-23，`docs/verification/m5_props/`）
  - [ ] 翻新前后反差强化留待后续打磨轮次
  - [ ] 待制作人双击 `Play-UE-2K.cmd` 试玩声音听感（关门隔音、脚步区分、音量配比）与氛围观感

- [ ] **M6 — 30 分钟垂直切片验收（Go/No-Go）**
  - [ ] 制作人前台完整试玩并回答蓝图 7 问体验标准
  - [ ] 通过后再规划第二张风景地图、更多大空间住宅与新委托

## 2026-12-23 工具维护

统一 UE 入口与技能。入口校验和 C++ 文案初筛见 [工程规则](../AGENTS.md)。本轮不改变 M5 试玩状态或 M6 决策。

新增空间、美术、关卡、选材与画面复核技能，实测工具见[场景检查](SCENE_CHECKS.md)。本轮只读主地图，未改变关卡与试玩进度。
