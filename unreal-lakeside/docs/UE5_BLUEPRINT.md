# Lakeside Cottage — UE 5.9 v3.0 唯一权威蓝图（徒步 + 装修）

> **状态**：**唯一主开发权威文档**（2026-12-22 起）。
> **方向**：从零干净重起于 **Unreal Engine 5.9（`unreal-lakeside/`）**，**不背任何旧版 v2 废土/生存/惊悚/纯蓝图技术债**。`godot-lakeside/` 冻结为已定版参考原型，仅供设计对照与玩法参考。

---

## 0. 一页纸产品总览

| 项 | 内容 |
|---|---|
| 一句话定位 | **《Lakeside Cottage》= 沉浸式写实自然徒步 + 《房产达人》式房屋翻新 + 轻度生活剧情** |
| 目标玩家 | 成年 PC 玩家（Steam Windows 独显主力，基准 RTX 5060 Laptop 8GB / 1080p 60fps） |
| 核心体验权重 | **40%** 房屋翻新与装修 · **35%** 徒步观景与自然沉浸 · **15%** 自家住宅成长 · **10%** 人物故事与轻剧情 |
| 核心情绪 | 宁静、辽阔、自由、成就感、推门回家的归属感（零生存压力、零惊悚、零强制倒计时） |
| 核心循环 | **徒步出发 → 欣赏风景并抵达房产 → 清理翻新 → 交付验收（Before/After + 报酬 `¥` + 工具升级）→ 回家买家具装修自家 → 暮色远眺对岸亮灯 → 解锁新路线与新住宅** |
| 招牌记忆点 | **Horizon Beacon（世界因你亮起来）**：每交付一单，该建筑在自家视野与湖面反光中永久亮起暖灯 |
| 彻底冻结/放弃 | 废土生存、夜晚敲门惊悚、灯油/燃料扣耗、黄昏施工限时、旧拾荒防御数值、低模风格化（看火人风）路线、纯蓝图堆砌复杂逻辑 |

---

## 1. 为什么这套 UE 5.9 路线“最轻松、效果最好”

| 层面 | 唯一推荐方案 | 原因 |
|---|---|---|
| **核心玩法与数据** | **C++ Core（`Source/LakesideCottageUE/`）** | 纯文本、AI 读写/审查/重构效率最高、可单文件编译验证，彻底避免纯蓝图 `.uasset` 改不动的灾难 |
| **表现与 UI 布局** | **Blueprint / UMG 薄壳 + EnhancedInput** | 只负责挂载网格、材质参数、动画过渡、布局与字体；禁止把状态机和业务放进蓝图 `Tick` |
| **场景与资产组装** | **Official Unreal MCP（端口 `8090`）+ Editor Python** | 原生实时操控编辑器，批量摆件、改材质、PCG 散布、离屏 `SceneCaptureToolset` 验收 |
| **自然环境与建筑** | **Quixel Megascans（Fab 永久免费）+ Quixel Megaplants（PVE）+ `Water` / `PCG` + `DynamicWind` 试点** | 不再手拼方块房子或低模树；Megascans 的污渍 Decal 和木石 PBR 直接服务翻新与写实场景，Lumen + Nanite（SM6）拉满第一眼震撼感 |
| **资产检索与性能排查** | **官方 `FabToolset` + `PerfToolset`**（均已启用） | Agent 通过 `FabToolset` 搜免费资产核价导入；通过 `PerfToolset` 结合 `ue_trace_top.py` 监控 GPU/显存与热点 Pass |
| **跨项目参考边界** | `godot-lakeside/` 仅参考**体验节奏、文案口吻、任务闭环** | 不盲目搬运授权未核实的旧模型；所有 UE 资产严格记录授权并排除第三方 Fab 包出 Git |

---

## 2. 两大支柱玩法设计

### 2.1 徒步与风景沉浸（35% 权重）
- **开局与动线**：玩家在湖畔森林步道上出生，前方树林豁开、露出一栋临湖住宅与远山湖水。先用风景和构图建立“想住下来”的欲望，再推进任务。
- **徒步体感**：自然步频、镜头微晃、按地面材质区分脚步声（木地板 / 碎石土路 / 草地 / 栈桥）、`Shift` 慢跑、可坐下观景/休息、开关门窗带来的室内外隔音低通滤波切换。**M1 试点**：接入 UE 5.9 实验性 `DynamicWind` 插件 + 角色推进胶囊体（Push Capsule），实现走过草木实时拨开、离开后回弹（须带 8GB 显存/帧率与稳定性兜底，异常则回退轻量 WPO 风吹）。
- **景观结构**：真实高差湖岸地形 + `Water` 插件湖水（倒影、岸边泡沫）+ `Quixel Megaplants`（Nanite Foliage + PVE 程序化赤松/白桦/灌木）+ `Quixel Megascans`（苔石/倒木/崖岩/碎石滩，2026-11-05 起 Fab 永久免费）+ `PCG` 散布 + 木栈道与观景点 + 白天/黄昏/蓝调暮夜氛围切换。
- **红线**：徒步是松弛探索，**不做**饥饿/口渴/寒冷掉血条，**不做**迷路惩罚或空气墙乱拦。

### 2.2 房屋翻新与装修（40% 权重）
保留并打磨手感差异明显的 **六大翻新动词**（绝不退化成“对准按 E 等进度条”）：
1. **清理（垃圾）**：抓取实体垃圾抛入废料筐（投偏自动回手，零卡关）。
2. **清洁（污渍）**：拖把按住擦洗 Decal 污渍贴花（≥90% 自动连锁全清；最后 ≤5 处给柔和指引防找瞎）。
3. **修补（损坏）**：修补锤 2–3 击分步修复（递升敲击音 + 木屑粒子）。
4. **刷漆（墙面）**：滚筒竖条刷涂动态材质实例（`C` 键实时切色，满足底线后允许自由审美）。
5. **搬运（重物）**：双手搬运大件安装位（保留分量感，无限时压迫）。
6. **家具摆放**：射线吸附、旋转（45°/15°）、非法重叠红绿高亮提示、撤销（`Z`/`Ctrl+Z`）、收起按实付价全额退款。

### 2.3 极简经济与个人成长（15% 权重）
- 单货币 `¥`：委托基础报酬 + 客户讲究奖金 + 二级工具升级。
- 首单前即可逛家居商城建立欲望，家具价格梯度参考 `¥160–¥1,600`（旗舰件如毛石壁炉需要做完两单攒钱解锁）。
- 取消摆放/收起按实付价全额退款，杜绝误操作损失。

### 2.4 轻度生活剧情与设备分工（10% 权重）
- **人物**：现代社会正常成年人熟人口吻（老顾、阿远等），无废土惊悚、无煽情旁白。
- **手机**：外出随身工具（电话、短信、当前委托进度、余额、相册）。
- **家用电脑（Lakeside OS）**：窗前实体书桌坐下使用（委托大厅自主接单、家居商城、房产照片墙、个人财务、装修作品集 Before/After、邮件与手机短信共享数据）。
- **Horizon Beacon**：交付后客户真实入住，对岸建筑永久亮起暖灯与湖面反光。

---

## 3. 玩家文案硬门禁（所有 Agent 必读）

面向成年玩家，参考 GTA 系列美式任务指引，用直白自然的中文写清当前动作：
- **禁用 AI 式拼接符**：游戏内全部可见文字**禁用间隔号（`·`）、三角符号、竖线（`|`）、斜杠（`/`）、破折号（`—`）**串联短语，不得换个符号规避。
- **短提示不加句号**：任务标题、操作提示、按钮、状态和短通知默认不加句号。
- **任务写眼下动作**（动词开头，点明对象/按键）；**人物说人话**（不哄玩家、不替玩家描述情绪感受）。
- 验收时必须**逐张目视检查实际画面里的所有可见文字**（含 HUD、字幕、提示、手机/电脑界面）。

---

## 4. 干净 C++ 模块架构（`Source/LakesideCottageUE/`）

保持极简单主模块（先不做过度拆分的多 Module 工程，避免编译和依赖复杂度）：

```text
unreal-lakeside/Source/LakesideCottageUE/
├── LakesideCottageUE.Build.cs        # Core, Engine, InputCore, EnhancedInput, UMG, Slate, SlateCore
├── Public/ & Private/
│   ├── Core/                         # GameMode, GameInstance, SaveGameSubsystem (原子存档), TimeOfDaySubsystem
│   ├── Player/                       # FirstPersonCharacter (徒步/微晃/脚步声/视角), InteractComponent (射线+高亮)
│   ├── Interaction/                  # InteractableInterface, DoorActor, LightActor, SeatActor, ComputerDeskActor
│   ├── Renovation/                   # DirtDecalActor, TrashActor, RepairSpotActor, PaintableWallActor, PlacementComponent
│   ├── Economy/                      # CommissionDataAsset, CommissionSubsystem, WalletSubsystem, FurnitureCatalog
│   └── UI/                           # MinimalHUDWidget, PhoneWidget, ComputerWidget (C++ ViewModel 基类)
```

---

## 5. 视觉与空间基准

- **空间尺度与室内审美**：必须阅读 [../docs/references/interior_vision/README.md](../../docs/references/interior_vision/README.md)（10 张制作人精选参考图）与 [SCENE_DESIGN.md](./SCENE_DESIGN.md)。核心要素：宽敞有呼吸感的挑高空间、大面积落地观景窗框住湖泊森林远山、原木+毛石+浅色织物+焦糖皮革、室内外冷暖强反差。
- **硬件与帧率红线**：RTX 5060 Laptop 8GB / `1920×1080` 目标 **白天 ≥60 FPS、黄昏 ≥45 FPS**；纹理池 `2500MB`；默认 `D3D12 + SM6 + Nanite + 软件 Lumen + TSR`。

---

## 6. 验证与交付纪律

- **自动化 ≠ 体验通过**：每次重要改动需同时提供 **编译/无头校验结果** + **真实 GPU 截图（`SceneCaptureToolset.Capture` 离屏 Lit 模式）**；主观好玩与否由制作人前台 PIE 试玩拍板。
- **每轮收尾更新接力棒**：同步更新 [HANDOFF.md](../HANDOFF.md) 和 [ROADMAP.md](./ROADMAP.md)，通过门禁审查后自动 `git add -A`、`git commit`、`git push`。
