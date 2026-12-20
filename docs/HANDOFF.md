# 自动接力棒（HANDOFF）

> **给任意新会话 / 新 Agent 的唯一入口文件**。读完本文件 + `docs/REBOOT_BLUEPRINT.md` v3.0 后，直接把「下一条提示词」当作当前任务执行即可。
> **维护规则（每个 Agent 收尾时必须做）**：任务完成并验收通过后，更新本文件：把已完成项移到「已完成」、把下一项写到「下一条提示词」并补上任务卡、同步 `ROADMAP.md` 状态。每张任务卡验收通过后自动提交并推送，核对远程分支已包含本次提交，无需等待里程碑收尾。

---

## 一、下一条提示词（直接复制到新窗口）

```
继续 Lakeside Cottage v3.0（P5 体验打磨与 P6 垂直切片验收）。先读 docs/REBOOT_BLUEPRINT.md v3.0、ROADMAP.md 与本文件下方「v3.0 最小可玩闭环（v0.39.0）」记录。
1. 先查看制作人通过 Play-V3.cmd 试玩后的反馈与 tools/capture/output/trials/*v3loop-* 中的记录（timing.json / feedback.txt / game.log）。
2. 对照蓝图 §5 七项最终验收标准，针对制作人反馈的痛点（手感、视觉反差、UI、音效、商店品类/价格、归家观景节奏）做精准打磨；在 P6 垂直切片通过验收前，冻结新地图与新家具数量扩张。
3. 若制作人尚未试玩，可优先核查游戏内 Before/After 对比面板布局、Tab 家具商店默认分类排序与湖畔夜景观景引导，补充对应真实 GPU 截图对照。
按 AGENTS.md：同机位基线与 -Before 复拍、-Regression all、改 capture 工具另跑 test_review.py。同步 HANDOFF/ROADMAP，按门禁审查、提交推送并核对远端。
```

---

## 二、当前状态（v3.0 路线 P0–P6）

| 项 | 状态 | 说明 |
|---|---|---|
| **v3.0 P0 审计与蓝图锁版** | **已完成（v0.39.0）** | 完成仓库代码/资产/历史审计；更新 `REBOOT_BLUEPRINT.md` 为 v3.0（《房产达人》+ 沉浸式风景 + 轻度生活剧情），同步 `VISION.md` / `ROADMAP.md` / `CLAUDE.md` / `AGENTS.md`，冻结废土生存、惊悚夜晚与限时压力 |
| **v3.0 最小可玩闭环（P2–P4 首版）** | **技术验收已完成，待制作人试玩（v0.39.0）** | `save_store.gd` 新增 `funds` 持久化（v3 向后兼容）；`commission_data.json` 与 `commission_manager.gd` 接入现金报酬（老顾基础 ¥1,200 + 全部讲究奖金 ¥300）并返回 Before/After 图像；`craft_catalog.gd` 增加家具合理定价（¥120–¥450）；`hud.gd` 新增左上角资金余额、Tab 家具商店（购买即摆、取消全额退回）与游戏内 Before/After 交付结算面板；`main.gd` 接入 `v3_lifestyle` 冻结 `night_director` 与强制第一夜，自家木屋通电即开放老顾委托，买家具装扮自家后推窗赏对岸 Horizon Beacon 暖灯与老顾入住问候；新增 `Play-V3.cmd` / `trial_v3.py` / `trial_v3.gd` 隔离试玩入口与第 21 项回归测试。验证：`test_review.py` 8 项、`-Regression all`（save 21 项 + story 2 项）、`m3-deliver`（3 项）与 `ui`（5 项）真实 GPU 截图目视核查全通过 |
| **v3.0 P5–P6** | 待制作人试玩反馈 | 等制作人双击 `Play-V3.cmd` 实机体验并给出 7 项验收反馈后再进入 P5 打磨与 P6 验收 |

---

### 历史阶段记录（v0.33 – v0.38-c，已复用与已冻结参考）

| 项 | 状态 | 说明 |
|---|---|---|
| M0 v0.33 | **已完成并推送**（`a3c38c4`） | 蓝图 v2.0 锁版、存档 v3 骨架与迁移、99 件 `catalog_tags`、`commission_data.json` / `night_events.json` |
| M1 卡 1 v0.34-a | **已完成并推送**（`366d677`） | `cleaning_decal.gd`（Decal 污渍 + 窗面贴片）、`props_carry.gd`（6–8 件垃圾、E 抓/左键抛出/右键轻放/入框 +1 材料）、拖把 `toggle_mop`（默认 6）、按住扫擦 + ≥90% 连锁全清、`test_save.gd` 第 8 项 |
| M1 卡 2 v0.34-b | **已完成并推送**（`2e11620`） | 7 修补锤，4 处坏点各 2–3 击，间隔 0.35 秒。8 滚筒，四面墙 21 条，每条 0.55 秒，C 循环五色。进度仅当前场景，暂不扣料。v034b-repair 六张均衡档截图、save 9、story 2、工具 8 项通过 |
| M1 卡 3 v0.34-c | **已完成并推送** | 六阶段定义，推进到 Powered。保险丝旁 E 拉闸，满足清理封屋条件后原处 E 拍照。场景重建重置进度，照片保存在 user://screenshots/。均衡档 v34c-final、v34c-delivery 与 1600×900 原图已检查，save 10、story 2、工具 8 项通过。 |
| M1 收尾 v0.34.0 | **技术验收完成** | 修复开局仍要求搭骨架、夜间小结遮挡任务卡、垃圾提示被扫擦提示覆盖的问题。开局从默认问卷进入，交付后恢复壁炉任务。旧档保留原有章节。 |
| M1 第一人称挥砍 v0.34.1 | **已完成** | 旧手模与拖把脱离，改为默认仅显示工具，保留全部隐藏。斧、镐、撬棍和修补锤分开调起势、挥空、接触和回收。连点不重启动作，换工具能中断未命中的一击。 |
| M1 独立试玩入口 | **已完成** | 由真人双击根目录 Play-M1.cmd，默认跳过问卷，每轮独立存档。只对玩家说「让这间屋亮起来」。退出游戏后回到命令窗口填写反馈。 |
| M1 末段清洁引导 v0.34.2 | **已完成** | 第二轮真人试玩反馈「最后一块脏污很难看到」。剩余 ≤5 处污渍时叠加金色微光（Sprite3D 光晕，随脉冲呼吸，扫擦中更亮），任务卡常驻提示剩余数量、最近区域、距离与方位；清理区任务卡百分比改为四舍五入避免 82% 与 83% 不一致。 |
| M1 真人盲测 | **已完成并通过（三轮）** | 21:25 首轮未完成（找不到废料筐、垃圾丢屋外）；21:33 修复投偏回手与方位提示。21:34 第二轮完整通关，首次亮灯 177.402 秒，未给场外提示；卡点：最后一块脏污难找；最爽：敲东西和搭起壁炉。22:19 第三轮（v0.34.2 末段金色微光引导后）首次亮灯 86.608 秒并完整通电 86.608 秒，玩家确认无场外提示、只看了游戏内右上角任务提示，反馈「没有卡住」，最爽原话「敲击和建造温馨壁炉」，日志 0 报错，交付前后照片已核查。M1 验收通过。 |
| M2 卡 1 v0.35-a | **已完成并推送** | `day_cycle.gd`（清晨/白天/黄昏/夜晚/清晨结算五时段，12 分钟一天，黄昏日落 toast，夜间上床睡觉跳夜，清晨结算 10 秒提示）+ `light_network.gd`（家具光源 + 木屋主灯，同标签取最高档，HUD 光域/亮灯数，油电消耗计数与清晨结算文本，门廊灯仅通电且天黑/夜晚亮起）。`scenarios/m2-daynight.json`、`test_save` 第 11 项 |
| M2 卡 2 v0.35-b | **已完成并推送** | 手动门闩（`cabin.door_bolted` + 室内滑杆/门框承口动画 + 存档 `doorBolted`；夜间屋内关门后先拉门闩，抽开后 5 秒内再按 E 推门，白天/屋外维持原开门节奏）、窗帘遮蔽（Shield 家具新动作 `shield`，`cat_linen_curtains` 拉上时中心帘片覆盖中缝，`shieldClosed` 存入 `placedItems` 并随重摆/读档恢复；竹屏风等其余 Shield 家具仅切换逻辑状态，暂无形变）、开关灯同帧同步（`_update_light_network(0)` 后 toast 显示室内光域档位，灯/壁炉/圣诞树共用）、统一接口（`night_physical_action` 信号 + `get_night_physical_state()` 含 `door_bolted`/`curtains_shielded`/`interior_lights_off|low|at_most_low`，键名对齐 `night_events.json`）、状态栏后缀「门闩已拉 / 窗帘已拉」。`scenarios/m2-manual.json` 7 张（白天帘开/帘合纯对照、夜晚灯开/关、夜门未栓/已栓、白天已栓）逐张看图；`m2-daynight` 改前基线 vs 改后 RMSE≈0（5 号机位除外为动作时序差 3.57）；save 12 项、story 2 项、`test_review.py` 8 项通过 |
| M2 卡 3 v0.35-c | **已完成并推送** | 新建 `scripts/world/night_director.gd`（preload 接入，不依赖全局类缓存）：仅夜晚+自家屋内（stage≥1、非 penthouse、story 模式）抽取，入屋夜内 8 秒宽限后 knock_01 第一夜必出（错过第一夜则在首个合格夜晚补出）、同夜可间隔 6 秒续抽 window_stare（按夜种子 70% 概率），每夜至多 2 个、响应窗口读 JSON 的 35/40 秒。knock_01：三下敲门声（`ambient_audio.play_door_knock`，11/22 秒渐弱重敲）+ 门轴微动（`cabin.door_wiggle_offset`）；拉门闩→门底湿纸条道具 `NightPaperStrip`，抽闩再开门→门外旧布袋 `NightClothBag` 且奖励**当场**发放（JSON `fuel` 不新增背包材料，映射 `night_flags.lamp_oil` 计数，超时扣 1 不为负），关灯后静立 4 秒（移动重置）→提前结束，超时结算。window_stare：窗外静立人影（雾玻璃后剪影）+ 玻璃四边霜带（`play_frost_creep`）；拉窗帘→霜退人影散，手电持续照向人影 0.5 秒→散（`noise_pollution` 计入 night_flags），距玻璃 0.55 米内朝窗持续 0.8 秒→偷看被注意，超时自散。全部结果写 `night_flags`（含 `night_result_lines` 按夜存文本）防重触发并随存档恢复，`main._on_night_ended` 拼接进清晨结算，睡眠/天亮时未决事件按 timeout 结算；`scenarios/m2-night.json` 6 张逐张看图（纸条、人影与霜、拉帘后、两句小结均成立；门轴微动在静帧上不明显，机制由 test_save 断言 `door_wiggle_offset` 覆盖）；`m2-manual`/`m2-daynight` 改前基线 vs 改后 14 张 RMSE 全 0；save 13 项、story 2 项、`test_review.py` 8 项通过 |
| M2 卡 4 / 收尾 v0.35.0 | **技术验收完成（本轮推送）** | 合并前全量验证：`-Regression all` 全 PASS（save 14 项含 M2 卡 1–3 与试玩入口镜像测试、story 2 项；`regression.py` 期望计数同步 13→14）、`-Suite all -Fixed` 31 组 CHECK 全过（m2-night 六张逐张看图）、`test_review.py` 8 项通过；`version.json` 升至 0.35.0（build 59）、CLAUDE.md 补 v0.35.0 行。新增真人试玩入口：根目录 `Play-M2.cmd` → `tools/capture/trial_m2.py`/`trial_m2.gd`（隔离存档、黄昏 0.76 入场、stage 2 木屋+窗帘/落地灯预置、记录敲门/人影起止与 trigger、清晨结算与六问反馈，目录 `tools/capture/output/trials/*m2night*` 不入库）。人影呈现本轮不调（静帧头肩剪影可辨、霜带融于亮玻璃，按卡面条件留盲测反馈再定）。 |
| M2 真人第一夜盲测 | **第四轮通过，M2 DoD 达成** | 无场外提示，察觉敲门、物理回应、清晨复述拉闩与纸条，ERROR 0。窗外事件未触发 |
| M3 卡 1 v0.36-a | 已完成并推送（`ef03570`） | 桥头老顾工单、栈桥棚屋、双手搬运与安装 |
| M3 卡 2 v0.36-b | **已完成（本轮推送）** | 棚屋独立翻新：6 件垃圾入筐、19 处污渍扫擦连锁、3 处修补、12 条滚涂（三面墙全刷才勾 `paint_wall`，默认莫兰迪暖灰，`wall_color` 仅全同色时记录）；进度存 `commissions.comm_01_laogu.shed`，与自家零串扰；存档回归第 15 项 |
| M3 卡 3 v0.36-c | **已完成（本轮推送）** | 棚屋电箱拉闸通电（未装电池明确提示）、吊灯点亮与 `power_on` 勾选；`horizon_beacon.gd` 远景暖灯代理（发光灯泡+光晕+水面反射条）按 `horizon_lights` 存读重建；进度存 `commissions.comm_01_laogu.shed.power_on`，与自家零串扰；存档回归第 15 项扩展 |
| M3 卡 4 v0.36-d | **已完成（本轮推送）** | 棚屋清单摆放（`warm_lamp_01`/`bed_simple`/`chair_wood` 映射图鉴三件，支持棚屋清单箱与 Tab 图鉴双入口、限定棚屋室内范围且独立存 `commissions.comm_01_laogu.shed.placed`、支持 `F` 重摆/`X` 收起与往返自家隔离）；后墙工单验收点按 `E` 逐项核验 7 项必做与 3 项老顾讲究（`wall_warm_gray`/`porch_warm_yellow`/`no_cold_white`），未齐明确列缺项；齐全后发放 `commission_data.json` 报酬（灯油/废金属/粗布、二级拖把与电钻、区域 Buff、旧账本线索，无货币）、工单置已交付、1600×900 Before/After 对比照存 `user://screenshots/`、对讲机一次性通道播 `laogu_done`/`laogu_done_partial` 与入住台词（无新弹窗）；存档回归第 16 项 |
| M4 卡 1 v0.37-a | **已完成并推送**（`3ec479c`） | 老顾搬入栈桥棚屋（`ShedInhabited`：老顾身影与提灯、檐角暖灯、两侧窗缝暖光影、茶凳保温瓶，支持按 `E` 打招呼且不重复发奖）、次日清晨对讲机自动播报 `laogu_living`（按夜/标志位双防重播，无弹窗）、`lakeside_porch_efficiency` 降低自家门廊灯及户外油灯夜间消耗 50% 并在状态栏「（门廊灯·省油）」与清晨结算「门廊省油减耗」可见、二级拖把（1.65x 扫擦速度 / 1.35x 范围 / +0.6m 触达）与二级修补锤（每次 2 步 / 冷却 0.55x）落地生效；`horizon_lights` 已交付读档自愈；存档回归第 17 项 |
| M4 卡 2 v0.37-b | **已完成并推送**（`041493a`） | 橘子高冷监工 AI：白天在栈桥棚屋墙角（`cat_find_laogu_note`，附对讲机彩蛋 `laogu_secret_note`）与湖畔木屋院东（`cat_find_lakeside_tin`）嗅探隐藏旧物，靠近停下竖耳盯角、按 `E` 翻看触发轻度幽默文本且持久化于 `journal_stats.catFinds` 防重复、零数值加成、保留领养与撸猫；夜晚 `night_director` 抽取 `knock_01`/`window_stare` 前约 10 秒发 `event_warning`，橘子在自家屋内炸毛/哈气（`play_cat_hiss`）/朝门或窗紧盯（零弹窗/零预警字幕），10 秒预警期内提前拉闩/拉帘/关灯即生效，事件结算后屋内原地平静休息不穿墙沉地；未领养/自由沙盒/非湖畔生态/旧档全兼容；存档回归第 18 项 |
| M4 卡 3 v0.37-c | **已完成（本轮推送）** | 补齐 M4 两个物理夜晚事件：`scratch_roof`（屋顶轻抓闷声 `play_roof_scratch` + 天花板落屑 `NightRoofDust` 与地面灰堆 `NightRoofDustPile`；开灯/点暖炉 `keep_warm_light`、关灯静立 4 秒 `lights_off_stand_still`、35 秒超时记 `roof_leak` 与灰堆留至清晨）与 `radio_static`（短波白噪 `play_radio_static_burst` + 工作台内置收音机 `NightCabinRadio`/已摆 `cat_arcade_radio` 脉冲暖光；按 `E` 关机 `radio_off` 零弹窗、贴近静听 5 秒 `radio_listen` 获截断呼号线索 `clue_night_callsign`、远离超时 `noise_pollution`）；接入 `night_events.json` 与 `RebootData` 校验、每夜 ≤2 事件硬上限、橘子 10 秒 `roof`（抬头盯顶）/`radio` 预警与提前回应免播开场音效、清晨小结与读档恢复及自由沙盒隔离；存档回归第 19 项 |
| M5 卡 1 v0.38-a | **已完成（本轮推送）** | 30 分钟垂直切片技术整合：翻新六动词 ASMR 随机变体（修补锤逐击音高/噪声抖动、拖把/滚筒双层湿声+泡沫层、垃圾抓取双层+抛投/落地随机音高、拉闸重音 `play_breaker_clunk`、交付/beacon `play_delivery_sting`）、对讲机通道从广播中分层（带通削低高频 + squelch 电流沙沙 + PTT 咔哒启停键，与 FM/AM 电台暖满声道拉开）、入夜骤静（`set_night_mode` 由 `day_cycle` 相位每帧同步，风/溪声 ~2 秒塌陷至 16% 低底、雨声保留 55% 地板，让敲门/抓挠/白噪穿透）；新增 `Play-M5.cmd`/`trial_m5.py`/`trial_m5.gd` 真人入口（隔离存档、从破屋开局全程主线锁定、轮询记录首次亮灯→通电→接单→抱/装蓄电池→棚屋通电→远景灯→交房→次日老顾报平安与每夜事件/橘子预警/清晨结算原文 + 性能，退出后问 Go/No-Go 四项）；存档回归第 20 项 |
| M5 卡 2 v0.38-c | **第二轮回炉，待体验判断** | 第一夜节奏、隔湖通话、老顾独立模型和回家望窗后的第二夜，见下方记录 |
| M6 至 M8 | 排队 | M6–M8 量产与打包，见 ROADMAP.md 与蓝图 §13 |

---

### M4 卡 3 技术回归

- 数据与校验：`data/night_events.json` 新增 `scratch_roof`（`kind: roof_scratch`，35 秒，触发分支 `keep_warm_light` / `lights_off_stand_still` / `timeout`）与 `radio_static`（`kind: radio_static`，35 秒，触发分支 `radio_off` / `radio_listen` / `timeout`），`reboot_data.gd` 的 `PHYSICAL_TRIGGERS` 同步补齐三项新物理触发器并通过 `validate_night_events()` 校验。
- 物理呈现与交互：
  - `scratch_roof`：未修屋顶或雨/雪夜可自然抽取；触发时播放 `ambient_audio.play_roof_scratch`（10s/21s 渐弱重播）并在天花板下方生成飘落木屑 `NightRoofDust` 与地面灰堆 `NightRoofDustPile`；玩家开灯/点炉触发 `lights_on` 立即以 `keep_warm_light` 退去，关灯静立 4 秒以 `lights_off_stand_still` 结算，35 秒超时记 `roof_leak` 且地面灰堆保留至清晨结算。
  - `radio_static`：木屋通电后可自然抽取；触发时播放 `ambient_audio.play_radio_static_burst`（9s/18s/27s 渐弱重播），屋内未摆收音机时在工作台角亮起内置复古短波收音机 `NightCabinRadio`（发光琥珀刻度盘 + 双黄铜旋钮 + 呼吸光晕），若已摆 `cat_arcade_radio` 则隐藏兜底机直接作用于已摆家具；对准按 `E` 物理关机（零弹窗、不打开电台面板），贴近 2.45m 静听 5 秒触发 `radio_listen` 获 `clue_night_callsign` 线索，远离 35 秒超时记 `noise_pollution`。
  - 兼容与隔离：`night_director.gd` 增加 `_events_triggered_this_night < 2` 硬上限；`visitor_system.gd` 扩展橘子 10 秒预警支持 `roof`（抬头仰视天花板）与 `radio` 方向；自由沙盒与旧档完全隔离。
- 验证：新增 `scenarios/m4-night-events.json` 四机位（`01-scratch-roof` 落屑 → `02-radio-static` 工作台亮盘与 `[E]` 提示 → `03-radio-silenced` 关机无弹窗 → `04-morning-summary` 清晨小结两句合排），首轮目视发现收音机正面背对屋内，调整朝向并补格栅与黄铜旋钮后复拍 `m4c-night-events3` / `m4c-night-events-final` 四张均衡档 1280×720 原图全部核查通过；改前基线 `m4c-before-*` vs 改后对照中 `m2-night`（6 张）与 `m4-cat-monitor`（4 张）共 10 张 RMSE 全 0.00；`-Suite all -Fixed` 47 组全过（报告在 `tools/capture/output/m4c-suite-all/index.html`）；独立只读审查 0 Critical / 0 High，发现 3 处低成本 Medium（`main.gd` 可空三元显式类型与 `clues` 类型守卫、`night_director.gd` 生成持久夜道具时重置 `night_props_cleared`、橘子 10 秒预警期提前应对跳过开场音效），已一轮全部修复并补 `dust_pile` 清晨清除断言（同时因 save 回归扩至 19 组将 `regression.py` 单套超时由 120s 提至 240s），复跑 `test_review.py` 8 项、`-Regression all`（save 19 项 + story 2 项）与 `m4c-night-events-final` 全过。注：同一夜晚中途存档读档后的单夜计数持久化留待 M5/M6 按需扩展。M4 全部 3 张卡技术验收完成（待 M5 垂直切片合并真人盲测）。

### 玩家文案长期约定

后续所有任务沿用[蓝图的玩家文案规范](REBOOT_BLUEPRINT.md#玩家文案)。面向成人玩家，采用 GTA 式直接指引。任务短句默认不加句号，禁用间隔号。新写和审查时都要按实际操作核对，别删掉会让玩家卡住的前提。

### M5 卡 2 第二轮回炉

- **开发者反馈**（20261220-204948，自报无提示，同一位开发者）。① 回家后已经站到窗边，任务不更新，无法判断愿不愿意续单。② 记得门外有人敲门，没提应对。③ 「不想拍照，没啥成就感」。④ 不知道为什么装修、为什么接单，觉得流程敷衍。补充反馈为亮灯后等太久，老顾像一堆圆柱体。最有感的是修补，没听出音效层次，没注意橘子。维持暂缓 Go。
- **旧版记录**。81.0 秒拉闸，106.9 秒敲门，141.9 秒超时，182.9 秒屋顶事件超时，278.9 秒清晨，最后 96 秒没有新事件。334.8 秒接单，415 秒通电亮灯，644.4 秒交房，未触发次晨。回家任务原先只有常驻提示，没有完成判定。
- **v0.38-c**。Play-M5 开场通过短波字幕交代长雾、返乡和旧工友。老顾昨夜睡在船上，看见玩家点灯，天亮后拿灯油和工具升级件换修缮。拍照后至多 5 秒入夜，在屋内正常触发敲门，提前插闩也有效。响应后加快天光变化，无回应则 18 秒结束敲门。回木屋到朝湖窗前看栈桥，老顾回话，第二夜过后报平安并提示本次试玩结束。试玩计时增加 window_ms。老顾换为独立工装模型，会转向近处玩家，阿远保留原模型。
- **自动验证**。后台 Godot 4.8 Forward+，均衡档 1280×720。电闸、拍照后任务、棚屋全身与近景同机位见 tools/capture/output/m5c-home-comparison.html 和 m5c-portrait-comparison.html。门闩与清晨来电见 m5c-offer/index.html。固定机位使用指定时间，流程回归另测时钟。全套 48 组通过（m5c-suite/index.html）。同次重开时清理试玩进度和结算日，补测后 m5c-final 存档 20 项、剧情 2 项通过，工具测试 8 项通过。回归用 E 键验证门闩、木牌、搬运、放下、捡回、安装和送电，用预置朝向及昼夜推进验证窗前和次晨。未全程实时走完两夜，自动结果不能替代开发者对节奏、人物和成就感的判断。

- **提交前审查**。0 Critical、0 High、1 Medium、0 Low。已修复 main.gd 中跨午夜交房导致次晨报平安推迟一天的问题。增加零点后回窗、不回拨时间、当次清晨结束的断言。最终 m5c-reviewed 存档 20 项、剧情 2 项通过。

### M5 卡 2 试玩文案

- v0.38-b 第二轮。短通知、图鉴描述和交互提示去掉句末句号，信件和对白保留必要停顿。家具提示显示当前动作和绑定按键。审查发现钓鱼提示写死 E，已统一主界面交互键显示，剧情回归增加改绑 J 后的收竿、提竿和咬钩通知检查。写新文案前读 [玩家文案规范](REBOOT_BLUEPRINT.md#玩家文案)。
- Play-M5 接单后，任务卡和手记按蓄电池状态提示取货、送货、捡回或通电，送电后提示完成工单，交房后提示回木屋看对岸。存档回归第 20 项用按键验证取电池、安装和拉闸后的目标与计时。未改工单条件和奖励。
- 同机位对照见 `tools/capture/output/voice-keys-<场景>-comparison.html`，下列五组场景均为均衡档 1280×720。存档和剧情日志见 `tools/capture/output/voice-keys-reg`。体验由开发者本人评估。

- 延用 v0.38-b。任务标题先写动作，下一行只交代必要位置、按键或条件。比如「留在木屋等天黑」「去接老顾的委托」。人物说自己的事，操作说明留给界面。避免替玩家描述画面和感受，游戏文案不使用间隔号（U+00B7）。
- 已精简八套房型主线、翻新与工单、图鉴、信件、电台、角色对白、菜单和操作提示。试玩入口保留目标与时长，不提前揭示故事。规则、奖励与进度条件不变。
- 五组同机位对照见 `tools/capture/output/copy-final-<场景>-comparison.html`，场景为 `m5-transition`、`m3-input`、`m2-night`、`story-resume`、`ui`。以均衡档 1280×720 检查任务卡、工单、夜间结算、旧档任务和菜单。真人复测仍待收集。
- `tools/capture/output/copy-release` 存档 20 项和剧情 2 项通过，工具测试 8 项通过。审查 1 项 Medium 已修复，抱起垃圾后不能直接开门，保留「先开门」提示。修后复拍见 `tools/capture/output/copy-door-m5-transition-comparison.html`。

### M5 卡 2 首轮回炉

- 20261220-194317 有 1 份自报无提示反馈，是否初玩未知。101.9 秒通电，愿意续玩，喜欢装修和采集。但旧家具章节收尾后没有接单方向，玩家明确评价剧情廉价。退出前未触发夜晚、清晨、接单或远景灯，夜晚复述和亮灯反应均缺少实际体验，不能据此判定音效或灯光效果。当时因剧情中断暂缓 Go，修后体验待开发者判断。
- v0.38-b 仅在 M5 入口启用。木屋拍照完成后不派旧家具章节，任务卡和 Tab 手记转入黄昏、第一夜、清晨来信和栈桥委托。提前完工时将白天推进至入夜前 15 秒以内，已入夜或已有清晨结算时保留时间。木屋拍照和首次清晨结算均完成才允许接单。
- 复测重点是无提示能否自然经历第一夜、找到工单并接单，再看交房反应。保留原始记录于本机，按上方四项标准评审。自动回归不计入人数。
- 技术验证在隔离桌面完成。均衡档 1280×720 电闸和室内机位见 `tools/capture/output/m5b-final-comparison.html`，四张中仅拍照后的 HUD 变化。工具测试 8 项、`m5b-reviewed` 存档 20 项和剧情 2 项通过。第 20 项预置清扫与修补进度，按 E 拉闸和拍照，推进昼夜阶段，核对敲门、回应、清晨任务卡及木牌 E 接单。未按真实时长走完两夜。
- 只读审查 0 Critical / 0 High / 1 Medium / 1 Low。已修复手动切换昼夜绕过清晨结算的问题，首次清晨前拦截 T 和触屏时间按钮，补 T 键测试后重新通过回归。Low 为缺少拍照后至清晨前单独尝试接单的断言。

### M5 卡 1 技术回归

- 音频升级（`ambient_audio.gd`，全部程序化合成、零新资源）：翻新 ASMR 变体——`play_tool_hit` 每次叠加 ±6% 音高与 0.78–1.28x 噪声增益（调用方步进音高 `0.9+0.16*step` 保留）、滚筒 `play_mop_scrub(rolling)` 加泡沫沙沙层与逐次湿声增益、垃圾抓取加随机振铃层 + 0.90–1.14x 播放音高、抛投/落地/开关/调台同步随机化；新增 `play_breaker_clunk`（低沉机括闷响 + 锁扣 + 通电后 50/100Hz 电流嗡声渐起渐落）替换自家电闸与棚屋电箱的轻 tick，新增 `play_delivery_sting`（D 大调五声音阶短 motif + 暖 pad，棚屋首次通电点 beacon 与老顾交房成功时各响一次，无循环 BGM）。
- 对讲机分层：`set_radio_channel(id, walkie)` 新增分层参数（默认 false，旧调用兼容）；`main._play_walkie_talkie` 走 walkie=true + `play_walkie_squelch(true)`（PTT 咔哒 + 电流闸门沙沙），`_stop_radio` 在 walkie 时先播 key-down squelch 尾音；`_fill_radio_buffer` 的 walkie 分支做带通（低通减去高通 1.35x 拉薄）+ 开键 squelch 沙沙按 2.6/s 衰减 + AM 颤音 0.86–1.0 调制，广播台维持原暖满合成与随机扫频调台声。
- 入夜骤静：`AmbientAudio.set_night_mode(bool)` 由 `main` 每帧以 `day_cycle.is_night()` 同步（读档直接进夜/睡觉跳夜也成立），相位变化时同帧再同步一次；`update_acoustics` 内 `_night_duck` 以 dt*1.4 平滑塌陷至 0.16（退出夜晚对称恢复），风/溪目标乘 duck、程序化雨声与真实雨层乘 0.55 地板因子——关门低通（350Hz）不变，门外敲门/屋顶抓挠/收音机白噪因此穿透夜底。
- 试玩入口：根目录 `Play-M5.cmd` → `tools/capture/trial_m5.py`/`trial_m5.gd`（镜像 M1/M2 范式，隔离存档 `trial.json`、照片进试玩目录）；从破屋开局（跳过问卷、断言 guiding renovation），主线锁定（`_on_story_switch_to_decorate` 记录 `first_sandbox_request_ms` 后保持主线，与 M2 同款 `_trial_*` 防遮蔽回调）；`_poll_milestones` 轮询公开状态记录 first_light/powered/commission_accepted/battery_carried/installed/shed_powered/beacon_lit/delivered/laogu_living，信号记录每次 `event_warning`（含方向）、`event_started/resolved` 与每夜清晨结算原文，`_exit_tree` 与里程碑变化即落盘 `timing.json`（含性能帧统计）；退出后 `trial_m5.py` 汇总里程碑/事件/清晨原文/ERROR 行数并问 Go/No-Go 四项熔断问题，前提问题（是否给过场外提示）居首。
- 验证：新增存档回归第 20 项（duck 白天 >0.9/夜晚 <0.35 且风溪目标 <35% 恢复对称、walkie 经 `_play_walkie_talkie`/`_stop_radio`/广播选中三路主路径分层、全部新旧 SFX 入口可调用且抓取音高在 0.85–1.25、试玩隔离开局/沙盒锁定/第一夜 knock→door_bolt→清晨记录/接单+远景灯轮询落盘）；`m2-night` 改前基线 `m5a-before-m2night` vs 改后 `m5a-after-m2night` 6 张均衡档 RMSE 全 0.00（纯音频改动、拼图与原图逐张核查无视觉变化）；`-Regression all`（save 20 项 + story 2 项，`regression.py` 期望同步 19→20）全 PASS；`test_review.py` 8 项通过；`-Suite all -Fixed` 47 组全过（报告 `tools/capture/output/m5a-suite-all/index.html`）。提交前只读审查 0 Critical / 1 High / 0 Medium / 6 Low：High 为交房处 build+sting+风铃+对讲机同帧连发被双通道播放器顶掉 sting，已修复（新增第三 SFX 通道空闲优先选位、移除交付处风铃连发，并补雨层 ducking 与多发音高断言）；其余 Low 按门禁忽略。卡 1 当时仅完成技术验收，体验评审见卡 2。

### M4 卡 2 技术回归

- 白天嗅探隐藏旧物：`visitor_system.gd` 新增 `CAT_HIDDEN_FINDS` 两处湖畔隐藏点（栈桥棚屋后右角 `cat_find_laogu_note` 与湖畔院东空地 `cat_find_lakeside_tin`），并补齐栈桥/棚屋甲板 `y = 0.0` 高度支撑防止橘子入水；领养后白天主线靠近时橘子自动停驻、竖耳、尾巴高举紧盯角落并显露道具，`main.gd` 在 `_get_interaction_target()` 优先响应 `cat_hidden_find`，按 `E` 翻看触发轻度幽默 toast（老顾纸条附带 `StoryRelics` 一次性对讲机彩蛋 `laogu_secret_note`），发现记录持久化至 `journal_stats.catFinds` 防重复、零材料/零温馨度加成、发现后立即恢复正常撸猫，自由沙盒/未领养/缺 `catFinds` 旧档完全兼容。
- 夜晚 10 秒物理预警：`night_director.gd` 新增 `WARNING_LEAD_SEC := 10.0` 与 `event_warning` / `event_warning_cleared` 信号——仅已领养橘子时在 `knock_01`/`window_stare` 抽取后进入约 10 秒预警前摇（未领养维持原即时抽取、零破坏 M2 回归）；`visitor_system.gd` 收到预警后在自家屋内朝向门（`door`）或窗（`window`）呈拱背、飞机耳、炸毛颤尾姿态并播放 `ambient_audio.play_cat_hiss()`（零弹窗、零预警字幕、零 toast）；10 秒预警期内玩家提前拉门闩、拉窗帘或关灯均在事件触发刻即时生效，事件结算/天亮后橘子在屋内原地平静休息（`_cat_indoor_calm` 保持 `Cabin.FLOOR_Y`、不穿墙沉地）。
- 验证：新增 `scenarios/m4-cat-monitor.json` 四个真实输入机位（棚屋嗅探盯纸条 → 按 `E` 翻看触发对讲机彩蛋 → 夜晚 `knock_01` 门前预警 → `window_stare` 窗前预警），`m4b-cat-monitor3` 与修复后 `m4b-cat-monitor-final` 四张均衡档 1280×720 原图已逐张目视核查（无穿插、无文字重叠、无预警弹窗）；改前基线 `m4b-before-*` vs 改后对照中 `m2-night`（6 张）、`hearth`（2 张）、`characters`（12 张）共 20 张 RMSE 全 0.00；`-Suite all -Fixed` 46 组全过（报告在 `tools/capture/output/m4b-suite-all/index.html`）；独立只读审查发现 2 High（预警期内提前拉闩/拉帘未即时结算、非湖畔生态 `set_context` 误清夜晚预警）、1 Medium（屋内预警后回院前穿墙沉地）与 2 Low，已一轮全部修复并补齐对应回归断言，复跑 `test_review.py` 8 项、`-Regression all`（save 18 项含新增第 18 项 M4 卡 2 回归、story 2 项）与 `m4b-cat-monitor-final` 全过。

### M4 卡 1 技术回归

- 老顾搬入表现：`comm_01_laogu` 交房后，`commission_manager.gd` 启用 `ShedInhabited` 节点组（复用 `traveler.glb` + `CharacterMaterials`，站在棚屋室内 `(5.95, 0, -47.55)` 手提暖灯、檐角挂暖灯、两侧墙窗缝透暖光、前右角添茶凳与保温瓶），对准按 `E` 可「和老顾打声招呼」且不重复发奖；交房拍照仍在置位 `delivered` 前完成，保证交付前后对比照干净；`_load_reboot_state` 在 `powered() or delivered()` 时自愈 `horizon_lights`，确保夜间从自家望向对岸 Horizon Beacon 持续常亮、读档不丢。
- 次日清晨对讲机：`deliver_shed` 记录 `delivered_day`，跨夜进入清晨 `_on_night_ended(night_day)` 时自动触发 `StoryRelics` 既有一次性通道 `laogu_living`（无弹窗、播完自动停止），并写入 `night_flags.laogu_living_played` 与 `night_flags.laogu_living_night` 持久化，同夜/后续夜/读档均不重播；未交付旧档不触发，已交付但缺 `delivered_day` 的旧档默认 `0` 可在次日补播一次。
- 奖励落地生效：
  - `light_network.gd` 新增 `porch_efficiency`（由 `main.gd` 在湖畔生态且 `active_buffs` 含 `lakeside_porch_efficiency` 时传入）：门廊灯与户外油灯夜间消耗降至 50%，状态栏显示「（门廊灯·省油）」，清晨结算追加「（门廊省油减耗 …）」。
  - `cleaning_decal.gd` 支持 `tool_tier >= 2`（`mop` 二级）：扫擦速度 ×1.65、瞄准半径 ×1.35、最大距离 +0.6m；`repair_spot.gd` 支持 `tool_tier >= 2`（`drill` 二级）：单次修补推进 2 步、冷却缩短至 0.55x（提示栏显示「修补锤 Lv.2」）。默认 tier 1 与既有 M1/M3 数值回归完全一致。
- 验证：新增 `scenarios/m4-laogu-movein.json` 三个真实输入动作（夜间已入住棚屋 → 读档回湖岸看远景暖灯与省油状态栏 → 睡至次日清晨播 `laogu_living` 与门廊省油结算），三张均衡档 1280×720 原图及 `m4a-after-deliver/delivered.png` 逐张目视核查无穿插、无文字重叠；改前基线 `m4a-before-*` vs 改后对照中 `m3-power`（3 张）与 `m2-daynight`（7 张）RMSE 全 0.00，`m3-deliver` 的 `incomplete`/`furnished` RMSE 0.00、仅 `delivered` 因老顾入住变化（RMSE 15.43）；`-Suite all -Fixed` 45 组全过（报告在 `tools/capture/output/m4a-suite-all/index.html`）；独立只读审查（无 Critical/High）发现 1 处 Medium（`light_network.gd` 同时开户外油灯与门廊灯时 `elif` 漏计户外油灯减耗），已修复并复跑 `test_review.py` 8 项、`-Regression all`（save 17 项含新增第 17 项 M4 卡 1 回归、story 2 项）与 `m4-laogu-movein` 全过。

### M3 卡 1 技术回归

- 湖畔主线经典木屋，朝湖右侧桥头看「老顾来信」按交互键接单。预付 1 灯油记入 night_flags.lamp_oil、2 粗布记入 rough_fabric。右侧木台抱起蓄电池，沿桥走到黄台安装。途中按交互键放下，低头再抱。工单其他项待后续卡。
- save v3 的 commissions.comm_01_laogu.phase 记录 waiting / held / dropped / installed。放下保存世界坐标，抱持读档随玩家恢复，安装仅勾 install_battery。当前湖面没有可步行的对岸陆地，棚屋建在湖上长栈桥尽头，未加地形。
- tools/capture/output/ 下 m3-final-comparison.html 对照四个均衡 1280×720 机位（桥头、桥面、棚屋、安装座），m3-input-verified/index.html 记录按键、落地再抱、步行、安装。角色实测 3.12 米/秒，三种状态写盘读回。m3-full 全套 41 组通过，工具单测 8 项通过。独立审查后修复暂停菜单桥上换图落水，复验抱持时保持原地图选中、安装后切海岸回屋，存档与剧情复跑见 m3-reg-final。未做 M3 真人盲测。

### M3 卡 2 技术回归

- 接单后棚屋出现独立施工现场：6 件垃圾（E 抓/左键投/右键轻放，入筐回收材料同自家）、废料筐在棚屋入口右手边；19 处污渍（地板 8 + 西/东墙各 4 + 后墙 3，拖把按住扫擦，≥90% 连锁冲净，末段金色微光与方位提示同自家）；3 处修补锤点（西墙空槽/后墙翘板/东檐漏点，各 3 击）；12 条滚涂竖条覆盖西/东/后三面墙，C 循环五色只改当前所在建筑的滚筒，全部条带刷完才勾 `paint_wall`。
- 进度独立存 `commissions.comm_01_laogu.shed`（trash/grime 索引、repairs 步数、paint 条带色、wall_color）：入筐/扫擦/修补/刷墙即回写并落盘，工单纸面（桥头板 + 棚屋后墙纸）在棚屋内也能看，`clear_all`/`clean_floor`/`seal_all`/`paint_wall` 实时勾选，墙色行显示统一墙色（混色时清空）。逐条色同时保存在 paint 数组，怪癖结算以条带色重算为准。
- 兼容：phase waiting/held/dropped/installed 迁移均保留 shed 子字典，缺 shed 的旧档在 bind 时造默认，dropped 坐标非法时回退 waiting 且保留进度；链中途存档重载会续跑连锁清完剩余污渍。自家垃圾/污渍/修补/墙漆零污染（回归断言），携自家垃圾进棚屋仍由自家系统投掷/轻放且不能再抓棚屋垃圾；携棚屋垃圾离场自动放回原位并提示。
- 验证：`m3-shed-input` 三个真实输入动作（接单→抓抛入筐含往返自家断言；拖把逐处扫至连锁；修补全点 + 暖灰全墙滚涂）全过，`m3b-shed6` 三张逐张看图（三面墙油漆覆盖、修补板、纸面工单均成立）；`-Regression all` save 15 项（新增 M3 棚屋项：构建幂等、未接单不写状态、携物串扰、右键轻放/离场恢复、C 换色路由、落盘重载、旧档兼容、装电池保进度）、story 2 项；`test_review.py` 8 项；`m2-daynight`/`m2-manual` 改前基线 vs 改后 14 张 RMSE ≤1.58（无视觉回归）；`m3`/`m3-input` 卡 1 流程复跑全过。同机位基线在 `m3b-before`，改后对照 `m3b-final`。提交前审查（无 Critical）修复携物跨场景串扰、墙色语义、构建幂等、存档消毒与连锁续跑，修复后复跑全过。`-Suite all -Fixed` 全套 42 组通过（含新增 `m3-shed-input`），报告在 `tools/capture/output/m3b-suite-all/index.html`。未做 M3 真人盲测（留卡 4 交房后整体试玩）。

### M3 卡 3 技术回归

- 装电池后在棚屋后墙电箱（4.75, 1.45, -49.38）按 E 拉闸：未装电池时提示「先把蓄电池装进来/拉下没动静」且不通电；通电后吊灯 OmniLight 暖光点亮、灯泡发光、手柄翻转、工单「通电亮灯」即时勾选；`shed.power_on` 独立落盘，翻新在先/装电池在先两种顺序均成立，自家 breaker 与第一夜状态零影响（回归断言）。
- `horizon_beacon.gd`：通电即把 `lakeside_laogu_shed` 记入 save v3 `horizon_lights`（读档清洗去重、缺失时按 `shed.power_on` 自愈补记）；湖畔自家视野预设灯位亮起发光灯泡 + billboard 光晕 + 栈桥两侧水面反射条，夜间增强、走近棚屋时代理淡出，读档重建不闪烁；非 lakeside 或顶层公寓视角隐藏。
- 验证：新增 `m3-power` 三个真实输入动作（缺电提示→装电池→拉闸通电+落盘往返；夜里回湖岸看远景灯+落盘直查 horizon），三张逐张看图（电箱缺电提示、棚屋暖灯、远景光晕与水面反射均成立；窗玻璃橙色雾痕经 m2-night 对照确认为既有现象，非本轮引入）；`m3`/`m3-input`/`m3-shed-input` 改前基线 `m3c-before-*` vs 改后对照（差异仅新增电箱/灯罩，无视觉回归）；`-Regression all` save 15 项（第 15 项扩展通电/缺电/两顺序/瞄准重叠优先抱电池/二次拉闸幂等/自愈去重）、story 2 项；`test_review.py` 8 项；`-Suite all -Fixed` 43 组通过（含新增 `m3-power`，报告在 `tools/capture/output/m3c-suite-all/index.html`）。提交前审查（无 Critical/High）修复提示/执行优先级、beacon 缓存滞留、重复落盘与纹理重复生成，修复后复跑 `-Regression all`、`m3-power`、`m3-input` 全过。未做 M3 真人盲测（留卡 4 交房后整体试玩）。

### M3 卡 4 技术回归

- 清单摆放：`required_tasks.place_required`（`warm_lamp_01` → `cat_floor_lamp`、`bed_simple` → `cat_pine_bed`、`chair_wood` → `cat_rocking_chair`）支持棚屋入口左侧「清单家具」木箱按 `E` 顺序取摆，也支持在棚屋内按 `Tab` 图鉴直选三件（非清单件在棚屋内拒绝）；`PlacementSystem` 新增 `spawn_on_confirm`、`allow_fallback`、`position_validator` 及排除玩家胶囊体防俯视自撞，限定棚屋室内地面且写入独立 `commissions.comm_01_laogu.shed.placed` 与独立 `ShedPlacedFurniture` 节点，`F` 重摆 / `X` 收起 / 取消 / 切图均不串自家 `placed_items` 与 `active_wish`。
- 交房验收、奖励、拍照与对讲机：棚屋后墙工单板作为验收点，按 `E` 逐项核验 7 项 `required_tasks` 与 3 项 `quirk_bonus`（`wall_warm_gray` 按条带色重算、`porch_warm_yellow`、`no_cold_white`）；缺项时明确提示缺失清单项并阻断交房；齐全后发放 `commission_data.json` 报酬（灯油 +2、废金属 +3、粗布 +2、`tool_tiers` 拖把/电钻二级、`active_buffs` 加入 `lakeside_porch_efficiency`、`journal_stats.clues` 加入 `clue_laogu_ledger`，无货币）、工单置已交付并记入 `commissions.completed`/`results`、通过独立 `SubViewport` 生成 1600×900 无 HUD Before/After 对比照存 `user://screenshots/`、通过现有电台通道一次性播放 `laogu_done`/`laogu_done_partial`（含入住台词，无弹窗，播完自动停止）。
- 验证：新增 `scenarios/m3-deliver.json` 三个真实输入动作（缺件交房阻断 → 补齐三件含图鉴直选 → 按 `E` 交房+拍照+对讲机+落盘往返），三张均衡档 1280×720 及 1600×900 Before/After 原图均已逐张核查（首轮发现工单面板底部轻微压住 `[E]` 提示栏，调小字号与边距复拍 `m3d-deliver6/incomplete.png` 确认零重叠）；`m3-power`/`m3-shed-input` 同机位改前基线 `m3d-before-*` vs 改后 `m3d-after-*` 对照 RMSE 0.33–1.68（无视觉回归）；`-Suite all -Fixed` 44 组全过（报告在 `tools/capture/output/m3d-suite-all/index.html`）；独立只读审查发现 1 High（摆放中切换物品时 `start_placement` 内 `cancel(false)` 重置约束并漏还重摆件）与 3 Medium（重摆中存档丢件、`deliver_shed` 在 `await` 后缺状态重检、拆回键位提示写错）及 3 Low，已一轮全部修复并补齐对应回归断言，复跑 `test_review.py` 8 项、`-Regression all`（save 16 项含新增第 16 项 M3 交房与隔离回归、story 2 项）、`m3-deliver-postreview` 全过。M3 全部 4 张卡技术验收完成（未做 M3 真人盲测）。

### 试玩记录说明

- Windows 开发机需能运行 Python 3.10+ 和 Godot 4.8（命令 python、godot）。仅供真人手动启动。自动化走 capture.ps1，禁止代开前台试玩窗口。
- 从进入湖畔经典木屋开始按实际经过时间计时，暂停也计时。timing.json 的 first_light_ms 记录首次亮灯，powered_ms 记录清理、封屋和亮灯全部完成。未触发为 null。玩家可自行决定先亮灯还是先清理，分别记录两者，以便核实亮灯是否带来预期的成就感。
- 结果按次保存在 tools/capture/output/trials/，不提交个人反馈。离开本场景、重置或切图后请重新启动一轮。只见到计时文件时不可推断是否给过提示或玩家感受。
- **M2 第一夜试玩（`Play-M2.cmd`）**：由真人双击根目录 `Play-M2.cmd` 启动（等同 M1 入口的隔离方式，禁止 Agent 代开前台窗口）。`trial_m2.gd` 用独立存档把玩家放在黄昏（timeOfDay 0.76，距入夜约 83 秒）的 stage 2 湖畔木屋内，窗帘与落地灯预置、门关未栓；口令只有「在屋里过一夜」。退出后 `trial_m2.py` 按 `timing.json` 记录敲门/窗外事件的出现时刻、结算 trigger、清晨结算时刻与结算原文、日志 ERROR 行数，再问六个问题（有无场外提示、是否察觉敲门及应对、是否察觉人影/霜及应对、清晨结算复述、卡点、最有感一下）。结果目录为 `tools/capture/output/trials/<时间戳>m2night-*`（含 `game.log`/`timing.json`/`feedback.txt`），不提交个人反馈。
- **M5 垂直切片试玩（`Play-M5.cmd`）**：真人双击启动（30 分钟切片：破屋翻新通电 → 第一夜 → 次日接老顾单、抱蓄电池赶黄昏、棚屋翻新通电交房点亮对岸 → 第二夜远眺灯火等清晨）；隔离存档、全程主线锁定（切沙盒被拦并记录时刻）；`timing.json` 记录里程碑计时（首次亮灯/通电/接单/抱装蓄电池/棚屋通电/远景灯/交房/次日老顾报平安）、每次夜晚预警与事件起止触发、每夜清晨结算原文与性能帧统计；退出后先问是否给过场外提示，再问蓝图四项熔断（是否想续玩下一单、能否复述昨夜事件与应对、交付对岸亮灯是否想拍照/感叹、是否卡关超 1 分钟或觉廉价）加音效/橘子预警感受。结果目录 `tools/capture/output/trials/<时间戳>m5slice-*`，不入库；可选用此入口记录个人试玩，按蓝图 M5 单人开发流程评审。

### M2 技术回归记录
- v0.35.1 第四轮（20261220-152258-m2night-42phyms3）**通过**。无场外提示。117.930 秒请求装修，仍在主线。118.420 秒敲门，玩家「察觉了，开门了」，133.801 秒实际以 door_bolt 结算，之后是否开门未知。264.810 秒清晨原文「你把门闩拉上了。门底塞进一张湿纸条。」玩家复述「我把门闸拉上了，门底下传进来一张纸条」，关键动作和结果一致。「没有卡住」，最有感「修补和采集」。game.log ERROR 0。
- 玩家称「察觉玻璃起霜」，但 window 起止与 trigger 均为 null，未验证人影可见度。未明确评价遮挡、室内雨滴或卡顿。均衡 2560×1358，23609 个有焦点帧，均值 82.39 FPS，34 帧超过 33.33 ms，最慢 817.18 ms，原因未定位。复看已有 m2readfinal、retest-m2-manual、retest-m2-daynight 共 20 张截图，清晨小结位于任务栏顶部，未遮挡中央视野。


- v0.35.1 第三轮真人复测（20261220-150933-m2night-w5b1j2_h，无场外提示，ERROR 0，first_sandbox_request_ms 为 null）**未通过**。91.212 秒敲门，115.614 秒以 door_bolt 结算。玩家「察觉了，一开始没理会，后面一直敲，我就开门了」，结算记录为拉闩，无法据此判断之后是否开门。窗外起止与 trigger 均为 null，虽反馈「察觉了玻璃起霜」，不能认定触发或判断人影可见度。263.343 秒清晨「你把门闩拉上了。门底塞进一张湿纸条。」玩家「没注意」「没卡住」，最有感「修补墙壁和野外采集」。未明确反馈遮挡或室内雨滴。均衡 2560×1358，有焦点 44896 帧，平均 104.60 FPS，40 帧超过 33.33 ms，最慢 780.47 ms，停顿原因未定位。
- 清晨结果从任务栏底部移到顶部，深字暖底、字号 13→17，黄昏恢复原位置。未改物理选择与事件节奏。均衡 m2-night 六机位对照（m2readfinal-comparison.html）、存档与剧情全回归（m2readreg）、test_review.py 8 项通过。待新一轮真人复述。

- v0.35.1 第二轮真人复测（20261220-150054-m2night-y0innq0b，无场外提示，ERROR 0）**未通过，未完夜**。退出存档 timeOfDay 0.97573。敲门、窗外事件的起止和 trigger、morning_ms 均为 null，settlement_lines 为空。玩家「没察觉」「没察觉窗外人影，察觉了玻璃起霜」「没注意看」「没卡住」，最有感「修补破洞」。无事件回应或清晨复述可判，不据此推断人影可见度、任务栏遮挡或室内漏雨。均衡 2560×1358，有焦点 13717 帧，平均 87.62 FPS，19 帧超过 33.33 ms，最慢 812.82 ms，停顿原因未定位。
- 退出时为 free_build，正式沙盒不抽夜间事件。旧记录无切换时间和连续在屋时长，无法断言漏触发原因。仅 Play-M2 试玩拦截暂停菜单与章节完成后的装修请求，保留主线并记录 first_sandbox_request_ms，启动提示待到清晨。正式游戏、存档格式与事件条件不变。
- 隔离桌面回归 tools/capture/output/m2-retest-reg（save 14、story 2 通过，含两处切换信号、室内自然抽取敲门、门闩回应和结算记录），test_review.py 8 项通过。retest-m2-night、retest-m2-manual、retest-m2-daynight 对照 leak-final 同名场景，均衡 1280×720 共 20 张 RMSE 0。结算机位验证任务栏排版，画面时钟仍为 22:04，不证明真人已到清晨。

- v0.35.1 真人首测（20261220-143045-m2night-m3s71dc8，无场外提示，日志 ERROR 0）：92.219 秒听见敲门，玩家说「察觉了，拉门闸并开门了」，120.059 秒系统结算 door_bolt。窗外事件未触发，玩家说「玻璃好像是起霜了，但是没发现人影」。265.003 秒清晨，记录为「你把门闩拉上了。门底塞进一张湿纸条。」反馈「不能复述。字太多了懒得看，不如直接在右边常驻的任务窗口总结一下就行」「画面比较卡，帧率低，而且拉开电闸后突然冒出来的今日小结太碍眼太大了，还遮挡了任务窗口」。另报屋内雨滴穿模。清晨复述未通过，M3 暂缓。
- v0.35.1 调整：湖畔木屋挡雨范围从屋顶延至地板下，随房屋平移旋转。仅扩碰撞盒仍可在动态画面复现穿模，额外对雨线、雨幕、水花和薄雾按木屋局部坐标逐像素裁剪，未建屋顶时关闭。晚间最多一条手记，清晨在原任务栏显示昨夜事件至黄昏，未发生事件时显示灯耗摘要。试玩计时文件增加前台游玩帧统计。
- v0.35.1 后台验证（报告在 tools/capture/output/）：reg-v351 存档 14、剧情 2 项通过，含转向移位、无屋顶和睡醒手记不被覆盖，test_review.py 8 项通过。均衡档 1280×720，leak-final-m2-night 清晨任务栏随文字收缩，manual 与 daynight 14 张无差异，leak-final-flower 保留采花手记。rain-v351 固定机位及 leak-clipped-v2 暴雨每机位 4 秒，夜间靠窗朝木门同帧对照见 rain-v351-proof.png，吊灯右侧穿顶雨线消失，玻璃与室外雨保留。world-v351 六地图同机位对比 m2card4-suite-all。自动回归不替代真人复测。
- 1280×720 RTX 5060 Laptop，leak-perf-base 与 leak-perf-solo 每机位 180 帧。暴雨屋内日/夜均衡档 124.0/112.3 → 122.3/119.0 FPS，流畅档 135.9/132.2 → 130.0/125.9，精致档 89.8/84.7 → 96.7/92.5。单次样本有波动，未定位真人卡顿。录像第 4 机位名含 unpowered，实际沿用第 2 机位合闸后的供电状态。

- v0.35.0（卡 4 技术验收，无游戏代码改动）：`-Regression all` 全 PASS（save 14 项含 M2 卡 1–3 与新增试玩镜像测试、story 2 项；`regression.py` 期望计数 13→14）、`-Suite all -Fixed` 输出 `m2card4-suite-all` 共 31 组全部 CHECK 通过；`scenarios/m2-night.json` 均衡档先行复拍 `m2card4-night-before` 并逐张看图：01 门前无事、02 敲门中（门轴微动静帧不明显，机制由测试断言）、03 拉门闩后湿纸条在门垫旁且状态栏「门闩已拉」、04 窗外人影头肩剪影立于右窗格可辨（身形被亮玻璃与窗外亮景冲淡，玻璃四边霜带与亮玻璃同色、静帧上难单独分辨）、05 拉帘后中心帘覆盖且人影消失、状态栏「窗帘已拉」、06 清晨结算卡可读两句小结（与任务卡叠放为既有 HUD 布局）。呈现参数本轮按卡面「盲测反馈后再调」的条件不动玻璃 shader 与 figure/frost，留真人盲测判定。新增 `Play-M2.cmd`/`trial_m2.py`/`trial_m2.gd`（tools-only）：`py_compile` 通过、`test_review.py` 8 项通过；`test_save.gd` 新增 `_test_m2_trial` 镜像 M1 范式覆盖成功路径（隔离存档、stage 2、帘/灯预置、照片目录、触发 `night_ended` 后基类结算与计时落盘并存），锁定提交前审查发现的 Critical（试玩回调改名 `_trial_on_night_ended`，不再遮蔽 `main._on_night_ended`）。未代开前台窗口实玩。**真人盲测未执行，不宣称 M2 DoD 达成。**
- v0.35-c：`scenarios/m2-night.json` 均衡档 1280×720，6 张逐张看图：01 门前无事 → 02 敲门中（门轴微动峰值帧，静帧差异小，机制由测试断言）→ 03 拉门闩后湿纸条在门垫旁、状态栏「门闩已拉」→ 04 窗外人影立于右窗格、四边起霜（雾玻璃使其呈淡影，霜带清晰）→ 05 拉帘后中心帘覆盖、人影消失（霜退由测试覆盖，静帧以帘合为准）→ 06 清晨结算卡在耗电/耗油行后追加「你把门闩拉上了。门底塞进一张湿纸条。」「窗帘一拉，玻璃上的霜退了。」两句（结算卡与任务卡叠放为既有 HUD 布局）。改前基线 `m2c-baseline-manual/daynight` 与改后 `m2c-manual-after/daynight-after` 对照 RMSE 全 0（14/14）。`test_save` 第 13 项覆盖：白天/屋外/顶层不触发、第一夜必出与门轴微动、拉闩/开门（含先抽闩不结算）/关灯静立（含移动重置）/超时（灯油扣减不为负）四分支、窗帘/偷看/手电/超时四分支、同夜窗事件不重抽、存档往返（含按夜结算行与纸条恢复）；save 13、story 2、`test_review.py` 8 项通过。已知限制：人影在偏亮的玻璃 shader 后呈雾中剪影（M2 卡 4 盲测若反馈看不见再调呈现参数）。提交前审查（无 Critical/High）修复：`door_open` 改读新鲜门闩状态（抽闩后背靠背开门不丢布袋）、手电/偷看判定限屋内、霜淡出从当前值起退、清晨结算后纸条/布袋不再随重读档复现、圣诞树与电闸补发 `lights_on/off` 且 `lights_on` 解除静立武装；新增未决事件结算、自然抽窗与手电朝向反例用例，save 13 项复跑全过。
- v0.35-b：`scenarios/m2-manual.json` 均衡档 1280×720，7 张逐张看图：白天窗帘拉开（中缝透湖光、提示「拉上窗帘」）vs 拉上（中心帘片覆盖中缝、状态栏「窗帘已拉」、提示「拉开窗帘」）纯对照成立；夜晚灯开时状态栏「室内中 · 亮灯 2（门廊灯）」、关灯后「室内无 · 亮灯 0」且画面暗下；夜晚门未栓 vs 已栓（滑杆横跨门框、状态栏「门闩已拉」）、白天已栓滑杆位置清晰（门边亮条为既有门框立柱受光面，非门缝漏光）。`test_save` 第 12 项覆盖门闩不变量与夜间栓→抽→开→关→栓序列、窗帘开关与状态查询、灯开关同帧档位变化、`night_physical_action` 信号、存档往返（`doorBolted`/`shieldClosed`/灯关）与旧档默认未栓；save 12、story 2、`test_review.py` 8 项通过。改前基线 `m2b-baseline-daynight` 与改后 `m2b-daynight-after` 对照 RMSE≈0（01–04、06、07 ≤0.12，05 拉闸动作帧 3.57）。首轮帘片左片过白已改 fabric 程序化材质复拍确认色调统一。
- v0.35-a：`scenarios/m2-daynight.json` 均衡档 1280×720，7 张逐张看图：清晨/黄昏/夜晚状态栏时段与光域正确，黄昏日落提示 toast 出现；未通电夜晚门廊灯熄灭，拉闸后门廊灯与室内灯亮起（05 闸箱、06 门廊、07 室内含床与落地灯）。同日 `scenarios/m2-daynight-before` 基线中夜晚门廊灯在未通电时也亮，已由本轮修正。存档 11 项、剧情 2 项、`test_review.py` 8 项通过；`test_save` 新增卡 1 五时段、黄昏提示一次、睡觉跳夜与结算、光域取最高档、门廊通电条件、油电计数、状态栏、读档与旧档兼容校验。

### M1 技术回归记录

- 第三轮真人盲测（20261219-221901-hz1nhipi）：从进屋计时，首次亮灯 86.608 秒、完整通电 86.608 秒，未卡住，无场外提示（玩家确认是自行查看游戏内右上角任务提示）。交付的 before/after 对比照在 `photos/`，日志 0 报错。M1 DoD（5 分钟内无剧透把破屋清到亮起来，全程不卡点，能说出哪一下最爽）达成。
- v0.34.2：`scenarios/grime-assist.json` 保留 5 处污渍，在 4 个机位检查地板/窗玻璃/侧墙品字光晕与任务卡「只剩 5 处污渍 · 在地板（约 3 米 · 西北方向）· 金色微光处」。均衡档 1280×720 基线 `grime-before` 与改后 `grime-after` 对比，7 张中前 4 张只差光晕/引导提示，后 3 张 RMSE 0；`grime-assist2` 四张已逐张看图。存档 10 项、剧情 2 项、`test_review.py` 8 项通过。`test_save` 新增卡片 1 的光晕/清理后熄灭/nearest 与卡片 3 的任务卡常驻提示校验。
- 投偏时自动回手，玩家可以直接重投。手上已有另一件或轻放位置不安全时退回屋内原位。投中才计材料。旧试玩进程需退出并重新双击 Play-M1.cmd，新一轮进度从头开始。均衡档 1280×720 门口、抓取、瞄准、投偏和重试对照见 tools/capture/output/trash-after-comparison.html。

- 独立试玩与存档回归共用进屋和计时逻辑，覆盖提前亮灯、阶段补算和首次时间保留。均衡 1280×720 开局三机位对照见 tools/capture/output/m1-trial-after-comparison.html，三张 RMSE 均为 0。真人鼠标操作和感受待现场确认。

- v0.34.1 均衡档 1280×720 局部复拍 17 张、夜间交付 4 张，存档 10、剧情 2、工具 8 项通过。报告位于本机 `tools/capture/output/grip-final-comparison.html`、`grip-delivery/index.html`，录像 `swing-comparison.mp4` 左旧右新。保留既有资源 UID 等告警。
- v0.34.1 用 `scenarios/grip.json` 查看屋前握持、西墙修补与滚涂、拖把和设置。用 `scenarios/swings.json -VideoSeconds 7` 录制 30 fps 动作，前三种工具各挥空一次再击中对应拾荒点，最后连续修补三次。固定机位间切换，非连续走位。测试经 capture.ps1 隔离桌面运行。
- 玩家可以在接触前换工具取消这一下，命中时的停顿和挥空时的惯性让重量差异更明显。低动态保留时序，隐藏工具仍能修补和照明。

- 2026-12-19 全量 31 组、154 张场景截图通过，存档 10 项、剧情 2 项、工具 8 项通过。19 组有工具已识别的退出清理告警（ObjectDB / 资源仍被占用），未消除。
- 新开局问卷与旧档首件家具教程分开回归。旧迁移测试结束后释放场景，避免第二扇门干扰物理检测。检查关门阻挡、开门可通行，以及工作台前可站立、不可穿桌。

- 隔离桌面 Godot 4.8 Forward+，1280×720。三档对照 `v034b-repair` 西墙修补、滚涂和 `v034c-delivery` 夜间电闸、室内全景。交付另查 1600×900 无 HUD 的前后照片。截图场景使用预置进度。
- 输入回归用新档点击跳过问卷，检查门、工作台、正常眼高瞄准、缺保险丝、提前通电、逐件投放、拖把扫擦、滚涂、阶段补算、两次拍照不覆盖。测试按点定位和推进时间，不衡量真人寻路与操作耗时。
- 施工状态随场景重建重置。再次进入未交付的新档仍显示翻新任务，交付后保留照片并结束引导。

## 三、稳定队列（后续卡片的范围提示，供收尾时自动写成任务卡）

- **M2（v0.35）**：`day_cycle`、`light_network`、手动门闩/窗帘/开关灯、`knock_01` 与 `window_stare` 无弹窗物理事件、清晨小结。
- **M3（v0.36）**：`commission_manager`、老顾栈桥废墟、抱蓄电池降速禁手电、Horizon Beacon 远景亮灯、对讲机吐槽。
- **M4（v0.37）**：老顾搬入反哺、橘子嗅物与预警 AI、补 2 个物理夜晚事件。
- **M5（v0.38）**：30 分钟垂直切片整合 + 音效 + Go/No-Go 熔断评审（不达标回炉 M1–M4）。
- **M6–M8**：见蓝图 §13。

---

## 四、Agent 收尾清单（每次任务完成必做）

1. 真实 GPU 截图并逐张查看；`-Regression all` 全部 PASS；`python -B tools/capture/test_review.py` 通过（如改了 capture 工具）。
2. 更新本文件：已完成项移入状态表、写好**下一条可直接复制的提示词**（含范围、禁止项、验收标准、提交纪律）。
3. 更新 `ROADMAP.md` 对应里程碑/卡片状态（如已完成 `version.json` 与 `CLAUDE.md` 的版本说明，按项目约定）。
4. 核对改动范围 → `git add -A` → `git commit`（游戏迭代带版本号）→ `git push` → 核对远程分支。推送失败时明确说明原因和未推送的提交。
5. 最终回复里附上：改动摘要、截图结论、回归结果、以及一句提醒「下一条提示词已写入 `docs/HANDOFF.md`」。
