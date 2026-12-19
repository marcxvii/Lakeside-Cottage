# 自动接力棒（HANDOFF）

> **给任意新会话 / 新 Agent 的唯一入口文件**。读完本文件 + `docs/REBOOT_BLUEPRINT.md` v2.0 后，直接把「下一条提示词」当作当前任务执行即可。
> **维护规则（每个 Agent 收尾时必须做）**：任务完成并验收通过后，更新本文件：把已完成项移到「已完成」、把下一项写到「下一条提示词」并补上任务卡、同步 `ROADMAP.md` 状态、`git commit`。**不 push**（仅当用户明确说 push，或整个里程碑 M1/M2… 验收通过时）。

---

## 一、下一条提示词（直接复制到新窗口）

```
继续 Lakeside Cottage 的 M1 卡 3（v0.34-c：拉闸通电、房屋阶段和 Before/After 拍照）。
先读 CLAUDE.md、ROADMAP.md、docs/HANDOFF.md 与 docs/REBOOT_BLUEPRINT.md v2.0 §5.7、§13。卡 1、2 已完成，卡 2 仅本地提交。

1. 复用 cleaning_decal、props_carry、repairs.spots 和 paint.strips。新建 house_condition.gd，按蓝图定义六阶段。本卡实现到 Powered，保留 Furnished、Lit_Inhabited 接口。垃圾清空且污渍清理 ≥90% 才算 Cleared，窗台、墙洞、檐口全部修好才算 Sealed。允许提前动手，完成条件后自动补算阶段。
2. 在湖畔经典木屋主线室内接入可达的实体电闸。沿用 install_fuse 结果，验证缺保险丝时有提示、安装后可拉闸、室内灯实际亮起，昼夜更新不能覆盖电闸状态。保留原有门、工作台、手电和其他房型的交互。
3. 施工前记录固定机位无 HUD 原图，通电后在交付点拍同机位 After，对比照存 user://screenshots/。避免覆盖旧照片。原型阶段不接委托、不扩地图或家具、不改锁版蓝图和全局渲染。存档至多使用 v3 properties 预留字段。
4. 先拍基线，再用 tools/capture/capture.ps1 从隔离桌面实测完整操作链、未通电/通电和对比照片。新增 save 第 10 项，同步 regression.py 严格计数，跑 -Regression all 和 python -B tools/capture/test_review.py。检查图片、回归及输入后更新台账，本地提交 feat(v0.34-c)，M1 整体验收和统一推送留到收尾。
```

---

## 二、当前状态

| 项 | 状态 | 说明 |
|---|---|---|
| M0 v0.33 | **已完成并推送**（`a3c38c4`） | 蓝图 v2.0 锁版、存档 v3 骨架与迁移、99 件 `catalog_tags`、`commission_data.json` / `night_events.json` |
| M1 卡 1 v0.34-a | **已完成并推送**（`366d677`） | `cleaning_decal.gd`（Decal 污渍 + 窗面贴片）、`props_carry.gd`（6–8 件垃圾、E 抓/左键抛出/右键轻放/入框 +1 材料）、拖把 `toggle_mop`（默认 6）、按住扫擦 + ≥90% 连锁全清、`test_save.gd` 第 8 项 |
| M1 卡 2 v0.34-b | **已完成，本地提交** | 7 修补锤，4 处坏点各 2–3 击，间隔 0.35 秒。8 滚筒，四面墙 21 条，每条 0.55 秒，C 循环五色。进度仅当前场景，暂不扣料。v034b-repair 六张均衡档截图、save 9、story 2、工具 8 项通过 |
| M1 卡 3 v0.34-c | **待开始（下一条）** | 拉闸通电 + `house_condition.gd` 六阶段串联 + Before/After 拍照 |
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
