# 自动接力棒（HANDOFF）

> **给任意新会话 / 新 Agent 的唯一入口文件**。读完本文件 + `docs/REBOOT_BLUEPRINT.md` v2.0 后，直接把「下一条提示词」当作当前任务执行即可。
> **维护规则（每个 Agent 收尾时必须做）**：任务完成并验收通过后，更新本文件：把已完成项移到「已完成」、把下一项写到「下一条提示词」并补上任务卡、同步 `ROADMAP.md` 状态、`git commit`。**不 push**（仅当用户明确说 push，或整个里程碑 M1/M2… 验收通过时）。

---

## 一、下一条提示词（直接复制到新窗口）

```
继续 Lakeside Cottage 的 M1 卡 2（v0.34-b：分步修补 + 竖条快刷）。
先读 CLAUDE.md、ROADMAP.md、docs/HANDOFF.md、docs/REBOOT_BLUEPRINT.md（v2.0）并看 git log 最近两笔提交（M0 与 M1 卡 1 已实现并推送）；参考 cleaning_decal.gd / props_carry.gd 的接入方式与 test_save.gd 回归写法。
本轮范围：新建 repair_spot.gd 与 paint_strip.gd，接入第一人称手部/工具切换与 HUD 提示，补 scenarios/v034b-repair.json 截图场景与 test_save.gd 第 9 项回归；Godot 不在 PATH 时用 C:\Users\markx\.dsh\bin\godot.cmd。
不碰 docs/REBOOT_BLUEPRINT.md 定稿与渲染基线，不做卡 3 的完整通电逻辑，不做新地图/新家具/3D 运行时 UV 遮罩 Shader。

M1 卡 2（v0.34-b：分步修补 + 竖条快刷）方案确认，按以下 5 点细节修正后直接开工：

1. 修补交互改为「点击节拍三连动作」而非长按读条：
   - 对准坏点时，每次点击左键执行 1 个清晰动作节点（锤击/拧紧/装保险丝，动作间隔约 0.35s），共 2–3 下完成；每一下都必须有可见的模型/状态变化（木板压紧、补丁贴合、元件到位）+ 音调递升 + 木屑/火花粒子 + 镜头微震，最后一下触发「咔」收尾音并切为已修好外观。
   - 4–5 个坏点（含「屋顶/檐口漏点」）全部摆放在玩家站立可达的高度与射程内（离地 ≤ 2.4m、交互距离 ≤ 3.0m），绝不需要垫脚或梯子，且不遮挡原有门轴与工作台回归路径。

2. 竖条快刷（paint_strip.gd）防穿帮与连刷手感：
   - 直接采用风险项里的稳妥方案：在木屋室内墙面内侧贴装独立可刷漆竖条覆面（向内偏移 3–5mm 防 Z-fighting），每面墙按 4–6 条划分（宽约 0.8–1.2m），严格避开门洞与所有窗洞（不要糊住窗户玻璃）。
   - 支持「按住左键横向扫过连刷」：扫中某条 0.5–0.6s 自下而上拉满新材质后，无需松手即可滑向下一条继续刷；整面墙全部刷完触发一次「焕然一新」的收尾音效与轻微反馈。

3. 配色与 M1 颜料消耗约定：
   - 手持滚筒时复用 `C` 键循环切换 4–5 种室内色号（注意：手持滚筒时优先切色号，不要同时触发家具换色），必须包含「莫兰迪暖灰（warm_gray）」与暖白/浅米/淡木等色号（为 M3 老顾怪癖预留）。
   - M1 原型阶段暂不硬扣除颜料导致刷一半停摆（可保留扣料钩子或仅做消耗提示，保持玩家在原型里可以反复试色不卡死）。

4. 统一工具切换与第一人称呈现：
   - 将拖把、修补工具（锤/扳手）、油漆滚筒平滑并入现有第一人称手部与工具切换体系，不与现有快捷功能键冲突，并在 HUD 显示当前工具与极简操作提示。

5. 提交纪律不变：
   - 完成 capture.ps1 -Scenario scenarios/v034b-repair.json 真实 GPU 截图目视验收（修前/中/后、刷漆前/中/后）与 -Regression all（save 9 + story 2）全部 PASS 后，仅本地 git commit（如 feat(v0.34-b): ...），暂不 push。
   - 完成后汇报截图核查结论、实测手感自评，并更新 docs/HANDOFF.md 写入下一条提示词（M1 卡 3：拉闸通电 + house_condition 串联 + Before/After 拍照）。
```

---

## 二、当前状态

| 项 | 状态 | 说明 |
|---|---|---|
| M0 v0.33 | **已完成并推送**（`a3c38c4`） | 蓝图 v2.0 锁版、存档 v3 骨架与迁移、99 件 `catalog_tags`、`commission_data.json` / `night_events.json` |
| M1 卡 1 v0.34-a | **已完成并推送**（`366d677`） | `cleaning_decal.gd`（Decal 污渍 + 窗面贴片）、`props_carry.gd`（6–8 件垃圾、E 抓/左键抛出/右键轻放/入框 +1 材料）、拖把 `toggle_mop`（默认 6）、按住扫擦 + ≥90% 连锁全清、`test_save.gd` 第 8 项 |
| M1 卡 2 v0.34-b | **待开始（下一条）** | `repair_spot.gd` + `paint_strip.gd`，见上方提示词 |
| M1 卡 3 v0.34-c | 排队 | 拉闸通电 + `house_condition.gd` 六阶段串联 + Before/After 拍照 |
| M1 收尾 | 排队 | 3 张卡合并验收、三档画质复查、M1 整体通过后由用户确认统一 push |
| M2 – M8 | 排队 | 见 `ROADMAP.md` 与 `docs/REBOOT_BLUEPRINT.md` §13 |

---

## 三、稳定队列（后续卡片的范围提示，供收尾时自动写成任务卡）

- **M1 卡 3（v0.34-c）**：拉闸通电（保险丝 + 电闸 → 室内灯亮）、`house_condition.gd` 把清/擦/修/涂串成 `Ruin → Cleared → Sealed → Powered` 阶段（先不接委托与存档，或仅写入 v3 `properties` 预留）、交付点拍照生成 Before/After 对比照存 `user://screenshots/`。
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
4. `git add` 相关文件 → `git commit`（带版本号，如 `feat(v0.34-b): ...`）→ **默认不 push**，等用户确认或里程碑整体验收通过。
5. 最终回复里附上：改动摘要、截图结论、回归结果、以及一句提醒「下一条提示词已写入 `docs/HANDOFF.md`」。
