# 自动接力棒（HANDOFF · UE 5.9 主项目唯一入口）

> **致任意新会话 / 新 Agent**：当制作人只说「**继续**」或「**接着做**」时，你**只需读本文件** → [AGENTS.md](./AGENTS.md) → [docs/UE5_BLUEPRINT.md](./docs/UE5_BLUEPRINT.md) → [docs/ROADMAP.md](./docs/ROADMAP.md)，然后直接执行下方「**一、下一条任务**」。
> **制作人协作契约**：制作人专注规划愿景、提出感受与做最终试玩验收；**不要抛出一堆技术选项让制作人做决定**。技术实现、编译、截图、日志分诊、修复与推送由 Agent 全自动闭环，仅在需要制作人亲手点一下（如 Fab EULA 许可、前台 PIE 试玩体感）时用大白话清楚告知。

---

## 一、下一条任务（新窗口说“继续”直接开干）

**最新制作人反馈与开场修正（2026-12-23，优先于下方旧的等待试玩安排）**

制作人实际试玩后表示“目前试玩没啥大的问题”“其他的没啥了”，指出开场缘由不清、联系过早，并明确授权修复后继续开发。此前显示、声音、设备和修补的综合试玩已收到本人的正常体验反馈，不再要求重玩整单或重复确认旧项目。

**制作人进一步明确开场口吻（本条覆盖上一版解释式开场）**：第一人称交代不知不觉工作十年，对生活麻木厌倦；某天早上决定换一种生活，拜托住在不知名小岛上的朋友代买湖边木屋，悄悄乘飞机落在岛岸。四页演绎到此结束，不提前解释路线、装修或委托。取消“借住”“忙完工程歇一阵”的设定。开场后的任务追踪器先隐藏，留给玩家看景与往前走。

鼠标左键逐页继续，旧 E/空格兼容。出发至少 25 秒且走到半程林道（X > -12500 cm）后，老顾才来电；铃声、M 接听、15 秒未接转短信机制不变。朋友的问候自然接上抵岛与自有木屋，不在这次通话提前安排工作。

技术验证与截图见 [开场测试记录](docs/OPENING_QA.md)。已做独立只读差异审查，无 Critical/High；修正了 QA 同帧读取输入状态的问题，并核对实际音频组件播放与停止、来电到转短信的时间差。新开场文字与铃声音量的主观感受留待制作人下次自然试玩，不代签。

**墙面反差打磨与 M6 证据整理（2026-12-23，已完成）**：待刷墙加入局部褐色旧印，随真实滚筒刷涂逐条消退，换色重刷不复现；重置恢复旧印，同进程读盘应用完成存档后全部隐藏。隔离桌面实测六条刷涂、换色、重置与读盘恢复，三张同机位含 HUD 实拍和验证边界见[墙面复核](docs/RENOVATION_QA.md)。七项体验问题与已有证据集中到 [M6 记录](docs/M6_REVIEW.md)，未替制作人填写主观通过。

**交房结算打磨（2026-12-23，已完成）**：修正已交房邮件固定展示 ¥300 奖金的误导，改读存档实发工钱与奖金，补到账合计、奖金原因、二级工具和对岸亮灯提示。隔离桌面实测无奖金与有奖金两条分支，分别到账 ¥1,200 与 ¥1,500；提前交房、重复回车、财务页回车与同进程读盘均通过。四张含 UI 实拍已逐张审读，编译、文案和独立只读审查通过，详见[结算复核](docs/SETTLEMENT_QA.md)。主观成就感待自然试玩反馈。

**下一步**：继续当前垂直切片内清洁操作与提示的打磨，先从现有实现和实拍选择具体问题；也可直接接续制作人的新反馈。沿用已收到的综合试玩反馈，不要求问卷或重玩。新开场、铃声音量、墙面反差与交房结算的主观感受等自然试玩反馈；M6 七问尚未逐项得到明确结论，不据此扩建新地图。

**显示与性能专项（2026-12-23，覆盖下方旧的 800×450 和全原生说明）**

制作人已确认三个测试入口的模糊问题解决。主工程统一使用根目录 Play-UE-2K.cmd，默认高 DPI 1600×900。F6 小窗，F7 2K，F8 当前屏幕无边框。2K 保持原生，4K 由 TSR 从 2K 重建场景。未装第三方插件。详见[显示与徒步实测](docs/DISPLAY_QA.md)。

此前性能专项暂停玩法的安排已由上方最新制作人反馈接替。已完成木桥 GPU 双队列时间线破案与软件 Lumen 预算优化：默认 Epic Lumen 的异步 Compute 队列耗时 ~20 ms（`LumenScreenProbeGather` ~15 ms），盖过 Graphics 队列并吞掉阴影优化收益。已将 High 档 Lumen 采样/缓存/半透明体积预算写入 `Config/DefaultScalability.ini`，同时保留 `TwoSidedFoliageBackfaceDiffuse=1`（保住顶部背光松针透光感）与 `SurfaceCache.AtlasSize=4096`。完整徒步复测：900p 默认小窗 **77.2 FPS**（1% Low 60.3），1440p 原生 **46.2 FPS**（比上轮 37.2 **+9.0 FPS**，1% Low 38.9），1440p 叠加 `NaniteLODBias=2` 隔离试验 **48.0 FPS**（木桥 45.6、小屋 52.1），2160p（TSR 2K→4K）**44.1 FPS**（1% Low 37.0），峰值显存下降 139–249 MB。木桥与 2K 室内截图已目视无退化。暂未修改 `r.Shadow.NaniteLODBias` 默认值。详见[显示与徒步实测](docs/DISPLAY_QA.md)。

**制作人已确认（2026-12-23）**：制作人试玩最新版后反馈「没有发现什么问题，植物挺自然的，房间没有发现闪烁问题」。新 Lumen 预算下的植物透光与室内光影稳定性已通过制作人实机确认。

**资产打磨轮次（2026-12-23，已完成）**：将翻新垃圾与废料筐从纯色方块/圆柱升级为真实模型（均保留原 Actor、标签、存档与基础几何兜底）：`M2_Trash_Box1` 旧纸箱改用本地 Fab `Cardboard_Box_Open_1`（0.50 倍，PBR 原材质），`M2_Trash_Box2` 拆封木箱改用本地 Fab `Wooden_Crate_1`（0.82 倍，PBR 原材质），`M2_TrashBin_Living` 改用本地 Fab `Plastic_Trash_Bin_Bin`（0.50 倍，隐藏旧圆柱边沿并按实际高度重算投掷接住区；实测旧位上方绿植枝叶会垂入桶口，已挪至 `(-368, 150, 36)` 避开枝叶、玻璃框与餐椅），`M2_Trash_Bag` 废料袋改为程序化自绘扎口哑光黑袋 `SM_TrashBag_Tied`（`/Game/Meshes/SM_TrashBag_Tied`，2904 面含简单碰撞，配套 `MI_TrashBag_Dark` 粗糙度 0.54，脚本 `Tools/build_trash_bag.py`）。隔离桌面 `-TrashShot` 实测全部 4 件 `minZ=36.00 cm` 贴地零悬空，`TrashFlow held=1 cleared=1 reset=1` 全通；3 张真实 GPU 实拍留档 `docs/verification/m5_props/`，已逐张目视确认无穿模无锯齿，可见 HUD 文案通过门禁。

**第四轮性能达标优化（2026-12-23，已完成）**：按制作人硬性帧率红线（1K 均 90 / 低 60；2K 与 4K 均 60 / 低 40–45，同时保持高画质），已落地原生 TAA（`r.AntiAliasingMethod=2`，省下 ~4 ms TSR）、`r.Nanite.MaxPixelsPerEdge=1.5`、阴影参数调优（`MaxCSMResolution=1024`、`DistanceScale=0.30`、`RadiusThreshold=0.12`、`NaniteLODBias=3`，放弃偏薄的 `bias=4`）与 Lumen 探针/反射预算（`DownsampleFactor=48`、`NumAdaptiveProbes=8`、`Reflections.DownsampleFactor=2`，保留 `TwoSidedFoliageBackfaceDiffuse=1` 与 `SurfaceCache.AtlasSize=4096`）。完整 80 秒徒步实测：1K（1080p）**115.4 FPS（1% Low 90.4）**、2K（1440p）**80.6 FPS（1% Low 68.2）**、4K（2160p，2K→4K）**74.0 FPS（1% Low 62.5）**，三档 1% Low 均超过各自平均帧率目标，峰值显存 3.2–3.6 GB。关键截图留档 `docs/verification/perf_target/`，详见[显示与徒步实测](docs/DISPLAY_QA.md)。

**开局过暗紧急修正（2026-12-23，已完成）**：制作人反馈上轮回调曝光后开局松林几乎全黑（`AutoExposureMinBrightness=0.38` 在 `ExtendDefaultLuminanceRange=0` 下禁止了暗处提亮，且 `Sun_Main` 偏角压暗了松林步道，上轮测试漏拍出生点前视视角）。现已将 `MinBrightness` 恢复至 `0.09`、`MaxBrightness=2.20`、`bias=+0.10`、`Bloom=0.08`、轻微暗部提亮 `ColorGammaShadows=1.06`，太阳方向恢复原角并降低太阳/天空光比（`Sun=4.8`、`Sky=2.6`），搭配双向快速收敛（`SpeedUp=12` / `SpeedDown=8`）。新增 `-LightQA` 专项实拍 **8 个关键视角**（含出生点直看松林、刚转身看海、林中步道、出林看湖、棚屋门口与室内看窗），统计与实拍全部通过：出生点松林 `mean=0.235 / dark<4%=2.5%`，刚转身看海 `mean=0.293` vs 稳定后 `0.291`（`white>94%=0.0%`，零闪光弹），出林看湖 `white>94%=0.1%`；8 张截图归档 `docs/verification/light_qa_20261223/`。

**历史试玩安排（已由上方最新反馈接替）**：请制作人双击根目录 `Play-UE-2K.cmd` 试玩一圈（重点感受 2K/4K 流畅度、出生点松林与海面/湖面自然光影、湖畔淡水声、图形化手机/电脑与 L 键任务追踪器、修补木板效果）。满意后直接推进 **M6（30 分钟垂直切片 7 问 Go/No-Go 验收）**。

**制作人试玩四项体验打磨（2026-12-23，已完成）**：
1. **曝光防闪光弹 + 自然昼夜标定 + 亮度设置**：查明 `Lakeside_Main.umap` 原始 `Sun_Main=7.6`、`PPV_Main` 仅设 `bias=+0.15` 且未限制自动曝光上下界（`ExtendDefaultLuminanceRange=0` 时默认 `0.03..8.0` 剧烈波动导致转身看海/出林看湖像吃闪光弹），且 `ULakesideTimeOfDaySubsystem` 开局未同步应用 preset。现已在 `OnWorldBeginPlay` 自动应用标定后的 **白天**（`Sun=5.6`、`Sky=1.68`、`bias=-0.08`、紧致 `0.38..1.75` 自动直方图范围 + `SpeedUp=8.0` 快速收敛 + `Bloom=0.10`，严禁 `AEM_MANUAL`），同步写入 `Lakeside_Main.umap`；并在 `LakesideSaveGame`（兼容旧档）与 **Lakeside OS「显示」页** 新增可持久化的画面亮度、对比度与时段切换按钮。
2. **湖面声学修复**：查明 `LakesideAudioSubsystem` 在内湖与家门口 29m 处误放了 2 个大半径 `S_Amb_OceanSurf` 海浪声源，且 `S_Amb_LakeLap.wav` 原先是低通滤波后的海浪录音（`envMod=0.32`、低频轰鸣）。现已移除误放海浪声源（`S_Amb_OceanSurf` 仅保留在西侧外海 `X<=-21200`），并基于已核验 CC0 的 `AustralWaves 02_River_High_Flow`（120–144s，带通 240–2400Hz + 轻柔涟漪起伏、`envMod=0.15`）重做 `S_Amb_LakeLap.uasset`，内湖 3 点音量下调至 `0.26–0.30`。
3. **图形化手机/电脑界面 + 魔兽世界式任务追踪器（L 键）**：`ALakesideHUD` 升级为纯 C++ Slate 圆角深色北欧玻璃风图形界面（无 `.uasset` 脆弱依赖）：右上角任务追踪器按 **`L`** 展开/收起，含进度条、`已完成 X 件，还剩 Y 件`、图形化待办/完成勾选框与下一步按键提示；随身手机（`M`）含金属外框、状态栏、老顾头像与左右聊天气泡、三页底栏（短信/任务/家具，支持鼠标点击与 `Tab`）；窗前电脑 `Lakeside OS`（`F`）含圆角窗体、左栏五页导航（邮件/委托双栏进度/家居商城卡片网格/财务 KPI/显示设置）与底栏快捷提示；打开设备自动显示鼠标、关闭自动归还第一人称视角。全部按键回调使用弱引用防悬空。
4. **修补木板与装修系统打磨**：查明 `M2_Repair_Shed`（`Y=5935`）与 `M2_Dirt_Shed`（`Y=5930`）原先位于 `Shed_Floor` 前沿（`Y>=5970`）以外 35cm，导致浮空并穿入右侧前墙。现已将两者移入棚屋门洞内地板上（`M2_Repair_Shed` 位于 `(-2565,6045,36)`、`M2_Dirt_Shed` 位于 `(-2635,6095,36)`）；重做 `ALakesideRepairSpotActor`：未钉牢前为带真实木纹（`M_Lodge_Deck`）的单块翘板（一端数学严格贴地 `Z=0` 零浮空，微翘露出暗缝阴影 + 3 根凸出钢钉随锤击逐次钉入），钉牢后**整套覆盖层隐藏并关闭碰撞**，彻底恢复原本整洁地板与家具；`ALakesideInstallSlotActor` 引导垫同步改为低透明度薄贴片。
- **验证留档**：`check_copy.py` 通过（53 文件 197 条中文零违规），全量编译 0 Error，隔离桌面实机 GPU 截图 14 张归档 `docs/verification/polish_20261223/`（含海面、湖面 Reveal、棚屋修补前后、露台翘板、L 键追踪器展开/收起、手机与电脑全部页面），已逐张目视审查通过。

**制作人试玩反馈（2026-12-22，优先于下方旧场景描述）**

本轮先处理 2K 性能、过亮、断路、家具穿模、工具和入屋引导。双击根目录 Play-UE-2K.cmd 可直接进游戏，Alt+F4 退出。M 查看老顾短信和家务，回车回复。书房内按 F 打开电脑，回车接委托或交房，Tab 换页，Esc 或 F 离开。接单后在手机用 Tab 切换小屋与棚屋两份清单。两份清单来自同一套实际目标，家里 11 件，棚屋 2 件。

**M3 已完成（2026-12-22）**：接单、余额、交房报酬、工具等级、家具布局与对岸亮灯全部迁入原子存档，不再只活在本局。起始余额 ¥160（正好够买原木圆凳）。书房邮件回车接单，棚屋做完回书房邮件回车交房，基础工钱 ¥1,200，小屋也收拾利索再交房多拿讲究奖金 ¥300。交房只付一次，重复按回车不会重复发奖。买家具按目录价扣钱包，收起和撤销全额退款。交房后工具升二级，拖把擦得更快，锤子敲得更快；对岸棚屋亮灯永久保留，黄昏远眺能看见暖光。存档在 Saved/SaveGames/LakesideSave01.sav，测试可用启动参数 -LakesideSave=名字 换槽位，自动测试已用 M3QA01 槽并清理。纸箱和废料袋替换真实模型未在本轮做，留待后续资产轮次。

**M4 已完成（2026-12-22）**：手机与窗前电脑正式化。按 M 打开随身手机，老顾的聊天、余额、当前清单和家具入口都在，接单后按 Tab 在小屋与棚屋两份清单间切换。书房按 F 打开 Lakeside OS，左栏四页：邮件（接单与交房仍是回车，只在邮件页生效，在别页按回车不会误触发）、委托（未接、进行中、已交房的状态，两处还剩几件和工钱奖金）、家居商城（五件家具价格与余额是否够，已购几件，买法仍是关电脑后按 5 号键在屋里摆放，收起全额退款，没有假按钮）、财务（余额、工具等级、委托状态、上次工钱、已购家具数）。Tab 在电脑里换页，Esc 或 F 离开电脑，Esc 或 M 收起手机。顶部任务卡常驻余额，不用开手机也能看见钱。设备开关与页面状态做成蓝图可调用并在 PIE 里实测过开合与换页。Esc 在编辑器 PIE 里可能被鼠标释放先吃掉，打包游戏里走角色绑定，M 与 F 旧路径不变。审查顺手修了余额回落不一致、交付台词可能重复追加、商城页一处句号。界面截图在 docs/verification/m4_ui/（编辑器整窗捕获，含编辑器边框，游戏里只有面板本身）。

**M5 已完成（2026-12-23）**：真实 CC0 自然声学 + 微动态粒子。40 条 CC0 拟音与自然环境音入库 `/Game/Audio/`（授权与 SHA256 见 `Assets/SourceCC0/audio_manifest.json` 与 `docs/ASSET_LICENSES.md`）。新增 `ULakesideAudioSubsystem`（挂在世界生命周期，无需改地图）：12 路环境循环（林风 2D、炉火空间化、湖浪与海浪沿真实岸线多点、溪流向木栈道与山谷、虫鸣），按玩家在不在室内（小屋室内盒判定）与两扇外门（`Door_Front`/`Door_Back` 按世界坐标识别，打包版不依赖编辑器 Label）开合程度平滑插值低通截止频率与音量；鸟鸣、室内木梁轻响随机点缀；四种地面脚步声（草地/木地板与木栈道/碎石石滩/涉水）由角色真实步频触发；锤子（音调随敲击进度上升）、擦洗刷漆（带冷却）、开关门、灯具开关、垃圾抓扔入桶、搬运拾放与安装、家具摆放退款、接委托与交房金币、手机电脑开合全部接好真实 CC0 音效。新增 `ULakesideAmbienceSubsystem`（池化 ISM + 软高斯贴图材质）：烟囱炊烟 36 团、室内浮尘 78 点、壁炉火舌与飘火星 28 点、路灯与湖岸流萤 48 只（白天不显示、黄昏 0.55、蓝调 1.0）与炉火呼吸光。踩坑修复：ISM 粒子材质必须勾 `used_with_instanced_static_meshes=True`，否则引擎回退默认棋盘格方块；改 `IsTickable()` 不能依赖 `bAudioInitialized` 否则首次 tick 永远不来。纸箱与废料袋替换真实模型、翻新前后反差强化仍留待后续资产打磨轮次。

**M5 复核修正轮已完成（2026-12-23）**：独立审查 `8fe7684` 后修掉高/中问题并实测复验，详见下方 M5 证据更正条。核心更正有二：其一，旧证据里的 760Hz/4639Hz 是公式回读值、不是量到组件上的，关门低通对空间化浪声实际基本没生效（第二条溪流没登记、浪声被第二条曲线覆盖）；其二，引擎 `SetLowPassFilterFrequency` 只发命令不写属性，直写属性后无头诊断实测：室外 11 路外景循环全 18000Hz、强制室内全 650Hz、恢复室外回 18000Hz。本轮同时修了虫鸣白天误响（按时段门控）、炉火开关与火焰/噼啪声的脱节、火焰过曝与夜烟过亮、锤子完成音的木板声懒加载顺序、脚步地表判定顺序、家具音效嵌在装修子系统判空内、初始化失败逐帧重试、一次性音效不缓存、外门识别的静默失效风险（Tag/Label/坐标三级信号 + 失败重试 + 警告）、删除 2 条没接线的死资产（音频现 38 条）、manifest 补每来源许可证证据（包内许可证文件优先，否则来源页 CC0 字段），顺手把 HUD 9 处重复绑定改为幂等绑定消掉无头日志里的 ensure。本轮还处理了 2K 入口发糊：`DefaultEngine.ini` 自动分辨率曲线由 848p 内部渲染改回 1080p 内部渲染（1440 输出时 TSR 放大 1.33 倍而非 1.7 倍），本机那份被写成 1707×960 的用户存档窗口已重置为 2560×1440；新曲线下的前台帧率没有离屏测数，等制作人双击 `Play-UE-2K.cmd` 走一圈确认清晰度与流畅度。同日应制作人要求，该入口改为默认 800×450（半尺寸）可拖动缩放的窗口模式（`Alt+Enter` 切全屏、`Esc` 释放鼠标再点按重捕），不再强制全屏，本机用户存档窗口已同步。制作人反馈升频后的树叶锯齿落差太大，本轮画质档改为原生渲染（窗口多大渲多大；先试过 1440p 封顶，4K 窗口下仍是 1.5 倍放大发糊，制作人选定取消封顶走全原生）并恢复 Lumen 间接光、纹理池放宽到 3500MB（4K 原生下 2500MB 装不下地面/路径纹理工作集、会持续压低 mip 发糊，RHI 总池 4492MB 内仍留余量）；TSR 历史因原生渲染回 100%（200% 只配升频用）；FPS 改由窗口大小与阴影/雾/后处理的低可见度裁剪承担，4K 原生帧率待制作人双击入口按实际窗口大小走一圈确认。原生渲染森林截图 2 张在 `docs/verification/m5_fix/`。

**下一条任务：制作人试玩 M3–M5 后进 M6（30 分钟垂直切片验收）**

1. **制作人试玩动作**：双击根目录 `Play-UE-2K.cmd` 完整玩一单（走路听不同地面脚步 → 关门听外面风湖声变小 → 开门听声音放出来 → 听壁炉炉火声 → 按 T 切到蓝调暮夜看萤火虫与炊烟 → 手机接单、棚屋干活、书房电脑邮件页交房看对岸亮灯）。反馈只说感受即可（哪里吵、哪里太轻、节奏哪里拖），不用管技术细节。
2. **试玩后开工 M6**：30 分钟垂直切片 Go/No-Go 验收（对齐 `docs/UE5_BLUEPRINT.md` 的 7 问体验标准），之后按反馈修短板。纸箱/废料袋真实模型与翻新前后反差强化在资产轮次一起处理。
3. **M5 证据（2026-12-23 复核修正后口径）**：旧条所引 760Hz/4639Hz 是 `GetAmbientLowPassHz()` 的公式回读、不是组件实测，且当时空间化浪声有 8/9 路没按该值衰减——旧条已作废，勿再引用。现行实测（无头 `-game -AgentMode -LakesideDiag`，日志摘录在 `docs/verification/m5_fix/diagnostics.txt`）：12 路环境循环全部播放，11 路外景循环室外 18000Hz、强制室内统一 650Hz、恢复室外回 18000Hz（读的是组件属性实测值）；蓝调流萤 48、白天 0，虫鸣白天音量 0；全新编译 0 Error，无头日志 0 error（HUD 重复绑定 ensure 已修）。离屏 Lit 截图 2 张在 `docs/verification/m5_fix/`（`hearth_day.jpg` 室内炉火：去过曝后火舌与光晕分明；`reveal_dusk.jpg` 黄昏远眺：烟囱细烟可见、不再像光柱），已逐张目视；脚步与全部交互音效的逐项触发计数仍待制作人前台试玩时以听感复核为准，不再拿自报计数充证据。测试未碰默认存档 `Saved/SaveGames/` 与 `Lakeside_Main.umap`；本轮提交前做一轮完整只读 diff 审查。
4. **M4 证据**（供复查）：全量编译 0 Error；编辑器 PIE 内实测手机开合、电脑四页循环、委托页回车不接单而邮件页回车接单、接单只写测试槽 M4QA01 并已清理、默认槽位未被污染；五张界面截图在 docs/verification/m4_ui/ 并已逐张目视，文案门禁通过；提交前只读审查无 Critical 与 High，Medium 与 Low 已修低成本项。
5. **收尾纪律不变**：每轮更新本文件与 [docs/ROADMAP.md](./docs/ROADMAP.md)，门禁审查后自动 `git add -- <本次文件>`、`git commit`、`git push`。

---

## 二、当前环境与资产现状（2026-12-23 核验）

| 项 | 状态 | 说明 |
|---|---|---|
| **主工程目录** | `unreal-lakeside/` | `godot-lakeside/` 已冻结为参考原型；`style-lakeside/` 已按制作人决定删除 |
| **引擎与渲染** | **就绪** | UE `5.9.0`（CL `61469031`）+ `D3D12` + `SM6`（Nanite 可用）+ 软件 Lumen + TSR |
| **C++ 工具链** | **就绪** | VS 2022 Build Tools `17.14.38010.16`（MSVC `14.44.35230.0`）+ Win11 SDK `10.0.26100.0` + **`.NET Framework 4.8 SDK`** + `UnrealEditor-LakesideCottageUE.dll` 编译 `0 Error` |
| **官方 MCP** | **就绪** | 统一空闲端口 **`http://127.0.0.1:8090/mcp`**（Antigravity / OpenCode / Codex 全对齐） |
| **快捷启动** | **就绪** | 根目录双击 [Open-UE-Editor.cmd](../Open-UE-Editor.cmd) 一键启动带 `.uproject` 与 `8090` 端口的编辑器 |
| **已有场景** | **M1.5 大宅与密林升级完成（含 Fab 主卧 + 电竞房 + 显存/Lumen 调优）** | `Content/Maps/Lakeside_Main.umap`（海岸新月形海湾与木栈道 → 白蓝涂装 `Cessna 172` 降落点 → 1,767+ 棵茂密高松 + 16 株 Quixel `Megaplants Baltic Pine` + 55 株 `Bracken Fern` 遮天蔽日森林步道 + `TidewatchLite` 跨溪木栈道 → 高处 Reveal 豁口 → **100.8 m² 现代北欧木石湖畔大宅**【**2026-12-22 精修**：`r.LumenScene.SurfaceCache.AtlasSize=4096` + `CardMaxTexelDensity=0.15` + `r.Streaming.PoolSize=1800` 同时解决 Lumen 图集超量与显存告警；不锈钢法式双门冰箱移至北台柜东侧并加顶柜、后门 `Door_Back` 改为北铰链向北墙内平开，留出 149cm 净空通道（注：Fab `Infinity Refrigerator` 卖家包含 uproject/uplugin 被编辑器拒导，保留自建精修不锈钢法式冰箱）；主卧换装 Fab `Modern Luxury Bed 3` 全套 7 件高模床具 + Poly Haven `ClassicNightstand_01` 与亚麻陶瓷台灯 + 竖纹木格栅；书房升级为 Fab `L-Shaped Corner Desk` + `Gaming Chair White` + 双屏 `Realistic Computer Monitor` + `Gaming Keyboard 60 Percent` + Dekogon `Apartment Tech Props`（主机/音箱/鼠标/鼠标垫/耳机/台灯）+ 克制青紫氛围灯；客厅/餐厅/厨房换装 Poly Haven `sofa_03` / `modern_coffee_table_01` / `mid_century_lounge_chair` / `dining_chair_02` / `bar_chair_round_01`】+ 内湖 + 对岸老顾棚屋与栈桥；`T` 键切换白天/黄昏/蓝调暮夜） |
| **本地 Fab 资产** | **已就绪（Git 忽略）** | `Cessna 172 Aircraft`（CC-BY）、`TidewatchLite` 木栈道套件、`Megaplants: Baltic Pine / Bracken Fern / Common Bulrush`、`Modular_Rural_Cabin`；`ProceduralVegetationEditor` + `DynamicWind` + `r.Nanite.Foliage=1` 已启用 |
| **待制作人补测** | 待办 | 前台 1080p Play（PIE）真实帧率实测、从海岸徒步走到小屋的节奏体感，以及 `T` 键切换白天/黄昏/蓝调暮夜观感 |

---

## 三、M0–M6 进度看板

| 里程碑 | 目标 | 状态 |
|---|---|---|
| **Env** | UE 5.9 + VS BuildTools + SM6 + MCP `8090` + 文档/技能迁移 | **已完成** |
| **M0** | C++ 工程骨架 + EnhancedInput 第一人称徒步 + 门/灯/座椅交互 | **已完成**（待制作人前台 PIE 试玩补测 FPS） |
| **M1** | 海岸飞机降落点 + 徒步 Reveal 动线 + Megaplants/木栈道 + DynamicWind 试点 + 3 时段光影 | **已完成**（待制作人前台 PIE 试玩补测 FPS 与徒步体感；`Megaplants Baltic Pine` 成树待 M2 替换） |
| **M2** | 翻新六动词（清理/污渍 Decal/修补/刷漆/搬运/家具摆放） | **已完成**（7 张 1920×1080 Before/Half/After 截图留档 `docs/verification/m2_renovation/`；待制作人前台 PIE 试玩体感） |
| **M3** | 极简经济 `¥` + 原子存档 + 老顾首单 + Horizon Beacon 亮灯 | **已完成**（编译、PIE 全流程与重启恢复实测、亮灯前后截图、文案门禁通过；待制作人双击 Play-UE-2K.cmd 试玩补测） |
| **M4** | 简洁现代 UI（HUD + 手机 + 窗前电脑 Lakeside OS） | **已完成**（编译、PIE 开合与四页循环实测、界面截图与文案门禁通过；待制作人双击 Play-UE-2K.cmd 试玩补测） |
| **M5** | 真实 CC0 自然声学（低通隔音）+ 微动态粒子 + 审美收口 | **已完成（含复核修正轮）**（统一低通实测 18000→650Hz 全循环、虫鸣时段门控、炉火跟随开关、去过曝、38 条 CC0 带逐源许可证证据、2 张离屏截图复验、文案门禁通过；待制作人双击 Play-UE-2K.cmd 试玩听感与 2K 清晰度/帧率） |
| **M6** | 30 分钟垂直切片制作人完整试玩验收（Go/No-Go） | 未开始 |

---

## 四、给新 Agent 的必查链接
- 开发与 MCP 红线：[AGENTS.md](./AGENTS.md)
- 产品与架构蓝图：[docs/UE5_BLUEPRINT.md](./docs/UE5_BLUEPRINT.md)
- 详细里程碑：[docs/ROADMAP.md](./docs/ROADMAP.md)
- 10 张室内外视觉基准图：[../docs/references/interior_vision/README.md](../docs/references/interior_vision/README.md)
- 场景设计目标：[docs/SCENE_DESIGN.md](./docs/SCENE_DESIGN.md)
- MCP 实测与避坑日志：[docs/MCP_SETUP.md](./docs/MCP_SETUP.md)
- 实测性能与验收记录：[docs/VERIFICATION.md](./docs/VERIFICATION.md)
- 一键环境自检：`python unreal-lakeside/Tools/check_env.py`

## 2026-12-23 工具维护

统一 UE 入口与技能。入口校验和 C++ 文案初筛见 [工程规则](AGENTS.md)。本轮不改变 M5 试玩状态或 M6 决策。

新增空间、美术、关卡、选材与画面复核技能，实测工具见[场景检查](docs/SCENE_CHECKS.md)。本轮只读主地图，未改变关卡与试玩进度。
