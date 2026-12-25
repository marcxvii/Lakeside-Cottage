# Lakeside Cottage 交接

新会话收到“继续”时，先读本文件，再读工程规则和蓝图，然后直接执行第二节任务。不要向制作人索取确认，不要等试玩，也不要停在旧里程碑上原地打转。

## 永久工作规则

1. Turbo 双线并行无阻塞推进。收到“继续”即按装修线与徒步线同步推进新内容。技术验证先闭环，主观体验留待制作人自然试玩时反馈，不把试玩或确认设为开工门禁。
2. 已规划路线全部完成后自动滚动规划。若 [ROADMAP.md](docs/ROADMAP.md) 中已无未完成波次且收到“继续”，立刻对照 [UE5_BLUEPRINT.md](docs/UE5_BLUEPRINT.md) 与核心主题（慢节奏湖畔徒步加写实装修归家），在路线图和本文件中自动规划并启动下一波双线内容（新委托、新家具、新可装修空间与新地形、新风光、新路线），绝不原地微打磨。
3. 文档只记精确事实。只写当前基线、关键路径、坐标、命名、参数、避坑约束和下一波可直接执行的指令。禁止追加大段回忆流水账、微修复日记或待确认废话。
4. 工程红线不变。玩家文案先过门禁，默认后台隔离运行不抢桌面，真实存档不能动。三个以上代码文件改动提交前做只读差异审查。分发打包必须带入被忽略的 `Content/CC0Import/` 目录。

## 一、当前精确基线

代码与地图基线为本轮待提交（Wave 3）。主地图是 Content/Maps/Lakeside_Main.umap。

| 里程碑 | 精确交付物 | 关键回归入口 |
|---|---|---|
| Env | UE 5.9、D3D12、SM6、Nanite、软件 Lumen、TSR，官方 MCP 端口 8090 就绪 | Tools/check_env.py |
| M0 | C++ 工程骨架，第一人称徒步，门和灯和座椅交互 | D:/ue5.9/UE_5.9/Engine/Build/BatchFiles/Build.bat |
| M1 | 海岸出生点，飞机降落点，林道，跨溪栈道，Reveal 豁口，自家小屋，对岸棚屋和栈桥 | Tools/check_copy.py |
| M2 | 翻新六动词。清理、除渍、修补、刷漆、搬运、家具摆放均可真实操作 | 各专项 check 脚本 |
| M3 | 极简经济和原子存档。老顾首单可接单、交房、结算，工具升二级，对岸棚屋交付后亮灯 | 结算和读档回归 |
| M4 | 随身手机和窗前电脑正式化。邮件、委托进度、家居商城、财务和显示设置齐备 | 设备相关回归 |
| M5 | CC0 自然声学和微动态氛围。室内外低通隔离、脚步声、炊烟、浮尘、萤火和炉火均已接入 | D:/ue5.9/UE_5.9/Engine/Extras/AgentTools/ue_log_digest.py |
| Wave 1，f9182cd | 第二单栈桥照明修复，报酬 650 元并点亮栈桥三灯。多委托存档兼容旧档。家具库扩到 10 件。东岭步道和观景台建成 | Tools/check_wave1.py |
| Wave 2，a9f36c7 | 第二栋石木玻璃湖屋 LakeHouse2 建成。棚屋后墙换实体开窗墙并配暖磨砂玻璃和 Rect Light。东岭加密定向植被 960 个实例。观景台向北延出环湖步道，全长 8710 厘米 | Tools/check_wave2.py |
| Wave 3，本轮待提交 | 第三单 `lakehouse2_warm_lights` 报酬 ¥980。LakeHouse2 分层光 2100K/2700K/3000K，交付后壁炉与露台全亮。家具库 15 件总价 ¥7780。环湖步道闭环 10960 厘米。`WaterDeck_` 木台扎地贴岸。`Wave3Veg_` 480 实例。存档快照回滚加固。任务追踪器去掉圆点 | Tools/check_wave3.py |

### 坐标与资产速查

- 主小屋地板高度 FLOOR_Z 为 36.0 厘米。定义在 Tools/build_lodge_and_forest.py。
- 水面高度 WATER_Z = -180.0 厘米。Wave 2 脚本中同值使用。
- 内湖中心 LAKE_CENTER 为 (-4200, 1900)。做亲水段和视楔判断时以此为参照。
- 对岸棚屋 SHED_POS 为 (-2600, 6200)。棚屋带栈桥，是首单翻新点所在地。
- 第二栋湖屋 LakeHouse2 中心为 `(4600, 3800)`。前缀统一用 `LakeHouse2_`（石基座埋深 140 cm）。Wave 3 起为第三单 `lakehouse2_warm_lights`（¥980）所在地，未交付时仅值守微光，交付后分层暖光 2100K/2700K/3000K 全亮，读档自动复应用。
- 东岭观景台中心为 `(5900, 1300)`。西向俯瞰湖面和主小屋，是远眺暖光的主要机位。
- 北端歇脚点 `NorthRest` 为 `(1050, 7050)`。Wave 3 环湖步道自此向西并南返接入主小屋林道，全长 10960 厘米，`LoopTrail_` 前缀。北岸亲水木台 `WaterDeck_` 于 `(-450, 6400)` 扎地贴岸，`Wave3Veg_` 定向植被 480 实例避让步道与视楔。
- 主小屋常用材质前缀为 `M_Lodge_`（含 `M_Lodge_Oak`、`M_Lodge_Stone`、`M_Lodge_WoodExt`、`M_Lodge_DarkSlat`、`M_Lodge_Glass` 等）。棚屋暖磨砂玻璃材质为 `M_Shed_FrostedWarm`。
- 家具库现有 15 件，总价 ¥7780。目录价以游戏内商城为准，新增家具必须按真实包围盒定尺寸和价格。
- 委托现有 3 单。首单老顾棚屋翻新，第二单栈桥照明修复，第三单 `lakehouse2_warm_lights`（LakeHouse2 暖灯与室内整理，¥980）。存档结构为 LakesideSaveGame 中的 CommissionRecords 向后兼容多委托，SaveToDisk 写档失败走快照回滚，不留半截状态。
- 扩建脚本四件套。Tools/expand_wave1_content.py、Tools/expand_wave2_content.py 和 Tools/expand_wave3_content.py 负责原地幂等扩建。Tools/build_lodge_and_forest.py 与扩建脚本保持同参镜像，改一处必须同步另一处。
- 地图内标签清理必须精确匹配标签，禁止宽泛删类。扩建脚本必须带完成锚点和主程序守卫，缺失材质时硬报错退出。

### 已知非阻塞边界

- Content/CC0Import 目录不进 Git。当前 15 件家具和 Wave 2 部分网格依赖该目录，本地能跑但干净克隆缺网格，分发打包时必须带入。
- Tools/build_lodge_and_forest.py 只做语法和镜像参数核对，未用它整图覆写主地图。改地图走 expand 系列原地脚本。
- 主观手感和画面美感由制作人自然试玩后反馈。本节任何边界都不阻塞 Wave 4 开工。
- 蓝图中的 M6 七问保留为自然试玩参考清单，不再作为扩建前置门槛。

## 二、下一条任务 Wave 4 独立试玩打包与多槽位存档

本节直接开干，无需等待确认。按 0、1、2 顺序执行，先做制作人明确要求的两项，再滚动规划 Wave 4 双线新内容。

### 0. 独立试玩打包

- 用 RunUAT BuildCookRun 做独立试玩打包，产物输出到 D:\Lakeside-Playtest\。
- 同步补齐 Config/DefaultGame.ini 的打包必需项，CC0Import 目录按工程规则带入分发包，干净克隆缺网格不得漏带。
- 打包后在隔离目录实测可启动、可完整完成首单翻新闭环，真实存档哈希改前改后比对不变。

### 1. 多槽位存档 Lakeside OS 第 6 页

- 窗前电脑 Lakeside OS 第 6 页「存档」支持开新档、读档、删除，删除必须二次确认。
- 槽位列表显示每档名称、进度单数与保存时间，当前档有明确标记，空槽位可直接开新档。
- 读档走 OpenLevel 整关重载，读档后钱、委托、家具摆放与亮灯状态与存档一致，不出现半截状态。
- 存档写入沿用快照回滚加固。写档失败回滚到写入前状态并给出玩家可见的失败提示。

### 2. Wave 4 双线后续内容

- 0、1 两项落地后，按永久规则 2 滚动规划并启动 Wave 4 双线内容：新建筑、新委托与定制 Blender 单体暖灯网格各一条主干。
- 新建筑先选址采样扎地，沿用 LakeHouse2 的石基座、落地玻璃与分层暖光语言，不另起操作体系。
- 新委托复用 CommissionRecords 多委托结构，向后兼容旧档，报酬开工时按经济梯度验算定稿。
- Blender 单体只做暖灯网格配件，低 Emissive 防过曝，真实照明仍靠贴装 Rect Light 或 Point Light。

### 3. 脚本、验证与收尾

- 打包与存档改动按范围跑回归：编译零错误，相关 check 脚本通过，隔离存档实测开新档、读档、删除二次确认与整关重载。
- 文案先过 Tools/check_copy.py，再逐张审读受影响画面全部文字，包括 Lakeside OS 第 6 页。
- 三个以上代码文件改动，提交前做只读差异审查，修完 Critical 和 High 后收尾。
- 收尾同步更新本文件和 docs/ROADMAP.md。把 Wave 4 压成基线事实行并写好下一波指令。

## 三、必查入口

- 工程规则。unreal-lakeside/AGENTS.md
- 产品蓝图。unreal-lakeside/docs/UE5_BLUEPRINT.md
- 路线图。unreal-lakeside/docs/ROADMAP.md
- 建筑审美规范。unreal-lakeside/docs/ARCHITECTURAL_AESTHETIC_GUIDE.md
- 文案门禁。unreal-lakeside/Tools/check_copy.py
- 入口校验。unreal-lakeside/Tools/check_routes.py
