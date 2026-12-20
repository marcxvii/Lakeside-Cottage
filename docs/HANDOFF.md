# 自动接力棒（HANDOFF · v3.0 分轮迭代）

> **给任意新会话 / 新 Agent 的唯一入口文件**。读完本文件 + [docs/REBOOT_BLUEPRINT.md](./REBOOT_BLUEPRINT.md)（v3.0）+ [室内视觉参考图库](./references/interior_vision/README.md) + [ROADMAP.md](../ROADMAP.md) 后，直接按下方状态接力。
> **维护规则**：每轮只聚焦一个主要体验目标；**未经制作人实机体验/审美验收，不得擅自将当前轮次标记为已完成或跳入下一轮**。每轮交付后同步更新本文件与 [ROADMAP.md](../ROADMAP.md)，并按门禁自动 `git add -A` / `git commit` / `git push`。

---

## 一、下一条提示词（直接复制到新窗口，或直接发「继续」）

```
继续 Lakeside Cottage v3.0 分轮迭代：启动【第二轮：家具摆放系统体验打磨】。先读 docs/HANDOFF.md、ROADMAP.md 与 docs/REBOOT_BLUEPRINT.md（v3.0）。
本轮唯一主要目标：打磨 placement_system.gd 及相关交互链路，使家具摆放成为真正具有创造乐趣的核心玩法：
1. 完善家具包围体重叠检测、墙面穿模校验与合法摆放边界约束；
2. 提供清晰的红/绿（可放/不可放）实时半透明预览反馈与原因提示（不再在非法位置直接消失预览）；
3. 打磨旋转精度（45° / 15° 精细旋转键位与屏幕提示清晰可用）；
4. 补全家具摆放撤销操作（Undo，含摆放/移动/收起的合理回退与状态同步，不污染存档与资金一致性）；
5. 暂不修改委托品类化（第三轮）、清洁修补刷墙手感（第四轮）及无关外围功能；
6. 完成后通过 tools/capture/capture.ps1 隔离桌面跑真实 GPU 截图（前后对比）与 -Regression all，提交可运行版本并推送，等待制作人实机试玩验收。
```

---

## 二、分轮开发进度（v3.0 独立代码审计后）

| 轮次 | 主要体验目标 | 状态 | 说明 |
|---|---|---|---|
| **第一轮** | **高品质湖景样板间** | **已完成（制作人审美验收通过 · v0.39.3）** | 已交付 **142 m² L 型多分区湖景住宅**（玄关木格栅隔断 → 88 m² 挑高 5.05m 客厅与内嵌储柴壁龛毛石壁炉 → 临湖餐区 → 穿廊门洞 → 49 m² 独立 270° 全景主卧套房，含 3.25m 木平顶点状筒灯、木格栅床头墙与可躺卧观景大床 + 17.6m 环绕悬挑临水玻璃露台，`scripts/world/lakeside_showcase.gd`）；10 张视觉基准参考图全量入库 `docs/references/interior_vision/`；提供 `Play-Showcase.cmd` 与主菜单「湖景样板间」独立零存档污染入口，通过 8 机位真实 GPU 截图（v5）、三档画质 180 帧性能采样与全量回归验证 |
| **第二轮** | **家具摆放系统体验打磨** | **下一轮待启动** | 碰撞检测、包围体重叠、墙面穿模、摆放边界、红/绿预览反馈、旋转精度、撤销操作（核心文件：`placement_system.gd`、`main.gd`、`hud.gd`） |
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
  - 最新 142 m² 多分区（客厅/穿廊/主卧白天与暮色/L型外观/夜晚/雨天）8 机位报告：`tools/capture/output/r1-showcase-v5/index.html`
  - 单厅阶段 8 机位对比报告：`tools/capture/output/r1-showcase-v3-comparison.html`
  - 三档画质 180 帧 GPU 性能报告：`tools/capture/output/r1-showcase-perf-v2/index.html`
  - 原版湖畔小屋基线参考：`tools/capture/output/r1-baseline/index.html`
