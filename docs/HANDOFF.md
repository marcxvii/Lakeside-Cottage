# 自动接力棒（HANDOFF · v3.0 分轮迭代）

> **给任意新会话 / 新 Agent 的唯一入口文件**。读完本文件 + [docs/REBOOT_BLUEPRINT.md](./REBOOT_BLUEPRINT.md)（v3.0）+ [室内视觉参考图库](./references/interior_vision/README.md) + [ROADMAP.md](../ROADMAP.md) 后，直接按下方状态接力。
> **维护规则**：每轮只聚焦一个主要体验目标；**未经制作人实机体验/审美验收，不得擅自将当前轮次标记为已完成或跳入下一轮**。每轮交付后同步更新本文件与 [ROADMAP.md](../ROADMAP.md)，并按门禁自动 `git add -A` / `git commit` / `git push`。

---

## 一、下一条提示词（直接复制到新窗口）

```
继续 Lakeside Cottage v3.0 分轮迭代。先读 docs/HANDOFF.md、ROADMAP.md、docs/REBOOT_BLUEPRINT.md（v3.0）与 docs/references/interior_vision/README.md。
1. 当前处于「第一轮：高品质湖景样板间」的【待制作人审美验收】阶段，先根据制作人通过 Play-Showcase.cmd 或主菜单「湖景样板间」按钮实机漫步/坐下观景后的最新审美反馈继续微调第一轮。
2. 只有在制作人明确通过第一轮验收后，才可将第一轮标为完成并进入「第二轮：家具摆放系统体验打磨」（检查 placement_system.gd 的碰撞检测、包围体重叠、墙面穿模、摆放边界、红/绿预览反馈、旋转精度及撤销操作）。
3. 视觉与回归验证一律走 tools/capture/capture.ps1 隔离桌面真实 GPU（同机位基线与 -Before 复拍、-Regression all），改完同步 HANDOFF/ROADMAP 并按门禁审查提交推送。
```

---

## 二、分轮开发进度（v3.0 独立代码审计后）

| 轮次 | 主要体验目标 | 状态 | 说明 |
|---|---|---|---|
| **第一轮** | **高品质湖景样板间** | **进行中（待制作人审美验收）** | 已建立独立可进入、可自由漫步/坐下观景/开关移门与壁炉且零存档污染的 88 m² 挑高人字坡顶湖景样板间 + 37 m² 悬挑临水玻璃露台（`scripts/world/lakeside_showcase.gd`），精选 18 件高模 CC0/工坊家具组合、重做连续远景雪峰与对岸松林带；已提供 `Play-Showcase.cmd` 与主菜单「湖景样板间」入口，完成白天/沙发观景/壁炉餐区/黄昏室内/黄昏外观/夜晚/雨天 8 机位真实 GPU 截图、3 轮迭代对比与三档画质性能采集 |
| **第二轮** | **家具摆放系统体验打磨** | 待第一轮验收 | 碰撞检测、包围体重叠、墙面穿模、摆放边界、红/绿预览反馈、旋转精度、撤销操作 |
| **第三轮** | **委托装修自由度提升** | 待开始 | 将客户需求从硬编码指定型号（`ITEM_MAP` / `REQUIRED_ITEM_ORDER`）改为品类与合理属性要求 |
| **第四轮** | **清洁、修补与刷墙操作手感** | 待开始 | 核心翻新动词反馈节奏、视觉表现与操作流畅度 |
| **第五轮** | **第二份真实可玩的装修委托** | 待开始 | 不扩图前提下实现第二份小型真实委托，验证连续两轮装修与自家改善闭环 |
| **第六轮** | **经济系统与长期成长闭环** | 待开始 | 定价梯度、购买/拆解/取消退款一致性与长期住宅改善动机 |
| **第七轮** | **工程问题修复与整体品质打磨** | 待开始 | 入口路由、Before/After 读档准确性、旧版生存/燃料/Buff 残留清理、第三方资产授权记录与收尾 |

---

## 三、第一轮交付物索引（供制作人直接验收）

- **一键独立试玩入口（不影响主线与存档）**：仓库根目录双击 [Play-Showcase.cmd](../Play-Showcase.cmd)，或打开游戏后点击主菜单 / Esc 暂停菜单中的 **「湖景样板间」** 按钮。
- **样板间内快捷操作**：`WASD` 自由漫步室内与临水露台 · `E` 坐上湖景转角沙发 / 壁炉扶手椅 / 临窗休闲椅 / 露台躺椅 / 推开露台玻璃移门 / 开关石砌壁炉 / 开关氛围灯 · `T` 切换昼夜 · `R` 切换天气（晴/雨/雾/雪）· `P` 拍照模式 · `Esc` 退出样板间返回主线。
- **核心新增/修改文件**：
  - [lakeside_showcase.gd](../godot-lakeside/scripts/world/lakeside_showcase.gd)
  - [main.gd](../godot-lakeside/scripts/main.gd)
  - [hud.gd](../godot-lakeside/scripts/ui/hud.gd)
  - [time_weather.gd](../godot-lakeside/scripts/core/time_weather.gd)
  - [lakeside-showcase.json](../tools/capture/scenarios/lakeside-showcase.json)
- **真实 GPU 截图与对比报告**：
  - 最终 8 机位实机图与 HTML 报告：`tools/capture/output/r1-showcase-v3/index.html`
  - 迭代前后同机位对比报告：`tools/capture/output/r1-showcase-v3-comparison.html`
  - 原版湖畔小屋基线参考：`tools/capture/output/r1-baseline/index.html`
