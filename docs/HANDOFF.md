# 自动接力棒（HANDOFF）

> **给任意新会话 / 新 Agent 的唯一入口文件**。读完本文件 + `docs/REBOOT_BLUEPRINT.md` v2.0 后，直接把「下一条提示词」当作当前任务执行即可。
> **维护规则（每个 Agent 收尾时必须做）**：任务完成并验收通过后，更新本文件：把已完成项移到「已完成」、把下一项写到「下一条提示词」并补上任务卡、同步 `ROADMAP.md` 状态。每张任务卡验收通过后自动提交并推送，核对远程分支已包含本次提交，无需等待里程碑收尾。

---

## 一、下一条提示词（直接复制到新窗口）

```
继续 Lakeside Cottage 的 M2 卡 2（v0.35-b：手动门闩 / 窗帘 / 开关灯物理交互）。
先读 CLAUDE.md、ROADMAP.md、docs/HANDOFF.md、docs/REBOOT_BLUEPRINT.md §6、§7、§10、§13，并看 git log 最近两笔提交（M2 卡 1 已推送）。
参考 day_cycle.gd 与 light_network.gd（本轮新建）、cabin.gd（door_open / set_door_open / toggle_door）、main.gd 的 _handle_interact / _get_current_interact_target / _get_furniture_action_kind / _try_sleep_in_bed、placement_system.gd 的 set_placed_light、craft_catalog.gd 的 catalog_tags（shield/mute/calm/light）、tools/capture/test_save.gd 的 _test_m2_card1 写法。

本轮范围：
1. 门闩：木屋门在现有门交互基础上增加「门闩」状态（拉门闩/开门），night_director 需要的物理动作 door_bolt / door_open 先由本卡提供状态与接口（不实现夜晚事件本身）。门闩能影响风灌入/隔音判断或至少状态持久化并在 HUD 提示。
2. 窗帘/百叶（Shield 标签家具，如 cat_linen_curtains 及带 shield 标签的窗帘类）：E 交互拉起/拉上，状态持久化（placed_items 中记录遮挡状态），拉上时阻断窗外视线（供后续 window_stare 判定）。
3. 开关灯：已有 light/fireplace 家具 E 切换 isLit，本卡补齐「开关灯」手感与 light_network 即时同步（显示开关/熄灭提示、已摆光源计入光域），并检查不破坏现有放置/重摆/读档。
4. 信号与接口：为后续 night_director 暴露统一的物理动作/状态查询（如 door_bolted、curtains_shielded、interior_lights_off/low 档），不写夜晚事件弹窗。
禁止：night_director 与 knock_01 / window_stare 事件表现（卡 3 才做）、委托/电台系统（M3）、新地形/新天际线/新家具/新货币、夜晚文字选项弹窗、一击必杀或 Game Over；不改 docs/REBOOT_BLUEPRINT.md；不破坏 save_store.gd 原子存档与 v3 旧档迁移。

验收与提交纪律：
- 新增 scenarios/m2-manual.json 真实 GPU 截图场景，在隔离桌面拍基线、改后复拍并逐张看图（白天/夜晚门闩、窗帘拉上/拉开、开关灯前后）。
- powershell -NoProfile -File tools/capture/capture.ps1 -Regression all 保持 save/story 全部 PASS，test_save.gd 追加卡 2 回归项。
- 更新 docs/HANDOFF.md（把已完成项移入状态表，写 M2 卡 3 的下一条提示词）、ROADMAP.md，如更新 version.json 与 CLAUDE.md 版本说明则按约定提交推送（feat(v0.35-b): ...），并核对远端分支已包含本次提交。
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
| M2 卡 2 v0.35-b | **待开始（下一条）** | 手动门闩 / 窗帘(Shield) / 开关灯物理交互 + 为 night_director 暴露状态查询，见上方提示词 |
| M2 卡 3–4 / M3–M8 | 排队 | 见 `ROADMAP.md` 与 `docs/REBOOT_BLUEPRINT.md` §13 |

---

### 试玩记录说明

- Windows 开发机需能运行 Python 3.10+ 和 Godot 4.8（命令 python、godot）。仅供真人手动启动。自动化走 capture.ps1，禁止代开前台试玩窗口。
- 从进入湖畔经典木屋开始按实际经过时间计时，暂停也计时。timing.json 的 first_light_ms 记录首次亮灯，powered_ms 记录清理、封屋和亮灯全部完成。未触发为 null。玩家可自行决定先亮灯还是先清理，分别记录两者，以便核实亮灯是否带来预期的成就感。
- 结果按次保存在 tools/capture/output/trials/，不提交个人反馈。离开本场景、重置或切图后请重新启动一轮。只见到计时文件时不可推断是否给过提示或玩家感受。

### M2 技术回归记录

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
