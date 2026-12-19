# 自动接力棒（HANDOFF）

> **给任意新会话 / 新 Agent 的唯一入口文件**。读完本文件 + `docs/REBOOT_BLUEPRINT.md` v2.0 后，直接把「下一条提示词」当作当前任务执行即可。
> **维护规则（每个 Agent 收尾时必须做）**：任务完成并验收通过后，更新本文件：把已完成项移到「已完成」、把下一项写到「下一条提示词」并补上任务卡、同步 `ROADMAP.md` 状态。每张任务卡验收通过后自动提交并推送，核对远程分支已包含本次提交，无需等待里程碑收尾。

---

## 一、下一条提示词（直接复制到新窗口）

```
继续 Lakeside Cottage 的 M2 真人第一夜盲测判定：先查 tools/capture/output/trials/ 下有无 *m2night* 目录且 feedback.txt 已填写——有才读它判定；尚无则停下，提示用户双击根目录 Play-M2.cmd 完成一轮试玩，不要代玩、不要伪造结论。
先读 CLAUDE.md、ROADMAP.md、docs/HANDOFF.md，并读本轮试玩目录的 timing.json（knock/window 起止与 trigger、morning_ms、settlement_lines）、feedback.txt（玩家原话）与 game.log（ERROR 行数）。
参考：scripts/world/night_director.gd（knock_01 第一夜必出、window_stare、手电/偷看判定）、docs/HANDOFF.md「M2 技术回归记录」v0.35.0 条（人影在亮玻璃后呈雾中剪影，静帧可辨头肩；霜带与玻璃同亮）。

判定标准（蓝图 M2 DoD）：玩家无场外提示地从黄昏在自家木屋过完第一夜；能察觉敲门、并以拉门闩/开门/关灯静立/不理中的一种物理动作回应；能察觉窗外人影或霜（出现时）、并以拉帘/手电/偷看/不理回应；次日清晨结算能复述「昨晚发生了什么」；日志 0 报错。任一核心项未达成即为未通过。
本轮范围（判定后收尾，不新增夜晚事件/家具/地形）：
1. 把结论如实写入 HANDOFF 状态表与 M2 技术回归记录（通过/未通过、察觉与选择、复述、卡点原话、计时与日志错误数）。通过才可宣称 M2 DoD 达成并同步 ROADMAP M2 状态。
2. 只修盲测暴露的卡点（提示可达性、判定距离、手电/偷看误触、结算文本、可达性），不改 night_events.json 触发器命名与卡 2 操作节奏；人影可见度若反馈看不见，只能调 figure/frost 呈现参数并用 -Before 复拍 m2-night 对照，不得大改玻璃 shader 基线。修后重跑 -Regression all 与受影响场景截图，必要时请用户复测一轮。
3. 通过且无新卡点后：写 M3 卡 1 下一条提示词（commission_manager/老顾栈桥废墟/抱蓄电池降速禁手电），更新 ROADMAP，git add -A、commit（feat(v0.35.0): ... 或 fix(v0.35.1): ... 按改动性质）、push 并核对远端分支。
禁止：进入 M3 实现、新增夜晚事件、正文弹窗选项、新货币/新家具；不破坏 save v3、M1 翻新主线与第一夜必出节奏；未修卡点复测前不得宣布 DoD。

验收与提交纪律：
- 真实 GPU 截图并逐张看图（m2-night、m2-manual、m2-daynight），隔离桌面运行，禁止直接用 Godot 执行测试脚本。
- pwsh -NoProfile -File tools/capture/capture.ps1 -Regression all 全 PASS（改了 capture 工具时另跑 test_review.py）。
- 更新 docs/HANDOFF.md 状态表与下一条提示词、ROADMAP.md M2/M3 状态，按约定提交推送并核对远端分支。
```

---

## 二、当前状态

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
| M2 真人第一夜盲测 | **待开始（用户双击 Play-M2.cmd）** | 无场外提示过第一夜；判定见上方提示词（察觉敲门/人影、物理动作回应、清晨复述、0 报错）。通过前不宣称 M2 DoD 达成 |
| M3–M8 | 排队 | 见 `ROADMAP.md` 与 `docs/REBOOT_BLUEPRINT.md` §13 |

---

### 试玩记录说明

- Windows 开发机需能运行 Python 3.10+ 和 Godot 4.8（命令 python、godot）。仅供真人手动启动。自动化走 capture.ps1，禁止代开前台试玩窗口。
- 从进入湖畔经典木屋开始按实际经过时间计时，暂停也计时。timing.json 的 first_light_ms 记录首次亮灯，powered_ms 记录清理、封屋和亮灯全部完成。未触发为 null。玩家可自行决定先亮灯还是先清理，分别记录两者，以便核实亮灯是否带来预期的成就感。
- 结果按次保存在 tools/capture/output/trials/，不提交个人反馈。离开本场景、重置或切图后请重新启动一轮。只见到计时文件时不可推断是否给过提示或玩家感受。
- **M2 第一夜试玩（`Play-M2.cmd`）**：由真人双击根目录 `Play-M2.cmd` 启动（等同 M1 入口的隔离方式，禁止 Agent 代开前台窗口）。`trial_m2.gd` 用独立存档把玩家放在黄昏（timeOfDay 0.76，距入夜约 83 秒）的 stage 2 湖畔木屋内，窗帘与落地灯预置、门关未栓；口令只有「在屋里过一夜」。退出后 `trial_m2.py` 按 `timing.json` 记录敲门/窗外事件的出现时刻、结算 trigger、清晨结算时刻与结算原文、日志 ERROR 行数，再问六个问题（有无场外提示、是否察觉敲门及应对、是否察觉人影/霜及应对、清晨结算复述、卡点、最有感一下）。结果目录为 `tools/capture/output/trials/<时间戳>m2night-*`（含 `game.log`/`timing.json`/`feedback.txt`），不提交个人反馈。

### M2 技术回归记录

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
