# 自动接力棒（HANDOFF · UE 5.9 主项目唯一入口）

> **致任意新会话 / 新 Agent**：当制作人只说「**继续**」或「**接着做**」时，你**只需读本文件** → [AGENTS.md](./AGENTS.md) → [docs/UE5_BLUEPRINT.md](./docs/UE5_BLUEPRINT.md) → [docs/ROADMAP.md](./docs/ROADMAP.md)，然后直接执行下方「**一、下一条任务**」。
> **制作人协作契约**：制作人专注规划愿景、提出感受与做最终试玩验收；**不要抛出一堆技术选项让制作人做决定**。技术实现、编译、截图、日志分诊、修复与推送由 Agent 全自动闭环，仅在需要制作人亲手点一下（如 Fab EULA 许可、前台 PIE 试玩体感）时用大白话清楚告知。

---

## 一、下一条任务（新窗口说“继续”直接开干）

**制作人试玩反馈（2026-12-22，优先于下方旧场景描述）**

本轮先处理 2K 性能、过亮、断路、家具穿模、工具和入屋引导。双击根目录 Play-UE-2K.cmd 可直接进游戏，Alt+F4 退出。M 查看老顾短信和家务，回车回复。书房内按 F 打开电脑，回车接委托或交房，Tab 换页，Esc 或 F 离开。接单后在手机用 Tab 切换小屋与棚屋两份清单。两份清单来自同一套实际目标，家里 11 件，棚屋 2 件。

**M3 已完成（2026-12-22）**：接单、余额、交房报酬、工具等级、家具布局与对岸亮灯全部迁入原子存档，不再只活在本局。起始余额 ¥160（正好够买原木圆凳）。书房邮件回车接单，棚屋做完回书房邮件回车交房，基础工钱 ¥1,200，小屋也收拾利索再交房多拿讲究奖金 ¥300。交房只付一次，重复按回车不会重复发奖。买家具按目录价扣钱包，收起和撤销全额退款。交房后工具升二级，拖把擦得更快，锤子敲得更快；对岸棚屋亮灯永久保留，黄昏远眺能看见暖光。存档在 Saved/SaveGames/LakesideSave01.sav，测试可用启动参数 -LakesideSave=名字 换槽位，自动测试已用 M3QA01 槽并清理。纸箱和废料袋替换真实模型未在本轮做，留待后续资产轮次。

**M4 已完成（2026-12-22）**：手机与窗前电脑正式化。按 M 打开随身手机，老顾的聊天、余额、当前清单和家具入口都在，接单后按 Tab 在小屋与棚屋两份清单间切换。书房按 F 打开 Lakeside OS，左栏四页：邮件（接单与交房仍是回车，只在邮件页生效，在别页按回车不会误触发）、委托（未接、进行中、已交房的状态，两处还剩几件和工钱奖金）、家居商城（五件家具价格与余额是否够，已购几件，买法仍是关电脑后按 5 号键在屋里摆放，收起全额退款，没有假按钮）、财务（余额、工具等级、委托状态、上次工钱、已购家具数）。Tab 在电脑里换页，Esc 或 F 离开电脑，Esc 或 M 收起手机。顶部任务卡常驻余额，不用开手机也能看见钱。设备开关与页面状态做成蓝图可调用并在 PIE 里实测过开合与换页。Esc 在编辑器 PIE 里可能被鼠标释放先吃掉，打包游戏里走角色绑定，M 与 F 旧路径不变。审查顺手修了余额回落不一致、交付台词可能重复追加、商城页一处句号。界面截图在 docs/verification/m4_ui/（编辑器整窗捕获，含编辑器边框，游戏里只有面板本身）。

**下一条任务：等制作人试玩 M4 后进 M5**

1. **制作人试玩动作**：双击根目录 Play-UE-2K.cmd，按空格或 E 开始。路上按 M 看老顾短信，Tab 切清单。进书房按 F 开电脑，四页都翻一翻，家居商城页看看哪件家具余额够。答应老顾后去棚屋干活，回来邮件页交房。看对岸灯和余额。反馈只说感受即可，不用管技术细节。
2. **试玩后开工 M5**：真实 CC0 自然声学（林风、湖浪、炉火、脚步，室内关门低通切换）加微动态粒子与审美收口。动工前加载 `.agents/skills/ue59-lumen-visuals/SKILL.md` 与音频相关技能。纸箱与废料袋替换真实模型仍留待后续资产轮次。
3. **M4 证据**（供复查）：全量编译 0 Error；编辑器 PIE 内实测手机开合、电脑四页循环、委托页回车不接单而邮件页回车接单、接单只写测试槽 M4QA01 并已清理、默认槽位未被污染；五张界面截图在 docs/verification/m4_ui/ 并已逐张目视，文案门禁通过；提交前只读审查无 Critical 与 High，Medium 与 Low 已修低成本项。
4. **M3 证据**（供复查）：全量编译 0 Error；编辑器 PIE 内实测接单到交房全程，余额 160 到 1660 再买家具到 1500，撤销退回 1660；重启 PIE 后余额、二级工具、已交付状态、真实操作产生的翻新进度、已购家具和亮灯全部恢复；重复交房和超额消费都被拦下；损坏存档会先验头部魔数与 CRC 再决定是否隔离为 .corrupt 文件，实测不再崩溃并回落默认新档；预览一键完成不会写入存档，防污染默认槽位。亮灯前后离屏截图在 docs/verification/m3_beacon/；露台翘板 M2_Repair_Deck 已往东移 45cm 避开长凳并存图。
5. **收尾纪律不变**：每轮更新本文件与 [docs/ROADMAP.md](./docs/ROADMAP.md)，门禁审查后自动 `git add -A`、`git commit`、`git push`。

---

## 二、当前环境与资产现状（2026-12-22 核验）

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
| **M5** | 真实 CC0 自然声学（低通隔音）+ 微动态粒子 + 审美收口 | 未开始 |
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
